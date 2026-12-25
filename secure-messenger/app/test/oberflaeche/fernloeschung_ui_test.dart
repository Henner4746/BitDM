// fernloeschung_ui_test.dart — Countdown, Abbrechen, und das Loeschen selbst.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/woerter_probe_hilfe.dart';

void main() {
  late AppState st;
  late FakeMessengerCore kern;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = FakeMessengerCore();
    st = AppState(kern);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Future<void> bisZurListeMitSchutz(WidgetTester tester) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CREATE IDENTITY'));
    await warte(tester, 600);
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    // Seit 23.11.2026 fragt die App, bevor es ohne Schutz weitergeht (SEC-H1).
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CHATS'));
    await warte(tester);
    final vertraute = st.aktiveKontakte.map((k) => k.id).take(2).toList();
    expect(vertraute, hasLength(2));
    await tester.runAsync(() => st.setzeFernloeschung(
        Fernloeschung(an: true, schwelle: 2, vertraute: vertraute)));
    for (final v in vertraute) {
      kern.simuliereLoeschanfrage(v);
    }
    await warte(tester);
  }

  testWidgets('DER COUNTDOWN STEHT UEBER DER LISTE UND LAESST SICH ABBRECHEN', (tester) async {
    await bisZurListeMitSchutz(tester);
    expect(find.byKey(const ValueKey('fern-banner')), findsOneWidget, reason: 'kein Countdown zu sehen');
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('fern-banner')),
        matching: find.byWidgetPredicate((w) => w is Text && (w.data ?? '').toUpperCase() == 'CANCEL')));
    await warte(tester);
    // OHNE SPERRE FRAGT DIE APP NACH, statt auf einen Tipp hin abzubrechen
    // (mit Sperre verlangt sie eine frische Anmeldung, siehe frischBestaetigt).
    expect(find.byKey(const ValueKey('nachfrage')), findsOneWidget,
        reason: 'ein einziger Tipp hielt die Fernloeschung auf');
    expect(st.fernloeschung.faellig, isNotNull);
    // "Abbrechen" hiesse hier zweierlei; die Knoepfe sagen, was geschieht.
    expect(find.text('Let it run'), findsOneWidget);
    await tester.tap(find.text('Stop the wipe'));
    await warte(tester);
    expect(find.byKey(const ValueKey('fern-banner')), findsNothing);
    expect(st.fernloeschung.faellig, isNull);
    expect(st.hatIdentitaet, isTrue);
  });

  /// Oeffnet den Dialog zum Einrichten und tut dort [tun], dann "Save".
  Future<void> stelleUm(WidgetTester tester, Future<void> Function() tun) async {
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    final knopf = find.textContaining(RegExp('on \\(2 of 2', caseSensitive: false));
    await tester.scrollUntilVisible(knopf, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(knopf);
    await warte(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tun();
    await tester.pump();
    await tester.tap(find.text('Save'));
    await warte(tester);
  }

  testWidgets('ABSCHALTEN BRICHT DEN COUNTDOWN AB, nach derselben Nachfrage wie Abbrechen',
      (tester) async {
    // Bis 2.2.0 lief er weiter, und nach zehn Minuten war alles weg.
    await bisZurListeMitSchutz(tester);
    await stelleUm(tester, () => tester.tap(find.byType(SwitchListTile)));
    expect(find.byKey(const ValueKey('nachfrage')), findsOneWidget);
    expect(st.fernFrist, isNotNull, reason: 'ohne Bestaetigung laeuft er weiter');
    await tester.tap(find.text('Yes'));
    await warte(tester);
    expect(st.fernloeschung.an, isFalse);
    expect(st.fernloeschung.faellig, isNull);
    expect(st.fernFrist, isNull);
    expect(find.text('Remote wipe cancelled'), findsOneWidget);
    await tester.pump(const Duration(minutes: 11));
    await warte(tester);
    expect(st.hatIdentitaet, isTrue, reason: 'abgeschaltet und trotzdem geloescht');
  });

  testWidgets('"SICHERN" OHNE AENDERUNG haelt nichts auf und fragt nichts', (tester) async {
    // Sonst haette, wer das entsperrte Geraet hat, einen Weg am Abbrechen
    // mit frischer Anmeldung vorbei.
    await bisZurListeMitSchutz(tester);
    final vorher = st.fernloeschung.faellig;
    await stelleUm(tester, () async {});
    expect(find.byKey(const ValueKey('nachfrage')), findsNothing);
    expect(st.fernloeschung.faellig, vorher);
    expect(st.fernloeschung.anfragen, hasLength(2));
    await tester.pump(const Duration(minutes: 11));
    await warte(tester, 800);
    expect(st.hatIdentitaet, isFalse);
  });

  testWidgets('SCHON UEBERFAELLIG BEIM START: NACHFRIST MIT BALKEN, KEIN NETZ, DANN LOESCHEN',
      (tester) async {
    // Die App war zu, als der Countdown ablief. Vorher loeschte sie beim
    // Oeffnen sofort — ohne dass der Nutzer den Balken je gesehen hatte.
    kern.simulateExistingIdentity = true;
    await tester.runAsync(() => kern.setzeFernloeschung(Fernloeschung(
        an: true,
        schwelle: 2,
        vertraute: const ['a', 'b'],
        faellig: DateTime.now().toUtc().subtract(const Duration(minutes: 1)))));
    // Das Fenster startet selbst. Vorher gestartet, liefe der Wecker in echter Zeit.
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    expect(st.hatIdentitaet, isTrue, reason: 'sofort geloescht, ohne Nachfrist');
    expect(find.byKey(const ValueKey('fern-banner')), findsOneWidget);
    // In Sekunden: die Nachfrist ist kuerzer als eine Minute.
    expect(find.textContaining(' s, '), findsOneWidget);
    expect(kern.connectionState, ConnectionState.disconnected,
        reason: 'waehrend der Nachfrist geht die App nicht ins Netz');
    await tester.pump(AppState.fernNachfrist + const Duration(seconds: 1));
    await warte(tester, 800);
    expect(st.hatIdentitaet, isFalse, reason: 'nach der Nachfrist lief nichts');
  });

  testWidgets('DIE WARNUNG SAGT NICHT, WAS PASSIERT', (tester) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    expect(st.fernWarnText.toLowerCase(), isNot(contains('wipe')));
    expect(st.fernWarnText.toLowerCase(), isNot(contains('cancel')));
  });

  testWidgets('NACH ZEHN MINUTEN IST ALLES WEG', (tester) async {
    await bisZurListeMitSchutz(tester);
    await tester.pump(const Duration(minutes: 11));
    await warte(tester, 800);
    expect(st.hatIdentitaet, isFalse, reason: 'die Fernloeschung lief nicht');
    expect(find.text('CREATE IDENTITY'), findsOneWidget, reason: 'der Bildschirm blieb bei den Chats');
  });
}
