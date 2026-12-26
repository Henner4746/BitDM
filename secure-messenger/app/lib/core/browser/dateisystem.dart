// dateisystem.dart — Dateien im Browser, damit Anhaenge dort denselben Weg gehen.
//
// Der ganze Anhang-Weg (core/anhang/, real_messenger_core.dart) arbeitet mit
// `File` und `Directory` aus dart:io. Im Browser wirft das bei jedem Zugriff
// UnsupportedError. Statt den Weg ein zweites Mal zu schreiben, bekommt dart:io
// hier ein eigenes Dateisystem untergeschoben ([IOOverrides], dieselbe Stelle,
// die auch Tests benutzen). Verschluesselung, Pruefsumme, Fortsetzen,
// Aufraeumen: alles bleibt EIN Code.
//
// ZWEI SORTEN DATEIEN, nach dem Pfad ([BrowserDateisystem.dauerhaft]):
//   * anhaenge/…       in IndexedDB. Dort liegt nur, was RuheDatei schon
//                      verschluesselt hat — wie auf der Platte eines Geraets.
//   * alles andere     nur im Arbeitsspeicher: entschluesselte Kopien
//                      (anhaenge/.klar), bereinigte Bilder, gewaehlte Dateien.
//                      Mit dem Tab sind sie weg. KLARTEXT KOMMT NIE IN DEN
//                      BROWSERSPEICHER.
//
// DAS VERZEICHNIS STEHT IM SPEICHER, die Inhalte nicht. Der Kern fragt an vielen
// Stellen ohne Warten (`existsSync`, `listSync`, `deleteSync`), und IndexedDB
// kann nur mit Warten. Beim Start wird deshalb einmal die Liste gelesen
// ([BrowserDateisystem.oeffne]); geloescht wird sofort in der Liste und gleich
// danach im Speicher ([BrowserDateisystem.festschreiben] wartet darauf). Was dort
// nicht wegging (Tab zu, IndexedDB streikt), raeumt der naechste Start
// ([BrowserDateisystem.raeumeVerwaiste]).
//
// Reines Dart, ohne Browser: die Tests laufen auf dem Rechner. Die Schicht zu
// IndexedDB ist dateisystem_web.dart.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// Was ueber eine Datei dauerhaft gemerkt wird.
class DateiZeile {
  const DateiZeile({required this.id, required this.laenge, required this.geaendert});

  /// Unter dieser Nummer liegen die Stuecke. Umbenennen aendert sie nicht.
  final int id;
  final int laenge;
  final int geaendert;
}

/// Wo Dateien ueber das Neuladen hinaus liegen.
abstract interface class DateiSpeicher {
  Future<Map<String, DateiZeile>> liste();
  Future<Uint8List?> stueck(int id, int nr);
  Future<void> legeStueck(int id, int nr, Uint8List daten);
  Future<void> setzeZeile(String pfad, DateiZeile zeile);

  /// Zeile umhaengen, in EINEM Schritt: danach gibt es nur den neuen Namen.
  Future<void> benenneUm(String alt, String neu, DateiZeile zeile);
  Future<void> loesche(String pfad, int id);

  /// Stuecke, zu denen keine Zeile gehoert (abgebrochen, Tab zu).
  Future<void> raeumeAuf(Set<int> bekannt);

  /// Der ganze Speicher auf einmal.
  Future<void> vernichte();
}

/// Eine Datei, die der Browser hat und BitDM nur liest: vom Menschen gewaehlt.
/// Sie wird nie ganz in den Arbeitsspeicher geholt.
abstract interface class LeseQuelle {
  int get laenge;
  Future<Uint8List> lies(int ab, int bis);
}

/// Der Browser gibt keinen Platz mehr her. Eine eigene Art: die Nummern, an
/// denen man "voll" sonst erkennt (`osError`), gibt es hier nicht.
class BrowserVoll extends FileSystemException {
  const BrowserVoll() : super('kein Platz mehr im Browser');
}

/// Nach "Alles loeschen" liegen die verschluesselten Dateien oder die Datenbank noch
/// da: der Browser hat sie nicht hergegeben. Der naechste Start loescht sie
/// (IdbSpeicher.vernichteAlles, AblageVfs.holeLoeschenNach).
class BrowserDateienNochDa implements Exception {
  const BrowserDateienNochDa(this.grund);
  final Object grund;
  @override
  String toString() => 'BrowserDateienNochDa: $grund';
}

