// ablage_vfs.dart — das Dateisystem unter SQLite im Browser.
//
// SQLite schreibt SOFORT (synchron), IndexedDB kann nur mit Warten. Also
// arbeitet SQLite hier im Arbeitsspeicher, und was sich aendert, geht gleich
// danach in den dauerhaften Speicher ([BlockSpeicher]).
//
// WARUM NICHT IndexedDbFileSystem AUS package:sqlite3 (bis 25.12.2026 benutzt).
// Scheitert dort ein Vorgang, etwa weil der Speicher voll ist, ist er VERGESSEN:
// die Aenderung gilt als geschrieben, und spaetere landen trotzdem. In IndexedDB
// lag dann eine Datenbank aus zwei Staenden. Nach dem Neuladen fehlten
// Nachrichten, die beim anderen schon "gelesen" hiessen, und der Ratchet stand
// auf einem Stand, den die Gegenseite laengst verbraucht hatte: der Chat blieb in
// beide Richtungen still (Funktionstest vom 25.12.2026, B-001).
//
// WAS HIER GILT:
//   * NICHTS WIRD VERGESSEN. Eine Aenderung bleibt vorgemerkt, bis sie wirklich
//     steht, und wird so lange wieder versucht.
//   * NUR GANZE STAENDE. Ein Vorgang traegt alles, was seit dem letzten
//     dazukam, und zwar zwischen zwei Transaktionen von SQLite: die laufen
//     synchron, der Schnappschuss entsteht erst danach. Im Speicher liegt damit
//     immer ein Stand, den es wirklich gab, wenn auch vielleicht ein aelterer.
//   * [bisJetzt] SAGT DIE WAHRHEIT. Daran haengt, was gesendet und was dem Relay
//     bestaetigt wird (net/relay_client.dart, `erstFest`).
//
// Reines Dart, ohne Browser: test/core/ablage_vfs_test.dart faehrt echtes SQLite
// darauf. Die Schicht zu IndexedDB ist block_speicher_web.dart.

import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:sqlite3/common.dart';

import 'merkzettel.dart';

/// Was mit EINER Datei geschehen soll, vom letzten festen Stand aus.
class DateiAenderung {
  const DateiAenderung(
    this.name, {
    required this.vorherDa,
    required this.laenge,
    this.vonVorn = false,
    this.abAb,
    this.bloecke = const {},
  });

  final String name;

  /// Ob sie im Speicher liegen MUSS. Fehlt sie dort, hat jemand ihn geleert
  /// ([SpeicherGeleert]).
  final bool vorherDa;

  /// Null: die Datei soll weg.
  final int? laenge;

  /// Alles Bisherige gilt nicht mehr.
  final bool vonVorn;

  /// Bloecke ab hier wegnehmen, bevor [bloecke] geschrieben werden.
  final int? abAb;

  /// Anfang in der Datei -> ganzer Block ([AblageVfs.blockGroesse] Byte).
  final Map<int, Uint8List> bloecke;
}

/// Der dauerhafte Speicher ist nicht mehr der, den wir gefuellt haben (der
/// Nutzer hat die Websitedaten geloescht, waehrend BitDM offen war). Einzelne
/// Bloecke hineinzuschreiben ergaebe eine kaputte Datei.
class SpeicherGeleert implements Exception {
  const SpeicherGeleert();
}

/// Wo die Dateien ueber das Neuladen hinaus liegen.
abstract interface class BlockSpeicher {
  Future<Map<String, Uint8List>> lade();

  /// ALLES ODER NICHTS, und fertig erst, wenn es das Neuladen uebersteht.
  Future<void> schreibe(List<DateiAenderung> was);

  Future<void> schliesse();
}

class _Datei {
  _Datei([Uint8List? inhalt])
      : _puffer = inhalt ?? Uint8List(0),
        laenge = inhalt?.length ?? 0;

  Uint8List _puffer;
  int laenge;

  void schreibe(Uint8List daten, int ab) {
    final ende = ab + daten.length;
    if (ende > _puffer.length) {
      _puffer = Uint8List(max(ende, _puffer.length * 2))
        ..setRange(0, laenge, _puffer);
    }
    _puffer.setRange(ab, ende, daten);
    laenge = max(laenge, ende);
  }

  /// Hinter dem Ende stehen immer Nullen: waechst die Datei wieder, darf dort
  /// nichts Altes auftauchen.
  void setzeLaenge(int neu) {
    if (neu > _puffer.length) schreibe(Uint8List(neu - laenge), laenge);
    if (neu < laenge) _puffer.fillRange(neu, laenge, 0);
    laenge = neu;
  }

