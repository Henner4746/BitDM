// fernloeschung_sichtbar_test.dart — eine laufende Fernloeschung ist nicht zu
// uebersehen, und wer sie einrichtet, erfaehrt gleich, was sie nicht kann.
//
// DIE FEHLER, DIE DAS ABFAENGT (Nachttest vom 22.12.2026): der Balken stand nur
// ueber der Chatliste, die Frage nach den zwoelf Woertern legte sich darueber,
// "Speichern" mit zu wenigen Vertrauten tat scheinbar nichts, und ein
// entfernter Kontakt blieb bis zum Neustart in der Liste der Vertrauten.

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/n_dialoge_hilfe.dart';
import '../support/n_notfall_hilfe.dart';
import '../support/zeichen_finder.dart';

final _balken = find.byKey(const ValueKey('fern-banner'));

/// Zwei Vertraute, und beide haben gebeten: der Countdown laeuft.
Future<void> _loeseAus(WidgetTester tester, AppState st) async {
  final vertraute = st.aktiveKontakte
      .where((k) => !st.istNotizen(k.id))
      .map((k) => k.id)
      .take(2)
      .toList();
  expect(vertraute, hasLength(2));
  await tester.runAsync(() => st.setzeFernloeschung(
      Fernloeschung(an: true, schwelle: 2, vertraute: vertraute)));
  for (final v in vertraute) {
    (st.core as dynamic).simuliereLoeschanfrage(v);
  }
  await warte(tester);
  expect(st.fernloeschung.faellig, isNotNull);
}

/// Haelt den Countdown am Ende des Falls an.
Future<void> _raeume(WidgetTester tester, AppState st) async {
  await tester.runAsync(() => st.brichFernloeschungAb());
  await warte(tester, 2400);
}

Future<void> _zuDenEinstellungen(WidgetTester tester, String sprache) async {
  await tester.tap(find.text(textFuer(sprache, 'navSet').toUpperCase()).last);
  await warte(tester);
}

