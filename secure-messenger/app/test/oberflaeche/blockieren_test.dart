// blockieren_test.dart — laesst sich ein Absender in der App blockieren, und
// wieder freigeben? (Paket "blockieren", Dezember 2026, winget 2.12.)
//
// Drei Stellen: der Knopf "Ablehnen und blockieren" an einer Anfrage, der
// Knopf "Blockieren" im Blatt einer Unterhaltung, und die Liste "Blockiert" in
// den Einstellungen. Was der Kern dahinter tut, misst
// test/net/blockieren_test.dart; hier wird wirklich getippt.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

void main() {
  late AppState st;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore());
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  /// Baut die App und geht durchs Onboarding bis in die Chatliste.
  Future<void> bisZurChatliste(WidgetTester tester) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await warte(tester, 600);
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    final ohne = find.byKey(const ValueKey('ohne-schutz-weiter'));
    if (ohne.evaluate().isNotEmpty) await tester.tap(ohne);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CHATS').first);
    // Der Entwurfskern meldet die Anfrage gut eine Sekunde nach dem Verbinden.
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 600)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// Snackbars und Zeitgeber auslaufen lassen, bevor der Baum abgebaut wird.
  Future<void> auslaufen(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  testWidgets(
      'ABLEHNEN UND BLOCKIEREN AN DER ANFRAGE, AUFHEBEN IN DEN EINSTELLUNGEN',
      (tester) async {
    await bisZurChatliste(tester);
    expect(st.offeneAnfragen, isNotEmpty, reason: 'keine Anfrage da');
    final id = st.offeneAnfragen.first.id;

    final knopf = find.byKey(ValueKey('anfrage-blockieren-$id'));
    expect(knopf, findsOneWidget,
        reason: 'an der Anfrage fehlt "Ablehnen und blockieren"');
    await tester.ensureVisible(knopf);
    await tester.pump();
    await tester.tap(knopf);
    await warte(tester);

    // DIE RUECKFRAGE SAGT, WAS ES BEWIRKT — und was nicht.
    expect(find.text(textFuer('en', 'blockieren.anfrageTitel')), findsOneWidget);
    expect(find.text(textFuer('en', 'blockieren.ehrlich')), findsOneWidget,
        reason: 'ohne den Satz "nur auf diesem Geraet" verspraeche der Knopf '
            'mehr, als er haelt');
    await tester.tap(find.byKey(const ValueKey('blockieren-bestaetigen')));
    await warte(tester);

    expect(st.offeneAnfragen, isEmpty, reason: 'die Anfrage steht noch da');
    expect(st.blockierte.map((b) => b.adresse), [id]);
    expect(find.text(textFuer('en', 'blockieren.erledigt')), findsOneWidget,
        reason: 'die Rueckmeldung danach fehlt');
    // Die Rueckmeldung liegt ueber der unteren Leiste; erst wenn sie weg ist,
    // laesst sich "Einstellungen" antippen.
    await auslaufen(tester);

    // EINSTELLUNGEN → BLOCKIERT → AUFHEBEN.
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await oeffneGruppe(tester, 'privat');
    final aufheben = find.byKey(ValueKey('blockierung-aufheben-$id'));
    expect(aufheben, findsOneWidget,
        reason: 'die Liste "Blockiert" zeigt die Adresse nicht');
    await tester.ensureVisible(aufheben);
    await tester.pump();
    await tester.tap(aufheben);
    await warte(tester);

    expect(st.blockierte, isEmpty, reason: 'Aufheben hat nichts aufgehoben');
    expect(find.text(textFuer('en', 'blockieren.leer')), findsOneWidget);
    await auslaufen(tester);
  });

  testWidgets('BLOCKIEREN IM BLATT EINER UNTERHALTUNG, UND ABBRECHEN WIRKT NICHT',
      (tester) async {
    await bisZurChatliste(tester);
    final vorher = st.aktiveKontakte.length;
    expect(vorher, greaterThan(0), reason: 'ohne Kontakte prueft das nichts');

    // In die Unterhaltung und ueber "Details" ins Blatt — derselbe Weg wie
    // in kontakt_entfernen_test.dart.
    await tester.tap(
        find.byWidgetPredicate(
            (w) => w is Text && (w.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.textContaining('DETAILS').first, warnIfMissed: false);
    // Das Blatt faehrt ein.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    final knopf = find.byWidgetPredicate((w) =>
        w is Text && (w.data ?? '').toUpperCase() == 'BLOCK');
    expect(knopf, findsOneWidget, reason: 'im Blatt fehlt "Blockieren"');
    await tester.ensureVisible(knopf);
    await tester.pump();

    // Erst abbrechen: das darf nichts tun.
    await tester.tap(knopf);
    await warte(tester);
    expect(find.text(textFuer('en', 'blockieren.titel')), findsOneWidget,
        reason: 'ohne Rueckfrage waere ein Fehltipp der ganze Chat');
    await tester.tap(find.text(textFuer('en', 'cancel')).last);
    await warte(tester);
    expect(st.blockierte, isEmpty);
    expect(st.aktiveKontakte.length, vorher);

    // Dann wirklich.
    await tester.ensureVisible(knopf);
    await tester.pump();
    await tester.tap(knopf);
    await warte(tester);
    await tester.tap(find.byKey(const ValueKey('blockieren-bestaetigen')));
    await warte(tester);

    expect(st.blockierte, hasLength(1));
    expect(st.aktiveKontakte.length, vorher - 1,
        reason: 'der Kontakt steht noch in der Liste');
    await auslaufen(tester);
  });
}
