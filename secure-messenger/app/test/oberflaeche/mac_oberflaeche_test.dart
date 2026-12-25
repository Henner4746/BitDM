// Was es nur am Mac gibt, von der Oberflaeche aus: der Schalter fuer die
// Menueleiste, die Sperrfrist bei verstecktem Fenster, Touch ID in den Zeilen
// der Sperre und das Kamerafenster fuer QR-Codes.
//
// Fenster, Chip und Kamera selbst prueft nur ein echter Mac
// (tools/apple_lauf.sh mit BITDM_PHASEN=hand).

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/fenster.dart';
import 'package:bitdm/core/qr_kamera.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/texte/n_apple.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const fenster = MethodChannel('bitdm/fenster');
  const qr = MethodChannel('bitdm/qr');

  Future<Object?> vomMac(MethodChannel k, String was, Object? mit) async {
    Object? antwort;
    await bote.handlePlatformMessage(
        k.name,
        const StandardMethodCodec().encodeMethodCall(MethodCall(was, mit)),
        (b) => antwort = b == null ? null : const StandardMethodCodec().decodeEnvelope(b));
    return antwort;
  }

  group('Oberflaeche', () {
    late AppState st;
    final leiste = <Map<Object?, Object?>>[];

    setUp(() {
      leiste.clear();
      Fenster.vergissLeiste();
      bote.setMockMethodCallHandler(fenster, (c) async {
        if (c.method == 'menueleiste') {
          leiste.add(c.arguments as Map);
          return null;
        }
        return false;
      });
      st = AppState(FakeMessengerCore()..simulateExistingIdentity = true);
    });
    tearDown(() {
      bote.setMockMethodCallHandler(fenster, null);
      st.dispose();
    });

    Future<void> warte(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    Future<void> auf(WidgetTester tester, TargetPlatform plattform,
        Future<void> Function() pruefe) async {
      debugDefaultTargetPlatformOverride = plattform;
      try {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(1280, 5000);
        addTearDown(tester.view.reset);
        await tester.runAsync(() => st.boot());
        await tester.pumpWidget(BitApp(state: st));
        await warte(tester);
        await pruefe();
        await warte(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    }

    final titel = texteNApple['en']!['n_apple.leiste']!;

    testWidgets('Menueleiste: ab Werk an, abschaltbar, gemerkt', (tester) async {
      await auf(tester, TargetPlatform.macOS, () async {
        expect(leiste.single['an'], isTrue);
        await tester.tap(find.text('SETTINGS').last);
        await warte(tester);
        expect(find.text(texteNApple['en']!['n_apple.empfangMac']!), findsOneWidget);
        await tester.tap(find.text(titel));
        await warte(tester);
        expect(leiste.last['an'], isFalse);
        expect((await st.core.getPreferences()).menueleiste, isFalse);
        expect(find.text(texteNApple['en']!['n_apple.empfangMac']!), findsNothing);
      });
    });

    testWidgets('unter Linux: kein Schalter, kein Ruf', (tester) async {
      await auf(tester, TargetPlatform.linux, () async {
        await tester.tap(find.text('SETTINGS').last);
        await warte(tester);
        expect(find.text(titel), findsNothing);
        expect(leiste, isEmpty);
      });
    });

    testWidgets('FENSTER WEG HEISST WEGGELEGT, auch wenn Flutter "da" sagt',
        (tester) async {
      await auf(tester, TargetPlatform.macOS, () async {
        expect(st.weggelegt, isFalse);
        await vomMac(fenster, 'sichtbar', false);
        expect(st.weggelegt, isTrue, reason: 'daran haengt die Sperrfrist');
        // Cmd+Tab auf BitDM, waehrend das Fenster im Dock liegt.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        expect(st.weggelegt, isTrue);
        await vomMac(fenster, 'sichtbar', true);
        expect(st.weggelegt, isFalse);
      });
    });
  });

  group('QR-Kamera', () {
    tearDown(() => bote.setMockMethodCallHandler(qr, null));

    Future<({String? code, QrKameraHindernis? hindernis})> scanne() => QrKamera.scanne(
        titel: 't', hinweis: 'h', abbrechen: 'a', fremderCode: 'f', passt: (s) => s == 'gut');

    test('ob ein Code passt, entscheidet BitDM', () async {
      final urteile = <Object?>[];
      bote.setMockMethodCallHandler(qr, (c) async {
        expect((c.arguments as Map)['fremderCode'], 'f');
        urteile.add(await vomMac(qr, 'gelesen', 'WLAN'));
        urteile.add(await vomMac(qr, 'gelesen', 'gut'));
        return 'gut';
      });
      expect(await scanne(), (code: 'gut', hindernis: null));
      expect(urteile, [false, true]);
    });

    test('abgebrochen, keine Kamera, kein Zugriff, kein Mac', () async {
      bote.setMockMethodCallHandler(qr, (_) async => null);
      expect(await scanne(), (code: null, hindernis: null));
      bote.setMockMethodCallHandler(
          qr, (_) async => throw PlatformException(code: 'KEINE_KAMERA'));
      expect((await scanne()).hindernis, QrKameraHindernis.keineKamera);
      bote.setMockMethodCallHandler(
          qr, (_) async => throw PlatformException(code: 'RECHTE'));
      expect((await scanne()).hindernis, QrKameraHindernis.keinZugriff);
      bote.setMockMethodCallHandler(qr, null);
      expect((await scanne()).hindernis, QrKameraHindernis.keineKamera);
      await QrKamera.schliesse();
    });
  });
}
