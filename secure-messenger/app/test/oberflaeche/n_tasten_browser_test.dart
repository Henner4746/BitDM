// n_tasten_browser_test.dart — die Eingabetaste im Browser laesst das Feld in
// Ruhe (r8-linux der Nacht 2026-12-22, Fund 2).
//
// Mit eingeschalteter Vorlesehilfe ging nur die erste Nachricht hinaus: nach
// jeder Eingabetaste baute Flutter die Verbindung zum Feld neu auf, und der
// Browser verlor dabei die Schreibmarke (Begruendung in eingabetaste.dart).
// Die Vorlesehilfe selbst gibt es im Widget-Test nicht; gemessen wird, was sie
// ausloest: eine neue Verbindung nach dem Senden.

import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/oberflaeche/eingabetaste.dart';
import 'package:bitdm/oberflaeche/geheim_feld.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';

void main() {
  tearDown(() => imBrowserFuerTests = null);

  /// Wie oft das Feld sich bei der Eingabe des Systems angemeldet hat.
  int verbindungen(WidgetTester tester) => tester.testTextInput.log
      .where((c) => c.method == 'TextInput.setClient')
      .length;

  /// Drueckt die Eingabetaste so, wie die Engine es tut: sie meldet genau die
  /// Handlung zurueck, die das Feld angegeben hat.
  Future<void> eingabetaste(WidgetTester tester) async {
    final letzte = tester.testTextInput.log
        .lastWhere((c) => c.method == 'TextInput.setClient');
    final name = ((letzte.arguments as List)[1] as Map)['inputAction'] as String;
    await tester.testTextInput.receiveAction(
        TextInputAction.values.firstWhere((a) => a.toString() == name));
    await warte(tester);
  }

  aufPlattform('ZEHN NACHRICHTEN HINTEREINANDER, DAS FELD BLEIBT DASSELBE',
      (tester) async {
    imBrowserFuerTests = true;
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    await tester.showKeyboard(schreibzeile);
    await warte(tester);
    final anfang = verbindungen(tester);
    for (var i = 1; i <= 10; i++) {
      tester.testTextInput.enterText('Nummer $i');
      await tester.pump();
      await eingabetaste(tester);
      expect(tester.widget<TextField>(schreibzeile).controller!.text, isEmpty,
          reason: 'Nummer $i steht noch im Feld');
      expect(tester.widget<TextField>(schreibzeile).focusNode!.hasFocus, isTrue);
    }
    final texte = [for (final m in st.verlaufVon(st.offeneUnterhaltung!)) m.text];
    for (var i = 1; i <= 10; i++) {
      expect(texte, contains('Nummer $i'));
    }
    expect(verbindungen(tester), anfang,
        reason: 'nach dem Senden wurde das Feld ab- und wieder angemeldet; mit '
            'Vorlesehilfe verliert der Browser dabei die Schreibmarke');
    // Die Wecker des Entwurfskerns (Haken, Antwort) ablaufen lassen.
    await warte(tester, 2400);
  }, plattform: TargetPlatform.linux);

  // Funktionstest vom 25.12.2026, B-009: aus "text" macht der Browser ein <input>,
  // und das kennt keine Umbrueche. Im echten Browser prueft das
  // tools/web_zwei_browser.py.
  aufPlattform('MEHRERE ZEILEN: im Browser ein mehrzeiliges Feld, sonst nicht',
      (tester) async {
    for (final browser in [true, false]) {
      imBrowserFuerTests = browser;
      expect(mehrzeilig(amRechner: true),
          browser ? TextInputType.multiline : TextInputType.text);
      expect(mehrzeilig(amRechner: false), TextInputType.multiline);
    }
    imBrowserFuerTests = true;
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    await tester.showKeyboard(schreibzeile);
    await warte(tester);
    final an = tester.testTextInput.log
        .lastWhere((c) => c.method == 'TextInput.setClient')
        .arguments as List;
    expect(((an[1] as Map)['inputType'] as Map)['name'], 'TextInputType.multiline');
    tester.testTextInput.enterText('Oben');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(tester.widget<TextField>(schreibzeile).controller!.text, 'Oben\n');
    tester.testTextInput.enterText('Oben\nUnten');
    await eingabetaste(tester);
    expect(st.verlaufVon(st.offeneUnterhaltung!).where((m) => m.isMine).last.text,
        'Oben\nUnten');
    await warte(tester, 2400);
  }, plattform: TargetPlatform.linux);

  // Ohne eigenen Knoten ging das Feld im schmalen Browser in dem der ganzen
  // Seite auf und lag fuer die Vorlesehilfe ueber dem ganzen Chat.
  aufPlattform('DAS SCHREIBFELD IST FUER DIE VORLESEHILFE NUR SO GROSS WIE ES IST',
      (tester) async {
    imBrowserFuerTests = true;
    await starteApp(tester, groesse: const Size(390, 844));
    await oeffneDemoChat(tester);
    final felder = [
      for (final k in find.semantics
          .byPredicate((k) => k.flagsCollection.isTextField)
          .evaluate())
        k.rect.size
    ];
    expect(felder, hasLength(1));
    expect(felder.single.height, lessThan(120));
  }, plattform: TargetPlatform.linux);

  aufPlattform('IM PROGRAMM BLEIBT ES BEI "SENDEN"', (tester) async {
    await starteApp(tester);
    await oeffneDemoChat(tester);
    expect(tester.widget<TextField>(schreibzeile).textInputAction,
        TextInputAction.send);
  }, plattform: TargetPlatform.linux);

  aufPlattform('EIN FALSCHES PASSWORT LAESST SICH GLEICH NOCH EINMAL TIPPEN',
      (tester) async {
    imBrowserFuerTests = true;
    final feld = TextEditingController();
    addTearDown(feld.dispose);
    var versuche = 0;
    await tester.pumpWidget(MaterialApp(
        home: Material(child: GeheimFeld(
            controller: feld,
            autofokus: true,
            hinweis: 'Passwort',
            schrift: const TextStyle(fontSize: 13),
            hinweisSchrift: const TextStyle(fontSize: 13),
            augeFarbe: const Color(0xFF888888),
            zeigenText: 'zeigen',
            verbergenText: 'verbergen',
            rahmenlos: true,
            beiFertig: () => versuche++))));
    await tester.pump();
    final anfang = verbindungen(tester);
    for (var i = 1; i <= 3; i++) {
      tester.testTextInput.enterText('falsch $i');
      await tester.pump();
      await eingabetaste(tester);
      expect(versuche, i);
    }
    expect(verbindungen(tester), anfang);
    // UND DER TEXT STEHT IN DER MITTE, auf der Hoehe des Auges daneben
    // (Fund 17: er sass am oberen Rand des Kastens).
    final auge = tester.getCenter(find.byIcon(Icons.visibility)).dy;
    expect((tester.getCenter(find.byType(EditableText)).dy - auge).abs(),
        lessThan(2));
  }, plattform: TargetPlatform.linux);
}
