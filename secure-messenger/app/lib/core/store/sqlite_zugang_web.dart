// Der Zweig fuer den Browser.
//
// DER KNACKPUNKT WAR SYNCHRON GEGEN ASYNCHRON: `WasmSqlite3.loadFromUrlString`
// ist asynchron, `EncryptedDatabase.open` ist synchron und soll es bleiben — 27
// Aufrufstellen in vier Testdateien haengen daran. Aufgeloest wird das hier:
// das Laden passiert EINMAL in [sqliteVorbereiten], das Ergebnis bleibt in
// [_laufzeit] liegen, und `open()` davon ist wieder synchron
// (package:sqlite3/src/sqlite3.dart:22 — "CommonDatabase open(String filename,
// ...)"). Der asynchrone Anteil endet damit an der einen Zeile in
// real_messenger_core.dart und dringt nicht weiter nach oben.

// Kein eigener Import von package:sqlite3/common.dart: wasm.dart:15 gibt
// `export 'common.dart';` weiter, CommonSqlite3 kommt also schon mit.
import 'dart:async';
import 'dart:js_interop';

import 'package:sqlite3/wasm.dart';
import 'package:web/web.dart' as web;

import '../browser/merkzettel_web.dart';
import 'ablage_vfs.dart';
import 'block_speicher_web.dart';

/// Wird nur von [sqliteVorbereiten] gesetzt. `null` heisst: noch nicht geladen.
WasmSqlite3? _laufzeit;

/// Das Dateisystem ueber IndexedDB. Gebraucht zum Loeschen
/// ([loescheDatenbank]) und fuer die Frage, was feststeht ([bisAllesFest]).
AblageVfs? _dateisystem;

/// Unter diesem Namen haengt das Dateisystem an SQLite.
const String _vfsName = 'bitdm-idb';

/// So heisst die Datenbank in IndexedDB.
const String _idbName = 'bitdm';

/// Wartet, bis alles bisher Geschriebene in IndexedDB steht, und sagt, ob es
/// das tut. Davon haengt ab, wann eine Nachricht dem Relay bestaetigt wird
/// und wann eine eigene hinausgeht (net/relay_client.dart, `erstFest`).
///
/// Ohne Dateisystem ist auch nichts offen, was fehlen koennte.
Future<bool> Function()? get bisAllesFest =>
    () => _dateisystem?.bisJetzt() ?? Future<bool>.value(true);

/// Ob der Browser gerade nichts mehr dauerhaft ablegt, meist weil der Speicher
/// voll ist. Dann darf nichts hinaus, was den Ratchet weiterdreht, und nichts
/// als empfangen gelten: nach dem Neuladen waere es nicht geschehen.
bool get speicherKlemmt => _dateisystem?.klemmt ?? false;

/// Meldet jeden Wechsel von [speicherKlemmt].
Stream<bool> get speicherKlemmen => _klemmen.stream;
final _klemmen = StreamController<bool>.broadcast(sync: true);

/// UND UNTER DIESEM WIRD GEOEFFNET — nicht unter [_vfsName].
///
/// Das war der Grund, warum die erste Datenbank im Browser nie aufging
/// (gemessen am 25.09.2026, Chrome headless): `PRAGMA cipher` bzw. `PRAGMA
/// key` scheiterten mit einer SqliteException, [EncryptedDatabase] machte
/// daraus ordnungsgemaess eine DatabaseUnlockException, und im Browser stand
/// nur "Error". sqlite3mc verschluesselt nicht in SQLite selbst, sondern als
/// Zwischenschicht UEBER einem Dateisystem. Fuer jedes Dateisystem, das man
/// in sqlite3mc.wasm anmeldet, legt es eine solche Schicht mit dem Vorsatz
/// "multipleciphers-" an — nachzulesen im Beispiel des Pakets,
/// package:sqlite3-3.5.0/example/web/main.dart:46. Wer das nackte Dateisystem
/// oeffnet, bekommt gewoehnliches SQLite ohne Verschluesselung, und das
/// PRAGMA scheitert (oder wuerde, schlimmer, still nichts tun — genau dagegen
/// steht _pruefeVerschluesselung).
const String _vfsMitVerschluesselung = 'multipleciphers-$_vfsName';

