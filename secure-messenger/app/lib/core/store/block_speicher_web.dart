// block_speicher_web.dart — die Dateien von SQLite in IndexedDB
// (ablage_vfs.dart).
//
// DASSELBE FORMAT WIE package:sqlite3 (vfs/indexed_db.dart), das hier bis
// 25.12.2026 schrieb. Bestehende Datenbanken gehen damit weiter auf, und auch
// eine aeltere Web-Fassung kann sie wieder lesen:
//   files   Nummer -> { name, length }, dazu ein Verzeichnis ueber den Namen
//   blocks  [Nummer, Anfang] -> 4096 Byte, der letzte mit Nullen aufgefuellt

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'ablage_vfs.dart';

class IdbBloecke implements BlockSpeicher {
  IdbBloecke(this.datenbank);

  final String datenbank;

  /// Null, wenn der Browser sie geschlossen hat (Safari tut das im
  /// Hintergrund). Der naechste Vorgang oeffnet sie neu.
  web.IDBDatabase? _db;

  static const int _ganzHinten = 9007199254740991;

  Future<web.IDBDatabase> _verbinde() async {
    final frage = web.window.indexedDB.open(datenbank, 1);
    frage.onupgradeneeded = ((web.Event _) {
      final db = frage.result as web.IDBDatabase;
      db
          .createObjectStore('files', web.IDBObjectStoreParameters(autoIncrement: true))
          .createIndex('fileName', 'name'.toJS, web.IDBIndexParameters(unique: true));
      db.createObjectStore('blocks');
    }).toJS;
    final db = await _antwort(frage) as web.IDBDatabase;
    db.onclose = ((web.Event _) => _db = null).toJS;
    return db;
  }

  web.IDBTransaction _neu(web.IDBDatabase db, String art) => db.transaction(
      ['files'.toJS, 'blocks'.toJS].toJS,
      art,
      // "Fertig" soll heissen: auf der Platte, nicht nur beim Betriebssystem.
      web.IDBTransactionOptions(durability: 'strict'));

  /// OHNE WARTEN zwischen dem Anlegen und der ersten Anfrage: sonst schliesst der
  /// Browser den Vorgang.
  Future<T> _vorgang<T>(
      String art, Future<T> Function(web.IDBTransaction t) tun) async {
    web.IDBTransaction t;
    try {
      t = _neu(_db ??= await _verbinde(), art);
    } catch (_) {
      // Zugegangen, ohne dass es jemand sagte.
      _db = null;
      t = _neu(_db = await _verbinde(), art);
    }
    return tun(t);
  }

  static web.IDBKeyRange _alleVon(int nummer, [int ab = 0]) => web.IDBKeyRange.bound(
      [nummer.toJS, ab.toJS].toJS, [nummer.toJS, _ganzHinten.toJS].toJS);

  static int _zahl(JSAny? z) => (z! as JSNumber).toDartDouble.toInt();

  // ═════════════════════════════════════════════════════════════ Lesen

  @override
  Future<Map<String, Uint8List>> lade() async {
    final dateien = await _vorgang('readonly', (t) async {
      final l = t.objectStore('files');
      final beide =
          await Future.wait([_antwort(l.getAllKeys()), _antwort(l.getAll())]);
      final nummern = (beide[0]! as JSArray<JSNumber>).toDart;
      final zeilen = (beide[1]! as JSArray<JSObject>).toDart;
      return [
        for (var i = 0; i < nummern.length; i++)
          (
            nummer: _zahl(nummern[i]),
            name: (zeilen[i]['name']! as JSString).toDart,
            laenge: _zahl(zeilen[i]['length']),
          )
      ];
    });
    final aus = <String, Uint8List>{};
    for (final d in dateien) {
      aus[d.name] = await _ladeEine(d.nummer, d.laenge);
    }
    return aus;
  }