class _Knoten {
  _Knoten({required this.id, required this.dauerhaft, this.quelle});

  final int id;
  final bool dauerhaft;
  final LeseQuelle? quelle;
  int laenge = 0;
  DateTime geaendert = DateTime.now();

  /// Nur fuer Dateien im Arbeitsspeicher.
  final List<Uint8List> ram = [];

  DateiZeile get zeile => DateiZeile(
      id: id, laenge: laenge, geaendert: geaendert.millisecondsSinceEpoch);
}

base class BrowserDateisystem extends IOOverrides {
  BrowserDateisystem._(this._speicher, this.klemmt, this._vernichte);

  /// Das Dateisystem dieses Tabs. Nur im Browser gesetzt
  /// (dateien_zugang_web.dart).
  static BrowserDateisystem? aktiv;

  /// Liest das Verzeichnis. [speicher] null: alles nur im Arbeitsspeicher
  /// (privater Tab, in dem IndexedDB fehlt) — dann ueberlebt nichts, aber
  /// senden und ansehen gehen. [vernichte]: wie sich der Speicher trotzdem
  /// loeschen laesst, wenn er nur dieses Mal nicht aufging.
  static Future<BrowserDateisystem> oeffne(DateiSpeicher? speicher,
      {Future<void> Function()? vernichte}) async {
    final d = BrowserDateisystem._(
        speicher, speicher == null, vernichte ?? speicher?.vernichte);
    if (speicher == null) return d;
    final liste = await speicher.liste();
    for (final MapEntry(key: pfad, value: z) in liste.entries) {
      d._dateien[pfad] = _Knoten(id: z.id, dauerhaft: true)
        ..laenge = z.laenge
        ..geaendert = DateTime.fromMillisecondsSinceEpoch(z.geaendert);
    }
    d._altbestand = liste.keys.toSet();
    d._spaeter(() => speicher.raeumeAuf({for (final z in liste.values) z.id}));
    return d;
  }

  /// Ein Stueck im Speicher. So gross wie ein Stueck der Ablage
  /// (RuheDatei.standardStueck).
  static const int stueckGroesse = 1 << 20;

  static const String klarOrdner = 'anhaenge/.klar';

  static bool dauerhaft(String pfad) =>
      pfad.startsWith('anhaenge/') && !pfad.startsWith('$klarOrdner/');

  final DateiSpeicher? _speicher;

  /// Der dauerhafte Speicher ging bei diesem Start nicht auf. DANN HEISST
  /// "gibt es nicht" NICHT "ist weg": die Datei kann beim naechsten Start
  /// wieder da sein.
  final bool klemmt;

  final Future<void> Function()? _vernichte;

  final Map<String, _Knoten> _dateien = {};
  final Set<String> _ordner = {};
  final _zufall = Random.secure();

  /// Was schon beim Start da lag, bis [raeumeVerwaiste] es durchgesehen hat.
  Set<String> _altbestand = const {};

  /// Zaehlt mit jedem [vernichte] weiter. Was davor angefangen hat, schreibt
  /// danach nichts mehr.
  var _lauf = 0;

  Future<void> _kette = Future.value();

  /// Haengt Arbeit am dauerhaften Speicher an, in der Reihenfolge der Aufrufe.
  Future<void> _spaeter(Future<void> Function() tun) {
    final lauf = _lauf;
    final f = _kette.then((_) async => lauf == _lauf ? await tun() : null);
    _kette = f.catchError((Object _) {});
    f.ignore();
    return f;
  }

  /// Fertig, wenn alles bis hierher Geloeschte und Geschriebene fest ist.
  Future<void> festschreiben() => _kette;

  /// "Alles loeschen": die Dateien sind sofort weg, der Speicher als Ganzes
  /// danach. Wartet NICHT auf das, was noch in der Schlange steht (es koennte
  /// haengen), und hoechstens [frist]. Wirft [BrowserDateienNochDa].
  Future<void> vernichte({Duration frist = const Duration(seconds: 5)}) async {
    _lauf++;
    _kette = Future.value();
    for (final k in _dateien.values) {
      k.ram.clear();
    }
    _dateien.clear();
    _ordner.clear();
    _altbestand = const {};
    try {
      await _vernichte?.call().timeout(frist);
    } catch (e) {
      throw BrowserDateienNochDa(e);
    }
  }

  /// Loescht, was beim Start schon da lag und zu keinem Pfad aus [gebraucht]
  /// gehoert: beim letzten Mal ging der Tab zu frueh zu, oder IndexedDB
  /// scheiterte. Nur einmal je Start, denn was spaeter dazukommt, steht
  /// womoeglich noch nirgends (ein Versand traegt sich erst am Ende ein).
  void raeumeVerwaiste(Iterable<String> gebraucht) {
    final bleibt = {for (final p in gebraucht) normal(p)};
    final alt = _altbestand;
    _altbestand = const {};
    for (final p in alt) {
      final k = _dateien[p];
      if (k != null && !bleibt.contains(p)) _entferne(p, k);
    }
  }

  /// Stellt eine gewaehlte Datei unter einem eigenen Pfad hin. Zurueckgeben mit
  /// [vergiss].
  String stelleHin(String name, LeseQuelle quelle) {
    final sauber = name.replaceAll('/', '_');
    final pfad = 'wahl/${_neueNummer()}/${sauber.isEmpty ? 'datei' : sauber}';
    _dateien[pfad] = _Knoten(id: _neueNummer(), dauerhaft: false, quelle: quelle)
      ..laenge = quelle.laenge;
    return pfad;
  }

  void vergiss(String pfad) => _dateien.remove(normal(pfad));

  /// "./anhaenge//x" und "anhaenge/x" sind dieselbe Datei.
  static String normal(String pfad) {
    final teile = <String>[];
    for (final t in pfad.split('/')) {
      if (t.isEmpty || t == '.') continue;
      if (t == '..') {
        if (teile.isNotEmpty) teile.removeLast();
        continue;
      }
      teile.add(t);
    }
    return teile.join('/');
  }

  /// 52 Bit: mehr traegt eine Zahl im Browser nicht genau. Und kein `1 << 32`,
  /// das ist dort 0.
  int _neueNummer() =>
      _zufall.nextInt(0x100000000) * 0x100000 + _zufall.nextInt(0x100000);

  _Knoten _hole(String pfad) =>
      _dateien[normal(pfad)] ??
      (throw FileSystemException('gibt es nicht', pfad,
          const OSError('No such file or directory', 2)));

  _Knoten _lege(String pfad) {
    final n = normal(pfad);
    final alt = _dateien[n];
    if (alt != null) _entferne(n, alt);
    return _dateien[n] = _Knoten(
        id: _neueNummer(), dauerhaft: _speicher != null && dauerhaft(n));
  }

  /// Weg ist die Datei sofort. Die Rueckgabe sagt, ob sie auch im Speicher
  /// wegging; niemand muss darauf warten.
  Future<void> _entferne(String n, _Knoten k) {
    _dateien.remove(n);
    k.ram.clear();
    if (!k.dauerhaft) return Future.value();
    return _spaeter(() => _speicher!.loesche(n, k.id));
  }

  bool _ordnerDa(String pfad) {
    final n = normal(pfad);
    if (n.isEmpty || _ordner.contains(n)) return true;
    return _dateien.keys.any((p) => p.startsWith('$n/')) ||
        _ordner.any((o) => o.startsWith('$n/'));
  }

  Future<Uint8List> _lies(_Knoten k, int ab, int bis) async {
    bis = min(bis, k.laenge);
    if (ab >= bis) return Uint8List(0);
    final q = k.quelle;
    if (q != null) return q.lies(ab, bis);
    final aus = Uint8List(bis - ab);
    for (var nr = ab ~/ stueckGroesse; nr * stueckGroesse < bis; nr++) {
      final Uint8List? s;
      if (k.dauerhaft) {
        s = await _speicher!.stueck(k.id, nr);
      } else {
        s = nr < k.ram.length ? k.ram[nr] : null;
      }
      if (s == null) throw const FileSystemException('ein Stueck fehlt');
      final anfang = nr * stueckGroesse;
      final von = max(ab, anfang), ende = min(bis, anfang + s.length);
      if (ende < min(bis, anfang + stueckGroesse)) {
        throw const FileSystemException('ein Stueck ist zu kurz');
      }
      aus.setRange(von - ab, ende - ab, s, von - anfang);
    }
    return aus;
  }

  // ═════════════════════════════════════════════════════════ fuer dart:io

  @override
  File createFile(String path) => BrowserDatei._(this, path);

  @override
  Directory createDirectory(String path) => BrowserOrdner._(this, path);

  @override
  Directory getCurrentDirectory() => createDirectory('.');

  @override
  Directory getSystemTempDirectory() => createDirectory('zwischen');

  @override
  FileSystemEntityType fseGetTypeSync(String path, bool followLinks) =>
      _dateien.containsKey(normal(path))
          ? FileSystemEntityType.file
          : _ordnerDa(path)
              ? FileSystemEntityType.directory
              : FileSystemEntityType.notFound;

  @override
  Future<FileSystemEntityType> fseGetType(String path, bool followLinks) async =>
      fseGetTypeSync(path, followLinks);
}

