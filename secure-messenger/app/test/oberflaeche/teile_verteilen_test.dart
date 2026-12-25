// teile_verteilen_test.dart — die zwoelf Woerter in Teilen: wer hat welchen,
// reicht das, und was fehlt beim Zurueckholen.
//
// DIE FEHLER, DIE DAS ABFAENGT (Nachttest vom 22.12.2026): ein Tipp auf einen
// Namen schickte den Teil sofort los, danach stand nirgends, an wen. Wer nach
// einem von drei Teilen aufhoerte, erfuhr nicht, dass das nichts nuetzt. Und
// beim Wiederherstellen stand der Rohtext einer Ausnahme und "32 / 12".

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/teilgeheimnis.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/home.dart' show teileImText;
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/n_dialoge_hilfe.dart';
import '../support/n_notfall_hilfe.dart';

/// Oeffnet das Blatt mit 2 von 3 Teilen.
Future<AppState> _oeffneBlatt(WidgetTester tester, {String sprache = 'en'}) async {
  final st = await starteApp(tester, sprache: sprache, groesse: const Size(411, 891));
  await tester.tap(find.text(textFuer(sprache, 'navSet').toUpperCase()).last);
  await warte(tester);
  await oeffneGruppe(tester, 'konto');
  final knopf = find.text(textFuer(sprache, 'trustCreate').toUpperCase());
  await tester.ensureVisible(knopf);
  await warte(tester, 1);
  await tester.tap(knopf);
  await warte(tester);
  await tester.tap(find.text('2 / 3'));
  await tester.pump();
  await tester.tap(find.text(textFuer(sprache, 'actCreate')));
  await warte(tester, 800);
  expect(find.byKey(const ValueKey('teil-0')), findsOneWidget);
  return st;
}

Finder _imTeil(int i, String text) =>
    find.descendant(of: find.byKey(ValueKey('teil-$i')), matching: textMit(text));

Future<void> _waehle(WidgetTester tester, int teil, String ende, {String sprache = 'en'}) async {
  final knopf = _imTeil(teil, textFuer(sprache, 'trustSend'));
  await tester.ensureVisible(knopf);
  await warte(tester, 1);
  await tester.tap(knopf);
  await warte(tester);
  await tester.tap(find
      .descendant(of: find.byType(SimpleDialog), matching: textMit(ende))
      .first);
  await warte(tester);
}

