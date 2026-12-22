// n_dialoge_escape_test.dart — Escape schliesst immer die oberste Ebene, und
// davon nur eine (Funde t13-10, t13-27, t14-8, t14-9 der Nacht 2026-12-22).

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';

void main() {
  Future<void> escape(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await warte(tester);
  }

  Future<void> rechtsklick(WidgetTester tester, Finder ziel) async {
    await tester.tap(ziel, buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await warte(tester);
  }

  final nachricht = textMit('Did you get the file?').last;

  aufPlattform('ESCAPE SCHLIESST DAS MENUE UND LAESST DEN CHAT OFFEN', (tester) async {
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    // Der Fokus steht im Eingabefeld, wie beim Schreiben. Genau dann ging
    // Escape am offenen Menue vorbei an den Chat dahinter.
    await tester.tap(schreibzeile);
    await warte(tester);
    await rechtsklick(tester, nachricht);
    expect(find.text('Reply'), findsOneWidget, reason: 'das Menue ist nicht aufgegangen');

    await escape(tester);
    expect(find.text('Reply'), findsNothing, reason: 'Escape hat das Menue nicht geschlossen');
    expect(st.offeneUnterhaltung, isNotNull, reason: 'Escape hat den Chat dahinter geschlossen');

    await escape(tester);
    expect(st.offeneUnterhaltung, isNull, reason: 'ohne Menue schliesst Escape den Chat');
  });

  aufPlattform('OHNE FOKUS IM BLATT GEHT ESCAPE TROTZDEM ANS BLATT', (tester) async {
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    await rechtsklick(tester, nachricht);
    // Im Browser blieb der Fokus im Feld hinter dem Blatt. Hier von Hand.
    final feld = tester.state<EditableTextState>(
        find.descendant(of: schreibzeile, matching: find.byType(EditableText)));
    feld.widget.focusNode.requestFocus();
    await tester.pump();
    await escape(tester);
    expect(find.text('Reply'), findsNothing);
    expect(st.offeneUnterhaltung, isNotNull);
  });

  aufPlattform('GEHALTENES ESCAPE SCHLIESST NUR EINE EBENE', (tester) async {
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    await rechtsklick(tester, nachricht);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
    await warte(tester);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
    await warte(tester);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    expect(find.text('Reply'), findsNothing);
    expect(st.offeneUnterhaltung, isNotNull);
  });

  aufPlattform('ESCAPE BRICHT ERST DIE ANTWORT AB, DANN DEN CHAT', (tester) async {
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    await rechtsklick(tester, nachricht);
    await tester.tap(find.text('Reply'));
    await warte(tester);
    await tester.enterText(schreibzeile, 'halber Satz');
    expect(textMit('Reply to'), findsOneWidget);

    await escape(tester);
    expect(textMit('Reply to'), findsNothing);
    expect(st.offeneUnterhaltung, isNotNull, reason: 'der Chat war mit weg');
    expect(tester.widget<TextField>(schreibzeile).controller!.text, 'halber Satz',
        reason: 'der angefangene Text gehoert nicht zur Antwortleiste');

    await escape(tester);
    expect(st.offeneUnterhaltung, isNull);
  });

  aufPlattform('ESCAPE BRICHT ERST DAS BEARBEITEN AB', (tester) async {
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    await rechtsklick(tester, textMit('Yes, everything arrived.').last);
    await tester.tap(find.text('Edit'));
    await warte(tester);
    expect(tester.widget<TextField>(schreibzeile).controller!.text, 'Yes, everything arrived.');

    await escape(tester);
    expect(st.offeneUnterhaltung, isNotNull);
    expect(tester.widget<TextField>(schreibzeile).controller!.text, isEmpty,
        reason: 'der Text der Bearbeitung waere sonst eine neue Nachricht');
  });

  aufPlattform('ESCAPE SCHLIESST EINE GANZE SEITE (Wallet, Bild)', (tester) async {
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    // Dieselbe Bauart wie Wallet und Vollbild: eine eigene Seite im Navigator,
    // ohne Danebentippen und ohne eigenes Escape.
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const Scaffold(key: ValueKey('ganze-seite'), body: Text('Seite'))));
    await warte(tester);
    expect(find.byKey(const ValueKey('ganze-seite')), findsOneWidget);
    await escape(tester);
    expect(find.byKey(const ValueKey('ganze-seite')), findsNothing,
        reason: 'aus der Seite kam man nur mit der Maus');
    expect(st.offeneUnterhaltung, isNotNull);
  });

  aufPlattform('EIN DIALOG, DER EINE ANTWORT WILL, BLEIBT', (tester) async {
    await starteApp(tester);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(DialogRoute<void>(
        context: nav.context,
        barrierDismissible: false,
        builder: (_) => const AlertDialog(title: Text('Antworte'))));
    await warte(tester);
    await escape(tester);
    expect(find.text('Antworte'), findsOneWidget);
  });
}