/// `parent` ohne dart:io: dessen `parentOf` fragt nach Windows, und das weiss im
/// Browser niemand.
String _elternPfad(String pfad) {
  final i = pfad.lastIndexOf('/');
  return i < 0 ? '.' : (i == 0 ? '/' : pfad.substring(0, i));
}

Never _gehtNicht(Invocation i) =>
    throw UnsupportedError('${i.memberName} gibt es im Browser nicht');

class BrowserDatei implements File {
  BrowserDatei._(this._d, this.path);

  final BrowserDateisystem _d;

  @override
  final String path;

  @override
  Uri get uri => Uri(pathSegments: BrowserDateisystem.normal(path).split('/'));

  @override
  File get absolute => this;

  @override
  bool get isAbsolute => true;

  @override
  Directory get parent => _d.createDirectory(_elternPfad(path));

  @override
  bool existsSync() => _d._dateien.containsKey(BrowserDateisystem.normal(path));

  @override
  Future<bool> exists() async => existsSync();

  @override
  int lengthSync() => _d._hole(path).laenge;

  @override
  Future<int> length() async => lengthSync();

  @override
  DateTime lastModifiedSync() => _d._hole(path).geaendert;

  @override
  Future<DateTime> lastModified() async => lastModifiedSync();

  @override
  Future<File> create({bool recursive = false, bool exclusive = false}) async {
    if (existsSync()) {
      if (exclusive) throw FileSystemException('gibt es schon', path);
      return this;
    }
    await (await open(mode: FileMode.write)).close();
    return this;
  }

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async {
    if (mode == FileMode.read) return _Griff(_d, path, _d._hole(path), false);
    if (mode == FileMode.append || mode == FileMode.writeOnlyAppend) {
      final k = existsSync() ? _d._hole(path) : _d._lege(path);
      final g = _Griff(_d, path, k, true);
      await g.setPosition(k.laenge);
      return g;
    }
    return _Griff(_d, path, _d._lege(path), true);
  }

  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    final k = _d._hole(path);
    final bis = min(end ?? k.laenge, k.laenge);
    for (var ab = start ?? 0; ab < bis; ab += BrowserDateisystem.stueckGroesse) {
      yield await _d._lies(k, ab, min(bis, ab + BrowserDateisystem.stueckGroesse));
    }
  }

  @override
  Future<Uint8List> readAsBytes() async {
    final k = _d._hole(path);
    return _d._lies(k, 0, k.laenge);
  }

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async =>
      encoding.decode(await readAsBytes());

  @override
  Future<File> writeAsBytes(List<int> bytes,
      {FileMode mode = FileMode.write, bool flush = false}) async {
    final g = await open(mode: mode);
    try {
      await g.writeFrom(bytes);
    } finally {
      await g.close();
    }
    return this;
  }

  @override
  Future<File> writeAsString(String contents,
          {FileMode mode = FileMode.write,
          Encoding encoding = utf8,
          bool flush = false}) =>
      writeAsBytes(encoding.encode(contents), mode: mode, flush: flush);

  @override
  Future<File> copy(String newPath) async {
    final ziel = _d.createFile(newPath);
    final g = await ziel.open(mode: FileMode.write);
    try {
      await for (final s in openRead()) {
        await g.writeFrom(s);
      }
    } finally {
      await g.close();
    }
    return ziel;
  }

  @override
  Future<File> rename(String newPath) async {
    final alt = BrowserDateisystem.normal(path), neu = BrowserDateisystem.normal(newPath);
    final k = _d._hole(path);
    final ziel = _d.createFile(newPath);
    if (alt == neu) return ziel;
    if (k.dauerhaft != (_d._speicher != null && BrowserDateisystem.dauerhaft(neu)) ||
        k.quelle != null) {
      // Zwischen Arbeitsspeicher und Ablage: eine Kopie, keine andere Zeile.
      await copy(newPath);
      await delete();
      return ziel;
    }
    final vorher = _d._dateien[neu];
    if (vorher != null) _d._entferne(neu, vorher);
    _d._dateien
      ..remove(alt)
      ..[neu] = k;
    if (k.dauerhaft) await _d._spaeter(() => _d._speicher!.benenneUm(alt, neu, k.zeile));
    return ziel;
  }

  @override
  void deleteSync({bool recursive = false}) =>
      _d._entferne(BrowserDateisystem.normal(path), _d._hole(path));

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async {
    await _d._entferne(BrowserDateisystem.normal(path), _d._hole(path));
    return this;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => _gehtNicht(invocation);

  @override
  String toString() => "Datei im Browser: '$path'";
}