CommonSqlite3 get sqliteLaufzeit {
  final geladen = _laufzeit;
  if (geladen == null) {
    // Absichtlich laut. Ohne diesen Wurf waere die Folge eine Nullreferenz
    // irgendwo mitten im Oeffnen, und die zeigt nicht auf die Ursache.
    throw StateError('sqliteVorbereiten() wurde nicht abgewartet — im Browser '
        'muss das WASM-Modul vor dem ersten open() geladen sein');
  }
  return geladen;
}

/// Oeffnet die Datei ueber die verschluesselnde Schicht. Siehe
/// [_vfsMitVerschluesselung] — ohne diesen Namen gaebe es keine
/// Verschluesselung.
///
/// [nurLesen] wie in sqlite_zugang_native.dart.
CommonDatabase oeffneDatei(String pfad, {bool nurLesen = false}) =>
    sqliteLaufzeit.open(pfad,
        vfs: _vfsMitVerschluesselung,
        mode: nurLesen ? OpenMode.readOnly : OpenMode.readWriteCreate);

/// Laedt das WASM-Modul und haengt das virtuelle Dateisystem daran.
///
/// Mehrfachaufruf ist erlaubt, auch gleichzeitig: der Start holt das Modul im
/// Hintergrund schon ab ([sqliteVorladen]), und wer waehrenddessen "Identitaet
/// erstellen" drueckt, wartet auf denselben Lauf. Nach einem Fehlschlag faengt
/// der naechste Aufruf von vorn an.
Future<void> sqliteVorbereiten() =>
    _vorbereitung ??= _bereiteVor().onError<Object>((fehler, spur) {
      _vorbereitung = null;
      Error.throwWithStackTrace(fehler, spur);
    });

Future<void>? _vorbereitung;

/// Holt das WASM-Modul, bevor es jemand braucht (0,8 MB). Bis 22.12.2026 kam es
/// erst beim Druck auf "Identitaet erstellen": bei 3G elf Sekunden Warten, ohne
/// Netz eine Fehlermeldung. Scheitert still, dann holt es eben jener Druck.
Future<void> sqliteVorladen() async {
  try {
    await sqliteVorbereiten();
  } catch (_) {
    // Siehe oben.
  }
}

/// Das Dateisystem in IndexedDB, einmal geoeffnet. GETRENNT VOM MODUL: um
/// nachzusehen, ob eine alte Datenbank daliegt, braucht es SQLite nicht.
Future<AblageVfs> _oeffneDateisystem() =>
    _oeffnung ??= AblageVfs.oeffne(IdbBloecke(_idbName), name: _vfsName).then((fs) async {
      fs.klemmen.listen((klemmt) {
        // VOR DEM NEULADEN FRAGEN: was nur im Arbeitsspeicher steht, waere weg.
        web.window.onbeforeunload = klemmt
            ? ((web.Event e) => e.preventDefault()).toJS
            : null;
        _klemmen.add(klemmt);
      });
      // Damit fragte BitDM bis 25.12.2026 nach, ob etwas feststeht.
      fs.xDelete('/bitdm-marke', 0);
      // VOR JEDEM, DER NACHSIEHT: nach einem "Alles loeschen", das nicht durchkam,
      // stuende sonst da "In diesem Browser gab es schon eine Identität".
      await fs.holeLoeschenNach(_dazu, _zettel);
      return _dateisystem = fs;
    })
        .onError<Object>((fehler, spur) {
      _oeffnung = null;
      Error.throwWithStackTrace(fehler, spur);
    });

Future<AblageVfs>? _oeffnung;

/// Ob unter [pfad] eine Datenbank liegt — ohne sie zu oeffnen.
Future<bool> datenbankVorhanden(String pfad) async {
  final fs = await _oeffneDateisystem();
  return fs.xAccess(fs.xFullPathName(pfad), 0) != 0;
}

