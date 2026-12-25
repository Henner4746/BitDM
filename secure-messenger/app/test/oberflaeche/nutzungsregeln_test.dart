// nutzungsregeln_test.dart — die Zeile "Nutzungsregeln" unter "Über BitDM".

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nutzungsregeln.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/texte/nutzungsregeln.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

void main() {
  test('Der Link fuehrt auf bitdm.net/terms', () {
    expect(nutzungsregelnUrl, 'https://bitdm.net/terms');
  });

  test('Alle Texte stehen in en und de, mit gleichen Schluesseln und Praefix', () {
    final en = texteNutzungsregeln['en']!;
    final de = texteNutzungsregeln['de']!;
    expect(en, isNotEmpty);
    expect(en.keys.toSet(), de.keys.toSet());
    for (final k in en.keys) {
      expect(k, startsWith('nutzungsregeln.'));
      expect(en[k], isNotEmpty);
      expect(de[k], isNotEmpty);
      expect(textFuer('de', k), de[k]);
      expect(textFuer('en', k), en[k]);
    }
    expect(textFuer('de', 'nutzungsregeln.ueber'), 'Über BitDM');
  });

  testWidgets('Die Einstellungen zeigen "Rules of use" unter "About BitDM"', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null));
    final st = AppState(FakeMessengerCore());
    addTearDown(st.dispose);
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    Future<void> warte([int ms = 400]) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(Duration(milliseconds: ms ~/ 2));
      }
    }

    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await warte(600);
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SETTINGS'));
    await warte();
    await oeffneGruppe(tester, 'ueber');
    final zeile = find.byKey(const ValueKey('nutzungsregeln-zeile'));
    await tester.ensureVisible(zeile);
    await tester.pump();
    expect(zeile, findsOneWidget);
    expect(find.descendant(of: zeile, matching: find.text('Rules of use')), findsOneWidget);
    expect(find.text('ABOUT BITDM'), findsOneWidget);
  });
}