/// Eine offene Datei. Geschrieben wird stueckweise: das angefangene Stueck steht
/// im Arbeitsspeicher und geht hinaus, sobald ein anderes dran ist.
class _Griff implements RandomAccessFile {
  _Griff(this._d, this.path, this._k, this._schreibt) : _lauf = _d._lauf;

  final BrowserDateisystem _d;
  final int _lauf;
  final _Knoten _k;
  final bool _schreibt;
  var _pos = 0;
  var _offen = true;

  /// Das Stueck in Arbeit, nur bei dauerhaften Dateien.
  int? _nr;
  Uint8List? _puffer;
  var _fuell = 0;
  var _schmutzig = false;

  @override
  final String path;

  void _pruefe() {
    if (!_offen) throw FileSystemException('schon geschlossen', path);
    if (_lauf != _d._lauf) throw FileSystemException('inzwischen geloescht', path);
  }

  @override
  Future<int> length() async => _k.laenge;

  @override
  Future<int> position() async => _pos;

  @override
  Future<RandomAccessFile> setPosition(int position) async {
    _pruefe();
    _pos = position;
    return this;
  }

  @override
  Future<Uint8List> read(int count) async {
    _pruefe();
    if (_schmutzig) await flush();
    final b = await _d._lies(_k, _pos, _pos + count);
    _pos += b.length;
    return b;
  }