/// Ein leerer Vermerk NEBEN der Datenbank, denn hinein kommt ohne die Woerter
/// niemand mehr: dieser Browser wurde abgemeldet. Er verschwindet mit ihr.
Future<void> merkeAbgemeldet(String pfad, bool ja) async {
  final fs = await _oeffneDateisystem();
  final name = fs.xFullPathName('$pfad$_abgemeldet');
  if (ja) {
    fs.xOpen(Sqlite3Filename(name), SqlFlag.SQLITE_OPEN_CREATE).file.xClose();
  } else {
    fs.xDelete(name, 0);
  }
  await fs.bisJetzt();
}

Future<bool> istAlsAbgemeldetVermerkt(String pfad) async {
  final fs = await _oeffneDateisystem();
  return fs.xAccess(fs.xFullPathName('$pfad$_abgemeldet'), 0) != 0;
}

const String _abgemeldet = '-abgemeldet';

/// Was neben der Datenbank liegen kann und mit ihr geht.
const List<String> _dazu = ['-journal', _abgemeldet];

/// Dass sie weg soll, falls IndexedDB das Loeschen verweigert. Der Name sagt nicht,
/// was hier war.
const _zettel = BrowserMerkzettel('bitdm-rest');

Future<void> _bereiteVor() async {
  if (_laufzeit != null) return;

  // sqlite3mc.wasm, nicht sqlite3.wasm: nur die MultipleCiphers-Fassung kennt
  // `PRAGMA key`. Mit dem gewoehnlichen Modul lieferte `PRAGMA cipher` eine
  // leere Ergebnismenge und encrypted_database.dart wuerfe
  // DatabaseNotEncryptedException — richtig so, aber die Datei muss eben da
  // sein. Der Name ist relativ zur Seite; alles in web/ landet unveraendert in
  // build/web/.
  final WasmSqlite3 modul;
  try {
    modul = await WasmSqlite3.loadFromUrlString('sqlite3mc.wasm');
  } catch (e) {
    // Der wahrscheinlichste Fehler ist ein 404, und dessen eigene Meldung sagt
    // nicht, WELCHE Datei fehlt und wo sie herkommt.
    throw StateError('sqlite3mc.wasm liess sich nicht laden ($e). Die Datei '
        'gehoert nach web/sqlite3mc.wasm und muss zur Fassung von '
        'package:sqlite3 passen (3.5.0) — sie kommt aus den GitHub-Releases '
        'von simolus3/sqlite3.dart. WASM-Module aus anderen Quellen (sql.js) '
        'passen nicht zu den WasmBindings.');
  }

  // WARUM IndexedDB UND NICHT OPFS. OPFS ist schneller, aber
  // SimpleOpfsFileSystem sagt in seinem eigenen Doc-Kommentar
  // (package:sqlite3/src/wasm/vfs/simple_opfs.dart:110) "only works in
  // dedicated web workers". BitDM laeuft im Haupt-Isolate; die andere OPFS-
  // Fassung (WasmVfs) braucht dafuer einen eigenen Worker samt
  // SharedArrayBuffer, und der braucht die COOP/COEP-Kopfzeilen auf dem Server.
  // Das ist eine Anforderung an die AUSLIEFERUNG, nicht an den Code — dafuer
  // ist eine Datenbank, die einfach funktioniert, zu wichtig. IndexedDB kann
  // jeder Browser, den Flutter Web ueberhaupt bedient.
  //
  // HALTBARKEIT: SQLite schreibt hier in den Arbeitsspeicher, und was sich
  // aendert, geht gleich danach nach IndexedDB (ablage_vfs.dart). Ein COMMIT
  // allein heisst also noch nichts, trotz `PRAGMA synchronous = FULL`. Deshalb
  // wird DARAUF GEWARTET, WO ES ZAEHLT: bevor der Relay seine Kopie loeschen darf
  // und bevor etwas Eigenes hinausgeht ([bisAllesFest]). Wer dazwischen neu
  // laedt, bekommt die Nachricht noch einmal.
  final dateisystem = await _oeffneDateisystem();
  modul.registerVirtualFileSystem(dateisystem, makeDefault: true);

  _laufzeit = modul;
}