  /// In Portionen von vier Megabyte: alles auf einmal laege sonst doppelt im
  /// Speicher.
  Future<Uint8List> _ladeEine(int nummer, int laenge) async {
    const portion = 1024 * AblageVfs.blockGroesse;
    final aus = Uint8List(laenge);
    for (var von = 0; von < laenge; von += portion) {
      final bereich = web.IDBKeyRange.bound([nummer.toJS, von.toJS].toJS,
          [nummer.toJS, min(von + portion, laenge).toJS].toJS, false, true);
      final (stellen, inhalte) = await _vorgang('readonly', (t) async {
        final l = t.objectStore('blocks');
        final beide = await Future.wait(
            [_antwort(l.getAllKeys(bereich)), _antwort(l.getAll(bereich))]);
        return (
          (beide[0]! as JSArray<JSArray<JSNumber>>).toDart,
          (beide[1]! as JSArray<JSAny>).toDart,
        );
      });
      for (var i = 0; i < stellen.length; i++) {
        final ab = _zahl(stellen[i].toDart[1]);
        final roh = inhalte[i];
        // Sehr alte Fassungen des Pakets legten Blobs ab.
        final block = roh.isA<web.Blob>()
            ? (await (roh as web.Blob).arrayBuffer().toDart).toDart
            : (roh as JSArrayBuffer).toDart;
        final n = min(min(AblageVfs.blockGroesse, block.lengthInBytes), laenge - ab);
        aus.setRange(ab, ab + n, block.asUint8List(0, n));
      }
    }
    return aus;
  }

  // ═════════════════════════════════════════════════════════ Schreiben

  @override
  Future<void> schreibe(List<DateiAenderung> was) =>
      _vorgang('readwrite', (t) {
        final fertig = Completer<void>();
        var geleert = false;
        void scheitere(web.Event _) {
          if (fertig.isCompleted) return;
          fertig.completeError(geleert
              ? const SpeicherGeleert()
              : StateError('IndexedDB: ${t.error?.name}'));
        }

        // VOLL MELDET DER BROWSER ERST HIER: der Vorgang bricht beim Abschluss
        // ab, die einzelnen Anfragen waren da schon "erfolgreich".
        t
          ..oncomplete = ((web.Event _) => fertig.complete()).toJS
          ..onabort = scheitere.toJS
          ..onerror = scheitere.toJS;
        for (final a in was) {
          _schreibeEine(t, a, geleertWenn: () {
            geleert = true;
            t.abort();
          });
        }
        return fertig.future;
      });

  /// Mit Rueckrufen statt `await`: jede Anfrage entsteht im Rueckruf der
  /// vorigen, und so lange haelt der Browser den Vorgang sicher offen.
  static void _schreibeEine(web.IDBTransaction t, DateiAenderung a,
      {required void Function() geleertWenn}) {
    final dateien = t.objectStore('files'), bloecke = t.objectStore('blocks');
    final wo = dateien.index('fileName').getKey(a.name.toJS);
    wo.onsuccess = ((web.Event _) {
      final gefunden = wo.result;
      final laenge = a.laenge;
      if (laenge == null) {
        if (gefunden == null) return;
        dateien.delete(gefunden);
        bloecke.delete(_alleVon(_zahl(gefunden)));
        return;
      }
      if (gefunden == null && a.vorherDa) return geleertWenn();

      void inhalt(int nummer) {
        if (gefunden != null) {
          if (a.vonVorn) {
            bloecke.delete(_alleVon(nummer));
          } else if (a.abAb case final ab?) {
            bloecke.delete(_alleVon(nummer, ab));
          }
        }
        for (final MapEntry(key: ab, value: block) in a.bloecke.entries) {
          bloecke.put(block.buffer.toJS, [nummer.toJS, ab.toJS].toJS);
        }
      }

      final zeile = JSObject()
        ..['name'] = a.name.toJS
        ..['length'] = laenge.toJS;
      if (gefunden != null) {
        dateien.put(zeile, gefunden);
        inhalt(_zahl(gefunden));
      } else {
        final neu = dateien.add(zeile);
        neu.onsuccess = ((web.Event _) => inhalt(_zahl(neu.result))).toJS;
      }
    }).toJS;
  }

  @override
  Future<void> schliesse() async {
    _db?.close();
    _db = null;
  }

  static Future<JSAny?> _antwort(web.IDBRequest frage) {
    final fertig = Completer<JSAny?>();
    frage.onsuccess = ((web.Event _) => fertig.complete(frage.result)).toJS;
    frage.onerror = ((web.Event _) =>
        fertig.completeError(StateError('IndexedDB: ${frage.error?.name}'))).toJS;
    return fertig.future;
  }
}
