// n_dialoge_breite_test.dart — Blaetter und Dialoge am breiten Schirm, und das
// Rechtsklick-Menue an der Maus (Funde t13-25 und t14-20 der Nacht 2026-12-22).

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';
import '../support/zeichen_finder.dart';

void main() {
  final mausMenue = find.byKey(const ValueKey('maus-menue'));
  final nachricht = textMit('Did you get the file?').last;

  Future<void> rechtsklick(WidgetTester tester, Finder ziel) async {
    await tester.tap(ziel, buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await warte(tester);
  }

  /// Die sichtbare Flaeche von Flutters Blatt. Das [BottomSheet] selbst ist
  /// immer so breit wie das Fenster.
  final blattFlaeche = find
      .descendant(of: find.byType(BottomSheet), matching: find.byType(Material))
      .first;

  /// Mittig und nicht breiter als eine Spalte.
  void pruefeKasten(WidgetTester tester, Finder f, double fenster) {
    final r = tester.getRect(f);
    expect(r.width, lessThanOrEqualTo(560));
    expect(r.center.dx, closeTo(fenster / 2, 1), reason: 'nicht mittig');
  }

  for (final breite in [1280.0, 1900.0]) {
    aufPlattform('BLAETTER UND DIALOGE BLEIBEN SCHMAL BEI ${breite.toInt()}', (tester) async {
      final st = await starteApp(tester, groesse: Size(breite, 1000));
      await oeffneDemoChat(tester);

      // Flutters eigenes Blatt: das "+".
      await tester.tap(zeichen('+').last);
      await warte(tester);
      pruefeKasten(tester, blattFlaeche, breite);
      await tester.tapAt(const Offset(5, 5));
      await warte(tester);

      // Das eigene Blatt: "i" im Chatkopf.
      await tester.tap(zeichen('i'));
      await warte(tester);
      final blatt = find
          .ancestor(of: textMit('ENCRYPTION').last, matching: find.byType(SingleChildScrollView))
          .first;
      pruefeKasten(tester, blatt, breite);
      await tester.tapAt(const Offset(5, 5));
      await warte(tester);

      // Ein Dialog mit einem langen Satz.
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(DialogRoute<void>(
          context: nav.context,
          builder: (_) => AlertDialog(content: Text('Ein langer Satz. ' * 60))));
      await warte(tester);
      pruefeKasten(
          tester,
          find.descendant(of: find.byType(AlertDialog), matching: find.byType(Material)).first,
          breite);
      expect(st.bereit, isTrue);
    });
  }

  aufPlattform('AM TELEFON GEHT DAS BLATT WEITER VON RAND ZU RAND', (tester) async {
    await starteApp(tester, groesse: const Size(411, 891));
    await oeffneDemoChat(tester);
    await tester.longPress(nachricht);
    await warte(tester);
    expect(mausMenue, findsNothing);
    expect(tester.getSize(blattFlaeche).width, 411);
  }, plattform: TargetPlatform.android);

  aufPlattform('RECHTSKLICK OEFFNET DAS MENUE AN DER MAUS', (tester) async {
    await starteApp(tester);
    await oeffneDemoChat(tester);
    final klick = tester.getCenter(nachricht);
    await rechtsklick(tester, nachricht);
    expect(mausMenue, findsOneWidget);
    final r = tester.getRect(mausMenue);
    // Die neueste Nachricht steht ganz unten: dort geht das Menue nach oben auf,
    // aber an der Maus und ganz im Fenster.
    expect(r.left, closeTo(klick.dx, 1));
    expect(r.top, lessThanOrEqualTo(klick.dy + 1));
    expect(r.bottom, inInclusiveRange(klick.dy - 1, 800));
    expect(r.width, lessThan(400));
    // Dieselben Eintraege wie im Blatt, und sie tun dasselbe.
    expect(find.text('Copy'), findsOneWidget);
    await tester.tap(find.text('Reply'));
    await warte(tester);
    expect(mausMenue, findsNothing);
    expect(textMit('Reply to'), findsOneWidget);
  });

  aufPlattform('RECHTSKLICK IN DER CHATLISTE', (tester) async {
    await starteApp(tester);
    await rechtsklick(tester, textMit(demoZwei).first);
    expect(mausMenue, findsOneWidget);
    // Danebenklicken schliesst.
    await tester.tapAt(const Offset(900, 700));
    await warte(tester);
    expect(mausMenue, findsNothing);
  });

  for (final schrift in ['normal', 'sehrgross']) {
    for (final sprache in ['en', 'de']) {
      aufPlattform('DAS MENUE BLEIBT GANZ IM FENSTER $schrift $sprache', (tester) async {
        await starteApp(tester,
            groesse: const Size(500, 480), schrift: schrift, sprache: sprache);
        await oeffneDemoChat(tester);
        await rechtsklick(tester, textMit('Yes, everything arrived.').last);
        for (var i = 0; i < 40 && mausMenue.evaluate().isEmpty; i++) {
          await warte(tester, 40);
        }
        final r = tester.getRect(mausMenue);
        expect(r.left, greaterThanOrEqualTo(8));
        expect(r.top, greaterThanOrEqualTo(8));
        expect(r.right, lessThanOrEqualTo(492));
        expect(r.bottom, lessThanOrEqualTo(472));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
