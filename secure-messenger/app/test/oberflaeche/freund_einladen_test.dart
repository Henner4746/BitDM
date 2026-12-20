// freund_einladen_test.dart — der Knopf "Freund einladen" auf "Meine ID".
//
// Android teilt den Text, Windows/Linux legen ihn in die Zwischenablage und
// zeigen zusaetzlich "Per E-Mail". Die ID bleibt wie bisher kopierbar.
import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/address.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/woerter_probe_hilfe.dart';

void main() {
  late AppState st;
  final geteilt = <Map<Object?, Object?>>[];
  String? zwischenablage;

  setUp(() {
    geteilt.clear();
    zwischenablage = null;
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (c) async {
      if (c.method == 'teile') geteilt.add(c.arguments as Map<Object?, Object?>);
      return true;
    });
    m.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') {
        zwischenablage = (c.arguments as Map)['text'] as String?;
      }
      return null;
    });
    st = AppState(FakeMessengerCore());
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    m.setMockMethodCallHandler(SystemChannels.platform, null);
    st.dispose();
  });

  Future<void> bisId(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(() async => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 600));
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('MY ID'), findsWidgets);
  }

  testWidgets('Android: Freund einladen oeffnet den Teilen-Dialog, kein Mail-Knopf',
      (tester) async {
    await bisId(tester);
    final knopf = find.byKey(const ValueKey('freund-einladen'));
    expect(knopf, findsOneWidget);
    expect(find.byKey(const ValueKey('freund-einladen-mail')), findsNothing);
    await tester.tap(knopf);
    await tester.pump(const Duration(milliseconds: 100));
    expect(geteilt, hasLength(1));
    final text = geteilt.single['text'] as String;
    expect(text, contains('https://bitdm.net/add#'));
    expect(text, contains('https://bitdm.net\n'));
    expect(text, contains(BitdmAddress.format(st.meineAdresse)));
    expect(zwischenablage, isNull);
  });

  testWidgets('Linux: Freund einladen kopiert den Text und bestaetigt es',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await bisId(tester);
      expect(find.byKey(const ValueKey('freund-einladen-mail')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('freund-einladen')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(geteilt, isEmpty);
      expect(zwischenablage, contains('https://bitdm.net/add#'));
      expect(zwischenablage, contains(BitdmAddress.format(st.meineAdresse)));
      expect(find.textContaining('Invitation copied'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('Die ID bleibt wie bisher kopierbar', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await bisId(tester);
      await tester.tap(find.text('COPY').first);
      await tester.pump(const Duration(milliseconds: 100));
      expect(zwischenablage, adresseFormatiert(st.meineAdresse));
      await tester.pump(const Duration(milliseconds: 1500));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
