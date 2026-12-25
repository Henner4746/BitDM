// einstieg_test.dart — der Einstieg nach dem Erstnutzer-Bericht vom
// 20.12.2026:
//
//   * kein "Vorabversion" und kein Rat zu einem anderen Messenger, nirgends in
//     der App (Henriks Entscheidung vom 22.12.2026); "Mehr erfahren" unter
//     "Ueber BitDM" fuehrt zu bitdm.net;
//   * "Ich habe schon 12 Woerter" als zweiter Knopf, gleich gross;
//   * nach "Habe ich notiert" die Kontrolle — falsch fuehrt zur Liste
//     zurueck, richtig zum freiwilligen naechsten Schritt
//     (Vertrauenspersonen), "Spaeter" zur EINMALIGEN Erinnerung beim
//     naechsten Start.
//
// Die Woerter sind die des Entwurfskerns ("abandon … about"); kein Geheimnis.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart' show AppPreferences;
import 'package:bitdm/core/webseite.dart';
import 'package:bitdm/data.dart' show strings, textFuer;
import 'package:bitdm/texte/alle.dart' show zusatzTexte;
import 'package:bitdm/fassung.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

String en(String k) => textFuer('en', k, telefon: true);

/// Der Hinweis nach einer Kontrolle, bei der ALLE Antworten falsch waren.
final Finder probeFalsch = find.textContaining("don't match. Compare your note");

