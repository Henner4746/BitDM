// Browserfassung von dateien_zugang.dart.
import 'dart:async';
import 'dart:io' show File, FileSystemException, IOOverrides;
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../dateien.dart';
import 'dateisystem.dart';

/// VOR DEM KERN und erst, wenn dieser Tab dran ist (tab_waechter.dart): das
/// Verzeichnis steht danach im Arbeitsspeicher, und ein zweiter Tab machte es
/// falsch.
///
/// Geht IndexedDB nicht auf (privater Tab), bleibt alles im Arbeitsspeicher.
Future<void> browserDateienBereit() async {
  if (BrowserDateisystem.aktiv != null) return;
  BrowserDateisystem d;
  try {
    d = await BrowserDateisystem.oeffne(
        await IdbSpeicher.oeffne().timeout(const Duration(seconds: 10)));
  } catch (_) {
    d = await BrowserDateisystem.oeffne(null);
  }
  IOOverrides.global = BrowserDateisystem.aktiv = d;
}

DateiWahl browserDateiWahl() => const BrowserDateiWahl();

// ═══════════════════════════════════════════════════════════════ IndexedDB

/// Eine eigene Datenbank neben der von sqlite3 (sqlite_zugang_web.dart), mit
/// zwei Lagern: `zeilen` (Pfad -> Nummer, Laenge, Zeit) und `stuecke`
/// ([Nummer, Stueck] -> Bytes).
class IdbSpeicher implements DateiSpeicher {
  IdbSpeicher._(this._db);

  static const String name = 'bitdm-dateien';

  final web.IDBDatabase _db;

  static Future<IdbSpeicher> oeffne() async {
    final frage = web.window.indexedDB.open(name, 1);
    frage.onupgradeneeded = ((web.Event _) {
      final db = frage.result as web.IDBDatabase;
      db.createObjectStore('zeilen');
      db.createObjectStore('stuecke');
    }).toJS;
    return IdbSpeicher._(await _antwort(frage) as web.IDBDatabase);
  }

  static Future<JSAny?> _antwort(web.IDBRequest frage) {
    final fertig = Completer<JSAny?>();
    frage.onsuccess = ((web.Event _) => fertig.complete(frage.result)).toJS;
    frage.onerror = ((web.Event _) => fertig.completeError(
        FileSystemException('IndexedDB', '${frage.error?.name}'))).toJS;
    return fertig.future;
  }

  /// Schreibt und wartet, bis der Vorgang ABGESCHLOSSEN ist, nicht nur die
  /// Anfrage beantwortet: erst dann ueberlebt es den Tab. Voll meldet der
  /// Browser auch erst hier (QuotaExceededError).
  Future<void> _aendere(
      List<String> lager, void Function(web.IDBTransaction t) tun) {
    final fertig = Completer<void>();
    final t = _db.transaction([for (final l in lager) l.toJS].toJS, 'readwrite');
    void scheitere(web.Event _) {
      if (!fertig.isCompleted) {
        final name = t.error?.name;
        fertig.completeError(name == 'QuotaExceededError'
            ? const BrowserVoll()
            : FileSystemException('IndexedDB', '$name'));
      }
    }

    t.oncomplete = ((web.Event _) => fertig.complete()).toJS;
    t.onabort = scheitere.toJS;
    t.onerror = scheitere.toJS;
    tun(t);
    return fertig.future;
  }

  static JSObject _alsZeile(DateiZeile z) => JSObject()
    ..['id'] = z.id.toJS
    ..['laenge'] = z.laenge.toJS
    ..['geaendert'] = z.geaendert.toJS;

  static JSArray<JSNumber> _platz(int id, int nr) => [id.toJS, nr.toJS].toJS;

  static web.IDBKeyRange _alleVon(int id) =>
      web.IDBKeyRange.bound(_platz(id, 0), _platz(id, 0x7fffffff));

