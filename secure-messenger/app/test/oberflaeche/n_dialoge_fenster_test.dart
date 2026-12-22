// n_dialoge_fenster_test.dart — Fenster breiter und schmaler ziehen, und
// Meldungen am unteren Rand (Funde t13-12, t13-13 der Nacht 2026-12-22).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';

void main() {
  /// Der Bildlauf der offenen Unterhaltung: die Liste ueber der Schreibzeile.
  ScrollController chatLauf(WidgetTester tester) => tester
      .widgetList<ListView>(find.byType(ListView))
      .map((l) => l.controller)
      .whereType<ScrollController>()
      .first;

  bool feldHatFokus(WidgetTester tester) => tester
      .state<EditableTextState>(
          find.descendant(of: schreibzeile, matching: find.byType(EditableText)))
      .widget
      .focusNode
      .hasFocus;

  Future<void> volleUnterhaltung(WidgetTester tester, {Size groesse = const Size(1280, 800)}) async {
    final st = await starteApp(tester, groesse: groesse);
    await oeffneDemoChat(tester);
    int fremde() => st.verlaufVon(st.offeneUnterhaltung!).where((m) => !m.isMine).length;
    final vorher = fremde();
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(() => st.senden(st.offeneUnterhaltung!, 'Zeile $i mit etwas mehr Text darin'));
    }
    // Der Entwurfskern antwortet auf jede Zeile nach 1,1 s ECHTER Zeit. Kamen
    // die vierzig Antworten erst mitten im Test, war die Liste ploetzlich
    // doppelt so lang.
    for (var i = 0; i < 200 && fremde() < vorher + 40; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    }
    expect(fremde(), vorher + 40);
    await warte(tester, 800);
  }

  aufPlattform('UEBER 900 PIXEL UND ZURUECK: BILDLAUF UND FOKUS BLEIBEN', (tester) async {
    await volleUnterhaltung(tester);
    await tester.enterText(schreibzeile, 'halber Satz');
    await warte(tester);
    // Mitten in der Unterhaltung, nicht am Ende.
    final lauf = chatLauf(tester);
    lauf.jumpTo(600);
    await warte(tester);
    expect(feldHatFokus(tester), isTrue);

    for (final breite in [860.0, 1280.0, 440.0, 1000.0]) {
      setzeGroesse(tester, Size(breite, 800));
      await warte(tester);
      expect(chatLauf(tester).offset, closeTo(600, 1),
          reason: 'bei $breite px steht die Unterhaltung woanders');
      expect(tester.widget<TextField>(schreibzeile).controller!.text, 'halber Satz');
      expect(feldHatFokus(tester), isTrue, reason: 'bei $breite px ist der Eingabefokus weg');
    }
  });

  aufPlattform('WER UNTEN STAND, STEHT DANACH WIEDER UNTEN', (tester) async {
    await volleUnterhaltung(tester);
    double rest() {
      final lage = chatLauf(tester).position;
      return lage.maxScrollExtent - lage.pixels;
    }

    // Mehrmals: die Laenge der Liste ist erst am Ende bekannt.
    for (var i = 0; i < 6 && rest() > 1; i++) {
      final lauf = chatLauf(tester);
      lauf.jumpTo(lauf.position.maxScrollExtent);
      await tester.pump();
    }
    expect(rest(), lessThan(1));
    for (final breite in [600.0, 1280.0]) {
      setzeGroesse(tester, Size(breite, 800));
      await warte(tester);
      expect(rest(), lessThan(2), reason: 'bei $breite px nicht mehr unten');
    }
  });

  /// Zeigt eine Meldung und liefert ihre sichtbare Flaeche.
  Future<Rect> meldung(WidgetTester tester, String text) async {
    ScaffoldMessenger.of(tester.element(find.byType(Navigator).first))
        .showSnackBar(SnackBar(content: Text(text)));
    await warte(tester, 800);
    return tester.getRect(find
        .ancestor(of: find.text(text), matching: find.byType(Material))
        .first);
  }

  for (final (groesse, plattform) in [
    (const Size(360, 640), TargetPlatform.android),
    (const Size(411, 891), TargetPlatform.android),
    (const Size(700, 800), TargetPlatform.windows),
    (const Size(1280, 800), TargetPlatform.windows),
  ]) {
    for (final schrift in ['normal', 'sehrgross']) {
      aufPlattform(
          'EINE MELDUNG LAESST DIE REITER FREI ${groesse.width.toInt()} $schrift',
          plattform: plattform, (tester) async {
        final st = await starteApp(tester, groesse: groesse, schrift: schrift);
        final reiter = find.text('MY ID').last;
        final kasten = await meldung(tester, 'Gespeichert unter Dokumente');
        expect(kasten.overlaps(tester.getRect(reiter)), isFalse,
            reason: 'die Meldung liegt auf dem Reiter');
        expect(kasten.width, lessThanOrEqualTo(560));
        await tester.tap(reiter);
        await warte(tester);
        expect(textMit('SETTINGS').evaluate().isNotEmpty, isTrue);
        expect(st.bereit, isTrue);
        expect(find.text('MY ID'), findsNWidgets(2),
            reason: 'der Tipp auf den Reiter kam nicht an: die Seite heisst auch so');
      });
    }

    aufPlattform('EINE MELDUNG LAESST DIE SCHREIBZEILE FREI ${groesse.width.toInt()}',
        plattform: plattform, (tester) async {
      await starteApp(tester, groesse: groesse);
      await oeffneDemoChat(tester);
      final kasten = await meldung(tester, 'Weitergeleitet');
      final senden = tester.getRect(find.byKey(const ValueKey('senden-knopf')));
      expect(kasten.overlaps(senden), isFalse);
      expect(kasten.overlaps(tester.getRect(schreibzeile)), isFalse);
    });
  }
}