void main() {
  late FakeMessengerCore kern;
  late AppState st;

  /// Was die Oberflaeche zuletzt an den Screenshot-Kanal geschickt hat.
  final schutz = <bool>[];

  /// Welche Seiten "Mehr erfahren" aufgemacht hat.
  final geoeffnet = <Uri>[];
  var seiteGeht = true;

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    schutz.clear();
    geoeffnet.clear();
    seiteGeht = true;
    Webseite.attrappe = (ziel) async {
      geoeffnet.add(ziel);
      return seiteGeht;
    };
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'),
        (c) async {
      if (c.method == 'setzeScreenshotSperre') {
        schutz.add((c.arguments as Map)['an'] as bool);
      }
      return true;
    });
    kern = FakeMessengerCore();
    st = AppState(kern);
  });

  tearDown(() {
    Webseite.attrappe = null;
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Future<void> starte(WidgetTester tester, {AppState? mit}) async {
    final s = mit ?? st;
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async => s.boot());
    await tester.pumpWidget(BitApp(state: s));
    await warte(tester);
  }

  /// onboard → 'phrase'; gibt die Woerter zurueck, die dort stehen.
  ///
  /// Screenshot-Schutz in den Einstellungen AUS, wie in
  /// sperre_oberflaeche_test: dann zeigt sich, dass 'phrase' ihn erzwingt —
  /// auch waehrend der Kontrolle — und danach wieder loslaesst.
  Future<List<String>> bisZuDenWoertern(WidgetTester tester) async {
    await kern.setPreferences(const AppPreferences(blockScreenshots: false));
    await starte(tester);
    await tester.tap(find.text('CREATE IDENTITY'));
    await warte(tester, 600);
    expect(find.text('YOUR 12 WORDS'), findsOneWidget);
    return List.of(st.frischePhrase!);
  }

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(f);
    await warte(tester);
  }

  final pruefen = find.byKey(const ValueKey('probe-pruefen'));
  final erinnerung = find.byKey(const ValueKey('woerter-erinnerung'));
  final secure = find.text('SECURE THIS DEVICE');

  group('ANFANG', () {
    testWidgets('DER ERSTE BILDSCHIRM raet nicht von BitDM ab', (tester) async {
      await starte(tester);
      expect(find.text('CREATE IDENTITY'), findsOneWidget);
      for (final wort in ['Pre-release', 'audit', 'use Signal']) {
        expect(find.textContaining(wort, findRichText: true), findsNothing,
            reason: '"$wort" steht wieder auf dem ersten Bildschirm');
      }
      expect(find.text('LEARN MORE'), findsNothing);
    });

    test('KEIN TEXT DER APP nennt sie Vorabversion, spricht vom fehlenden '
        'Audit oder schickt die Leute zu Signal', () {
      final verboten = RegExp(
          r'pre-?release|vorabversion|\baudit|auditiert|unabhängig geprüft|'
          r'independently|use signal|nimm (bis dahin|vorerst) signal',
          caseSensitive: false);
      for (final tabelle in [strings, ...zusatzTexte]) {
        tabelle.forEach((sprache, texte) => texte.forEach((schluessel, text) {
              expect(text, isNot(contains(verboten)),
                  reason: '$sprache/$schluessel');
            }));
      }
    });

    testWidgets('"I ALREADY HAVE 12 WORDS" IST EIN KNOPF, so gross wie '
        '"Create identity", und fuehrt zur Wiederherstellung', (tester) async {
      await starte(tester);
      final anlegen = find.text('CREATE IDENTITY');
      final zurueck = find.text('I ALREADY HAVE 12 WORDS');
      expect(zurueck, findsOneWidget);

      Size knopf(Finder text) => tester.getSize(find
          .ancestor(of: text, matching: find.byType(Container))
          .first);
      expect(knopf(zurueck).height, knopf(anlegen).height,
          reason: 'der Weg zurueck ist kleiner als das Anlegen');
      expect(knopf(zurueck).width, knopf(anlegen).width);
      expect(tester.widget<Text>(zurueck).style!.fontSize,
          tester.widget<Text>(anlegen).style!.fontSize);

      await tippe(tester, zurueck);
      expect(find.text('RESTORE IDENTITY'), findsOneWidget);
    });
  });

  group('DIE KONTROLLE NACH "I WROTE THEM DOWN"', () {
    testWidgets('ERST DIE FRAGEN, nicht gleich weiter; falsch fuehrt zur Liste '
        'zurueck, richtig zum naechsten Schritt', (tester) async {
      final woerter = await bisZuDenWoertern(tester);

      await tippe(tester, find.text('I WROTE THEM DOWN'));
      expect(secure, findsNothing,
          reason: '"Habe ich notiert" ging ohne Kontrolle weiter');
      expect(probeFragen, findsNWidgets(3));
      final erste = (tester.widget(probeFragen.first).key! as ValueKey<String>)
          .value
          .split('-');
      expect(find.text('WORD ${int.parse(erste[3]) + 1}'), findsOneWidget,
          reason: 'die Frage nennt die Stelle nicht');
      expect(st.frischePhrase, isNotNull,
          reason: 'die Woerter sind vergessen, bevor die Kontrolle durch ist');
      expect(schutz.last, isTrue,
          reason: 'waehrend der Kontrolle stehen Woerter da — ohne Schutz');

      // Ohne Antworten tut "Pruefen" nichts.
      await tippe(tester, pruefen);
      expect(probeFragen, findsNWidgets(3));

      // FALSCH: zurueck zur Liste, mit dem Hinweis.
      await beantworteProbe(tester, woerter, falsch: true);
      await tippe(tester, pruefen);
      expect(probeFragen, findsNothing);
      expect(find.text('YOUR 12 WORDS'), findsOneWidget,
          reason: 'nach einem Fehler gehoert die Liste wieder her');
      expect(probeFalsch, findsOneWidget);
      expect(secure, findsNothing);
      expect(st.frischePhrase, isNotNull);

      // Noch einmal, diesmal richtig.
      await tippe(tester, find.text('I WROTE THEM DOWN'));
      expect(probeFalsch, findsNothing);
      await beantworteProbe(tester, woerter);
      await tippe(tester, pruefen);
      expect(find.byKey(const ValueKey('probe-gut')), findsOneWidget);

      // DER FREIWILLIGE NAECHSTE SCHRITT, mit dem Weg dorthin.
      final vertrauen = find.byKey(const ValueKey('vertrauen-hinweis'));
      expect(vertrauen, findsOneWidget);
      expect(
          find.descendant(
              of: vertrauen,
              matching: find.textContaining('Settings › Identity & devices › Split your 12 words')),
          findsOneWidget,
          reason: 'der Hinweis sagt nicht, wo es die Vertrauenspersonen gibt');

      await tippe(tester, find.byKey(const ValueKey('probe-weiter')));
      expect(secure, findsOneWidget);
      expect(st.frischePhrase, isNull);
      expect(schutz.last, isFalse, reason: 'der Schutz blieb nach den Woertern');
      expect((await kern.getPreferences()).woerterPruefen, isFalse,
          reason: 'bestanden heisst: keine Erinnerung');
    });

    testWidgets('"SHOW THE WORDS AGAIN" UND DIE ZURUECK-GESTE fuehren zur '
        'Liste, ohne Fehler und ohne die App zu verlassen', (tester) async {
      await bisZuDenWoertern(tester);
      await tippe(tester, find.text('I WROTE THEM DOWN'));
      expect(probeFragen, findsNWidgets(3));

      await tippe(tester, find.byKey(const ValueKey('probe-liste')));
      expect(find.text('YOUR 12 WORDS'), findsOneWidget);
      expect(probeFalsch, findsNothing);

      await tippe(tester, find.text('I WROTE THEM DOWN'));
      expect(probeFragen, findsNWidgets(3));
      // Ob die App die Geste durchliesse (zurueck_test.dart, darfSchliessen).
      bool darfSchliessen() => (tester.widget(
              find.byKey(const Key('zurueckWaechter'))) as PopScope)
          .canPop;
      expect(darfSchliessen(), isFalse,
          reason: 'mitten in der Kontrolle haette die Geste die App beendet');
      await tester.binding.handlePopRoute();
      await warte(tester);
      expect(find.text('YOUR 12 WORDS'), findsOneWidget);
      expect(probeFragen, findsNothing);
    });

    testWidgets('AUCH AUF EINEM KLEINEN BILDSCHIRM (800x600) bleibt alles '
        'erreichbar', (tester) async {
      await tester.runAsync(() async => st.boot());
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
      await tester.tap(find.text('CREATE IDENTITY'));
      await warte(tester, 600);
      await woerterNotiert(tester);
      await warte(tester);
      expect(secure, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('"LATER" UND DIE ERINNERUNG', () {
    /// Ein neuer Start auf demselben "Geraet": neuer Kern mit der
    /// Identitaet und den Einstellungen des alten (die Speicherschicht
    /// prueft test/store/woerter_pruefen_einstellung_test.dart).
    Future<AppState> neustart(WidgetTester tester) async {
      final prefs = await kern.getPreferences();
      await tester.pumpWidget(const SizedBox());
      kern = FakeMessengerCore()..simulateExistingIdentity = true;
      await kern.setPreferences(prefs);
      final neu = AppState(kern);
      addTearDown(neu.dispose);
      await starte(tester, mit: neu);
      return neu;
    }

    testWidgets('"LATER" GEHT WEITER, merkt es sich, erinnert in diesem Lauf '
        'nicht und beim naechsten Start GENAU EINMAL', (tester) async {
      await bisZuDenWoertern(tester);
      await tippe(tester, find.text('I WROTE THEM DOWN'));
      expect(find.text(en('einstieg.probeSpaeterSub')), findsOneWidget,
          reason: 'es steht nicht da, was "Later" bedeutet');
      await tippe(tester, find.byKey(const ValueKey('probe-spaeter')));
      expect(secure, findsOneWidget);
      expect(st.frischePhrase, isNull);
      expect((await kern.getPreferences()).woerterPruefen, isTrue,
          reason: '"Later" wurde nicht gespeichert');

      // Weiter bis zu den Reitern: in DIESEM Lauf keine Erinnerung.
      await tippe(tester, find.text('SKIP FOR NOW'));
      await tippe(tester, find.byKey(const ValueKey('ohne-schutz-weiter')));
      await warte(tester);
      expect(erinnerung, findsNothing,
          reason: 'die Erinnerung kam gleich nach dem "Later"');

      // Naechster Start: die Erinnerung, und sie ist gleich verbraucht.
      final zweiter = await neustart(tester);
      expect(erinnerung, findsOneWidget);
      expect(zweiter.einstellungen.woerterPruefen, isFalse);
      expect((await kern.getPreferences()).woerterPruefen, isFalse,
          reason: '"einmal" heisst: beim Zeigen geloescht');
      await tippe(tester, find.byKey(const ValueKey('erinnerung-nein')));
      expect(erinnerung, findsNothing);
      expect(find.byKey(const ValueKey('probe-dialog')), findsNothing,
          reason: '"Not now" hat die Kontrolle trotzdem geoeffnet');

      // Und der Start danach fragt nicht mehr.
      await neustart(tester);
      expect(erinnerung, findsNothing, reason: 'die Erinnerung kam ein zweites Mal');
      // Bis der Verbindungsversuch der Attrappe ausgelaufen ist (900 ms in
      // fake_messenger_core.dart) — ein Timer, der den Test ueberlebt, gilt
      // flutter_test als Fehler.
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('"CHECK NOW": dieselbe Kontrolle im Dialog, unter Schutz; '
        'falsch zeigt die Liste, richtig den naechsten Schritt', (tester) async {
      kern.simulateExistingIdentity = true;
      await kern.setPreferences(
          const AppPreferences(woerterPruefen: true, blockScreenshots: false));
      await starte(tester);
      expect(erinnerung, findsOneWidget);
      expect(schutz.isEmpty || schutz.last == false, isTrue);

      await tippe(tester, find.byKey(const ValueKey('erinnerung-jetzt')));
      final dialog = find.byKey(const ValueKey('probe-dialog'));
      expect(dialog, findsOneWidget);
      expect(schutz.last, isTrue, reason: 'Woerter zur Wahl ohne Screenshot-Schutz');
      expect(probeFragen, findsNWidgets(3));
      final woerter = await kern.getRecoveryPhrase();

      await beantworteProbe(tester, woerter, falsch: true);
      await tippe(tester, pruefen);
      expect(probeFalsch, findsOneWidget);
      expect(find.descendant(of: dialog, matching: find.text('about')),
          findsOneWidget, reason: 'nach dem Fehler stehen die Woerter nicht da');

      await tippe(tester, find.byKey(const ValueKey('probe-nochmal')));
      expect(probeFragen, findsNWidgets(3));
      await beantworteProbe(tester, woerter);
      await tippe(tester, pruefen);
      expect(find.byKey(const ValueKey('probe-gut')), findsOneWidget);
      expect(find.byKey(const ValueKey('vertrauen-hinweis')), findsOneWidget);

      await tippe(tester, find.byKey(const ValueKey('probe-schliessen')));
      expect(dialog, findsNothing);
      expect(schutz.last, isFalse,
          reason: 'der Schutz blieb nach dem Dialog erzwungen');
    });
  });

  testWidgets('UEBER BITDM: Version und Webseite in den Einstellungen',
      (tester) async {
    kern.simulateExistingIdentity = true;
    await starte(tester);
    await tippe(tester, find.text('SETTINGS'));
    await oeffneGruppe(tester, 'ueber');
    final block = find.byKey(const ValueKey('ueber-bitdm'));
    await tester.ensureVisible(block);
    await warte(tester);
    expect(find.text('ABOUT BITDM'), findsOneWidget);
    expect(find.descendant(of: block, matching: find.text('BitDM · Version $appFassung')),
        findsOneWidget);
    await tippe(tester, find.descendant(of: block, matching: find.text('LEARN MORE')));
    expect(geoeffnet, [Uri.parse('https://bitdm.net/')]);
    expect(find.text(en('einstieg.seiteFehlt')), findsNothing);

    // Geht der Browser nicht auf, sagt die App es — und wo die Seite ist.
    seiteGeht = false;
    await tippe(tester, find.descendant(of: block, matching: find.text('LEARN MORE')));
    expect(find.text(en('einstieg.seiteFehlt')), findsOneWidget);
  });

  testWidgets('IM FENSTER: die Eingabetaste startet die Kontrolle, prueft erst '
      'mit allen Antworten und geht dann weiter', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async => st.boot());
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
      await tester.tap(find.text('CREATE IDENTITY'));
      await warte(tester, 600);
      final woerter = List.of(st.frischePhrase!);

      Future<void> eingabe() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await warte(tester);
      }

      await eingabe();
      expect(probeFragen, findsNWidgets(3), reason: 'Eingabe startet die Kontrolle nicht');
      await eingabe();
      expect(probeFragen, findsNWidgets(3), reason: 'Eingabe prueft ohne Antworten');

      await beantworteProbe(tester, woerter);
      await eingabe();
      expect(find.byKey(const ValueKey('probe-gut')), findsOneWidget);
      await eingabe();
      expect(secure, findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
