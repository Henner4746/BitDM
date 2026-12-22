// signal_laden_web.dart — siehe signal_laden.dart.
//
// WARUM NICHT EINFACH LibSignal.init(): dessen Lader haengt pkg/libsignal_frb.js
// als Skript ein und wartet auf "geladen" — kommt es nicht an, wartet er fuer
// immer. Ohne Netz blieb BitDM bei "Identitaet wird angelegt" stehen, ohne ein
// Wort (gemessen am 22.12.2026). Darum werden beide Dateien erst geholt: das
// scheitert laut, und danach liegen sie im Zwischenspeicher.
import 'dart:async';
import 'dart:js_interop';

import 'package:libsignal/libsignal.dart';
import 'package:web/web.dart' as web;

Future<void>? _lauf;

/// Mehrfachaufruf ist erlaubt, auch gleichzeitig. Nach einem Fehlschlag faengt
/// der naechste Aufruf von vorn an.
Future<void> signalLaden() => _lauf ??= _lade().onError<Object>((fehler, spur) {
      _lauf = null;
      Error.throwWithStackTrace(fehler, spur);
    });

/// Im Hintergrund, solange die Startseite steht. Scheitert still, dann holt es
/// der Druck auf "Identitaet erstellen".
Future<void> signalVorladen() async {
  try {
    await signalLaden();
  } catch (_) {
    // Siehe oben.
  }
}

Future<void> _lade() async {
  await Future.wait([_hole('pkg/libsignal_frb.js'), _hole('pkg/libsignal_frb_bg.wasm')]);
  // Reisst das Netz genau dazwischen, haengt der Lader doch noch.
  await LibSignal.init().timeout(const Duration(seconds: 60));
}

Future<void> _hole(String datei) async {
  final antwort = await web.window.fetch(datei.toJS).toDart;
  if (!antwort.ok) throw StateError('$datei: ${antwort.status}');
  await antwort.arrayBuffer().toDart;
}
