// m3_buehne.dart — die ganze App im Thema "Material", mit einem vollen Uebungsverlauf.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/material_farben.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/oberflaeche/m3_stil.dart';
import 'package:bitdm/themen.dart' show bauThemen;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'echte_schriften.dart';
import 'n_dialoge_hilfe.dart' show NahfunkAttrappe;
import 'uebungsverlauf.dart';

Future<void> warteM3(WidgetTester tester, [int runden = 5]) async {
  for (var i = 0; i < runden; i++) {
    await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Startet BitDM in Material und raeumt danach auf. [pruefe] bekommt den Zustand und die Kennung
/// von "Ben Hartmann".
Future<void> aufDerM3Buehne(
  WidgetTester tester,
  Future<void> Function(AppState st, String ben) pruefe, {
  TargetPlatform art = TargetPlatform.android,
  Size groesse = const Size(412, 915),
  double skala = 1,
  bool dunkel = false,
  String thema = materialAutoId,
  AppState Function(FakeMessengerCore) zustand = AppState.new,
}) async {
  debugDefaultTargetPlatformOverride = art;
  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  bote.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
  final kern = FakeMessengerCore()..simulateExistingIdentity = true;
  final st = zustand(kern)..funk = NahfunkAttrappe();
  try {
    const rand = FakeViewPadding(top: 24, bottom: 24);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = groesse
      ..padding = rand
      ..viewPadding = rand;
    addTearDown(tester.view.reset);
    tester.platformDispatcher
      ..textScaleFactorTestValue = skala
      ..platformBrightnessTestValue = dunkel ? Brightness.dark : Brightness.light;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    anzeigeThema.value = bauThemen().first;
    MaterialFarben.instanz = MaterialFarben();
    MaterialFarben.instanz.stand.value = MaterialStand(dunkel: dunkel);
    Glas.instanz = Glas();
    final hand = art == TargetPlatform.android || art == TargetPlatform.iOS;
    Glas.instanz.stand.value = GlasStand(moeglich: true, eigen: true, hand: hand, systemDeckt: hand);
    // DIE PRUEFSCHRIFT IST DOPPELT SO BREIT wie jede echte: damit liefe alles ueber.
    final vorher = M3Schrift.familie;
    addTearDown(() => M3Schrift.familie = vorher);
    M3Schrift.familie = 'Chivo Mono';
    // Hier gilt die Schreibweise der App, auch im Lauf mit BITDM_THEMA (zeichen_finder.dart).
    final versalien = M3Stil.versalienImTest;
    addTearDown(() => M3Stil.versalienImTest = versalien);
    M3Stil.versalienImTest = false;
    late final String ben;
    await tester.runAsync(() async {
      await ladeEchteSchriften();
      await GlasSchriften.lade();
      await st.boot();
      await st.setzeEinstellungen(st.einstellungen.copyWith(
          thema: thema, sprache: 'de', entschluesseln: false, materialAngeboten: true));
    });
    await tester.pumpWidget(BitApp(state: st));
    await warteM3(tester);
    await tester.runAsync(() async {
      final verlauf = Uebungsverlauf(st, kern);
      await verlauf.fuelle();
      ben = verlauf.ben;
    });
    await warteM3(tester);
    await pruefe(st, ben);
    await warteM3(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
  } finally {
    st.dispose();
    debugDefaultTargetPlatformOverride = null;
    Glas.instanz = Glas();
    MaterialFarben.instanz = MaterialFarben();
    anzeigeThema.value = bauThemen().first;
    bote.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
  }
}
