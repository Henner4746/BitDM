// weiterreichen_schalter_test.dart — der Schalter "Fuer andere weiterreichen".
//
// AB WERK AUS, und erst zu sehen, wenn Bluetooth an ist. Der Text sagt, was es
// kostet, und verspricht keine Reichweite: wie weit ein Handy funkt und ob ein
// passendes vorbeikommt, weiss die App nicht.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/woerter_probe_hilfe.dart';

class FunkMitZustand implements Nahfunk {
  FunkMitZustand(this.z);
  final Funkzustand z;
  @override
  Future<Funkzustand> zustand() async => z;
  @override
  Future<Rechtelage> fordereRechte() async => Rechtelage.erteilt;
  @override
  Future<void> oeffneEinstellungen() async {}
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

void main() {
  late AppState st;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  String en(String k) => strings['en']![k]!;

  /// In die Einstellungen, mit einem Telefon, das [z] meldet.
  Future<void> einstellungenMit(WidgetTester tester, Funkzustand z) async {
    st = AppState(FakeMessengerCore())..funk = FunkMitZustand(z);
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 600));
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    // Seit 23.11.2026 fragt die App, bevor es ohne Schutz weitergeht (SEC-H1).
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SETTINGS'));
    await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 400));
    // Unter dem Block steht der Link zur Anleitung; ist er zu sehen, ist der
    // Block gebaut.
    await tester
        .ensureVisible(find.text(en('nearGuideLink').toUpperCase()));
    await tester.pump(const Duration(milliseconds: 200));
  }

  const kann = Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);

  Future<void> tippe(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text(text));
    await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('erst mit Bluetooth zu sehen, ab Werk aus, ein Tipp schaltet ihn',
      (tester) async {
    await einstellungenMit(tester, kann);
    expect(st.einstellungen.weiterreichen, isFalse);
    expect(find.text(en('relayOthers')), findsNothing);

    await tippe(tester, en('nearbyUse'));
    expect(st.einstellungen.naheAn, isTrue);
    expect(find.text(en('relayOthers')), findsOneWidget);
    expect(find.text(en('relayOthersCost')), findsNothing,
        reason: 'was es kostet, steht da, sobald es an ist');
    expect(st.einstellungen.weiterreichen, isFalse,
        reason: 'Bluetooth einzuschalten heisst nicht, fuer andere zu tragen');

    await tippe(tester, en('relayOthers'));
    expect(st.einstellungen.weiterreichen, isTrue);
    expect(find.text(en('relayOthersCost')), findsOneWidget);

    await tippe(tester, en('relayOthers'));
    expect(st.einstellungen.weiterreichen, isFalse);
  });

  test('die Texte nennen Kosten und versprechen keine Reichweite', () {
    st = AppState(FakeMessengerCore()); // fuer das Aufraeumen danach
    for (final sprache in ['en', 'de']) {
      final alles = [
        for (final k in ['relayOthers', 'relayOthersSub', 'relayOthersCost'])
          strings[sprache]![k]!,
      ].join(' ');
      expect(alles.toLowerCase(), contains(sprache == 'de' ? 'akku' : 'battery'));
      expect(
          RegExp(r'\d+\s*(m|km|meter|metres|meters|kilomet\w+)\b',
                  caseSensitive: false)
              .hasMatch(alles),
          isFalse);
    }
  });
}
