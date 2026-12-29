// pc_ehrliche_schalter_test.dart — am Rechner nichts versprechen, was es dort
// nicht gibt.
//
// GEFUNDEN im Nachttest vom 22.12.2026 (t14-linux Funde 16 und 21): unter
// Linux stand "Screenshot-Schutz" als Schalter auf "an", ohne dass es dort
// eine Sperre gibt, und der Verbindungstest zeigte auch am PC eine Zeile zum
// Bluetooth-Funk — auf Englisch mit deutschem Zusatz.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/verbindungstest.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/texte/n_apple.dart';
import 'package:bitdm/texte/n_dialoge.dart';
import 'package:bitdm/texte/n_pcstart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';

void main() {
  late AppState st;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore()..simulateExistingIdentity = true);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// Oeffnet die Einstellungen auf [plattform], laesst [pruefe] nachsehen.
  Future<void> inEinstellungen(WidgetTester tester, TargetPlatform plattform,
      Future<void> Function() pruefe, {String gruppe = 'privat'}) async {
    debugDefaultTargetPlatformOverride = plattform;
    try {
      await tester.binding.setSurfaceSize(const Size(420, 5000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(() => st.boot());
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
      await tester.tap(find.text('SETTINGS'));
      await warte(tester);
      await oeffneGruppe(tester, gruppe);
      await pruefe();
      await warte(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  final ohne = texteNPcstart['en']!['n_pcstart.keinScreenshotSchutz']!;

  /// Der Schalter zu [titel], oder nichts: toggleRow traegt als einziges
  /// `toggled`.
  Finder schalter(String titel) => find.ancestor(
      of: find.text(titel),
      matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.toggled != null));

  testWidgets('LINUX: kein Schalter, sondern der Grund', (tester) async {
    await inEinstellungen(tester, TargetPlatform.linux, () async {
      expect(find.text('Screenshot protection'), findsOneWidget);
      expect(schalter('Screenshot protection'), findsNothing);
      expect(find.text(ohne), findsOneWidget);
    });
  });

  for (final plattform in const [TargetPlatform.android, TargetPlatform.windows]) {
    testWidgets('${plattform.name}: der Schalter bleibt', (tester) async {
      await inEinstellungen(tester, plattform, () async {
        expect(schalter('Screenshot protection'), findsOneWidget);
        expect(find.text(ohne), findsNothing);
      });
    });
  }

  testWidgets('Mac, auf dem die Sperre verlaesslich ist: der Schalter', (tester) async {
    await inEinstellungen(tester, TargetPlatform.macOS, () async {
      expect(schalter('Screenshot protection'), findsOneWidget);
      expect(find.text(texteNApple['en']!['n_apple.screenshotMac']!), findsNothing);
    });
  });

  for (final (plattform, schluessel) in const [
    (TargetPlatform.macOS, 'n_apple.screenshotMac'),
    // Ohne Sperre deckt BitDM die Uebersicht nicht gleich ab, und so steht es da (AP-044).
    (TargetPlatform.iOS, 'n_apple.screenshotIphoneOffen'),
  ]) {
    testWidgets('${plattform.name} ohne Sperre: kein Schalter, sondern der eigene Grund',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('bitdm/fenster'), (_) async => false);
      await inEinstellungen(tester, plattform, () async {
        expect(schalter('Screenshot protection'), findsNothing);
        expect(find.text(texteNApple['en']![schluessel]!), findsOneWidget);
        expect(find.text(ohne), findsNothing);
      });
    });
  }

  testWidgets('iPhone: es steht da, dass nur bei offener App etwas kommt',
      (tester) async {
    await inEinstellungen(tester, TargetPlatform.iOS, () async {
      expect(find.text(texteNApple['en']!['n_apple.empfangIphone']!), findsOneWidget);
      await zurUebersicht(tester);
      await oeffneGruppe(tester, 'verbindung');
      expect(find.text('Use Bluetooth'), findsNothing);
      expect(find.text(texteNApple['en']!['n_apple.torIphone']!.replaceFirst('{port}', '9050')),
          findsOneWidget);
    }, gruppe: 'meldungen');
  });

  testWidgets('LINUX: schmal, breit, grosse Schrift, beide Sprachen',
      (tester) async {
    await inEinstellungen(tester, TargetPlatform.linux, () async {
      for (final sprache in const ['en', 'de']) {
        await tester.runAsync(() => st.setzeEinstellungen(
            st.einstellungen.copyWith(sprache: sprache)));
        for (final breite in const [360.0, 411.0, 1280.0]) {
          for (final schrift in const [1.0, 1.5, 2.0]) {
            // Ueberlaeuft etwas, scheitert der Test von selbst.
            tester.platformDispatcher.textScaleFactorTestValue = schrift;
            await tester.binding.setSurfaceSize(Size(breite, 9000));
            await warte(tester);
            expect(
                find.text(
                    texteNPcstart[sprache]!['n_pcstart.keinScreenshotSchutz']!),
                findsOneWidget,
                reason: '$sprache, $breite breit, Schrift $schrift');
          }
        }
      }
    });
  });

  Future<void> verbindungstest(
      WidgetTester tester, TargetPlatform plattform, Matcher zeile) async {
    await inEinstellungen(tester, plattform, () async {
      await tester.tap(find.text('Check connection'));
      await warte(tester);
      // Danach: das Oeffnen startet selbst eine Pruefung und leert die Liste.
      st.testSchritte
        ..clear()
        ..add(const Schritt('pruefIdentitaet', Befund.gut))
        ..add(const Schritt('pruefFunk', Befund.uebersprungen,
            hinweis: 'n_dialoge.funkAus'));
      await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen));
      await warte(tester);
      expect(find.text('Identity on this device'), findsOneWidget);
      expect(find.text('Nearby over Bluetooth'), zeile);
      expect(find.text(texteNDialoge['en']!['n_dialoge.funkAus']!), zeile);
      expect(find.text('der Schalter steht auf aus'), findsNothing);
    }, gruppe: 'verbindung');
  }

  testWidgets('LINUX: der Verbindungstest schweigt ueber Bluetooth',
      (tester) => verbindungstest(tester, TargetPlatform.linux, findsNothing));

  testWidgets('ANDROID: die Zeile bleibt, in der Sprache der App',
      (tester) => verbindungstest(tester, TargetPlatform.android, findsOneWidget));
}