  @override
  Future<Map<String, DateiZeile>> liste() async {
    final l = _db.transaction('zeilen'.toJS, 'readonly').objectStore('zeilen');
    final beide = await Future.wait([_antwort(l.getAllKeys()), _antwort(l.getAll())]);
    final namen = (beide[0] as JSArray<JSString>).toDart;
    final werte = (beide[1] as JSArray<JSObject>).toDart;
    int zahl(JSObject o, String feld) => (o[feld] as JSNumber).toDartDouble.toInt();
    return {
      for (var i = 0; i < namen.length; i++)
        namen[i].toDart: DateiZeile(
          id: zahl(werte[i], 'id'),
          laenge: zahl(werte[i], 'laenge'),
          geaendert: zahl(werte[i], 'geaendert'),
        )
    };
  }

  @override
  Future<Uint8List?> stueck(int id, int nr) async {
    final b = await _antwort(_db
        .transaction('stuecke'.toJS, 'readonly')
        .objectStore('stuecke')
        .get(_platz(id, nr)));
    return b == null ? null : (b as JSUint8Array).toDart;
  }

  @override
  Future<void> legeStueck(int id, int nr, Uint8List daten) => _aendere(
      ['stuecke'], (t) => t.objectStore('stuecke').put(daten.toJS, _platz(id, nr)));

  @override
  Future<void> setzeZeile(String pfad, DateiZeile zeile) => _aendere(
      ['zeilen'], (t) => t.objectStore('zeilen').put(_alsZeile(zeile), pfad.toJS));

  @override
  Future<void> benenneUm(String alt, String neu, DateiZeile zeile) =>
      _aendere(['zeilen'], (t) {
        t.objectStore('zeilen')
          ..delete(alt.toJS)
          ..put(_alsZeile(zeile), neu.toJS);
      });

  @override
  Future<void> loesche(String pfad, int id) => _aendere(['zeilen', 'stuecke'], (t) {
        t.objectStore('zeilen').delete(pfad.toJS);
        t.objectStore('stuecke').delete(_alleVon(id));
      });

  @override
  Future<void> raeumeAuf(Set<int> bekannt) async {
    final alle = await _antwort(_db
        .transaction('stuecke'.toJS, 'readonly')
        .objectStore('stuecke')
        .getAllKeys()) as JSArray<JSArray<JSNumber>>;
    final fremd = {
      for (final p in alle.toDart) p.toDart.first.toDartDouble.toInt()
    }.difference(bekannt);
    if (fremd.isEmpty) return;
    await _aendere(['stuecke'], (t) {
      for (final id in fremd) {
        t.objectStore('stuecke').delete(_alleVon(id));
      }
    });
  }
}

/// Eine Datei aus der Auswahl. Gelesen wird stueckweise aus dem Original.
class _BlobQuelle implements LeseQuelle {
  _BlobQuelle(this._blob);
  final web.Blob _blob;

  @override
  int get laenge => _blob.size;

  @override
  Future<Uint8List> lies(int ab, int bis) async {
    try {
      return (await _blob.slice(ab, bis).arrayBuffer().toDart).toDart.asUint8List();
    } catch (e) {
      // Inzwischen geaendert, verschoben oder der Stick ist weg.
      throw FileSystemException('die Datei laesst sich nicht mehr lesen', '$e');
    }
  }
}

// ═════════════════════════════════════════════════════ Waehlen und speichern

class BrowserDateiWahl extends DateiWahl {
  const BrowserDateiWahl();

  @override
  String? get auswahlFehlt => null;

  @override
  bool get oeffnetFremdes => false;

  @override
  Future<GewaehlteDatei?> waehlen() async =>
      (await _waehle(mehrere: false, nurBilder: false))?.dateien.firstOrNull;

  @override
  Future<MehrereGewaehlt?> waehlenMehrere(
          {bool nurBilder = false, int hoechstens = 30}) =>
      _waehle(mehrere: true, nurBilder: nurBilder, hoechstens: hoechstens);

