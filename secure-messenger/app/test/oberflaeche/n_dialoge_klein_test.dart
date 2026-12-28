// n_dialoge_klein_test.dart — Mitgliederzahl, leeres Archiv, wandernde Themen,
// Umbrueche bei grosser Schrift, Mausrad neben der Spalte, Bluetooth in der
// Verbindungspruefung (Funde t13-26, t13-30, t14-21, zwei aus t11 der Nacht
// 2026-12-22).

import 'dart:async';

import 'package:bitdm/core/verbindungstest.dart';
import 'package:bitdm/oberflaeche/app_thema.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/n_dialoge_hilfe.dart';
import '../support/zeichen_finder.dart';

void main() {
  // ── Zahl der Mitglieder ───────────────────────────────────────────────────

  for (final (sprache, eins, zwei) in [
    ('de', '1 Mitglied', '2 Mitglieder'),
    ('en', '1 member', '2 members'),
  ]) {
    aufPlattform('EIN MITGLIED IST EINS $sprache', (tester) async {
      final st = await starteApp(tester, sprache: sprache);
      final ids = st.aktiveKontakte.map((k) => k.id).toList();
      await tester.runAsync(() async {
        await st.legeVerteilerAn('Allein', [ids.first]);
        await st.legeVerteilerAn('Zu zweit', ids.take(2).toList());
      });
      await warte(tester);
      expect(find.textContaining(RegExp('$eins\$')), findsOneWidget);
      expect(find.textContaining(RegExp('$zwei\$')), findsOneWidget);
    });
  }

  // ── Archiv ────────────────────────────────────────────────────────────────

  aufPlattform('MIT DEM LETZTEN CHAT SCHLIESST SICH DAS ARCHIV', (tester) async {
    final st = await starteApp(tester);
    final ids = [demoId(st, demoEins), demoId(st, demoZwei)];
    await tester.runAsync(() async {
      for (final id in ids) {
        await st.setzeOrdnung(id, archiviert: true);
      }
    });
    await warte(tester);
    await tester.tap(textMit('ARCHIVED ('));
    await warte(tester);
    expect(textMit('Back to chats'), findsOneWidget);

    Future<void> zurueckholen(String teil) async {
      await tester.tap(textMit(teil).first,
          buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
      await warte(tester);
      await tester.tap(find.text('Unarchive'));
      await warte(tester);
    }

    await zurueckholen(demoEins);
    expect(textMit('Back to chats'), findsOneWidget, reason: 'es liegt noch einer darin');
    await zurueckholen(demoZwei);
    expect(textMit('Back to chats'), findsNothing);
    expect(textMit(demoEins), findsWidgets);
    expect(textMit(demoZwei), findsWidgets);
  });

  // ── Wandernde Themen ──────────────────────────────────────────────────────

  aufPlattform('WANDERN AUS HEISST ZURUECK ZUM GEWAEHLTEN THEMA', (tester) async {
    final st = await starteApp(tester);
    final gewaehlt = anzeigeThema.value.id;
    // In der Testzeit gesetzt, nicht in runAsync — sonst liefe der Wecker in
    // echter Zeit (wie in sperre_oberflaeche_test.dart).
    unawaited(st.setzeEinstellungen(st.einstellungen.copyWith(themaWandern: 1)));
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(anzeigeThema.value.id, isNot(gewaehlt), reason: 'es ist nicht gewandert');
    expect(st.einstellungen.thema, isNot(anzeigeThema.value.id));

    unawaited(st.setzeEinstellungen(st.einstellungen.copyWith(themaWandern: 0)));
    await warte(tester, 800);
    expect(anzeigeThema.value.id, st.einstellungen.thema);
    // Und dort bleibt es.
    await tester.pump(const Duration(minutes: 3));
    expect(anzeigeThema.value.id, st.einstellungen.thema);
  });

  // ── Umbrueche ─────────────────────────────────────────────────────────────

  /// Texte, die in ihrer Breite mitten im Wort umbrechen.
  List<String> zerrissen(WidgetTester tester, Finder wo) => [
        for (final e in find.descendant(of: wo, matching: find.byType(RichText)).evaluate())
          if (e.renderObject case final RenderParagraph r
              when r.attached && r.hasSize && r.maxLines != 1)
            if (r.getMinIntrinsicWidth(double.infinity) > r.size.width + 0.5)
              r.text.toPlainText(),
      ];

  /// Tippt links in den Reiter: bei 360 Pixeln liegt der Entwicklerknopf
  /// (nur im Debug-Bau) auf seiner Mitte.
  Future<void> zuDenEinstellungen(WidgetTester tester, String wort) async {
    await tester.tapAt(tester.getTopLeft(textMit(wort).last) + const Offset(4, 6));
    await warte(tester);
  }

  for (final (groesse, schrift, system) in [
    (const Size(360, 640), 'normal', 1.0),
    (const Size(360, 640), 'sehrgross', 1.0),
    (const Size(360, 640), 'normal', 1.5),
    (const Size(411, 891), 'normal', 1.0),
    (const Size(411, 891), 'normal', 1.5),
    (const Size(411, 891), 'sehrgross', 1.0),
    (const Size(411, 891), 'normal', 2.0),
  ]) {
    final name = '${groesse.width.toInt()} $schrift $system';
    aufPlattform('DIE AUSWAHL IN DEN EINSTELLUNGEN BRICHT KEIN WORT $name', (tester) async {
      await starteApp(tester,
          groesse: groesse, schrift: schrift, systemSchrift: system, sprache: 'de');
      await zuDenEinstellungen(tester, 'EINSTELLUNGEN');
      for (final wort in ['Einstellungen', 'Ständig', '15 Min.', 'Deutsch', 'Sehr groß']) {
        if (wort == 'Ständig') await oeffneGruppe(tester, 'meldungen');
        if (wort == 'Deutsch') {
          await zurUebersicht(tester);
          await oeffneGruppe(tester, 'aussehen');
        }
        // Die Ueberschrift, nicht der Reiter unten.
        final text = wort == 'Einstellungen' ? textMit(wort).first : find.text(wort);
        expect(text, findsWidgets, reason: wort);
        for (final e in find.descendant(of: text, matching: find.byType(RichText)).evaluate()) {
          final r = e.renderObject! as RenderParagraph;
          expect(r.getMinIntrinsicWidth(double.infinity), lessThanOrEqualTo(r.size.width + 0.5),
              reason: '"$wort" bricht um');
        }
      }
      expect(tester.takeException(), isNull);
    }, plattform: TargetPlatform.android);

    aufPlattform('DER CHATKOPF BRICHT KEIN WORT $name', (tester) async {
      final st = await starteApp(tester,
          groesse: groesse, schrift: schrift, systemSchrift: system, sprache: 'de');
      await tester.runAsync(() => st.setzeGeprueft(demoId(st, demoEins), true));
      await oeffneDemoChat(tester);
      final zeile = tester.renderObject<RenderParagraph>(
          find.descendant(of: find.byKey(const ValueKey('kopf-unterzeile')), matching: find.byType(RichText)));
      expect(zeile.maxLines, 1);
      // PASST NICHT ALLES HIN, FAELLT "DETAILS" GANZ WEG, statt als "VERSCHLÜSSELT · …" dazustehen.
      final steht = zeile.text.toPlainText();
      expect(steht, anyOf('VERSCHLÜSSELT · DETAILS', 'VERSCHLÜSSELT'));
      if (steht.contains('·')) expect(zeile.didExceedMaxLines, isFalse);
      final abzeichen = find.byKey(const ValueKey('kopf-geprueft'));
      expect(abzeichen, findsOneWidget);
      final breitGenug = groesse.width > 400 && schrift == 'normal' && system == 1.0;
      expect(find.descendant(of: abzeichen, matching: zeichen('✓')),
          breitGenug ? findsNothing : findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('geprüft', caseSensitive: false)), findsWidgets,
          reason: 'vorgelesen wird das ganze Wort');
      expect(tester.takeException(), isNull);
    }, plattform: TargetPlatform.android);

    aufPlattform('DER STERN IN DER FILTERZEILE STEHT IM BILD $name', (tester) async {
      await starteApp(tester,
          groesse: groesse, schrift: schrift, systemSchrift: system, sprache: 'de');
      final stern = tester.getRect(find.byKey(const ValueKey('filter-stern')));
      expect(stern.right, lessThanOrEqualTo(groesse.width));
      expect(zerrissen(tester, find.byKey(const ValueKey('filter-ungelesen'))), isEmpty);
    }, plattform: TargetPlatform.android);
  }

  aufPlattform('DER STERN AUCH IN DER SCHMALEN LISTE AM RECHNER', (tester) async {
    await starteApp(tester, schrift: 'sehrgross', sprache: 'de');
    expect(tester.getRect(find.byKey(const ValueKey('filter-stern'))).right,
        lessThanOrEqualTo(300));
  });

  // ── Mausrad ───────────────────────────────────────────────────────────────

  for (final (breite, seite) in [(1280.0, 1270.0), (800.0, 10.0)]) {
    aufPlattform('DAS MAUSRAD NEBEN DER SPALTE BEWEGT SIE ${breite.toInt()}', (tester) async {
      await starteApp(tester, groesse: Size(breite, 800));
      await tester.tap(textMit('SETTINGS').last);
      await warte(tester);
      await oeffneGruppe(tester, 'aussehen');
      // So niedrig, dass die Seite rollen kann.
      tester.view.physicalSize = Size(breite, 480);
      await warte(tester);
      final kopf = find.text('English');
      final vorher = tester.getTopLeft(kopf).dy;
      final maus = TestPointer(7, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(maus.hover(Offset(seite, 240)));
      await tester.sendEventToBinding(maus.scroll(const Offset(0, 120)));
      await warte(tester);
      expect(tester.getTopLeft(kopf).dy, closeTo(vorher - 120, 1),
          reason: 'genau einmal und genau so weit wie sonst');
      // Ueber der Spalte selbst bleibt es bei einer Drehung.
      await tester.sendEventToBinding(maus.hover(Offset(breite * 0.6, 240)));
      await tester.sendEventToBinding(maus.scroll(const Offset(0, 50)));
      await warte(tester);
      expect(tester.getTopLeft(kopf).dy, closeTo(vorher - 170, 1));
    });
  }

  // ── Verbindungspruefung ───────────────────────────────────────────────────

  Future<void> pruefung(WidgetTester tester) async {
    final st = await starteApp(tester, groesse: const Size(411, 891));
    await zuDenEinstellungen(tester, 'SETTINGS');
    await oeffneGruppe(tester, 'verbindung');
    await tester.scrollUntilVisible(find.text('Check connection'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Check connection'));
    await warte(tester);
    // Der Entwurfskern prueft nichts; das Ergebnis kommt von hier.
    st.testSchritte.addAll(const [
      Schritt('pruefIdentitaet', Befund.gut),
      Schritt('pruefFunk', Befund.uebersprungen, hinweis: 'n_dialoge.funkAus'),
    ]);
    await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen));
    await warte(tester);
    expect(find.text('Identity on this device'), findsOneWidget);
  }

  aufPlattform('AM RECHNER STEHT KEIN BLUETOOTH IN DER PRUEFUNG', (tester) async {
    await pruefung(tester);
    expect(textMit('Bluetooth'), findsNothing);
  });

  aufPlattform('AM TELEFON STEHT DER GRUND IN DER SPRACHE DER APP', (tester) async {
    await pruefung(tester);
    expect(textMit('Bluetooth'), findsOneWidget);
    expect(find.text('Off in Settings.'), findsOneWidget);
    expect(find.textContaining('Schalter'), findsNothing);
  }, plattform: TargetPlatform.android);
}
