// n_tasten_fokus_test.dart — am Rechner steht die Schreibmarke dort, wo man
// hinsieht: Strg + F von ueberall, Alt + Pfeil und Escape aus der Suche
// (r8-linux der Nacht 2026-12-22, Fund 1, 3 und 8).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';

void main() {
  const strg = LogicalKeyboardKey.controlLeft;
  const alt = LogicalKeyboardKey.altLeft;
  final suche = find.byKey(const ValueKey('suchfeld'));

  /// Die Tasten allein, OHNE ein Bild danach: das Bild bestellt die App selbst
  /// oder keiner.
  Future<void> nurTasten(WidgetTester tester, LogicalKeyboardKey halten,
      LogicalKeyboardKey taste) async {
    await tester.sendKeyDownEvent(halten);
    await tester.sendKeyEvent(taste);
    await tester.sendKeyUpEvent(halten);
  }

  Future<void> mit(WidgetTester tester, LogicalKeyboardKey halten,
      LogicalKeyboardKey taste) async {
    await nurTasten(tester, halten, taste);
    await warte(tester);
  }

  bool hatFokus(WidgetTester tester, Finder feld) =>
      tester.widget<TextField>(feld).focusNode!.hasFocus;

  for (final plattform in [TargetPlatform.windows, TargetPlatform.linux]) {
    aufPlattform('STRG+F WIRKT SOFORT, AUCH WENN SICH SONST NICHTS REGT',
        (tester) async {
      await starteApp(tester);
      // "Chat auswaehlen": keine blinkende Schreibmarke, kein Bild von selbst.
      await tester.pump(const Duration(seconds: 2));
      await nurTasten(tester, strg, LogicalKeyboardKey.keyF);
      expect(hatFokus(tester, suche), isTrue,
          reason: 'das Feld wartete auf ein Bild, das niemand bestellt hatte');
      // Was man gleich danach tippt, steht im Feld.
      tester.testTextInput.enterText('zwei');
      await warte(tester);
      expect(tester.widget<TextField>(suche).controller!.text, 'zwei');
    }, plattform: plattform);

    aufPlattform('STRG+F AM SCHMALEN FENSTER BESTELLT SICH SEIN BILD', (tester) async {
      await starteApp(tester, groesse: const Size(600, 800));
      await oeffneDemoChat(tester);
      await nurTasten(tester, strg, LogicalKeyboardKey.keyF);
      expect(tester.binding.hasScheduledFrame, isTrue);
      await warte(tester);
      expect(hatFokus(tester, suche), isTrue);
    }, plattform: plattform);

    aufPlattform('ALT+PFEIL AUS DER SUCHE: DER TEXT LANDET IM CHAT', (tester) async {
      final st = await starteApp(tester);
      await mit(tester, strg, LogicalKeyboardKey.keyF);
      expect(hatFokus(tester, suche), isTrue);
      await mit(tester, alt, LogicalKeyboardKey.arrowDown);
      expect(st.offeneUnterhaltung, isNotNull);
      expect(hatFokus(tester, suche), isFalse,
          reason: 'der Chat ist offen, die Schreibmarke steht noch in der Suche');
      expect(hatFokus(tester, schreibzeile), isTrue);

      // Und genauso der Weg aus dem Bericht: Strg+F, Esc, Esc, Alt+Pfeil.
      await mit(tester, strg, LogicalKeyboardKey.keyF);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await warte(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await warte(tester);
      expect(schreibzeile, findsNothing);
      await mit(tester, alt, LogicalKeyboardKey.arrowDown);
      expect(hatFokus(tester, schreibzeile), isTrue);
    }, plattform: plattform);
  }

  aufPlattform('ESCAPE BEI LEERER SUCHE GEHT INS SCHREIBFELD ZURUECK', (tester) async {
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    await tester.enterText(schreibzeile, 'halber Satz');
    await warte(tester);
    final offen = st.offeneUnterhaltung;
    await mit(tester, strg, LogicalKeyboardKey.keyF);
    expect(hatFokus(tester, suche), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await warte(tester);
    expect(st.offeneUnterhaltung, offen, reason: 'Escape schloss den Chat');
    expect(hatFokus(tester, schreibzeile), isTrue,
        reason: 'die Schreibmarke stand danach nirgends');
    expect(tester.widget<TextField>(schreibzeile).controller!.text, 'halber Satz');
  });

  aufPlattform('MIT SUCHTEXT EBENSO, UND DER TEXT IST WEG', (tester) async {
    await starteApp(tester);
    await oeffneDemoChat(tester);
    await mit(tester, strg, LogicalKeyboardKey.keyF);
    await tester.enterText(suche, 'abc');
    await warte(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await warte(tester);
    expect(tester.widget<TextField>(suche).controller!.text, isEmpty);
    expect(hatFokus(tester, schreibzeile), isTrue);
  });
}