  @override
  Future<RandomAccessFile> writeFrom(List<int> buffer, [int start = 0, int? end]) async {
    _pruefe();
    if (!_schreibt) throw FileSystemException('nur zum Lesen offen', path);
    if (_pos > _k.laenge) {
      throw FileSystemException('Luecken gibt es im Browser nicht', path);
    }
    final bis = end ?? buffer.length;
    while (start < bis) {
      final nr = _pos ~/ BrowserDateisystem.stueckGroesse;
      final im = _pos % BrowserDateisystem.stueckGroesse;
      await _nimmStueck(nr);
      final n = min(bis - start, BrowserDateisystem.stueckGroesse - im);
      _puffer!.setRange(im, im + n, buffer, start);
      _fuell = max(_fuell, im + n);
      _schmutzig = true;
      start += n;
      _pos += n;
      _k.laenge = max(_k.laenge, _pos);
    }
    _k.geaendert = DateTime.now();
    return this;
  }

  Future<void> _nimmStueck(int nr) async {
    if (_nr == nr) return;
    await _gibAus();
    final anfang = nr * BrowserDateisystem.stueckGroesse;
    final alt = await _d._lies(_k, anfang, anfang + BrowserDateisystem.stueckGroesse);
    _puffer = Uint8List(BrowserDateisystem.stueckGroesse)..setAll(0, alt);
    _fuell = alt.length;
    _nr = nr;
  }