  /// `image/*` und keine Liste: dann wandelt das iPhone seine HEIC-Bilder beim
  /// Waehlen selbst in JPEG um, und jeder Browser kann sie anzeigen.
  static Future<MehrereGewaehlt?> _waehle(
      {required bool mehrere, required bool nurBilder, int hoechstens = 1}) async {
    final feld = web.document.createElement('input') as web.HTMLInputElement
      ..type = 'file'
      ..multiple = mehrere
      ..accept = nurBilder ? 'image/*' : ''
      ..style.display = 'none';
    web.document.body!.append(feld);
    final fertig = Completer<List<web.File>?>();
    feld.onchange = ((web.Event _) {
      final f = feld.files;
      if (fertig.isCompleted) return;
      fertig.complete([
        for (var i = 0; i < (f?.length ?? 0); i++) f!.item(i)!,
      ]);
    }).toJS;
    feld.oncancel = ((web.Event _) {
      if (!fertig.isCompleted) fertig.complete(null);
    }).toJS;
    feld.click();
    final List<web.File>? alle;
    try {
      alle = await fertig.future;
    } finally {
      feld.remove();
    }
    final d = BrowserDateisystem.aktiv;
    if (alle == null || alle.isEmpty || d == null) return null;
    return MehrereGewaehlt([
      for (final f in alle.take(hoechstens))
        () {
          final pfad = d.stelleHin(f.name, _BlobQuelle(f));
          return GewaehlteDatei(
              pfad: pfad, name: f.name, groesse: f.size, zettel: pfad, kopiert: false);
        }(),
    ], zuViele: max(0, alle.length - hoechstens));
  }

  @override
  Future<void> gibFrei(String zettel) async =>
      BrowserDateisystem.aktiv?.vergiss(zettel);

  /// IMMER ALS DOWNLOAD, nie im Tab. Eine Adresse vom Typ `blob:` gehoert zu
  /// bitdm.net: eine HTML- oder SVG-Datei von der Gegenstelle liefe darin als
  /// Teil von BitDM und kaeme an alles, was hier liegt. `octet-stream` laesst
  /// dem Browser keine Wahl.
  @override
  Future<bool> oeffne(String pfad, {String? name}) async =>
      await speichere(pfad, name ?? pfad.split('/').last) != null;

  @override
  Future<String?> speichere(String quelle, String name) async {
    final adresse =
        web.URL.createObjectURL(await _alsBlob(quelle, 'application/octet-stream'));
    final a = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = adresse
      ..download = name
      ..style.display = 'none';
    web.document.body!.append(a);
    a.click();
    a.remove();
    Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(adresse));
    return name;
  }

  /// STUECKWEISE ZUSAMMENGESETZT: der Browser lagert einen grossen Blob selbst
  /// aus, ein zusammenhaengendes Feld im Speicher von Dart nicht.
  static Future<web.Blob> _alsBlob(String pfad, String art) async {
    // Kein `cast()`: das gibt eine Huelle, und die nimmt `toJS` nicht.
    final teile = <web.BlobPart>[];
    await for (final s in File(pfad).openRead()) {
      teile.add(Uint8List.fromList(s).toJS);
    }
    return web.Blob(teile.toJS, web.BlobPropertyBag(type: art));
  }

  // ── Teilen: auf dem iPhone der Weg in "Fotos" und "Dateien" ──

  @override
  bool get teilenGeht {
    final nav = web.window.navigator;
    if (!nav.has('canShare')) return false;
    try {
      final probe = web.File([''.toJS].toJS, 'a.txt', web.FilePropertyBag(type: 'text/plain'));
      return nav.canShare(web.ShareData(files: [probe].toJS));
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> teile(String pfad, {String? name}) async {
    final n = name ?? pfad.split('/').last;
    try {
      final art = _teilArt(n);
      final f = web.File([await _alsBlob(pfad, art)].toJS, n, web.FilePropertyBag(type: art));
      final was = web.ShareData(files: [f].toJS);
      if (!web.window.navigator.canShare(was)) return false;
      await web.window.navigator.share(was).toDart;
      return true;
    } catch (e) {
      // Abgebrochen ist kein Fehler: das Menue war offen.
      return e is web.DOMException ? e.name == 'AbortError' : '$e'.contains('AbortError');
    }
  }

  /// Das Teilen-Menue verlangt eine Art, die der Browser kennt.
  static String _teilArt(String name) => switch (name.split('.').last.toLowerCase()) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        'heic' => 'image/heic',
        'mp4' => 'video/mp4',
        'mov' => 'video/quicktime',
        'm4a' => 'audio/mp4',
        'mp3' => 'audio/mpeg',
        'pdf' => 'application/pdf',
        'txt' => 'text/plain',
        _ => 'application/octet-stream',
      };
}