/// Entfernt die Datenbank samt Rollback-Journal aus IndexedDB.
///
/// Die Blocks darin sind verschluesselt; ohne den Schluessel sind sie so viel
/// wert wie auf der Platte. Geloescht wird trotzdem, und zwar bis nach
/// IndexedDB durch. `false`, wenn das gerade nicht geht: das Dateisystem versucht es
/// weiter, und spaetestens der naechste Start bringt es zu Ende.
///
/// Laeuft auch, wenn sqliteVorbereiten() noch nie aufgerufen wurde — das
/// Loeschen der Identitaet darf nicht davon abhaengen, ob in dieser Sitzung
/// schon eine Datenbank offen war.
Future<bool> loescheDatenbank(String pfad) async {
  final fs = await _oeffneDateisystem();
  // UEBER xFullPathName. SQLite oeffnet 'bitdm.db' als '/bitdm.db' — es
  // fragt die VFS vorher nach dem vollen Namen —, und das Dateisystem
  // kennt die Datei nur unter diesem. Mit 'bitdm.db' blieb im ersten Anlauf
  // die alte Datei liegen, und die neue Identitaet scheiterte an ihr mit
  // einer DatabaseUnlockException (gemessen am 25.09.2026 in Chrome).
  return fs.loescheGanz(fs.xFullPathName(pfad), _dazu, _zettel);
}

/// Wartet, bis alles bisher Geschriebene wirklich in IndexedDB steht, und macht
/// das Dateisystem zu. Danach geht hier nichts mehr, die Seite muss neu laden.
///
/// Bevor ein Tab an den naechsten abgibt, muss es durch sein: der liest die
/// Datei sofort (core/browser/tab_waechter.dart).
Future<void> datenbankFestschreiben() async => _dateisystem?.schliesse();

/// IM BROWSER UEBERLEBT DIE IDENTITAET OHNE APP-PASSWORT KEINEN NEUSTART —
/// die Datenbank schon.
///
/// Die Entropie liegt dort ohne Passwort nur im Arbeitsspeicher (siehe
/// main.dart bei `basis:`), die verschluesselte Datenbank dagegen in
/// IndexedDB. Nach dem Neuladen steht also eine Datei da, zu der es keinen
/// Schluessel mehr gibt, ausser den zwoelf Woertern. [RealMessengerCore]
/// braucht das zu wissen: eine NEUE Identitaet darf an dieser Datei nicht
/// scheitern, eine wiederhergestellte soll sie wieder oeffnen.
const bool verwaisteDatenbankMoeglich = true;

/// Im Browser gibt es keine absoluten Pfade.
///
/// Der Pfad ist hier nur ein Name im virtuellen Dateisystem. Er wird
/// unveraendert durchgereicht: '/bitdm/bitdm.db' ist als Name genauso
/// eindeutig, und `EncryptedDatabase._offen` erkennt damit weiterhin die
/// doppelt geoeffnete Datei.
String absoluterPfad(String pfad) => pfad;

/// KEIN WAL im Browser — das ist keine Vorsicht, sondern unmoeglich.
///
/// WAL braucht die xShm-Rueckrufe der VFS fuer geteilten Speicher. In
/// package:sqlite3 3.5.0 kommt "xShm" in lib/src/wasm/ NICHT EIN EINZIGES MAL
/// vor (nachgesehen am 30.07.2026; auch die FFI-Fassung setzt fuer in Dart
/// geschriebene VFS iVersion = 1, src/ffi/bindings.dart:392). SQLites
/// sqlite3PagerWalSupported verlangt iVersion >= 2 UND xShmMap != 0 und liefert
/// sonst SQLITE_CANTOPEN. Das PRAGMA selbst laeuft dabei moeglicherweise noch
/// durch und der Fehler faellt erst bei der ersten Schreibtransaktion — also an
/// einer Stelle, die mit Journalen nichts zu tun hat.
///
/// DELETE und nicht MEMORY: MEMORY haelt das Rollback-Journal im
/// Arbeitsspeicher und gibt damit die Alles-oder-nichts-Zusage der Transaktion
/// auf. Genau die ist der Grund, warum es diese Transaktionen gibt.
const String journalModus = 'DELETE';