  int lies(Uint8List ziel, int ab) {
    final n = min(ziel.length, laenge - ab);
    if (n <= 0) return 0;
    ziel.setRange(0, n, _puffer, ab);
    return n;
  }

  Uint8List block(int ab) => Uint8List(AblageVfs.blockGroesse)
    ..setRange(0, min(AblageVfs.blockGroesse, laenge - ab), _puffer, ab);
}

/// Was seit dem letzten festen Stand an einer Datei anders ist. Nur Vermerke:
/// der Inhalt kommt beim Schreiben aus dem Arbeitsspeicher.
class _Offen {
  final Set<int> bloecke = {};
  bool vonVorn = false;
  int? abAb;

  void kuerze(int ab) => abAb = min(abAb ?? ab, ab);

  /// [aelter] ist gescheitert und kommt wieder dazu.
  void nimmDazu(_Offen aelter) {
    // Wurde sie seither neu angelegt, zaehlt das Aeltere nicht mehr.
    if (vonVorn) return;
    vonVorn = aelter.vonVorn;
    bloecke.addAll(aelter.bloecke);
    if (aelter.abAb case final ab?) kuerze(ab);
  }
}

final class AblageVfs extends BaseVirtualFileSystem {
  AblageVfs._(this._speicher, {required super.name});

  /// Liest alles ein. Danach ist der Arbeitsspeicher das Original.
  static Future<AblageVfs> oeffne(BlockSpeicher speicher,
      {required String name}) async {
    final v = AblageVfs._(speicher, name: name);
    for (final MapEntry(key: n, value: inhalt) in (await speicher.lade()).entries) {
      v._dateien[n] = _Datei(inhalt);
      v._fest.add(n);
    }
    return v;
  }

  static const int blockGroesse = 4096;

  /// Laenger wartet niemand auf einen Vorgang. Danach gilt er als gescheitert,
  /// auch wenn er vielleicht noch fertig wird.
  static Duration frist = const Duration(seconds: 15);

  /// So lange Pause, bevor es nach einem Fehlschlag von selbst weitergeht.
  static Duration pause = const Duration(seconds: 5);

  final BlockSpeicher _speicher;
  final Map<String, _Datei> _dateien = {};

  /// Zwischendateien von SQLite. Sie gibt es nur hier.
  final Set<String> _fluechtig = {};

  /// Was im Speicher liegt, soweit wir wissen.
  final Set<String> _fest = {};

  final Map<String, _Offen> _offen = {};

  /// Wie viele Aenderungen es gab, und bis zu welcher alles steht.
  int _stand = 0;
  int _stehtBis = 0;

  Future<bool>? _lauf;
  bool _geplant = false;
  bool _zu = false;
  Timer? _wecker;

  /// Ob gerade nichts mehr dauerhaft wird. Von da an ist jede Zusage falsch, die
  /// auf diesem Speicher beruht.
  bool get klemmt => _klemmt;
  bool _klemmt = false;

  /// Meldet jeden Wechsel von [klemmt].
  Stream<bool> get klemmen => _klemmen.stream;
  final _klemmen = StreamController<bool>.broadcast(sync: true);

  // ═══════════════════════════════════════════════════════════ Festschreiben

  /// Kehrt zurueck, wenn alles, was BIS JETZT geschrieben wurde, das Neuladen
  /// uebersteht. `false`: es steht nicht da, oder niemand weiss es.
  Future<bool> bisJetzt() async {
    final ziel = _stand;
    while (_stehtBis < ziel) {
      if (_zu) return false;
      if (!await (_lauf ?? _schreibe())) return false;
    }
    return true;
  }

  /// Schreibt den Rest und macht zu. Danach nimmt das Dateisystem nichts mehr an.
  Future<bool> schliesse() async {
    final ok = await bisJetzt();
    _zu = true;
    _wecker?.cancel();
    await _speicher.schliesse();
    return ok;
  }

  /// Loescht die Datenbank [name] und was mit [dazu] am Namen daneben liegt, bis in den
  /// Speicher. `false`: dort liegt sie noch. Dann steht auf [zettel], WELCHE weg soll,
  /// und der naechste Start bringt es zu Ende ([holeLoeschenNach]).
  ///
  /// NUR IHR ANFANG STEHT DARAUF: sqlite3mc legt dort sechzehn zufaellige Bytes ab, in
  /// jeder Datenbank andere. Was danach neu entsteht, trifft der Zettel also nie.
  Future<bool> loescheGanz(String name, List<String> dazu, Merkzettel zettel) async {
    if (_anfang(name) case final a?) zettel.schreibe(a);
    for (final n in [name, for (final d in dazu) '$name$d']) {
      xDelete(n, 0);
    }
    if (!await bisJetzt()) return false;
    zettel.leere();
    return true;
  }

