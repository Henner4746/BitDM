// Wann steht etwas wirklich in IndexedDB? Nur fuer den Browser.
//
// WARUM ES DAS BRAUCHT. SQLite schreibt im Browser in den Arbeitsspeicher, und
// package:sqlite3 traegt es NEBENHER nach IndexedDB. Ein COMMIT heisst dort
// also noch nichts. Bis 22.12.2026 bestaetigte die App dem Relay eine Nachricht
// gleich nach dem COMMIT; der loeschte seine Zeile, und wer in diesem
// Augenblick neu lud, hatte die Nachricht nirgends mehr (am Geraet viermal
// gesehen, Chromium und Firefox, beim Absender stand ein Haken). Beim Senden
// dasselbe andersherum: nach dem Neuladen stand der Ratchet wieder auf dem
// alten Stand, und die naechste Nachricht galt drueben als schon gelesen.
//
// WARUM NICHT flush(). Laeuft gerade ein Schreibvorgang, kehrt es sofort
// zurueck und wartet auf nichts (siehe datenbankFestschreiben in
// sqlite_zugang_web.dart). close() wartet richtig, danach ist aber Schluss.
//
// SO GEHT ES: eine kleine Marke ueber DASSELBE Dateisystem schreiben und ueber
// eine zweite Verbindung nachsehen, bis sie in IndexedDB steht. Das Dateisystem
// schreibt alles Wartende in einer Transaktion und die Transaktionen der Reihe
// nach — steht die Marke da, steht auch alles da, was vorher kam. Das
// Nachsehen ist kein Dauerfragen: eine Lese-Transaktion wartet in IndexedDB von
// selbst auf die Schreib-Transaktion, die vor ihr dran ist.

import 'dart:async';
import 'dart:js_interop';
import 'dart:math';
import 'dart:typed_data';

import 'package:sqlite3/wasm.dart';
import 'package:web/web.dart' as web;

class Festigkeit {
  Festigkeit(this._fs, {required this.datenbank});

  /// Eine Datei neben der Datenbank. Darin stehen zwoelf Byte ohne Bedeutung.
  static const String datei = '/bitdm-marke';

  /// Laenger wartet niemand. Kommt die Marke bis dahin nicht an, nimmt der
  /// Browser nichts mehr an (Speicher voll), und das ist dann auch die Antwort.
  static const Duration hoechstens = Duration(seconds: 15);

  final IndexedDbFileSystem _fs;

  /// Der Name der Datenbank in IndexedDB.
  final String datenbank;

  /// Unterscheidet diese Seite von einer frueheren, deren Marke noch daliegt.
  final int _seite = Random.secure().nextInt(0x100000000);
  int _stand = 0;

  /// Steigt mit jedem Loeschen. Eine Runde von davor wartet auf eine Marke, die
  /// nicht mehr kommt, und darf die naechste nicht aufhalten.
  int _leben = 0;

  VirtualFileSystemFile? _marke;
  int? _dateiNummer;
  Future<web.IDBDatabase>? _leser;

  Future<bool>? _laufend;
  Future<bool>? _naechste;

  /// Kehrt zurueck, wenn alles, was BIS JETZT geschrieben wurde, in IndexedDB
  /// steht. `false`: es steht nicht da, oder niemand weiss es.
  ///
  /// EINE RUNDE FUER VIELE: wer waehrend einer Runde fragt, teilt sich die
  /// naechste. Die laufende genuegt nicht, ihre Marke ist aelter als die Frage.
  Future<bool> bisJetzt() {
    if (_naechste case final n?) return n;
    final l = _laufend;
    if (l == null) return _runde();
    return _naechste = l.then((_) {
      _naechste = null;
      return _runde();
    });
  }

  /// Die Marke geht mit der Datenbank weg.
  void vergiss() {
    _leben++;
    _marke = null;
    _dateiNummer = null;
    if (_fs.xAccess(datei, 0) != 0) _fs.xDelete(datei, 0);
  }

  Future<bool> _runde() {
    final lauf = _schreibUndWarte().onError<Object>((_, _) => false);
    _laufend = lauf;
    unawaited(lauf.whenComplete(() {
      if (identical(_laufend, lauf)) _laufend = null;
    }));
    return lauf;
  }

  Future<bool> _schreibUndWarte() async {
    // VOR dem ersten await: die Marke muss hinter allem stehen, was der
    // Aufrufer gerade geschrieben hat.
    final stand = ++_stand;
    final leben = _leben;
    final bytes = ByteData(12)
      ..setUint32(0, _seite)
      ..setUint32(4, stand ~/ 0x100000000)
      ..setUint32(8, stand % 0x100000000);
    final marke = _marke ??= _fs
        .xOpen(Sqlite3Filename(datei),
            SqlFlag.SQLITE_OPEN_READWRITE | SqlFlag.SQLITE_OPEN_CREATE)
        .file;
    marke.xWrite(bytes.buffer.asUint8List(), 0);

    final uhr = Stopwatch()..start();
    final leser = await (_leser ??= _oeffneLeser()).timeout(hoechstens);
    for (var mal = 0; uhr.elapsed < hoechstens && leben == _leben; mal++) {
      if (await _liegtDa(leser, stand).timeout(hoechstens)) return true;
      // Die ersten Male ohne Pause: jede Abfrage hat schon auf eine
      // Schreib-Transaktion gewartet. Und im Hintergrund drosselt der Browser
      // Zeitgeber auf eine Sekunde und mehr.
      if (mal >= 3) await Future<void>.delayed(Duration(milliseconds: min(20 * mal, 500)));
    }
    return false;
  }

  Future<web.IDBDatabase> _oeffneLeser() async {
    try {
      final db = await _antwort(web.window.indexedDB.open(datenbank)) as web.IDBDatabase;
      db.onclose = ((web.Event _) => _leser = null).toJS;
      return db;
    } catch (_) {
      _leser = null;
      rethrow;
    }
  }

  Future<bool> _liegtDa(web.IDBDatabase db, int stand) async {
    // JE TRANSAKTION EINE ABFRAGE. Zwei mit einem await dazwischen koennen
    // die Transaktion verlieren, wenn Dart seine Microtasks anders einreiht.
    final nummer = _dateiNummer ??= await _holeDateiNummer(db);
    if (nummer == null) return false;
    final block = await _antwort(db
        .transaction('blocks'.toJS, 'readonly')
        .objectStore('blocks')
        .get([nummer.toJS, 0.toJS].toJS));
    if (block == null || !block.isA<JSArrayBuffer>()) return false;
    final b = (block as JSArrayBuffer).toDart.asByteData();
    return b.lengthInBytes >= 12 &&
        b.getUint32(0) == _seite &&
        b.getUint32(4) * 0x100000000 + b.getUint32(8) >= stand;
  }

  Future<int?> _holeDateiNummer(web.IDBDatabase db) async {
    final n = await _antwort(db
        .transaction('files'.toJS, 'readonly')
        .objectStore('files')
        .index('fileName')
        .getKey(datei.toJS));
    return n == null ? null : (n as JSNumber).toDartInt;
  }

  static Future<JSAny?> _antwort(web.IDBRequest frage) {
    final fertig = Completer<JSAny?>();
    frage.onsuccess = ((web.Event _) => fertig.complete(frage.result)).toJS;
    frage.onerror = ((web.Event _) =>
        fertig.completeError(frage.error ?? StateError('IndexedDB'))).toJS;
    return fertig.future;
  }
}
