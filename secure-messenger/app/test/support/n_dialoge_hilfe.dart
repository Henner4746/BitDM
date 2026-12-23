// n_dialoge_hilfe.dart — gemeinsamer Einstieg fuer die Tests zu Fenster,
// Dialogen und Tasten: App mit fertiger Identitaet (Demo-Kontakte des
// Entwurfskerns) in der gewuenschten Fenstergroesse und Plattform.

import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/dateien.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class NahfunkAttrappe implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 40);
  @override
  Future<Rechtelage> fordereRechte() async => Rechtelage.erteilt;
  @override
  Future<void> oeffneEinstellungen() async {}
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

/// Ein Testfall auf [plattform]. Die Weiche `_imFenster` haengt an der
/// Plattform, und flutter_test prueft gleich nach dem Fall, ob sie noch
/// steht — deshalb hier im `finally` zurueck (siehe fenster_abfolge_test.dart).
void aufPlattform(String name, Future<void> Function(WidgetTester) koerper,
    {TargetPlatform plattform = TargetPlatform.windows}) {
  testWidgets('$name [${plattform.name}]', (tester) async {
    debugDefaultTargetPlatformOverride = plattform;
    try {
      await koerper(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

/// Laesst Kern und Animationen durchlaufen. `pumpAndSettle` geht nicht: die
/// App bewegt sich immer ein wenig.
Future<void> warte(WidgetTester tester, [int ms = 400]) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(Duration(milliseconds: ms ~/ 2));
  }
}

void setzeGroesse(WidgetTester tester, Size groesse) {
  tester.view.physicalSize = groesse;
  tester.view.devicePixelRatio = 1;
}

/// Startet die App mit fertiger Identitaet auf der Chatliste.
Future<AppState> starteApp(WidgetTester tester,
    {Size groesse = const Size(1280, 800),
    String sprache = 'en',
    String schrift = 'normal',
    double systemSchrift = 1.0,
    DateiWahl dateien = const SystemDateiWahl()}) async {
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(
      const MethodChannel('bitdm/fenster'), (_) async => true);
  addTearDown(() => m.setMockMethodCallHandler(
      const MethodChannel('bitdm/fenster'), null));
  setzeGroesse(tester, groesse);
  tester.platformDispatcher.textScaleFactorTestValue = systemSchrift;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(() => anzeigeThema.value = bauThemen().first);

  final st = AppState(FakeMessengerCore()..simulateExistingIdentity = true,
      dateien: dateien)
    ..funk = NahfunkAttrappe()
    // Ohne sie gilt die Ablage als unlesbar, und die Warnungen reden von einer
    // Wallet, die es nicht gibt.
    ..walletAblage = SpeicherWalletAblage();
  addTearDown(st.dispose);
  await tester.runAsync(() async {
    await st.boot();
    await st.setzeEinstellungen(
        st.einstellungen.copyWith(sprache: sprache, schriftGroesse: schrift));
  });
  await tester.pumpWidget(BitApp(state: st));
  await warte(tester);
  // Der Entwurfskern verbindet sich erst nach 0,9 s — sonst steht sein Wecker
  // am Ende eines kurzen Tests noch aus.
  await tester.pump(const Duration(seconds: 1));
  return st;
}

/// Ein Text, der [teil] enthaelt — gross oder klein geschrieben.
Finder textMit(String teil) => find.byWidgetPredicate((w) =>
    w is Text && (w.data ?? '').toUpperCase().contains(teil.toUpperCase()));

/// Die zwei Demo-Kontakte: der erste hat zwei Nachrichten, der zweite keine.
const demoEins = '2L-X', demoZwei = '-VQD';

/// Die ganze Adresse eines Demo-Kontakts zu seinem Ende ([demoEins], [demoZwei]).
String demoId(AppState st, String ende) => st.aktiveKontakte
    .firstWhere((k) => AppState.erwaehnungVon(k.id).endsWith(ende))
    .id;

Future<void> oeffneDemoChat(WidgetTester tester, [String teil = demoEins]) async {
  // Auf einem langsamen Rechner stehen die Kontakte noch nicht da.
  for (var i = 0; i < 200 && textMit(teil).evaluate().isEmpty; i++) {
    await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 20));
  }
  await tester.tap(textMit(teil).first, warnIfMissed: false);
  await warte(tester);
}

/// Die Schreibzeile der offenen Unterhaltung.
final Finder schreibzeile = find.byKey(const ValueKey('schreibfeld'));
