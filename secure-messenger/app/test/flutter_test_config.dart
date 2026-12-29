// flutter_test_config.dart — laeuft vor JEDER Testdatei (flutter_test sucht
// diese Datei im Testordner und ruft `testExecutable` statt `main` direkt).
//
// Seit 2.0.0 rechnet BitDM ueber Signals offizielle libsignal (Rust, ueber
// flutter_rust_bridge). Die native Bibliothek muss geladen sein, bevor
// irgendein Schluessel angefasst wird. Der Kern tut das beim Oeffnen
// (real_messenger_core `LibSignal.init()`); viele Tests bauen aber Identitaeten
// oder Buendel, ohne einen Kern zu oeffnen, und scheiterten dann mit "Bad
// state: flutter_rust_bridge has not been initialized". Hier einmal fuer alle —
// ein zweiter Aufruf je Isolate tut nichts.

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/oberflaeche/m3_stil.dart';
import 'package:bitdm/oberflaeche/retro_stil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libsignal/libsignal.dart';

import 'support/echte_schriften.dart';

//
// WELCHES THEMA GILT NACH DEM EINRICHTEN? Auf Android ist es "Material", und ein Widget-Test
// laeuft dort. Die vorhandenen Tests suchen nach den Beschriftungen des alten Grundthemas und
// bekommen es deshalb. Mit
//     flutter test --dart-define=BITDM_THEMA=materialAuto
// laufen sie alle in Material (M3Stil.versalienImTest haelt nur die Schreibweise gleich), mit
// BITDM_THEMA=retro alle in Retro.

const _thema = String.fromEnvironment('BITDM_THEMA', defaultValue: 'nocturne');

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await LibSignal.init();
  AppState.neuesThemaImTest = _thema;
  M3Stil.versalienImTest = materialIds.contains(_thema);
  if (M3Stil.versalienImTest) {
    // DIE PRUEFSCHRIFT IST DOPPELT SO BREIT wie jede echte, und die Schrift des Geraets gibt es
    // hier nicht: damit liefe ueber, was am Telefon bequem passt.
    TestWidgetsFlutterBinding.ensureInitialized();
    await ladeEchteSchriften();
    M3Schrift.familie = 'Chivo Mono';
  }
  RetroStil.versalienImTest = _thema == retroId;
  if (RetroStil.versalienImTest) {
    TestWidgetsFlutterBinding.ensureInitialized();
    await ladeEchteSchriften();
    await GlasSchriften.lade();
  }
  await testMain();
}