  Future<void> _gibAus() async {
    final nr = _nr;
    if (nr == null || !_schmutzig || _lauf != _d._lauf) return;
    final daten = Uint8List.fromList(Uint8List.sublistView(_puffer!, 0, _fuell));
    _schmutzig = false;
    if (_k.dauerhaft) {
      await _d._spaeter(() => _d._speicher!.legeStueck(_k.id, nr, daten));
    } else if (nr < _k.ram.length) {
      _k.ram[nr] = daten;
    } else {
      _k.ram.add(daten);
    }
  }

  @override
  Future<RandomAccessFile> flush() async {
    _pruefe();
    await _gibAus();
    return this;
  }

  /// Erst mit der Zeile gibt es die Datei nach dem Neuladen. Bricht der Tab
  /// vorher ab, raeumt der naechste Start die Stuecke weg.
  @override
  Future<void> close() async {
    if (!_offen) return;
    try {
      await _gibAus();
      final n = BrowserDateisystem.normal(path);
      if (_schreibt && _k.dauerhaft && identical(_d._dateien[n], _k)) {
        await _d._spaeter(() => _d._speicher!.setzeZeile(n, _k.zeile));
      }
    } finally {
      _offen = false;
      _puffer = null;
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => _gehtNicht(invocation);
}

class BrowserOrdner implements Directory {
  BrowserOrdner._(this._d, this.path);

  final BrowserDateisystem _d;

  @override
  final String path;

  String get _n => BrowserDateisystem.normal(path);

  @override
  Uri get uri => Uri(path: '$_n/');

  @override
  Directory get absolute => this;

  @override
  bool get isAbsolute => true;

  @override
  Directory get parent => _d.createDirectory(_elternPfad(path));

  @override
  bool existsSync() => _d._ordnerDa(path);

  @override
  Future<bool> exists() async => existsSync();

  @override
  void createSync({bool recursive = false}) {
    if (_n.isNotEmpty) _d._ordner.add(_n);
  }

  @override
  Future<Directory> create({bool recursive = false}) async {
    createSync(recursive: recursive);
    return this;
  }

  @override
  List<FileSystemEntity> listSync({bool recursive = false, bool followLinks = true}) {
    if (!existsSync()) throw FileSystemException('gibt es nicht', path);
    final vorn = _n.isEmpty ? '' : '$_n/';
    final aus = <FileSystemEntity>[];
    final unter = <String>{};
    for (final p in _d._dateien.keys) {
      if (!p.startsWith(vorn)) continue;
      final rest = p.substring(vorn.length);
      final i = rest.indexOf('/');
      if (i < 0 || recursive) aus.add(_d.createFile(p));
      if (i > 0) unter.add('$vorn${rest.substring(0, i)}');
    }
    for (final o in _d._ordner) {
      if (o.startsWith(vorn) && o.length > vorn.length) {
        unter.add('$vorn${o.substring(vorn.length).split('/').first}');
      }
    }
    return [...aus, for (final u in unter) _d.createDirectory(u)];
  }

  @override
  Stream<FileSystemEntity> list({bool recursive = false, bool followLinks = true}) =>
      Stream.fromIterable(listSync(recursive: recursive, followLinks: followLinks));

  @override
  void deleteSync({bool recursive = false}) => _loesche(recursive);

  List<Future<void>> _loesche(bool recursive) {
    if (!existsSync()) throw FileSystemException('gibt es nicht', path);
    final n = _n;
    final drin = [
      for (final e in _d._dateien.entries)
        if (n.isEmpty || e.key.startsWith('$n/')) e
    ];
    if (drin.isNotEmpty && !recursive) throw FileSystemException('nicht leer', path);
    _d._ordner.removeWhere((o) => o == n || o.startsWith('$n/'));
    return [for (final e in drin) _d._entferne(e.key, e.value)];
  }

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async {
    await Future.wait(_loesche(recursive));
    return this;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => _gehtNicht(invocation);

  @override
  String toString() => "Ordner im Browser: '$path'";
}
