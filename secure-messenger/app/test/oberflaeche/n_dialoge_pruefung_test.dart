// n_dialoge_pruefung_test.dart — was die Gegenpruefung des Pakets "dialoge"
// gefunden hat (Nacht 2026-12-22): Wege, auf denen Escape und die neuen Kuerzel
// noch danebengingen.

import 'package:bitdm/core/wallet/wallet_ablage.dart';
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

  Future<void> mitStrg(WidgetTester tester, LogicalKeyboardKey taste) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(taste);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await warte(tester);
  }

  final suche = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Search chats and messages');

  // Ein Textfeld reicht Escape nur an die naechste Handlung ueber sich weiter.
  // Das war die des Scaffold, und die tat nichts.
  aufPlattform('ESCAPE SCHLIESST DIE WALLET AUCH AUS EINEM TEXTFELD HERAUS', (tester) async {
    final st = await starteApp(tester);
    st.walletAblage = SpeicherWalletAblage();
    await tester.tap(textMit('SETTINGS').last);
    await warte(tester);
    final zeile = find.byKey(const ValueKey('wallet-zeile'));
    await tester.ensureVisible(zeile);
    await tester.pump();
    await tester.tap(zeile);
    await warte(tester);
    // Der Start las noch die echte Ablage, und die gibt es im Test nicht. Seine
    // Absage kommt erst jetzt an: noch einmal lesen, wie "Nochmal versuchen".
    await tester.runAsync(st.ladeWallet);
    await warte(tester);
    final feld = find.byKey(const ValueKey('wallet-einspielen-woerter'));
    await tester.ensureVisible(feld);
    await tester.pump();
    await tester.tap(feld);
    await warte(tester);
    await escape(tester);
    expect(find.byKey(const ValueKey('wallet-seite')), findsNothing);
    expect(textMit('SETTINGS'), findsWidgets, reason: 'nur die Wallet geht zu');
  });

  aufPlattform('ESCAPE SCHLIESST ERST DAS MENUE IM TEXTFELD (Kopieren, Einfuegen)', (tester) async {
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    await tester.enterText(schreibzeile, 'halber Satz');
    await warte(tester);
    await tester.tap(schreibzeile, buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await warte(tester);
    final menue = find.byType(DesktopTextSelectionToolbar);
    expect(menue, findsOneWidget);
    await escape(tester);
    expect(menue, findsNothing);
    expect(st.offeneUnterhaltung, isNotNull, reason: 'Escape hat den Chat dahinter geschlossen');
    await escape(tester);
    expect(st.offeneUnterhaltung, isNull);
  });

  aufPlattform('GEHALTENES ESCAPE BRICHT NUR DIE ANTWORT AB', (tester) async {
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    await tester.tap(textMit('Did you get the file?').last,
        buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await warte(tester);
    await tester.tap(find.text('Reply'));
    await warte(tester);
    await tester.tap(schreibzeile);
    await warte(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
    await warte(tester);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
    await warte(tester);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    expect(textMit('Reply to'), findsNothing);
    expect(st.offeneUnterhaltung, isNotNull);
  });

  aufPlattform('STRG+N UND ZURUECK: DER CHAT GEHT WIEDER UNTEN AUF', (tester) async {
    final st = await starteApp(tester, groesse: const Size(700, 700));
    await oeffneDemoChat(tester);
    final cid = st.offeneUnterhaltung!;
    int fremde() => st.verlaufVon(cid).where((m) => !m.isMine).length;
    final vorher = fremde();
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(() => st.senden(cid, 'Zeile $i mit etwas mehr Text darin'));
    }
    // Der Entwurfskern antwortet auf jede Zeile nach 1,1 s echter Zeit.
    for (var i = 0; i < 200 && fremde() < vorher + 25; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    }
    await warte(tester, 800);

    await mitStrg(tester, LogicalKeyboardKey.keyN);
    expect(textMit('ADD CONTACT'), findsOneWidget);
    await escape(tester);
    await oeffneDemoChat(tester);
    expect(st.offeneUnterhaltung, cid);
    final lage = tester
        .widget<CustomScrollView>(find.byKey(const ValueKey('verlaufsliste')))
        .controller!
        .position;
    // Die Liste laeuft umgekehrt: unten ist der kleinste Wert.
    expect(lage.maxScrollExtent - lage.minScrollExtent, greaterThan(300));
    expect(lage.pixels - lage.minScrollExtent, lessThan(60),
        reason: 'der Chat ging nicht bei der neuesten Nachricht auf');
  });

  aufPlattform('ESCAPE IN DER SUCHE VERLAESST DIE SUCHE, NICHT DEN CHAT DANEBEN', (tester) async {
    final st = await starteApp(tester);
    await oeffneDemoChat(tester);
    await mitStrg(tester, LogicalKeyboardKey.keyF);
    await tester.enterText(suche, 'file');
    await warte(tester);
    await escape(tester);
    expect(st.offeneUnterhaltung, isNotNull, reason: 'Escape hat den Chat rechts geschlossen');
    expect(tester.widget<TextField>(suche).controller!.text, isEmpty);
    expect(st.suchText, isEmpty, reason: 'links stehen sonst weiter die Treffer');
    expect(tester.widget<TextField>(suche).focusNode!.hasFocus, isFalse);

    await escape(tester);
    expect(st.offeneUnterhaltung, isNull, reason: 'danach gilt wieder die alte Ordnung');
  });

  aufPlattform('DAS ARCHIV SCHLIESST SICH AUCH, WENN DER LETZTE CHAT ENTFERNT WIRD', (tester) async {
    final st = await starteApp(tester);
    final id = demoId(st, demoZwei);
    await tester.runAsync(() => st.setzeOrdnung(id, archiviert: true));
    await warte(tester);
    await tester.tap(textMit('ARCHIVED ('));
    await warte(tester);
    expect(textMit('Back to chats'), findsOneWidget);
    await tester.runAsync(() => st.entferneKontakt(id));
    await warte(tester);
    expect(textMit('Back to chats'), findsNothing, reason: 'es sah aus, als waeren alle Chats weg');
    expect(textMit(demoEins), findsWidgets);
  });

  aufPlattform('DAS RECHTSKLICK-MENUE WAECHST NICHT AUS DEM FENSTER, WENN MAN "+" OEFFNET',
      (tester) async {
    await starteApp(tester, groesse: const Size(900, 560), schrift: 'sehrgross');
    await oeffneDemoChat(tester);
    await tester.tap(textMit('Yes, everything arrived.').last,
        buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await warte(tester);
    await tester.tap(find.byKey(const ValueKey('reaktion-mehr')));
    await warte(tester);
    final r = tester.getRect(find.byKey(const ValueKey('maus-menue')));
    expect(r.top, greaterThanOrEqualTo(8));
    expect(r.bottom, lessThanOrEqualTo(552));
    expect(r.right, lessThanOrEqualTo(892));
    expect(tester.takeException(), isNull);
  });

  // Im Debug-Bau schiebt der Entwicklerknopf unten rechts jede Meldung hoch. In
  // der fertigen App gibt es ihn nicht: dort zaehlt allein dieser Abstand.
  for (final (groesse, schrift) in [
    (const Size(360, 640), 'normal'),
    (const Size(411, 891), 'sehrgross'),
  ]) {
    aufPlattform('DER ABSTAND DER MELDUNG REICHT AUCH OHNE ENTWICKLERKNOPF ${groesse.width.toInt()} $schrift',
        plattform: TargetPlatform.android, (tester) async {
      await starteApp(tester, groesse: groesse, schrift: schrift);
      final reiter = tester.getRect(find.text('MY ID').last);
      ScaffoldMessenger.of(tester.element(find.byType(Navigator).first))
          .showSnackBar(const SnackBar(content: Text('Kopiert')));
      await warte(tester);
      final rand = Theme.of(tester.element(find.text('Kopiert'))).snackBarTheme.insetPadding!;
      expect(rand.bottom, greaterThan(groesse.height - reiter.top),
          reason: 'ohne den Knopf laege die Meldung auf den Reitern');
    });
  }
}