  /// GLEICH NACH DEM OEFFNEN: wurde ein [loescheGanz] nicht fertig, sind die Dateien ab
  /// jetzt weg, und der Speicher zieht nach. Klemmt er wieder, bleibt der Zettel.
  Future<void> holeLoeschenNach(List<String> dazu, Merkzettel zettel) async {
    final steht = zettel.lies();
    if (steht == null) return;
    for (final n in _dateien.keys) {
      if (_anfang(n) == steht) {
        await loescheGanz(n, dazu, zettel);
        return;
      }
    }
    zettel.leere();
  }

  String? _anfang(String name) {
    final d = _dateien[name];
    if (d == null || d.laenge < 16) return null;
    return [
      for (final b in Uint8List.sublistView(d.block(0), 0, 16))
        b.toRadixString(16).padLeft(2, '0')
    ].join();
  }

  void _geaendert() {
    _stand++;
    if (_geplant || _lauf != null || _klemmt || _zu) return;
    _geplant = true;
    // ALS MICROTASK: das laeuft, sobald der synchrone Teil durch ist, also nach
    // dem COMMIT und nie mitten in einer Transaktion. Ein Zeitgeber waere im
    // Hintergrund auf eine Sekunde und mehr gedrosselt.
    scheduleMicrotask(() {
      _geplant = false;
      if (_lauf == null && !_zu && _stehtBis < _stand) unawaited(_schreibe());
    });
  }

  /// Ueber einen Microtask, damit [_lauf] steht, bevor der Vorgang endet.
  Future<bool> _schreibe() => _lauf = Future.microtask(_einVorgang);

  Future<bool> _einVorgang() async {
    _wecker?.cancel();
    final stand = _stand;
    final unterwegs = Map.of(_offen);
    _offen.clear();
    final was = [
      for (final MapEntry(key: n, value: o) in unterwegs.entries) ?_aenderung(n, o)
    ];
    var ok = false;
    try {
      // Einer, auf den schon einmal vergeblich gewartet wurde: erst muss der
      // weg sein, sonst stauten sich die naechsten dahinter.
      if (_haengt case final h?) await h.timeout(frist);
      if (was.isNotEmpty) await _mitFrist(_speicher.schreibe(was));
      ok = true;
      _stehtBis = stand;
      for (final a in was) {
        a.laenge == null ? _fest.remove(a.name) : _fest.add(a.name);
      }
    } on SpeicherGeleert {
      // Von vorn, und zwar alles.
      _fest.clear();
      _offen.clear();
      _dateien.forEach(_merkeGanz);
      return _schreibe();
    } catch (_) {
      unterwegs.forEach((n, aelter) {
        (_offen[n] ??= _Offen()).nimmDazu(aelter);
      });
    }
    _lauf = null;
    _setzeKlemmt(!ok);
    if (_zu) return ok;
    if (!ok) {
      _wecker = Timer(pause, () {
        if (_lauf == null && !_zu) unawaited(_schreibe());
      });
    } else if (_stehtBis < _stand) {
      unawaited(_schreibe());
    }
    return ok;
  }

  Future<void> _mitFrist(Future<void> vorgang) =>
      vorgang.timeout(frist, onTimeout: () {
        _haengt = vorgang
            .then((_) {}, onError: (Object _) {})
            .whenComplete(() => _haengt = null);
        throw TimeoutException('der Speicher antwortet nicht', frist);
      });

  Future<void>? _haengt;

  DateiAenderung? _aenderung(String name, _Offen o) {
    final d = _dateien[name];
    final da = _fest.contains(name);
    // Zwischen zwei Staenden angelegt und wieder geloescht, wie das Journal
    // jeder Transaktion.
    if (d == null && !da) return null;
    return DateiAenderung(
      name,
      vorherDa: da,
      laenge: d?.laenge,
      vonVorn: o.vonVorn,
      abAb: o.abAb,
      bloecke: {
        if (d != null)
          for (final ab in o.bloecke)
            if (ab < d.laenge) ab: d.block(ab)
      },
    );
  }

