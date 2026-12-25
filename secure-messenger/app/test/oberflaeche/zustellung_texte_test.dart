// zustellung_texte_test.dart — was BitDM vorher sagt: wann eine geplante
// Nachricht wirklich hinausgeht, und was nicht in die Sicherung kommt.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/verlauf_hilfe.dart';

void main() {
  late VerlaufKern kern;
  late AppState st;

  setUp(() {
    meldeFensterkanal();
    kern = VerlaufKern();
    st = AppState(kern)..funk = FunkAttrappe();
  });

  tearDown(() {
    raeumeFensterkanal();
    st.dispose();
  });

  Future<void> plane(WidgetTester tester) async {
    await tester.enterText(schreibfeld, 'bis morgen');
    await warte(tester);
    await tester.longPressAt(tester.getTopLeft(sendeknopf) + amSendeRand);
    await warte(tester);
    // Tag und Uhrzeit so lassen, wie sie vorgeschlagen sind.
    await tester.tap(find.text('OK'));
    await warte(tester);
    await tester.tap(find.byWidgetPredicate((w) => w is Text &&
        [for (final s in ['de', 'en']) textFuer(s, 'n_meldungen.uhrFertig')].contains(w.data)));
    await warte(tester);
  }

  for (final (groesse, schrift, sprache) in [
    for (final g in const [Size(360, 640), Size(411, 891), Size(1280, 800)])
      for (final s in const [1.0, 1.5, 2.0])
        for (final l in const ['de', 'en']) (g, s, l),
  ]) {
    testWidgets('GEPLANT: es steht dabei, wann sie hinausgeht '
        '(${groesse.width.round()}, Schrift $schrift, $sprache)', (tester) async {
      stelleGroesse(tester, const Size(1280, 800));
      await bisZumPartner(tester, st, kern);
      await tester.runAsync(
          () => st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache)));
      await oeffnePartner(tester);
      stelleGroesse(tester, groesse, schrift: schrift);
      await warte(tester);
      expect(tester.takeException(), isNull);
      await plane(tester);
      expect(kern.verlauf, hasLength(1), reason: 'sie wurde nicht geplant');
      expect(find.textContaining(textFuer(sprache, 'n_zustellung.geplantAndroid')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 8));
      await warte(tester);
    });
  }

  testWidgets('AM RECHNER steht da, dass BitDM offen sein muss', (tester) async {
    st.verbindungImHintergrund = true;
    await bisZumPartner(tester, st, kern);
    await oeffnePartner(tester);
    await plane(tester);
    expect(find.textContaining(textFuer('en', 'n_zustellung.geplantRechner')), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
    await warte(tester);
  });

  testWidgets('NUR IN DER NAEHE weckt niemand: BitDM muss offen sein', (tester) async {
    // AppState meldet Android dann gar keine geplante Zeit (_plan). Hier stand
    // trotzdem "auch wenn BitDM zu ist".
    await bisZumPartner(tester, st, kern);
    await tester.runAsync(
        () => st.setzeEinstellungen(st.einstellungen.copyWith(nurNahbereich: true)));
    await oeffnePartner(tester);
    await plane(tester);
    expect(kern.verlauf, hasLength(1), reason: 'sie wurde nicht geplant');
    expect(find.textContaining(textFuer('en', 'n_zustellung.geplantRechner')), findsOneWidget);
    expect(find.textContaining(textFuer('en', 'n_zustellung.geplantAndroid')), findsNothing);
    await tester.pump(const Duration(seconds: 8));
    await warte(tester);
  });

  test('gesperrt geht nichts hinaus, und das steht da', () {
    expect(textFuer('de', 'n_zustellung.geplantGesperrt'),
        contains('erst nach dem Entsperren'));
    expect(textFuer('en', 'n_zustellung.geplantGesperrt'), contains('once you unlock'));
  });

  testWidgets('SICHERUNG: was nicht hineinkommt, steht vorher da', (tester) async {
    for (final sprache in ['en', 'de']) {
      expect(textFuer(sprache, 'n_zustellung.sicherungOhne'), isNotEmpty);
    }
    final ohne = find.text(textFuer('en', 'n_zustellung.sicherungOhne'));
    await bisZurListe(tester, st);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await oeffneGruppe(tester, 'sicherung');
    // Erst jetzt klein: im Testbau liegt unten der Entwicklerknopf.
    stelleGroesse(tester, const Size(360, 640), schrift: 1.5);
    await warte(tester);
    await tester.ensureVisible(ohne);
    await warte(tester);
    expect(ohne, findsOneWidget);
    await tester.tap(find.text(textFuer('en', 'backupCreate').toUpperCase()));
    await warte(tester);
    expect(find.descendant(of: find.byType(AlertDialog), matching: ohne), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