void main() {
  aufPlattform('DER BALKEN STEHT AUF JEDEM REITER, IM CHAT UND BEIM HINZUFUEGEN',
      (tester) async {
    final st = await starteApp(tester, groesse: const Size(411, 891));
    await _loeseAus(tester, st);
    expect(_balken, findsOneWidget, reason: 'Chatliste');

    await tester.tap(find.text('MY ID'));
    await warte(tester);
    expect(_balken.hitTestable(), findsOneWidget, reason: 'Meine ID');
    await _zuDenEinstellungen(tester, 'en');
    expect(_balken.hitTestable(), findsOneWidget, reason: 'Einstellungen');

    await tester.tap(find.text('CHATS'));
    await warte(tester);
    await tester.tap(find.bySemanticsLabel('Add contact').first);
    await warte(tester);
    expect(_balken.hitTestable(), findsOneWidget, reason: 'Kontakt hinzufuegen');
    await _raeume(tester, st);
    expect(_balken, findsNothing);
  }, plattform: TargetPlatform.android);

  aufPlattform('IM CHAT: DER BALKEN KOMMT DAZU, DER ANGEFANGENE TEXT BLEIBT', (tester) async {
    final st = await starteApp(tester, groesse: const Size(360, 640));
    await tester.tap(find.byKey(ValueKey('chat-${st.aktiveKontakte.first.id}')).first);
    await warte(tester);
    await tester.enterText(schreibzeile, 'halber Satz');
    final fokus = FocusManager.instance.primaryFocus;
    await _loeseAus(tester, st);
    expect(_balken.hitTestable(), findsOneWidget, reason: 'im Chat war nichts zu sehen');
    expect(find.text('halber Satz'), findsOneWidget);
    expect(FocusManager.instance.primaryFocus, fokus, reason: 'der Balken nahm den Fokus weg');
    await _raeume(tester, st);
  }, plattform: TargetPlatform.android);

  aufPlattform('AM PC STEHT ER EINMAL, UEBER BEIDEN SPALTEN', (tester) async {
    final st = await starteApp(tester);
    await _loeseAus(tester, st);
    expect(_balken, findsOneWidget);
    await _zuDenEinstellungen(tester, 'en');
    expect(_balken, findsOneWidget);
    await _raeume(tester, st);
  });

  aufPlattform('DIE FRAGE NACH DEN ZWOELF WOERTERN WARTET, BIS DIE FERNLOESCHUNG VORBEI IST',
      (tester) async {
    final st = await starteApp(tester, groesse: const Size(411, 891));
    await _loeseAus(tester, st);
    st.merkeWoerterGesichert(false);
    // Ein Kontakt, mit dem schon beide geschrieben haben.
    await tester.runAsync(() => st.unterhaltungOeffnen(
        st.aktiveKontakte.firstWhere((k) => k.id.endsWith('q2lx')).id));
    await warte(tester);
    expect(find.byKey(const ValueKey('woerter-erinnerung')), findsNothing,
        reason: 'die Frage lag ueber dem Balken');
    await _raeume(tester, st);
    expect(find.byKey(const ValueKey('woerter-erinnerung')), findsOneWidget,
        reason: 'danach soll sie kommen');
  }, plattform: TargetPlatform.android);

  aufPlattform('/wipe OHNE NETZ SAGT, DASS DIE BITTE NOCH WARTET', (tester) async {
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    Future<void> bitte() async {
      await tester.enterText(schreibzeile, '/wipe');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await warte(tester);
      await tester.tap(find.text(textFuer('en', 'wipeSend')));
      await warte(tester);
    }

    await bitte();
    expect(find.text(textFuer('en', 'wipeSent')), findsOneWidget);
    await warte(tester, 3000);
    await tester.runAsync(() => st.core.disconnect());
    await bitte();
    expect(find.text(textFuer('en', 'wipeSent')), findsNothing);
    expect(find.text(textFuer('en', 'n_gruppen.anfrageWartet')), findsOneWidget);
    await warte(tester, 8000);
  });

  aufPlattform('ENTFERNT HEISST SOFORT NICHT MEHR VERTRAUT, AUCH NACH DEM BLOCKIEREN',
      (tester) async {
    final st = await starteApp(tester);
    final drei = st.aktiveKontakte
        .where((k) => !st.istNotizen(k.id))
        .map((k) => k.id)
        .take(2)
        .toList();
    await tester.runAsync(() async {
      await st.setzeFernloeschung(Fernloeschung(an: true, schwelle: 2, vertraute: drei));
      await st.entferneKontakt(drei[0]);
    });
    expect(st.fernloeschung.vertraute, [drei[1]]);
    await _zuDenEinstellungen(tester, 'en');
    await oeffneGruppe(tester, 'notfall');
    final hinweis = find.textContaining('Too few trusted contacts');
    expect(hinweis, findsOneWidget);
    expect(textMit('of 1 contacts'), findsNothing, reason: '"An (2 von 1 Kontakten)"');
    await tester.runAsync(() => st.blockiere(drei[1]));
    expect(st.fernloeschung.vertraute, isEmpty);
    await warte(tester);
  });

  aufPlattform('EIN ENTFERNTER VERTRAUTER HAELT EINEN LAUFENDEN COUNTDOWN NICHT AUF',
      (tester) async {
    final st = await starteApp(tester);
    await _loeseAus(tester, st);
    final faellig = st.fernloeschung.faellig;
    await tester.runAsync(() => st.entferneKontakt(st.fernloeschung.vertraute.first));
    expect(st.fernloeschung.faellig, faellig);
    await _raeume(tester, st);
  });

  aufPlattform('KONTAKTE ANGEKREUZT, SCHALTER AUS: BEIM SPEICHERN STEHT DA, DASS SIE AUS BLEIBT',
      (tester) async {
    final st = await starteApp(tester);
    await _zuDenEinstellungen(tester, 'en');
    await oeffneGruppe(tester, 'notfall');
    final knopf = find.descendant(
        of: find
            .ancestor(of: find.text(textFuer('en', 'n_einst.fernloeschung')), matching: find.byType(Column))
            .at(1),
        matching: find.text(textFuer('en', 'wipeSetup').toUpperCase()));
    final dialog = find.byKey(const ValueKey('fern-einrichten'));
    final hinweis = find.text(textFuer('en', 'n_notfall.fernBleibtAus'));
    Future<void> oeffne() async {
      await tester.ensureVisible(knopf);
      await warte(tester);
      await tester.tap(knopf);
      await warte(tester);
      expect(dialog, findsOneWidget);
    }

    Future<void> tippe(Finder f) async {
      await tester.ensureVisible(f);
      await warte(tester);
      await tester.tap(f);
      await warte(tester);
    }

    await oeffne();
    final haken = find.descendant(of: dialog, matching: fernHaken);
    await tippe(haken.at(0));
    await tippe(haken.at(1));
    await tester.tap(find.text(textFuer('en', 'actSave')));
    await warte(tester);
    expect(dialog, findsNothing);
    expect(hinweis, findsOneWidget);
    expect(st.fernloeschung.an, isFalse, reason: 'am Verhalten aendert sich nichts');
    expect(st.fernloeschung.vertraute, hasLength(2));
    await warte(tester, 8000);

    // Mit dem Schalter steht der Satz nicht da.
    await oeffne();
    await tippe(find.descendant(of: dialog, matching: fernSchalter));
    await tester.tap(find.text(textFuer('en', 'actSave')));
    await warte(tester);
    expect(st.fernloeschung.an, isTrue);
    expect(hinweis, findsNothing);
    await warte(tester, 2400);
  });

  for (final (groesse, plattform) in [
    (const Size(360, 640), TargetPlatform.android),
    (const Size(411, 891), TargetPlatform.android),
    (const Size(1280, 800), TargetPlatform.windows),
  ]) {
    for (final sprache in ['en', 'de']) {
      for (final schrift in [1.0, 1.5, 2.0]) {
        final fall = '${groesse.width.toInt()}, $sprache, Schrift $schrift';
        aufPlattform('EINRICHTEN: GRENZE OBEN, FEHLER NEBEN SPEICHERN ($fall)', (tester) => ohneChatliste(() async {
          // Hinein in normaler Groesse: hier geht es um den Dialog, nicht um
          // den Weg dorthin.
          final st = await starteApp(tester,
              sprache: sprache,
              groesse: groesse.width < 700 ? const Size(411, 891) : groesse);
          await _zuDenEinstellungen(tester, sprache);
          await oeffneGruppe(tester, 'notfall');
          setzeGroesse(tester, groesse);
          await stelleSchrift(tester, schrift);
          expect(tester.takeException(), isNull, reason: 'die Einstellungen selbst');
          // "Einrichten" gibt es mehrmals: der Knopf in der Karte zu diesem
          // Titel (erst die Spalte des Kopfes, dann die der Karte).
          final knopf = find.descendant(
              of: find
                  .ancestor(
                      of: find.text(textFuer(sprache, 'n_einst.fernloeschung')),
                      matching: find.byType(Column))
                  .at(1),
              matching: find.text(textFuer(sprache, 'wipeSetup').toUpperCase()));
          final dialog = find.byKey(const ValueKey('fern-einrichten'));
          // Die neue Schriftgroesse kommt in der Seite manchmal erst nach dem
          // Rollen an; dann ist der Knopf wieder weg, und es geht von vorn los.
          for (var i = 0; i < 10 && dialog.evaluate().isEmpty; i++) {
            await tester.ensureVisible(knopf);
            await warte(tester, 1);
            await tester.tap(knopf, warnIfMissed: false);
            await warte(tester);
          }
          expect(dialog, findsOneWidget);
          // Die Grenze steht als Erstes da, ohne zu scrollen.
          expect(find.textContaining(textFuer(sprache, 'n_notfall.fernGrenze')).hitTestable(
              at: Alignment.topCenter), findsOneWidget);
          final schalter = find.descendant(of: dialog, matching: fernSchalter);
          await tester.ensureVisible(schalter);
          await warte(tester);
          await tester.tap(schalter);
          await tester.pump();
          await tester.tap(find.text(textFuer(sprache, 'actSave')));
          await warte(tester);
          expect(dialog, findsOneWidget);
          final fehler =
              find.text(textFuer(sprache, 'wipeTooFew').replaceFirst('{k}', '2'));
          expect(fehler.hitTestable(), findsOneWidget,
              reason: 'die Meldung war nur nach dem Scrollen zu sehen');
          expect(tester.takeException(), isNull);
          await tester.tap(fensterZu(textFuer(sprache, 'cancel')));
          await warte(tester);
          expect(st.fernloeschung.an, isFalse);
        }), plattform: plattform);
        if (groesse.width > 411) continue;
        aufPlattform('BALKEN IM CHAT MIT OFFENER TASTATUR ($fall)', (tester) async {
          final st = await starteApp(tester,
              groesse: const Size(411, 891), sprache: sprache);
          await tester.tap(find.byKey(ValueKey('chat-${st.aktiveKontakte.first.id}')).first);
          await warte(tester);
          setzeGroesse(tester, groesse);
          tester.view.viewInsets = const FakeViewPadding(bottom: 260);
          addTearDown(tester.view.resetViewInsets);
          await stelleSchrift(tester, schrift);
          expect(tester.takeException(), isNull, reason: 'der Chat schon ohne Balken');
          await _loeseAus(tester, st);
          expect(_balken, findsOneWidget);
          expect(tester.takeException(), isNull);
          await _raeume(tester, st);
        }, plattform: plattform);
      }
    }
  }
}