  void _merkeGanz(String name, _Datei d) {
    if (_fluechtig.contains(name)) return;
    final o = _offen[name] = _Offen()..vonVorn = true;
    for (var ab = 0; ab < d.laenge; ab += blockGroesse) {
      o.bloecke.add(ab);
    }
  }

  void _setzeKlemmt(bool neu) {
    if (_klemmt == neu) return;
    _klemmt = neu;
    if (!_klemmen.isClosed) _klemmen.add(neu);
  }

  // ══════════════════════════════════════════════════════════════ fuer SQLite

  void _pruefeOffen() {
    if (_zu) throw const VfsException(SqlError.SQLITE_IOERR);
  }

  @override
  int xAccess(String path, int flags) => _dateien.containsKey(path) ? 1 : 0;

  @override
  void xDelete(String path, int syncDir) {
    _pruefeOffen();
    if (_dateien.remove(path) == null || _fluechtig.remove(path)) return;
    _offen[path] = _Offen()..vonVorn = true;
    _geaendert();
  }

  @override
  String xFullPathName(String path) => _namen.xFullPathName(path);
  static final _namen = InMemoryFileSystem(name: 'bitdm-namen');

  @override
  XOpenResult xOpen(Sqlite3Filename path, int flags) {
    final name = path.path ?? '/zufall-${random.nextInt(0x100000000)}';
    final kurz = flags & SqlFlag.SQLITE_OPEN_DELETEONCLOSE != 0;
    if (!_dateien.containsKey(name)) {
      if (flags & SqlFlag.SQLITE_OPEN_CREATE == 0) {
        throw const VfsException(SqlError.SQLITE_CANTOPEN);
      }
      _pruefeOffen();
      _dateien[name] = _Datei();
      if (kurz || path.path == null) {
        _fluechtig.add(name);
      } else {
        _offen[name] = _Offen()..vonVorn = true;
        _geaendert();
      }
    }
    return (outFlags: 0, file: _Griff(this, name, wegBeimSchliessen: kurz));
  }

  @override
  void xSleep(Duration duration) {}
}

class _Griff extends BaseVfsFile {
  _Griff(this._v, this._name, {required this.wegBeimSchliessen});

  final AblageVfs _v;
  final String _name;
  final bool wegBeimSchliessen;
  var _sperre = SqlFileLockingLevels.SQLITE_LOCK_NONE;

  _Datei get _d => _v._dateien[_name] ??= _Datei();

  void _merke(void Function(_Offen o) was) {
    if (_v._fluechtig.contains(_name)) return;
    was(_v._offen[_name] ??= _Offen());
    _v._geaendert();
  }

  @override
  int readInto(Uint8List buffer, int offset) => _d.lies(buffer, offset);

  @override
  void xWrite(Uint8List buffer, int fileOffset) {
    _v._pruefeOffen();
    if (buffer.isEmpty) return;
    // Von hinter dem alten Ende an ist auch die Luecke dazwischen neu.
    final von = min(fileOffset, _d.laenge);
    _d.schreibe(buffer, fileOffset);
    final bis = fileOffset + buffer.length;
    const g = AblageVfs.blockGroesse;
    _merke((o) {
      for (var ab = von ~/ g * g; ab < bis; ab += g) {
        o.bloecke.add(ab);
      }
    });
  }

  @override
  void xTruncate(int size) {
    _v._pruefeOffen();
    const g = AblageVfs.blockGroesse;
    final kuerzer = size < _d.laenge;
    _d.setzeLaenge(size);
    _merke((o) {
      if (!kuerzer) return;
      final ab = (size + g - 1) ~/ g * g;
      o
        ..bloecke.removeWhere((b) => b >= ab)
        ..kuerze(ab);
      // Der angeschnittene letzte Block, hinten jetzt mit Nullen.
      if (size % g != 0) o.bloecke.add(size ~/ g * g);
    });
  }

  @override
  int xFileSize() => _d.laenge;

  /// Warten geht hier nicht. Wer wissen muss, ob es steht, fragt
  /// [AblageVfs.bisJetzt].
  @override
  void xSync(int flags) {}

  @override
  void xClose() {
    if (wegBeimSchliessen) _v.xDelete(_name, 0);
  }

  @override
  int xCheckReservedLock() =>
      _sperre >= SqlFileLockingLevels.SQLITE_LOCK_RESERVED ? 1 : 0;

  @override
  void xLock(int mode) => _sperre = mode;

  @override
  void xUnlock(int mode) => _sperre = mode;
}
