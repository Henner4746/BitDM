// n_dialoge_sprache_test.dart — Kalender und Uhr sprechen die Sprache der App
// (Funde t13-15 und t11 der Nacht 2026-12-22).

import 'package:bitdm/oberflaeche/sprach_ort.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';
import '../support/sende_stelle.dart';

void main() {
  group('Sprache und Region', () {
    test('Deutsch ist Deutsch, gleich wo', () {
      expect(sprachOrt('de', const Locale('en', 'US')), const Locale('de'));
      expect(sprachOrt(null, const Locale('de', 'AT')), const Locale('de'));
    });
    test('Englisch behaelt die Region des Geraets', () {
      expect(sprachOrt('en', const Locale('en', 'US')), const Locale('en', 'US'));
      expect(sprachOrt(null, const Locale('en', 'CA')), const Locale('en', 'CA'));
    });
    test('Englisch ausserhalb: 24 Stunden und Montag', () {
      expect(sprachOrt('en', const Locale('de', 'DE')), const Locale('en', 'GB'));
      expect(sprachOrt('en', const Locale('de')), const Locale('en', 'GB'));
      expect(sprachOrt(null, const Locale('fr', 'FR')), const Locale('en', 'GB'));
      expect(sprachOrt(null, const Locale('en')), const Locale('en', 'US'));
    });
    test('jede moegliche Antwort steht auf der Liste der App', () {
      for (final g in ['de', 'en', null]) {
        for (final l in [...appSprachen, const Locale('fr', 'FR'), const Locale('en')]) {
          expect(appSprachen, contains(sprachOrt(g, l)));
        }
      }
    });
  });

  /// "Spaeter senden": erst der Kalender, dann die Uhr.
  Future<void> plane(WidgetTester tester) async {
    await oeffneDemoChat(tester);
    await tester.enterText(schreibzeile, 'bis morgen');
    await tester.pump();
    await tester.longPressAt(
        tester.getTopLeft(find.byKey(const ValueKey('senden-knopf'))) + amSendeRand);
    await warte(tester);
    expect(find.byType(DatePickerDialog), findsOneWidget);
  }

  for (final (groesse, plattform) in [
    (const Size(360, 640), TargetPlatform.android),
    (const Size(411, 891), TargetPlatform.android),
    (const Size(1280, 800), TargetPlatform.windows),
  ]) {
    for (final schrift in ['normal', 'sehrgross']) {
      aufPlattform('KALENDER UND UHR AUF DEUTSCH ${groesse.width.toInt()} $schrift',
          plattform: plattform, (tester) async {
        await starteApp(tester, groesse: groesse, sprache: 'de', schrift: schrift);
        await plane(tester);
        expect(find.text('Abbrechen'), findsOneWidget);
        expect(find.text('Cancel'), findsNothing);
        final tage = tester
            .widgetList<Text>(find.descendant(
                of: find.byType(CalendarDatePicker), matching: find.byType(Text)))
            .map((w) => w.data)
            .toList();
        expect(tage.where((x) => const {'M', 'D', 'F', 'S'}.contains(x)).first, 'M',
            reason: 'die Woche faengt mit dem Montag an');
        await tester.tap(find.text('OK'));
        await warte(tester);
        expect(find.byType(TimePickerDialog), findsOneWidget);
        expect(find.text('AM'), findsNothing);
        expect(find.text('PM'), findsNothing);
        expect(find.text('Abbrechen'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  aufPlattform('AUF ENGLISCH IN DEN USA BLEIBT ES, WIE ES WAR', (tester) async {
    await starteApp(tester);
    await plane(tester);
    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await warte(tester);
    expect(find.text('AM'), findsOneWidget);
  });
}
