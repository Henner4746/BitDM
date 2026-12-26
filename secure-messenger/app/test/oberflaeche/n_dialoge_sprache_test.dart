// n_dialoge_sprache_test.dart — Kalender und Uhr sprechen die Sprache der App
// (Funde t13-15 und t11 der Nacht 2026-12-22).

import 'dart:io';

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

  for (final (sprache, zwoelf, stunde, geht) in [
    ('de', true, '19', true),
    ('de', false, '19', true),
    ('en', true, '19', false),
    ('en', false, '19', true),
  ]) {
    aufPlattform('GETIPPTE STUNDE $stunde, $sprache, System mit ${zwoelf ? 12 : 24} Stunden',
        (tester) async {
      tester.platformDispatcher.alwaysUse24HourFormatTestValue = !zwoelf;
      addTearDown(tester.platformDispatcher.clearAlwaysUse24HourTestValue);
      await starteApp(tester, sprache: sprache);
      await plane(tester);
      // Morgen: dann ist jede Uhrzeit noch kuenftig.
      final morgen = DateTime.now().add(const Duration(days: 1));
      if (morgen.month != DateTime.now().add(const Duration(hours: 1)).month) return;
      await tester.tap(find.descendant(
          of: find.byType(CalendarDatePicker), matching: find.text('${morgen.day}')));
      await tester.tap(find.text('OK'));
      await warte(tester);
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await warte(tester);
      final felder = find.descendant(
          of: find.byType(TimePickerDialog), matching: find.byType(TextField));
      await tester.enterText(felder.first, stunde);
      await tester.enterText(felder.last, '30');
      await tester.tap(find.text(sprache == 'de' ? 'Übernehmen' : 'Set'));
      await warte(tester);
      expect(find.byType(TimePickerDialog), geht ? findsNothing : findsOneWidget,
          reason: 'eine getippte $stunde');
      expect(find.text('Diese Uhrzeit gibt es nicht'), findsNothing);
      await warte(tester, 8000);
    });
  }

  test('JEDE UHRZEIT WIRD GLEICH ERFRAGT: keine Abfrage ohne die 24-Stunden-Regel', () {
    var gefunden = 0;
    for (final d in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!d.path.endsWith('.dart')) continue;
      final text = d.readAsStringSync();
      final fragen = 'showTimePicker('.allMatches(text).length;
      gefunden += fragen;
      expect("alwaysUse24HourFormat: lang == 'de'".allMatches(text).length, fragen,
          reason: d.path);
    }
    expect(gefunden, greaterThan(0));
  });

  aufPlattform('AUF ENGLISCH IN DEN USA BLEIBT ES, WIE ES WAR', (tester) async {
    await starteApp(tester);
    await plane(tester);
    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await warte(tester);
    expect(find.text('AM'), findsOneWidget);
  });
}
