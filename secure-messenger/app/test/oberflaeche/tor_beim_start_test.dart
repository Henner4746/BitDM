// tor_beim_start_test.dart — Tor vor der ersten Verbindung (Nachttest vom
// 22.12.2026, g6-vertrauen Fund 8).
//
// Bis 2.2.0 stand der Schalter nur in den Einstellungen, und dorthin kommt
// man erst, wenn die App laengst verbunden war.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/tor_hinweis.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';

/// Merkt sich bei jedem Verbinden, ob Tor da schon eingestellt war.
class _Kern extends FakeMessengerCore {
  final torBeimVerbinden = <bool>[];
  @override
  Future<void> connect() async {
    torBeimVerbinden.add((await getPreferences()).tor);
    return super.connect();
  }
}

void main() {
  setUpAll(ladeAppSchriften);

  final echteProbe = TorHinweis.antwortet;
  late _Kern kern;
  late AppState st;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    // Kein echter Griff nach Port 9050: unter Windows antwortet er erst nach Sekunden.
    TorHinweis.antwortet = (_) async => true;
    kern = _Kern();
    st = AppState(kern);
  });

  tearDown(() {
    TorHinweis.antwortet = echteProbe;
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  final zeile = find.byKey(const ValueKey('tor-beim-start'));
  final erklaerung = find.byKey(const ValueKey('tor-beim-start-text'));

  // Lange genug, dass auch die Wecker des Uebungskerns ablaufen.
  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 600));
    }
  }

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await warte(tester);
  }

  Future<void> starte(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
  }

  testWidgets('MIT HAKEN: schon die erste Verbindung geht ueber Tor', (tester) async {
    await starte(tester);
    expect(erklaerung, findsNothing, reason: 'die Erklaerung erst, wenn sie jemand braucht');
    await tippe(tester, zeile);
    expect(erklaerung, findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    expect(kern.torBeimVerbinden, isEmpty);

    await tippe(tester, find.text('GET STARTED'));
    expect(kern.torBeimVerbinden, isNotEmpty);
    expect(kern.torBeimVerbinden, everyElement(isTrue));
    expect(st.einstellungen.tor, isTrue, reason: 'und dabei bleibt es');
    expect(st.torBeimStart, isFalse, reason: 'verbraucht');
  });

  testWidgets('auch beim Wiederherstellen', (tester) async {
    await starte(tester);
    await tippe(tester, zeile);
    await tippe(tester, find.text(textFuer('en', 'restoreLink').toUpperCase()));
    await tester.enterText(find.byType(TextField), Bip39.generate().join(' '));
    await tester.pump();
    await tippe(tester, find.text(textFuer('en', 'restoreDo').toUpperCase()));
    expect(kern.torBeimVerbinden, isNotEmpty);
    expect(kern.torBeimVerbinden, everyElement(isTrue));
  });

  testWidgets('OHNE HAKEN aendert sich nichts, und der Haken geht wieder ab', (tester) async {
    await starte(tester);
    await tippe(tester, zeile);
    await tippe(tester, zeile);
    expect(erklaerung, findsNothing);
    await tippe(tester, find.text('GET STARTED'));
    expect(kern.torBeimVerbinden, isNotEmpty);
    expect(kern.torBeimVerbinden, everyElement(isFalse));
    expect(st.einstellungen.tor, isFalse);
  });

  for (final sprache in const ['en', 'de']) {
    for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
      for (final schrift in const [1.0, 1.5, 2.0]) {
        testWidgets('KEIN UEBERLAUF: $sprache ${groesse.width.toInt()}x'
            '${groesse.height.toInt()} Schrift $schrift', (tester) async {
          if (groesse.width > 1000) debugDefaultTargetPlatformOverride = TargetPlatform.windows;
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = groesse;
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
          tester.platformDispatcher.localeTestValue = Locale(sprache);
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          await tester.pumpWidget(BitApp(state: st));
          await warte(tester);
          expect(find.text(textFuer(sprache, 'torTitle')), findsOneWidget);
          expect(tester.getSize(zeile).height, greaterThanOrEqualTo(48));
          await tippe(tester, zeile);
          expect(find.text(textFuer(sprache, 'n_sicher.torBeimStart')), findsOneWidget);
          expect(tester.takeException(), isNull);
          debugDefaultTargetPlatformOverride = null;
        });
      }
    }
  }
}
