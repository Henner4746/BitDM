// Das Dateisystem unter SQLite im Browser (core/store/ablage_vfs.dart), hier mit
// ECHTEM SQLite ueber einem nachgebauten IndexedDB.
//
// Worum es geht: Funktionstest vom 25.12.2026, B-001. War der Speicher des
// Browsers voll und die Seite wurde neu geladen, fehlten Nachrichten, und der
// Chat blieb danach fuer immer still. IndexedDB selbst prueft nur ein Browser
// (tools/web_zwei_browser.py).

import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:bitdm/core/store/ablage_vfs.dart';
import 'package:bitdm/core/store/merkzettel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Wie IndexedDB: je Datei eine Laenge und Bloecke, alles oder nichts.
class Bloecke implements BlockSpeicher {
  final dateien = <String, (int, Map<int, Uint8List>)>{};
  bool voll = false;
  bool haengt = false;
  int vorgaenge = 0;

  Bloecke kopie() => Bloecke()
    ..dateien.addAll({
      for (final e in dateien.entries) e.key: (e.value.$1, Map.of(e.value.$2))
    });

  @override
  Future<Map<String, Uint8List>> lade() async => {
        for (final e in dateien.entries) e.key: inhalt(e.key),
      };

  Uint8List inhalt(String name) {
    final (laenge, bloecke) = dateien[name]!;
    final aus = Uint8List(laenge);
    bloecke.forEach((ab, b) {
      expect(ab, lessThan(laenge), reason: 'ein Block hinter dem Ende');
      aus.setRange(ab, min(ab + b.length, laenge), b);
    });
    return aus;
  }

  @override
  Future<void> schreibe(List<DateiAenderung> was) async {
    vorgaenge++;
    if (haengt) await Completer<void>().future;
    await Future<void>.delayed(Duration.zero);
    if (voll) throw StateError('IndexedDB: QuotaExceededError');
    final neu = Map.of(dateien);
    for (final a in was) {
      final da = neu[a.name];
      if (a.laenge == null) {
        neu.remove(a.name);
        continue;
      }
      if (da == null && a.vorherDa) throw const SpeicherGeleert();
      final b = a.vonVorn || da == null ? <int, Uint8List>{} : Map.of(da.$2);
      if (a.abAb case final ab?) b.removeWhere((k, _) => k >= ab);
      for (final e in a.bloecke.entries) {
        expect(e.value, hasLength(AblageVfs.blockGroesse));
        b[e.key] = e.value;
      }
      neu[a.name] = (a.laenge!, b);
    }
    dateien
      ..clear()
      ..addAll(neu);
  }

  @override
  Future<void> schliesse() async {}
}

class Zettel implements Merkzettel {
  String? steht;
  @override
  String? lies() => steht;
  @override
  void schreibe(String wert) => steht = wert;
  @override
  void leere() => steht = null;
}

