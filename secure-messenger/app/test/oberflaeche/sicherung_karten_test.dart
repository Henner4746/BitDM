// sicherung_karten_test.dart — die Sicherung von der Oberflaeche aus finden.
//
// Bis Dezember 2026 lag sie allein in den Einstellungen (Erstnutzer-Bewertung
// vom 20.12.2026). Geprueft wird hier, was ein Mensch sieht:
//
//  - nach dem Wiederherstellen mit den zwoelf Woertern die Karte "Sicherung
//    einspielen" ueber der Chatliste, und "Nicht jetzt" nimmt sie weg;
//  - nach einer Woche ohne Sicherung EINE Erinnerung, "Nicht jetzt" nimmt sie
//    weg und merkt sich das, "Jetzt sichern" fuehrt in denselben Dialog wie
//    die Einstellungen;
//  - der Schalter fuer die Erinnerung in den Einstellungen.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

void main() {
  late AppState st;
  late FakeMessengerCore kern;
  const angebot = ValueKey('sicherung-angebot');
  const erinnerung = ValueKey('sicherung-erinnerung');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = FakeMessengerCore();
    st = AppState(kern)..updateBenachrichtigen = false;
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

  Future<void> bisZurListe(WidgetTester tester) async {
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
  }

  Finder inKarte(Key karte, String text) =>
      find.descendant(of: find.byKey(karte), matching: find.text(text));

  testWidgets('NACH DEM WIEDERHERSTELLEN: "SICHERUNG EINSPIELEN" UEBER DER LISTE',
      (tester) async {
    // Hoch genug, dass Verweis und Knopf ohne Scrollen zu treffen sind — wie
    // in vertrauen_test.dart.
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(textFuer('en', 'restoreLink').toUpperCase()));
    await warte(tester);
    await tester.enterText(find.byType(TextField).first, Bip39.generate().join(' '));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text(textFuer('en', 'restoreDo').toUpperCase()).last);
    await warte(tester, 1600);

    expect(st.hatIdentitaet, isTrue, reason: 'die Wiederherstellung lief nicht');
    // Seit 22.12.2026 kommt vorher der Schutz-Schritt, wie nach dem Anlegen.
    await tester.tap(find.text('SKIP FOR NOW'));
    await warte(tester);
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await warte(tester);
    expect(find.byKey(angebot), findsOneWidget);
    expect(find.text(textFuer('en', 'sicherung.angebotText')), findsOneWidget);
    expect(inKarte(angebot, 'RESTORE BACKUP'), findsOneWidget);
    expect(find.byKey(erinnerung), findsNothing,
        reason: 'nicht zwei Sicherungs-Karten auf einmal');

    expect((await kern.getPreferences()).sicherungAngebot, isTrue,
        reason: 'nicht gespeichert: nach dem Neustart waere die Karte weg');

    await tester.tap(inKarte(angebot, 'NOT NOW'));
    await warte(tester);
    expect(find.byKey(angebot), findsNothing);
    expect(st.sicherungAnbieten, isFalse);
    expect((await kern.getPreferences()).sicherungAngebot, isFalse,
        reason: 'nach dem Neustart kaeme die weggetippte Karte wieder');
  });

  testWidgets('EINE NEUE IDENTITAET BEKOMMT KEINE DER BEIDEN KARTEN', (tester) async {
    await bisZurListe(tester);
    expect(find.byKey(angebot), findsNothing);
    expect(find.byKey(erinnerung), findsNothing,
        reason: 'die Woche beginnt gerade erst');
  });

  testWidgets('NACH EINER WOCHE OHNE SICHERUNG: EINE ERINNERUNG, "NOT NOW" MERKT ES SICH',
      (tester) async {
    await bisZurListe(tester);
    await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(
        sicherungSeit: DateTime.now().toUtc().subtract(const Duration(days: 8)))));
    await warte(tester);
    expect(find.byKey(erinnerung), findsOneWidget);
    expect(find.text(textFuer('en', 'sicherung.erinnerungText')), findsOneWidget);
    expect(inKarte(erinnerung, 'BACK UP NOW'), findsOneWidget);

    await tester.tap(inKarte(erinnerung, 'NOT NOW'));
    await warte(tester);
    expect(find.byKey(erinnerung), findsNothing);
    expect((await kern.getPreferences()).sicherungErinnert, isNotNull,
        reason: 'nicht gespeichert — nach dem Neustart kaeme sie wieder');
  });

  testWidgets('"BACK UP NOW" OEFFNET DENSELBEN DIALOG WIE DIE EINSTELLUNGEN',
      (tester) async {
    await bisZurListe(tester);
    await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(
        sicherungSeit: DateTime.now().toUtc().subtract(const Duration(days: 8)))));
    await warte(tester);
    await tester.tap(inKarte(erinnerung, 'BACK UP NOW'));
    await warte(tester);
    expect(find.text(textFuer('en', 'backupFilesAsk')), findsOneWidget);
    expect(find.text(textFuer('en', 'backupWithFiles')), findsOneWidget);
    // Weggetippt: es entsteht keine Sicherung, die Erinnerung bleibt.
    await tester.tapAt(const Offset(4, 4));
    await warte(tester);
    expect(find.text(textFuer('en', 'backupFilesAsk')), findsNothing);
    expect(find.byKey(erinnerung), findsOneWidget);
  });

  testWidgets('DER SCHALTER IN DEN EINSTELLUNGEN STELLT DIE ERINNERUNG AB',
      (tester) async {
    await bisZurListe(tester);
    await tester.tap(find.text('SETTINGS'));
    await tester.pump(const Duration(milliseconds: 400));
    await oeffneGruppe(tester, 'sicherung');
    // Der Untertitel der Sicherung nennt jetzt die Gruppen und "With files".
    await tester.ensureVisible(find.text(textFuer('en', 'sicherung.untertitel')));
    final titel = textFuer('en', 'sicherung.erinnernTitel');
    await tester.ensureVisible(find.text(titel));
    await tester.pump(const Duration(milliseconds: 200));
    expect(st.einstellungen.sicherungErinnern, isTrue);
    await tester.tap(find.text(titel));
    await warte(tester);
    expect(st.einstellungen.sicherungErinnern, isFalse);
    expect((await kern.getPreferences()).sicherungErinnern, isFalse);
  });
}
