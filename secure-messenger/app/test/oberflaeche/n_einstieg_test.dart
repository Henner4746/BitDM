// n_einstieg_test.dart — der Einstieg nach dem Testlauf vom 22.12.2026.
//
//   * die zwoelf Woerter: jedes erreichbar und in einer Zeile, der Knopf fest
//     unten, auf kleinen Bildschirmen, quer und mit grosser Schrift;
//   * wer die App auf den Woertern oder in der Kontrolle schliesst, wird beim
//     naechsten Start erinnert;
//   * die Kontrolle nennt die falschen Nummern.
//
// Die Woerter sind die des Entwurfskerns ("abandon … about"); kein Geheimnis.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart' show AppPreferences;
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/woerter_probe_hilfe.dart';

void main() {
  late FakeMessengerCore kern;
  late AppState st;

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUpAll(ladeAppSchriften);

  setUp(() {
    bote().setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = FakeMessengerCore();
    st = AppState(kern)..updateBenachrichtigen = false;
  });

  tearDown(() {
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  String txt(String sprache, String k) => textFuer(sprache, k, telefon: true);

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() async => Future<void>.delayed(Duration.zero));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Future<void> starte(WidgetTester tester, {AppState? mit}) async {
    final s = mit ?? st;
    await tester.runAsync(() async => s.boot());
    await tester.pumpWidget(BitApp(state: s));
    await warte(tester);
  }

  void groesse(WidgetTester tester, Size g, {double schrift = 1}) {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = g;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = schrift;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  void sprache(WidgetTester tester, String s) {
    tester.platformDispatcher.localeTestValue = Locale(s);
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
  }

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(f);
    await warte(tester);
  }

  /// onboard → die zwoelf Woerter.
  Future<void> bisZuDenWoertern(WidgetTester tester, [String s = 'en']) async {
    await starte(tester);
    await tippe(tester, find.text(txt(s, 'create').toUpperCase()));
    await warte(tester, 600);
    expect(find.text(txt(s, 'phraseTitle').toUpperCase()).evaluate().isNotEmpty ||
        find.text(txt(s, 'phraseTitle')).evaluate().isNotEmpty, isTrue,
        reason: 'wir stehen nicht auf den zwoelf Woertern');
  }

  group('DIE ZWOELF WOERTER SIND IMMER ZU SEHEN', () {
    for (final s in ['en', 'de']) {
      for (final (g, schrift) in [
        (const Size(360, 640), 1.0),
        (const Size(360, 640), 1.3),
        (const Size(360, 640), 2.0),
        (const Size(411, 891), 1.5),
        (const Size(411, 891), 2.0),
        (const Size(640, 360), 1.0),
        (const Size(640, 360), 2.0),
      ]) {
        testWidgets('$s, ${g.width.toInt()}x${g.height.toInt()}, Schrift $schrift',
            (tester) async {
          sprache(tester, s);
          groesse(tester, g, schrift: schrift);
          await bisZuDenWoertern(tester, s);
          expect(tester.takeException(), isNull, reason: 'Ueberlauf');

          // DER KNOPF STEHT FEST UNTEN, ganz im Bild.
          final knopf = find.text(txt(s, 'phraseDone').toUpperCase());
          Rect knopfRand() => tester.getRect(find.byKey(const ValueKey('woerter-fuss')));
          final fuss = knopfRand();
          expect(fuss.bottom, lessThanOrEqualTo(g.height + 0.1));
          expect(tester.getRect(knopf).bottom, lessThan(g.height));

          // OHNE ZU SCROLLEN ist schon ein Wort zu sehen (quer mit doppelter
          // Schrift passt dafuer nichts mehr hin, dort zaehlt das Scrollen).
          final woerter = find.text('abandon');
          expect(woerter, findsNWidgets(11));
          if (g.height > 400) {
            expect(tester.getRect(woerter.first).bottom, lessThan(fuss.top),
                reason: 'auf dem ersten Blick steht kein einziges Wort da');
          }

          // JEDES WORT laesst sich hinscrollen, ganz ueber den Knopf, und
          // steht in EINER Zeile.
          final zeile = tester.getSize(woerter.first).height;
          for (var i = 0; i < 12; i++) {
            final wort = i < 11 ? woerter.at(i) : find.text('about');
            await tester.ensureVisible(wort);
            await tester.pump();
            final r = tester.getRect(wort);
            expect(r.top, greaterThanOrEqualTo(0), reason: 'Wort ${i + 1}');
            expect(r.bottom, lessThanOrEqualTo(fuss.top + 0.1), reason: 'Wort ${i + 1}');
            expect(r.height, closeTo(zeile, 0.1),
                reason: 'Wort ${i + 1} bricht um');
            final absatz = tester.renderObject<RenderParagraph>(
                find.descendant(of: wort, matching: find.byType(RichText)));
            expect(absatz.getMaxIntrinsicWidth(double.infinity),
                lessThanOrEqualTo(absatz.size.width + 0.5),
                reason: 'Wort ${i + 1} passt nicht in seine Zeile');
          }
          expect(knopfRand(), fuss, reason: 'der Knopf wanderte beim Scrollen mit');

          // Auch die Kontrolle danach laeuft nicht ueber, und jedes Wort zur
          // Wahl steht in einer Zeile.
          await tester.tap(knopf);
          await warte(tester);
          expect(probeFragen, findsNWidgets(3));
          expect(tester.takeException(), isNull, reason: 'Ueberlauf in der Kontrolle');
        });
      }
    }
  });

  group('DIE KONTROLLE', () {
    testWidgets('NENNT DIE FALSCHE NUMMER, oder alle falschen', (tester) async {
      groesse(tester, const Size(420, 1400));
      await bisZuDenWoertern(tester);
      final woerter = List.of(st.frischePhrase!);

      // Alle drei falsch.
      await tippe(tester, find.text('I WROTE THEM DOWN'));
      List<int> stellen() => probeFragen
          .evaluate()
          .map((e) => int.parse(
              (e.widget.key! as ValueKey<String>).value.split('-').last))
          .toList();
      final alle = stellen();
      await beantworteProbe(tester, woerter, falsch: true);
      await tippe(tester, find.byKey(const ValueKey('probe-pruefen')));
      expect(
          find.textContaining(
              'Words ${alle[0] + 1}, ${alle[1] + 1} and ${alle[2] + 1} '
              "don't match."),
          findsOneWidget);

      // Nur die erste falsch: die anderen beiden richtig nachwaehlen.
      await tippe(tester, find.text('I WROTE THEM DOWN'));
      final jetzt = stellen();
      await beantworteProbe(tester, woerter, falsch: true);
      for (final k in [1, 2]) {
        await tippe(tester,
            find.byKey(ValueKey('probe-wahl-$k-${woerter[jetzt[k]]}')));
      }
      await tippe(tester, find.byKey(const ValueKey('probe-pruefen')));
      expect(find.textContaining("Word ${jetzt[0] + 1} doesn't match."),
          findsOneWidget);
    });
  });

  group('APP WAEHREND DER WOERTER GESCHLOSSEN', () {
    final erinnerung = find.byKey(const ValueKey('woerter-erinnerung'));

    /// Ein neuer Start auf demselben "Geraet" (wie in einstieg_test.dart).
    Future<AppState> neustart(WidgetTester tester) async {
      final prefs = await kern.getPreferences();
      await tester.pumpWidget(const SizedBox());
      kern = FakeMessengerCore()..simulateExistingIdentity = true;
      await kern.setPreferences(prefs);
      final neu = AppState(kern)..updateBenachrichtigen = false;
      addTearDown(neu.dispose);
      await starte(tester, mit: neu);
      return neu;
    }

    testWidgets('AUF DER WOERTERSEITE: beim naechsten Start die Erinnerung, '
        'und die Woerter sind von dort aus zu sehen', (tester) async {
      groesse(tester, const Size(420, 1400));
      await kern.setPreferences(const AppPreferences(readReceipts: false));
      await bisZuDenWoertern(tester);
      final gespeichert = await kern.getPreferences();
      expect(gespeichert.woerterPruefen, isTrue,
          reason: 'der Merker steht nicht schon beim Anlegen');
      expect(gespeichert.readReceipts, isFalse,
          reason: 'der Merker hat andere Einstellungen ueberschrieben');

      final neu = await neustart(tester);
      expect(erinnerung, findsOneWidget,
          reason: 'die App vergass, dass die Woerter nie geprueft wurden');
      expect(neu.einstellungen.woerterPruefen, isFalse,
          reason: 'die Erinnerung kommt genau einmal');

      await tippe(tester, find.byKey(const ValueKey('erinnerung-jetzt')));
      expect(probeFragen, findsNWidgets(3));
      // Wer sie nie notiert hat, sieht sie hier noch einmal — ohne zu raten.
      await tippe(tester, find.byKey(const ValueKey('probe-liste')));
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('probe-dialog')),
              matching: find.text('about')),
          findsOneWidget);
      expect(find.textContaining('match'), findsNothing,
          reason: 'es wurde noch nichts geprueft, also war auch nichts falsch');
      await tippe(tester, find.text(txt('en', 'close')).last);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('MITTEN IN DER KONTROLLE: ebenso', (tester) async {
      groesse(tester, const Size(420, 1400));
      await bisZuDenWoertern(tester);
      await tippe(tester, find.text('I WROTE THEM DOWN'));
      expect(probeFragen, findsNWidgets(3));
      await neustart(tester);
      expect(erinnerung, findsOneWidget);
      await tippe(tester, find.byKey(const ValueKey('erinnerung-nein')));
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('BESTANDEN: keine Erinnerung, auch wenn die App auf dem '
        'naechsten Bild geschlossen wird', (tester) async {
      groesse(tester, const Size(420, 1400));
      await bisZuDenWoertern(tester);
      final woerter = List.of(st.frischePhrase!);
      await tippe(tester, find.text('I WROTE THEM DOWN'));
      await beantworteProbe(tester, woerter);
      await tippe(tester, find.byKey(const ValueKey('probe-pruefen')));
      expect(find.byKey(const ValueKey('probe-gut')), findsOneWidget);
      await neustart(tester);
      expect(erinnerung, findsNothing);
      await tester.pump(const Duration(seconds: 2));
    });
  });
}