void main() {
  aufPlattform('ERST NACH DER NACHFRAGE GEHT EIN TEIL HINAUS, DANACH STEHT DER NAME DA',
      (tester) async {
    final st = await _oeffneBlatt(tester);
    final zwei = demoId(st, demoZwei);
    final vorher = st.verlaufVon(zwei).length;
    expect(find.textContaining('0 of 3 parts handed out'), findsOneWidget);

    await _waehle(tester, 0, demoZwei);
    expect(find.byKey(const ValueKey('teil-frage')), findsOneWidget);
    expect(find.textContaining(RegExp('Send part 1 to .*$demoZwei')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await warte(tester);
    expect(st.verlaufVon(zwei).length, vorher, reason: 'abgebrochen und trotzdem gesendet');
    expect(find.textContaining('0 of 3 parts handed out'), findsOneWidget);

    await _waehle(tester, 0, demoZwei);
    await tester.tap(find.text('Send'));
    await warte(tester);
    expect(st.verlaufVon(zwei).length, greaterThan(vorher));
    expect(_imTeil(0, 'Sent to'), findsOneWidget);
    expect(find.textContaining('1 of 3 parts handed out'), findsOneWidget);

    // Dieselbe Person bekommt den zweiten: sie haette damit alles.
    await _waehle(tester, 1, demoZwei);
    expect(find.textContaining('already has part 1'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await warte(tester);

    // Zu frueh geschlossen: einmal sagen, was das heisst, und zurueck koennen.
    await tester.tapAt(const Offset(200, 10));
    await warte(tester, 800);
    expect(find.byKey(const ValueKey('teile-zu-wenige')), findsOneWidget);
    expect(find.textContaining('1 of at least 2'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await warte(tester, 800);
    expect(_imTeil(0, 'Sent to'), findsOneWidget, reason: 'es muessen dieselben Teile sein');

    await _waehle(tester, 1, demoEins);
    await tester.tap(find.text('Send'));
    await warte(tester);
    expect(find.textContaining('2 of 3 parts handed out'), findsOneWidget);
    await tester.tapAt(const Offset(200, 10));
    await warte(tester, 800);
    expect(find.byKey(const ValueKey('teile-zu-wenige')), findsNothing);
    expect(find.byKey(const ValueKey('teil-0')), findsNothing);
    await tester.pump(const Duration(seconds: 6));
  }, plattform: TargetPlatform.android);

  aufPlattform('EIN TEIL AN ZWEI LEUTE: beide stehen da, und beide zaehlen bei der Warnung',
      (tester) async {
    final st = await _oeffneBlatt(tester);
    for (final wer in [demoZwei, demoEins]) {
      await _waehle(tester, 0, wer);
      await tester.tap(find.text('Send'));
      await warte(tester);
    }
    expect(_imTeil(0, 'Sent to'), findsNWidgets(2), reason: 'der erste war aus dem Blick');
    expect(_imTeil(0, demoZwei), findsOneWidget);
    expect(_imTeil(0, demoEins), findsOneWidget);
    // Zwei Leute, aber nur EIN Teil ist vergeben.
    expect(find.textContaining('1 of 3 parts handed out'), findsOneWidget);
    for (final wer in [demoZwei, demoEins]) {
      await _waehle(tester, 1, wer);
      expect(find.textContaining('already has part 1'), findsOneWidget, reason: wer);
      await tester.tap(find.text('Cancel'));
      await warte(tester);
    }
    // Derselbe Teil noch einmal an dieselbe Person: sie steht nur einmal da.
    await _waehle(tester, 0, demoZwei);
    expect(find.textContaining('already has part'), findsNothing);
    await tester.tap(find.text('Send'));
    await warte(tester);
    expect(_imTeil(0, 'Sent to'), findsNWidgets(2));
    expect(st.hatIdentitaet, isTrue);
    await tester.pump(const Duration(seconds: 6));
  }, plattform: TargetPlatform.android);

  aufPlattform('OHNE NETZ STEHT NICHT "GESENDET" DA, und die Meldung liegt ueber dem Blatt',
      (tester) async {
    final griff = tester.ensureSemantics();
    final st = await _oeffneBlatt(tester);
    await tester.runAsync(() => st.core.disconnect());
    await warte(tester);
    await _waehle(tester, 0, demoZwei);
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_imTeil(0, 'Sent to'), findsNothing, reason: 'der Teil liegt noch hier');
    expect(_imTeil(0, 'as soon as there is a connection'), findsOneWidget);
    expect(find.semantics.byLabel(textFuer('en', 'n_notfall.teilWartetSatz')), findsOne,
        reason: 'die Meldung lag hinter dem Blatt');
    // Er geht hinaus: das Blatt sagt es, ohne dass jemand etwas tut.
    await warte(tester, 1600);
    expect(_imTeil(0, 'Sent to'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    griff.dispose();
  }, plattform: TargetPlatform.android);

  aufPlattform('EIN BLATT UEBER DEN GANZEN SCHIRM HAELT ABSTAND ZUR STATUSLEISTE und laesst '
      'sich herunterziehen', (tester) async {
    final st = await starteApp(tester, groesse: const Size(402, 874));
    // iPhone mit Dynamic Island: oben nimmt iOS die Beruehrungen fuer sich.
    tester.view
      ..padding = const FakeViewPadding(top: 62, bottom: 34)
      ..viewPadding = const FakeViewPadding(top: 62, bottom: 34);
    await warte(tester);
    await tester.tap(find.text(textFuer('en', 'navSet').toUpperCase()).last);
    await warte(tester);
    await oeffneGruppe(tester, 'konto');
    final knopf = find.text(textFuer('en', 'trustCreate').toUpperCase());
    await tester.ensureVisible(knopf);
    await warte(tester, 1);
    await tester.tap(knopf);
    await warte(tester);
    await tester.tap(find.text('4 / 7'));
    await tester.pump();
    await tester.tap(find.text(textFuer('en', 'actCreate')));
    await warte(tester, 800);
    expect(find.byKey(const ValueKey('teil-0')), findsOneWidget);
    final blatt = tester.getRect(find.byType(BottomSheet));
    expect(blatt.height, greaterThan(700), reason: 'Voraussetzung: es fuellt den Schirm');
    expect(blatt.top, greaterThanOrEqualTo(62), reason: 'der Griff lag in der Statusleiste');
    await tester.dragFrom(Offset(201, blatt.top + 10), const Offset(0, 600));
    await warte(tester, 800);
    expect(find.byKey(const ValueKey('teil-0')), findsNothing);
    expect(st.hatIdentitaet, isTrue);
  }, plattform: TargetPlatform.iOS);

  aufPlattform('BLATT ZU, WAEHREND EIN TEIL NOCH KOPIERT WIRD: KEIN FEHLER',
      (tester) async {
    // Die Ablage antwortet erst, wenn das Blatt laengst zu ist.
    const kanal = MethodChannel('bitdm/ablage');
    final fertig = Completer<bool>();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    await _oeffneBlatt(tester);
    m.setMockMethodCallHandler(
        kanal, (c) async => c.method == 'kopiere' ? fertig.future : null);
    addTearDown(() => m.setMockMethodCallHandler(kanal, null));
    final knopf = _imTeil(0, textFuer('en', 'copy')).first;
    await tester.ensureVisible(knopf);
    await warte(tester, 1);
    await tester.tap(knopf);
    await warte(tester);
    await tester.tapAt(const Offset(200, 10));
    await warte(tester, 800);
    expect(find.byKey(const ValueKey('teil-0')), findsNothing);
    fertig.complete(true);
    await warte(tester);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 6));
  }, plattform: TargetPlatform.android);

  for (final sprache in ['en', 'de']) {
    for (final schrift in [1.0, 1.5, 2.0]) {
      aufPlattform('BLATT UND FRAGE PASSEN AUF 360x640 ($sprache, Schrift $schrift)',
          (tester) async {
        final st = await _oeffneBlatt(tester, sprache: sprache);
        setzeGroesse(tester, const Size(360, 640));
        await stelleSchrift(tester, schrift);
        await _waehle(tester, 0, demoZwei, sprache: sprache);
        expect(find.byKey(const ValueKey('teil-frage')), findsOneWidget);
        await tester.tap(find.text(textFuer(sprache, 'n_notfall.teilSenden')));
        await warte(tester);
        expect(tester.takeException(), isNull);
        await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen));
        Navigator.of(tester.element(find.byKey(const ValueKey('teil-0')))).pop();
        await warte(tester, 800);
        expect(find.byKey(const ValueKey('teile-zu-wenige')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(textFuer(sprache, 'n_notfall.teileSchliessen')));
        await warte(tester);
        await tester.pump(const Duration(seconds: 6));
      }, plattform: TargetPlatform.android);
    }
  }

  // Oeffentliche Testwoerter, keine Identitaet.
  final woerter = [...List.filled(11, 'abandon'), 'about'];

  test('GANZE NACHRICHTEN EINGEFUEGT: die Teile darin werden gefunden', () {
    final teile = teileWoerter(woerter, schwelle: 2, anzahl: 3);
    final satz = textFuer('de', 'trustMsg');
    final text = '$satz\n\n${teile[0].alsText()}\n$satz\n\n${teile[2].alsText()}';
    final e = teileImText(text);
    expect(e.kaputt, 0);
    expect([for (final x in e.gut) x.x], [1, 3]);
    expect(woerterAusTeilen(e.gut), woerter);
    // Derselbe Teil zweimal ist einer.
    expect(teileImText('${teile[0].alsText()} ${teile[0].alsText()}').gut, hasLength(1));
    // Mit Leerzeichen abgetippt geht weiter, was vorher ging.
    expect(teileImText(teile[1].alsText().replaceAll('-', ' ').replaceFirst(' ', '-')).gut,
        hasLength(1));
  });

  aufPlattform('BEIM WIEDERHERSTELLEN STEHT DA, WAS FEHLT', (tester) async {
    setzeGroesse(tester, const Size(411, 1400));
    addTearDown(tester.view.reset);
    final st = AppState(FakeMessengerCore())..funk = NahfunkAttrappe();
    addTearDown(st.dispose);
    await tester.runAsync(() => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await tester.tap(textMit(textFuer('en', 'restoreLink')).first);
    await warte(tester);
    final teile = teileWoerter(woerter, schwelle: 3, anzahl: 5);
    final andere = teileWoerter(woerter, schwelle: 3, anzahl: 5);
    Future<void> versuche(String text) async {
      await tester.enterText(find.byType(TextField).first, text);
      await tester.pump();
      await tester.tap(find.text(textFuer('en', 'restoreDo').toUpperCase()));
      await warte(tester);
    }

    await versuche('${teile[0].alsText()}\n${teile[2].alsText()}');
    expect(find.text('2 / 3 parts'), findsOneWidget, reason: 'da stand "32 / 12"');
    expect(find.text('Recognized: part 1, 3. Still needed: 1.'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);

    final t1 = teile[1].alsText();
    await versuche('${teile[0].alsText()}\n${t1.substring(0, t1.length - 6)}');
    expect(find.textContaining('incomplete or has a typo'), findsOneWidget);

    await versuche('${teile[0].alsText()} ${teile[1].alsText()} ${andere[2].alsText()}');
    expect(find.textContaining('do not belong together'), findsOneWidget);
    expect(st.hatIdentitaet, isFalse);
  }, plattform: TargetPlatform.android);
}
