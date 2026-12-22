// n_tasten_pruefung_test.dart — Gegenpruefung zu Tastatur und Fokus
// (22.12.2026): im Browser des Handys bleibt "Fertig" beim Schliessen der
// Bildschirmtastatur.
//
// Dort legt die Eingabetaste nichts an, das tut nur der Knopf. Mit "none"
// (eingabetaste.dart, gedacht fuer den Rechner) tat sie gar nichts mehr, und
// die Tastatur verdeckte die Mitglieder, die man als Naechstes ankreuzt.

import 'package:bitdm/core/browser/im_browser.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';

void main() {
  tearDown(() => imBrowserFuerTests = null);

  for (final knopf in ['New group', 'New distribution list']) {
    aufPlattform('HANDY-BROWSER, $knopf: "FERTIG" SCHLIESST DIE TASTATUR', (tester) async {
      imBrowserFuerTests = true;
      await starteApp(tester, groesse: const Size(411, 891));
      await tester.ensureVisible(textMit(knopf).first);
      await warte(tester);
      await tester.tap(textMit(knopf).first);
      await warte(tester);
      final name = find.descendant(
          of: find.byWidgetPredicate((w) => w is Dialog || w is AlertDialog).first,
          matching: find.byType(TextField));
      expect(tester.testTextInput.isVisible, isFalse,
          reason: 'die Tastatur geht nicht von selbst auf');
      await tester.showKeyboard(name);
      await warte(tester);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.testTextInput.receiveAction(
          tester.widget<TextField>(name).textInputAction ?? TextInputAction.done);
      await warte(tester);
      expect(tester.testTextInput.isVisible, isFalse,
          reason: 'die Tastatur bleibt stehen und verdeckt die Mitglieder');
      expect(name, findsOneWidget);
    }, plattform: TargetPlatform.android);
  }
}
