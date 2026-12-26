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

class _DemoKern extends FakeMessengerCore {
  /// ERST AB HIER VERBINDET ER. Die Tests starten den Zustand vorab in
  /// echter Zeit, und die App startet ihn danach noch einmal unter der
  /// Testuhr. Verbaende er sich beide Male, kaemen "online" und die fremde
  /// Anfrage doppelt, das zweite Mal nach der echten Uhr und damit mitten in
  /// irgendeinen Schritt.
  bool verbindet = false;

  @override
  Future<void> connect() async {
    if (verbindet) await super.connect();
  }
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

  final kern = _DemoKern()..simulateExistingIdentity = true;
  final st = AppState(kern, dateien: dateien)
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
  kern.verbindet = true;
  await tester.pumpWidget(BitApp(state: st));
  await warte(tester);
  // DIE FREMDE ANFRAGE IST DAS LETZTE, was der Entwurfskern von selbst tut,
  // und ihre Karte schiebt die Chats nach unten. Darauf warten und nicht auf
  // die Uhr: sonst kommt sie auf einem vollen Rechner mitten im Test.
  for (var i = 0; i < 400 && st.offeneAnfragen.isEmpty; i++) {
    await warte(tester, 100);
  }
  expect(st.offeneAnfragen, isNotEmpty);
  await warte(tester);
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
  // In einem niedrigen Fenster liegt die Zeile unter der Karte der fremden
  // Anfrage, und die Liste baut nur, was zu sehen ist.
  if (textMit(teil).hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(textMit(teil).hitTestable(), 60,
        scrollable: find
            .descendant(
                of: find.byType(ListView), matching: find.byType(Scrollable))
            .first);
    await warte(tester);
  }
  await tester.tap(textMit(teil).hitTestable().first);
  await warte(tester);
}

/// Die Schreibzeile der offenen Unterhaltung.
final Finder schreibzeile = find.byKey(const ValueKey('schreibfeld'));
