// n_dialoge_kuerzel_test.dart — Tastenkuerzel am Rechner und die Markierung
// des offenen Chats (Fund t14-18 der Nacht 2026-12-22).

import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';

void main() {
  Future<void> mit(WidgetTester tester, LogicalKeyboardKey halten,
      LogicalKeyboardKey taste) async {
    await tester.sendKeyDownEvent(halten);
    await tester.sendKeyEvent(taste);
    await tester.sendKeyUpEvent(halten);
    await warte(tester);
  }

  const strg = LogicalKeyboardKey.controlLeft;
  const alt = LogicalKeyboardKey.altLeft;

  final suche = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Search messages');

  bool sucheHatFokus(WidgetTester tester) =>
      tester.widget<TextField>(suche).focusNode!.hasFocus;

  aufPlattform('STRG+F SPRINGT IN DIE SUCHE, AUCH AUS DER SCHREIBZEILE', (tester) async {
    await starteApp(tester);
    await oeffneDemoChat(tester);
    await tester.enterText(schreibzeile, 'halb');
    await warte(tester);
    await mit(tester, strg, LogicalKeyboardKey.keyF);
    expect(sucheHatFokus(tester), isTrue);
    // Der Chat rechts bleibt offen, der halbe Satz auch.
    expect(tester.widget<TextField>(schreibzeile).controller!.text, 'halb');
  });

  aufPlattform('STRG+F AM SCHMALEN FENSTER GEHT ERST ZUR LISTE', (tester) async {
    await starteApp(tester, groesse: const Size(600, 800));
    await oeffneDemoChat(tester);
    expect(suche, findsNothing);
    await mit(tester, strg, LogicalKeyboardKey.keyF);
    expect(suche, findsOneWidget);
    expect(sucheHatFokus(tester), isTrue);
  });

  for (final halten in [strg, alt]) {
    aufPlattform('${halten.keyLabel}+N OEFFNET "KONTAKT HINZUFUEGEN"', (tester) async {
      await starteApp(tester);
      await mit(tester, halten, LogicalKeyboardKey.keyN);
      expect(textMit('ADD CONTACT'), findsOneWidget);
      // Noch einmal: was schon im Feld steht, bleibt.
      final feld = find.byType(TextField).last;
      await tester.enterText(feld, 'BITD');
      await warte(tester);
      await mit(tester, halten, LogicalKeyboardKey.keyN);
      expect(tester.widget<TextField>(feld).controller!.text, 'BITD');
    });
  }

  aufPlattform('ALT+PFEIL WECHSELT DEN CHAT UND DIE MARKE LINKS GEHT MIT', (tester) async {
    final st = await starteApp(tester);

    /// Die Zeile, die links als offen markiert ist.
    Finder markiert() => find.byWidgetPredicate((w) =>
        w is Container &&
        w.foregroundDecoration is BoxDecoration &&
        (w.foregroundDecoration! as BoxDecoration).border is Border);
    expect(markiert(), findsNothing, reason: 'noch ist kein Chat offen');

    await mit(tester, alt, LogicalKeyboardKey.arrowDown);
    final erster = st.offeneUnterhaltung;
    expect(erster, isNotNull);
    expect(markiert(), findsOneWidget);
    final obenY = tester.getTopLeft(markiert()).dy;

    // Mitten im Schreiben: das Feld darf die Tasten nicht verschlucken.
    await tester.enterText(schreibzeile, 'halber Satz');
    await warte(tester);
    await mit(tester, alt, LogicalKeyboardKey.arrowDown);
    final zweiter = st.offeneUnterhaltung;
    expect(zweiter, isNot(erster));
    expect(markiert(), findsOneWidget);
    expect(tester.getTopLeft(markiert()).dy, greaterThan(obenY),
        reason: 'der naechste Chat steht darunter');

    await mit(tester, alt, LogicalKeyboardKey.arrowUp);
    expect(st.offeneUnterhaltung, erster);
    // Am Anfang der Liste bleibt es stehen.
    await mit(tester, alt, LogicalKeyboardKey.arrowUp);
    expect(st.offeneUnterhaltung, erster);
  });

  aufPlattform('DIE MARKIERUNG STEHT NUR NEBEN DER LISTE UND WIRD ANGESAGT', (tester) async {
    final griff = tester.ensureSemantics();
    await starteApp(tester);
    final zeile = find.bySemanticsLabel(RegExp(demoEins));
    expect(tester.getSemantics(zeile.first).flagsCollection.isSelected, isNot(Tristate.isTrue));
    await oeffneDemoChat(tester);
    expect(tester.getSemantics(zeile.first).flagsCollection.isSelected, Tristate.isTrue);
    griff.dispose();
  });

  aufPlattform('AltGr UND ANDERE KOMBINATIONEN TUN NICHTS', (tester) async {
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    final offen = st.offeneUnterhaltung;
    // AltGr kommt am PC als Strg + Alt an.
    await tester.sendKeyDownEvent(strg);
    await mit(tester, alt, LogicalKeyboardKey.keyN);
    await mit(tester, alt, LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(strg);
    // Ohne Halten ist F ein Buchstabe.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await warte(tester);
    expect(textMit('ADD CONTACT'), findsNothing);
    expect(st.offeneUnterhaltung, offen);
    expect(sucheHatFokus(tester), isFalse);
  });

  aufPlattform('UEBER EINEM DIALOG GELTEN SIE NICHT', (tester) async {
    await starteApp(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.f1);
    await warte(tester);
    expect(find.byKey(const ValueKey('kuerzel-uebersicht')), findsOneWidget);
    // Die Uebersicht nennt sie.
    expect(find.text('Ctrl + F'), findsOneWidget);
    expect(find.text('Ctrl + N'), findsOneWidget);
    expect(find.text('Alt + arrow key'), findsOneWidget);
    await mit(tester, strg, LogicalKeyboardKey.keyN);
    expect(find.byKey(const ValueKey('kuerzel-uebersicht')), findsOneWidget);
    expect(textMit('ADD CONTACT'), findsNothing);
  });

  aufPlattform('AM TELEFON GIBT ES SIE NICHT', (tester) async {
    await starteApp(tester, groesse: const Size(411, 891));
    await mit(tester, strg, LogicalKeyboardKey.keyN);
    expect(textMit('ADD CONTACT'), findsNothing);
  }, plattform: TargetPlatform.android);
}