void main() {
  late Bloecke sp;
  late AblageVfs vfs;
  late Database db;
  var lauf = 0;

  Future<(AblageVfs, Database)> oeffne(Bloecke s) async {
    final v = await AblageVfs.oeffne(s, name: 'probe-${lauf++}');
    sqlite3.registerVirtualFileSystem(v);
    final d = sqlite3.open('bitdm.db', vfs: v.name);
    addTearDown(() {
      d.close();
      sqlite3.unregisterVirtualFileSystem(v);
    });
    d.execute('PRAGMA journal_mode = DELETE');
    return (v, d);
  }

  setUp(() async {
    AblageVfs.pause = const Duration(milliseconds: 40);
    AblageVfs.frist = const Duration(seconds: 15);
    sp = Bloecke();
    (vfs, db) = await oeffne(sp);
    db.execute('CREATE TABLE n (id INTEGER PRIMARY KEY, text TEXT, stand INTEGER)');
    expect(await vfs.bisJetzt(), isTrue);
  });

  void schreibe(int nr, {int gross = 300}) {
    db
      ..execute('BEGIN IMMEDIATE')
      ..execute('INSERT INTO n (text, stand) VALUES (?, ?)', ['$nr-${'x' * gross}', nr])
      ..execute('UPDATE n SET stand = ?', [nr])
      ..execute('COMMIT');
  }

  /// Was nach dem Neuladen da waere. Prueft gleich, dass es EIN Stand ist.
  Future<List<int>> nachDemNeuladen() async {
    final (_, d) = await oeffne(sp.kopie());
    expect(d.select('PRAGMA integrity_check').single.values.single, 'ok');
    final zeilen = d.select('SELECT text, stand FROM n ORDER BY id');
    final nummern = [
      for (final z in zeilen) int.parse((z['text'] as String).split('-').first)
    ];
    // Jede Transaktion setzt `stand` ueberall. Zwei Werte hiessen: gemischt.
    expect({for (final z in zeilen) z['stand']}, nummern.isEmpty ? isEmpty : {nummern.last});
    return nummern;
  }

  test('was feststeht, ist nach dem Neuladen da', () async {
    for (var i = 1; i <= 20; i++) {
      schreibe(i);
    }
    expect(await vfs.bisJetzt(), isTrue);
    expect(await nachDemNeuladen(), [for (var i = 1; i <= 20; i++) i]);
    expect(sp.dateien.keys, ['/bitdm.db'], reason: 'kein Journal bleibt liegen');
  });

  test('VOLL: bisJetzt sagt es, und im Speicher liegt der letzte ganze Stand', () async {
    schreibe(1);
    expect(await vfs.bisJetzt(), isTrue);
    final wechsel = <bool>[];
    vfs.klemmen.listen(wechsel.add);

    sp.voll = true;
    schreibe(2);
    expect(await vfs.bisJetzt(), isFalse);
    expect(vfs.klemmt, isTrue);
    for (var i = 3; i <= 9; i++) {
      schreibe(i, gross: 3000);
    }
    expect(await vfs.bisJetzt(), isFalse);
    expect(await nachDemNeuladen(), [1]);
    expect(wechsel, [true], reason: 'einmal gemeldet, nicht siebenmal');
  });

  test('WIEDER PLATZ: alles kommt nach, ohne dass noch jemand schreibt', () async {
    sp.voll = true;
    for (var i = 1; i <= 9; i++) {
      schreibe(i, gross: 3000);
      expect(await vfs.bisJetzt(), isFalse);
    }
    sp.voll = false;
    await vfs.klemmen.firstWhere((k) => !k).timeout(const Duration(seconds: 5));
    expect(await vfs.bisJetzt(), isTrue);
    expect(await nachDemNeuladen(), [for (var i = 1; i <= 9; i++) i]);
  });

  // Genau das ging vorher schief: der gescheiterte Vorgang war vergessen, der
  // naechste kleine passte wieder hinein.
  test('EIN GESCHEITERTER VORGANG MITTENDRIN HINTERLAESST KEINE LUECKE', () async {
    for (var i = 1; i <= 60; i++) {
      sp.voll = i % 3 == 0;
      schreibe(i, gross: i * 40);
      final fest = await vfs.bisJetzt();
      expect(fest, i % 3 != 0);
      expect((await nachDemNeuladen()).last, fest ? i : i - 1);
    }
  });

  test('NIE MITTEN AUS EINER TRANSAKTION, auch wenn dauernd geschrieben wird', () async {
    for (var i = 1; i <= 40; i++) {
      schreibe(i, gross: 2000);
      if (i % 4 == 0) await Future<void>.delayed(Duration.zero);
      if (sp.dateien.isNotEmpty) await nachDemNeuladen();
    }
    expect(await vfs.bisJetzt(), isTrue);
  });

  test('ohne Antwort gilt nichts als fest, und spaeter geht es weiter', () async {
    AblageVfs.frist = const Duration(milliseconds: 30);
    sp.haengt = true;
    schreibe(1);
    expect(await vfs.bisJetzt(), isFalse);
    expect(vfs.klemmt, isTrue);
    schreibe(2);
    expect(await vfs.bisJetzt(), isFalse);
    expect(sp.vorgaenge, lessThan(5), reason: 'die naechsten stauen sich nicht dahinter');
  });

  test('DER SPEICHER WURDE NEBENHER GELEERT: alles noch einmal, keine halbe Datei', () async {
    for (var i = 1; i <= 5; i++) {
      schreibe(i, gross: 5000);
    }
    expect(await vfs.bisJetzt(), isTrue);
    sp.dateien.clear();
    schreibe(6);
    expect(await vfs.bisJetzt(), isTrue);
    expect(await nachDemNeuladen(), [1, 2, 3, 4, 5, 6]);
  });

  test('kuerzer und wieder laenger: Byte fuer Byte dasselbe', () async {
    final r = Random(7);
    final f = vfs.xOpen(Sqlite3Filename('/roh'), SqlFlag.SQLITE_OPEN_CREATE).file;
    for (var i = 0; i < 400; i++) {
      sp.voll = r.nextInt(4) == 0;
      switch (r.nextInt(5)) {
        case 0:
          f.xTruncate(r.nextInt(30000));
        default:
          f.xWrite(Uint8List.fromList(List.generate(r.nextInt(9000) + 1, (_) => r.nextInt(256))),
              r.nextInt(40000));
      }
      if (r.nextInt(3) == 0) await vfs.bisJetzt();
    }
    sp.voll = false;
    expect(await vfs.bisJetzt(), isTrue);
    final hier = Uint8List(f.xFileSize());
    f.xRead(hier, 0);
    expect(sp.inhalt('/roh'), hier);
  });

  test('geloescht ist geloescht, auch wenn es erst spaeter ging', () async {
    schreibe(1);
    expect(await vfs.bisJetzt(), isTrue);
    sp.voll = true;
    vfs.xDelete('/bitdm.db', 0);
    expect(await vfs.bisJetzt(), isFalse);
    expect(sp.dateien, isNotEmpty);
    sp.voll = false;
    expect(await vfs.bisJetzt(), isTrue);
    expect(sp.dateien, isEmpty);
  });

  group('ALLES LOESCHEN, und der Browser verweigert es', () {
    late Zettel zettel;
    const dazu = ['-journal', '-abgemeldet'];

    /// Sechzehn eigene Bytes am Anfang, wie bei sqlite3mc.
    void lege(AblageVfs v, int nr) =>
        v.xOpen(Sqlite3Filename('/geheim.db'), SqlFlag.SQLITE_OPEN_CREATE).file.xWrite(
            Uint8List(9000)..fillRange(0, 9000, nr), 0);
    void legeVermerk(AblageVfs v) =>
        v.xOpen(Sqlite3Filename('/geheim.db-abgemeldet'), SqlFlag.SQLITE_OPEN_CREATE).file.xWrite(
            Uint8List(1), 0);

    setUp(() async {
      zettel = Zettel();
      lege(vfs, 7);
      legeVermerk(vfs);
      expect(await vfs.bisJetzt(), isTrue);
    });

    test('geht es, bleibt nichts, auch kein Zettel', () async {
      expect(await vfs.loescheGanz('/geheim.db', dazu, zettel), isTrue);
      expect(sp.dateien.keys, ['/bitdm.db']);
      expect(zettel.steht, isNull);
    });

    test('ES SAGT NEIN, und der naechste Start raeumt den Rest wirklich weg', () async {
      sp.voll = true;
      expect(await vfs.loescheGanz('/geheim.db', dazu, zettel), isFalse);
      expect(sp.dateien, contains('/geheim.db'));
      expect(zettel.steht, isNotNull);
      // Neu geladen, und es klemmt noch immer: gezeigt wird sie trotzdem nicht mehr.
      final (immerNoch, _) = await oeffne(sp);
      await immerNoch.holeLoeschenNach(dazu, zettel);
      expect(immerNoch.xAccess('/geheim.db', 0), 0);
      expect(zettel.steht, isNotNull);
      // Beim naechsten Mal geht es.
      sp.voll = false;
      final (neu, _) = await oeffne(sp.kopie());
      await neu.holeLoeschenNach(dazu, zettel);
      expect(neu.xAccess('/geheim.db', 0), 0);
      expect(neu.xAccess('/bitdm.db', 0), 1, reason: 'die andere gehoert nicht dazu');
      expect(zettel.steht, isNull);
    });

    test('noch einmal gedrueckt: dann geht es ohne Neuladen', () async {
      sp.voll = true;
      expect(await vfs.loescheGanz('/geheim.db', dazu, zettel), isFalse);
      sp.voll = false;
      expect(await vfs.loescheGanz('/geheim.db', dazu, zettel), isTrue);
      expect(sp.dateien.keys, ['/bitdm.db']);
      expect(zettel.steht, isNull);
    });

    test('EINE NEUE DATENBANK TRIFFT DER ZETTEL NIE', () async {
      sp.voll = true;
      expect(await vfs.loescheGanz('/geheim.db', dazu, zettel), isFalse);
      lege(vfs, 8);
      sp.voll = false;
      expect(await vfs.bisJetzt(), isTrue);
      final (neu, _) = await oeffne(sp.kopie());
      await neu.holeLoeschenNach(dazu, zettel);
      expect(neu.xAccess('/geheim.db', 0), 1);
      expect(zettel.steht, isNull);
    });
  });

  test('nach dem Zumachen geht nichts mehr, und alles davor steht', () async {
    schreibe(1);
    expect(await vfs.schliesse(), isTrue);
    expect(await nachDemNeuladen(), [1]);
    expect(() => schreibe(2), throwsA(isA<SqliteException>()));
  });
}
