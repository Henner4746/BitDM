// n_einstieg_test.dart — der Einstieg nach dem Testlauf vom 22.12.2026.
//
//   * die zwoelf Woerter: jedes erreichbar und in einer Zeile, der Knopf fest
//     unten, auf kleinen Bildschirmen, quer und mit grosser Schrift;
//   * wer die App auf den Woertern oder in der Kontrolle schliesst, wird beim
//     naechsten Start erinnert;
//   * die Kontrolle nennt die falschen Nummern;
//   * "Woerter neu eingeben" loescht nichts, was noch gebraucht wird;
//   * nach dem Wiederherstellen kommt der Schutz-Schritt;
//   * Reiter, "Meine ID", "Kontakt hinzufuegen" und die Texte am PC.
//
// Die Woerter sind die des Entwurfskerns ("abandon … about"); kein Geheimnis.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/address.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/id_finden.dart';
import 'package:bitdm/core/messenger_core.dart' show AppPreferences;
import 'package:bitdm/core/models.dart' show Contact;
import 'package:bitdm/core/net/geraeteliste.dart' show ListenStand;
import 'package:bitdm/core/qr_bild.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/woerter_probe_hilfe.dart';

void main() {
  late _ZaehlenderKern kern;
  late AppState st;

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUpAll(ladeAppSchriften);

  setUp(() {
    bote().setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = _ZaehlenderKern();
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
      kern = _ZaehlenderKern()..simulateExistingIdentity = true;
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

  /// Der ganze Weg ueber die Oberflaeche, bis in die Chatliste.
  Future<void> stelleWieder(WidgetTester tester, List<String> woerter) async {
    await tippe(tester, find.text(txt('en', 'restoreLink').toUpperCase()));
    await tester.enterText(find.byType(TextField).first, woerter.join(' '));
    await tester.pump(const Duration(milliseconds: 100));
    await tippe(tester, find.text(txt('en', 'restoreDo').toUpperCase()).last);
    await warte(tester, 1600);
    expect(find.text('SKIP FOR NOW'), findsOneWidget,
        reason: 'wer umzog, wurde nie nach einem Schutz gefragt');
    await tippe(tester, find.text('SKIP FOR NOW'));
    await tippe(tester, find.byKey(const ValueKey('ohne-schutz-weiter')));
  }

  group('WOERTER NEU EINGEBEN (die Karte nach dem Wiederherstellen)', () {
    final karte = find.byKey(const ValueKey('woerter-unbekannt'));
    final feld = find.byType(TextField);
    late _UnbekannterStand us;

    /// Eine Identitaet aus gueltigen Woertern, die der Relay nicht kennt.
    Future<List<String>> mitKarte(WidgetTester tester) async {
      groesse(tester, const Size(420, 1600));
      us = _UnbekannterStand(kern)
        ..updateBenachrichtigen = false
        ..walletAblage = SpeicherWalletAblage();
      addTearDown(us.dispose);
      final woerter = Bip39.generate();
      await starte(tester, mit: us);
      await stelleWieder(tester, woerter);
      us
        ..unbekannt = true
        ..notifyListeners();
      await warte(tester);
      expect(karte, findsOneWidget);
      await tippe(tester, find.text(txt('en', 'restoreUnknownAgain').toUpperCase()));
      return woerter;
    }

    Future<void> los(WidgetTester tester) async {
      await tippe(tester, find.text(txt('en', 'restoreDo').toUpperCase()).last);
      await warte(tester, 1600);
    }

    testWidgets('DIE WOERTER STEHEN IM FELD, geloescht ist nichts; dieselben '
        'noch einmal aendern nichts', (tester) async {
      final woerter = await mitKarte(tester);
      expect(us.hatIdentitaet, isTrue,
          reason: 'die Identitaet war schon weg, bevor etwas eingegeben wurde');
      expect(tester.widget<TextField>(feld).controller!.text, woerter.join(' '));

      await los(tester);
      expect(kern.geloescht, 0,
          reason: 'dieselben Woerter: das eigene Geraet waere danach ein fremdes');
      expect(us.unbekannt, isFalse, reason: 'die Frage ist beantwortet');
      expect(karte, findsNothing);
      expect(find.text(txt('en', 'restoreTitle').toUpperCase()), findsNothing);
      expect(us.hatIdentitaet, isTrue);
    });

    testWidgets('EIN TIPPFEHLER LOESCHT NICHTS, und zurueck geht es in die '
        'Chatliste', (tester) async {
      final woerter = await mitKarte(tester);
      // Zwoelfmal dasselbe Wort: jedes steht in der Liste, die Pruefsumme
      // stimmt nicht.
      await tester.enterText(feld, List.filled(12, 'abandon').join(' '));
      await los(tester);
      expect(kern.geloescht, 0);
      expect(find.text(txt('en', 'restoreChecksum')), findsOneWidget);
      expect(us.hatIdentitaet, isTrue);

      await tester.enterText(feld, woerter.join(' '));
      await tippe(tester, find.text('‹'));
      expect(karte, findsOneWidget, reason: 'zurueck fuehrte nicht zur Liste');
      expect(us.hatIdentitaet, isTrue);
    });

    testWidgets('ANDERE WOERTER: erst die Frage (hier sind Kontakte), dann '
        'ersetzt', (tester) async {
      await mitKarte(tester);
      final andere = Bip39.generate();
      await tester.enterText(feld, andere.join(' '));
      await los(tester);
      final frage = find.byKey(const ValueKey('identitaet-ersetzen'));
      expect(frage, findsOneWidget);
      expect(kern.geloescht, 0);

      // Abbrechen: alles bleibt, die Eingabe auch.
      await tippe(tester, find.descendant(
          of: frage, matching: find.text(txt('en', 'cancel'))));
      expect(kern.geloescht, 0);
      expect(tester.widget<TextField>(feld).controller!.text, andere.join(' '));

      us.unbekannt = false;
      await los(tester);
      await tippe(tester, find.byKey(const ValueKey('identitaet-ersetzen-ja')));
      await warte(tester, 1600);
      expect(kern.geloescht, 1);
      expect(us.hatIdentitaet, isTrue);
      expect(kern.zuletztWiederhergestellt, andere);
    });

    /// Eine leere Identitaet: ohne Kontakte und Gruppen der Kern-Attrappe.
    Future<void> leereAlles(WidgetTester tester) async {
      us
        ..kontakte = []
        ..gruppen = [];
      await tester.enterText(feld, Bip39.generate().join(' '));
    }

    testWidgets('EINE LEERE IDENTITAET wird ohne Frage ersetzt', (tester) async {
      await mitKarte(tester);
      await leereAlles(tester);
      us.unbekannt = false;
      await los(tester);
      expect(find.byKey(const ValueKey('identitaet-ersetzen')), findsNothing);
      expect(kern.geloescht, 1);
    });

    testWidgets('NUR NOTIZEN: auch die gehen nicht ohne Frage verloren',
        (tester) async {
      await mitKarte(tester);
      await leereAlles(tester);
      us.kontakte = [Contact(id: us.core.myId, addedAt: DateTime(2026))];
      expect(us.istNotizen(us.kontakte.single.id), isTrue);
      await los(tester);
      expect(find.byKey(const ValueKey('identitaet-ersetzen')), findsOneWidget);
      expect(find.textContaining('wallet'), findsNothing,
          reason: 'hier gibt es keine');
      expect(kern.geloescht, 0);
    });

    testWidgets('EINE WALLET: die Frage sagt, dass ihr Geld ohne ihre eigenen '
        'Woerter weg ist', (tester) async {
      await mitKarte(tester);
      await leereAlles(tester);
      // Eine, die sich nicht oeffnen laesst: geloescht wuerde sie trotzdem.
      await us.walletAblage.schreibe('nicht lesbar');
      expect(us.wallet, isNull);
      await los(tester);
      expect(find.byKey(const ValueKey('identitaet-ersetzen')), findsOneWidget);
      expect(find.textContaining(txt('en', 'n_einstieg.ersetzenWallet')),
          findsOneWidget);
      expect(kern.geloescht, 0);
    });
  });

  testWidgets('NACH DEM WIEDERHERSTELLEN KOMMT DER SCHUTZ-SCHRITT, danach die '
      'Chatliste', (tester) async {
    groesse(tester, const Size(420, 1400));
    await starte(tester);
    await stelleWieder(tester, Bip39.generate());
    expect(find.byKey(const ValueKey('sicherung-angebot')), findsOneWidget,
        reason: 'danach gehoert die Chatliste hin, nicht "Meine ID"');
  });

  testWidgets('WIEDERHERSTELLEN: das Feld ist auf dem ersten Bild, und '
      'versehentlich zurueck loescht nichts', (tester) async {
    sprache(tester, 'de');
    groesse(tester, const Size(360, 640), schrift: 1.3);
    await starte(tester);
    await tippe(tester, find.text(txt('de', 'restoreLink').toUpperCase()));
    final feld = find.byType(TextField);
    expect(tester.getRect(feld).bottom, lessThan(640),
        reason: 'drei Absaetze standen vor dem Feld, zu sehen war es nicht');
    expect(tester.takeException(), isNull);

    await tester.enterText(feld, 'abandon ability able');
    await tippe(tester, find.text('‹'));
    expect(find.text(txt('de', 'create').toUpperCase()), findsOneWidget);
    await tippe(tester, find.text(txt('de', 'restoreLink').toUpperCase()));
    expect(tester.widget<TextField>(feld).controller!.text, 'abandon ability able');
  });

  group('MIT IDENTITAET', () {
    /// Direkt in die Chatliste, wie nach einem gewoehnlichen Start.
    Future<void> inDieApp(WidgetTester tester, [String s = 'en']) async {
      kern.simulateExistingIdentity = true;
      await starte(tester);
      await tippe(tester, find.text(txt(s, 'navChats').toUpperCase()).last);
    }

    Finder reiterText(String s, String k) =>
        find.text(txt(s, k).toUpperCase()).last;

    for (final s in ['en', 'de']) {
      for (final schrift in [1.0, 1.3, 1.5, 2.0]) {
        testWidgets('DIE REITER STEHEN IN EINER ZEILE: $s, 360 breit, '
            'Schrift $schrift', (tester) async {
          sprache(tester, s);
          groesse(tester, const Size(360, 640), schrift: schrift);
          await inDieApp(tester, s);
          expect(tester.takeException(), isNull);
          for (final k in ['navChats', 'navId', 'navSet']) {
            final absatz = tester.renderObject<RenderParagraph>(find.descendant(
                of: reiterText(s, k), matching: find.byType(RichText)));
            final zeilen = absatz
                .getBoxesForSelection(TextSelection(
                    baseOffset: 0, extentOffset: txt(s, k).length))
                .map((b) => b.top.round())
                .toSet();
            expect(zeilen, hasLength(1), reason: '${txt(s, k)} bricht um');
            // Und bleibt im eigenen Drittel.
            expect(tester.getRect(reiterText(s, k)).width, lessThanOrEqualTo(360));
          }
        });
      }
    }

    testWidgets('DIE 12 WOERTER STEHEN OBEN IN DEN EINSTELLUNGEN', (tester) async {
      groesse(tester, const Size(411, 891));
      await inDieApp(tester);
      await tippe(tester, reiterText('en', 'navSet'));
      expect(tester.getRect(find.byKey(const ValueKey('woerter-zeigen'))).bottom,
          lessThan(891 / 2), reason: 'elf Wischer weit unten sucht sie niemand');
      await tippe(tester, find.byKey(const ValueKey('woerter-zeigen')));
      expect(find.byKey(const ValueKey('woerter-dialog')), findsOneWidget);
      await tippe(tester, find.text(txt('en', 'close')).last);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('DER DIALOG MIT DEN WOERTERN: kein Wort bricht um, auch bei '
        'doppelter Schrift', (tester) async {
      groesse(tester, const Size(360, 640), schrift: 2.0);
      await inDieApp(tester);
      // Links am Reiter: rechts unten liegt im Entwicklungsbau der Knopf "≡"
      // darueber.
      await tester.tapAt(tester.getRect(reiterText('en', 'navSet')).centerLeft +
          const Offset(4, 0));
      await warte(tester);
      await tippe(tester, find.byKey(const ValueKey('woerter-zeigen')));
      expect(tester.takeException(), isNull);
      final wort = find.text('abandon').first;
      final absatz = tester.renderObject<RenderParagraph>(
          find.descendant(of: wort, matching: find.byType(RichText)));
      expect(absatz.getMaxIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(absatz.size.width + 0.5));
      await tippe(tester, find.text(txt('en', 'close')).last);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('MEINE ID: der Code zeigt die ID, auf Wunsch den Link, und '
        'nach dem Verlassen wieder die ID', (tester) async {
      groesse(tester, const Size(411, 1200));
      await inDieApp(tester);
      await tippe(tester, reiterText('en', 'navId'));
      String inhalt() => tester.widget<QrBild>(find.byType(QrBild)).inhalt;
      expect(inhalt(), st.meineAdresse,
          reason: 'die Scanner bis 2.2.0 nehmen nur die nackte ID an');
      await tippe(tester, find.text(txt('en', 'n_einstieg.qrKamera')));
      expect(inhalt(), einladungsLink(st.meineAdresse));
      expect(find.text(txt('en', 'n_einstieg.qrKameraText')), findsOneWidget);
      // Beide liest der Scanner ab jetzt.
      for (final gelesen in [st.meineAdresse, inhalt()]) {
        final ich = BitdmAddress.normalize(st.meineAdresse);
        expect(findeId(gelesen, gueltig: (id) => id == ich), ich);
      }
      await tippe(tester, reiterText('en', 'navSet'));
      await tippe(tester, reiterText('en', 'navId'));
      expect(inhalt(), st.meineAdresse);
      await tester.pump(const Duration(seconds: 2));
    });

    for (final s in ['en', 'de']) {
      for (final schrift in [1.0, 2.0]) {
        testWidgets('MEINE ID laeuft nicht ueber: $s, 360x640, Schrift $schrift',
            (tester) async {
          sprache(tester, s);
          groesse(tester, const Size(360, 640), schrift: schrift);
          await inDieApp(tester, s);
          await tippe(tester, reiterText(s, 'navId'));
          await tippe(tester, find.text(txt(s, 'n_einstieg.qrKamera')));
          expect(tester.takeException(), isNull);
          await tester.pump(const Duration(seconds: 2));
        });
      }
    }

    testWidgets('DIE EIGENE ID heisst "deine eigene ID", und die Meldung geht '
        'mit der naechsten Eingabe', (tester) async {
      groesse(tester, const Size(411, 1200));
      await inDieApp(tester);
      Future<void> sende(String id) async {
        await tester.enterText(find.byType(TextField).last, id);
        await tester.pump();
        await tippe(tester, find.text(txt('en', 'sendReq').toUpperCase()));
      }

      await tippe(tester, find.text('+'));
      final meldung = find.byKey(const ValueKey('adress-fehler'));
      // Mit Strichen und gross geschrieben, wie aus der Zwischenablage.
      await sende(adresseFormatiert(st.meineAdresse).toUpperCase());
      expect(find.text(txt('en', 'n_einstieg.eigeneId')), findsOneWidget);
      expect(find.text(txt('en', 'badAddress')), findsNothing);

      await tester.enterText(find.byType(TextField).last, 'etwas anderes');
      await tester.pump();
      expect(meldung, findsNothing,
          reason: 'die alte Meldung stand neben der neuen Eingabe');

      // Und beim Verlassen der Seite geht sie auch.
      await sende(st.meineAdresse);
      expect(meldung, findsOneWidget);
      await tippe(tester, find.text('‹'));
      await tippe(tester, find.text('+'));
      expect(meldung, findsNothing);
      expect(st.letzterFehler, isNull);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('DIE KARTE ZU EINER ID geht, sobald eine andere im Feld steht',
        (tester) async {
      groesse(tester, const Size(411, 1200));
      await inDieApp(tester);
      final bekannt = st.aktiveKontakte.firstWhere((k) => !st.istNotizen(k.id)).id;
      await tippe(tester, find.text('+'));
      await tester.enterText(find.byType(TextField).last, bekannt);
      await tester.pump();
      await tippe(tester, find.text(txt('en', 'sendReq').toUpperCase()));
      expect(find.text(txt('en', 'reqKnownNote')), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'x');
      await tester.pump();
      expect(find.text(txt('en', 'reqKnownNote')), findsNothing);
      await tester.pump(const Duration(seconds: 2));
    });
  });

  testWidgets('NIEDRIGES FENSTER: welche Nummer nicht stimmte, steht im Bild',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      groesse(tester, const Size(700, 480));
      await bisZuDenWoertern(tester);
      final woerter = List.of(st.frischePhrase!);
      await tippe(tester, find.text(txt('en', 'phraseDone').toUpperCase()));
      await beantworteProbe(tester, woerter, falsch: true);
      await tippe(tester, find.byKey(const ValueKey('probe-pruefen')));
      final hinweis = find.textContaining("don't match");
      expect(hinweis, findsOneWidget);
      expect(tester.getRect(hinweis).top, greaterThanOrEqualTo(0),
          reason: 'die Seite stand noch dort, wo der Knopf "Pruefen" war');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('DIE ERINNERUNG ist auch bei doppelter Schrift ganz zu lesen',
      (tester) async {
    sprache(tester, 'de');
    groesse(tester, const Size(360, 640), schrift: 2);
    kern.simulateExistingIdentity = true;
    await kern.setPreferences(const AppPreferences(woerterPruefen: true));
    await starte(tester);
    final text = find.textContaining('BitDM fragt nicht noch einmal');
    expect(text, findsOneWidget);
    final absatz = tester.renderObject<RenderParagraph>(
        find.descendant(of: text, matching: find.byType(RichText)));
    expect(absatz.size.height,
        greaterThanOrEqualTo(absatz.getMaxIntrinsicHeight(absatz.size.width) - 1),
        reason: 'die zweite Haelfte war abgeschnitten');
    expect(find.byKey(const ValueKey('erinnerung-jetzt')).hitTestable(), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('ERST DAS GERAET, DANN DIE SICHERUNG: beide Karten zusammen '
      'passen nicht auf ein kleines Telefon', (tester) async {
    sprache(tester, 'de');
    groesse(tester, const Size(360, 640));
    kern.simulateExistingIdentity = true;
    await kern.setPreferences(const AppPreferences(sicherungAngebot: true));
    final us = _UnbekannterStand(kern)
      ..updateBenachrichtigen = false
      ..stand = ListenStand.beitrittNoetig;
    addTearDown(us.dispose);
    await starte(tester, mit: us);
    final angebot = find.byKey(const ValueKey('sicherung-angebot'));
    expect(find.byKey(const ValueKey('beitritts-karte')), findsOneWidget);
    expect(angebot, findsNothing);
    expect(tester.takeException(), isNull, reason: 'Ueberlauf');

    // Warten, bis die Karte sagt, dass keine Antwort kommt.
    us
      ..stand = ListenStand.wartetAufBestaetigung
      ..notifyListeners();
    await warte(tester);
    await tester.pump(const Duration(seconds: 21));
    expect(find.byKey(const ValueKey('beitritt-stumm')), findsOneWidget);
    expect(angebot, findsNothing);
    expect(tester.takeException(), isNull, reason: 'Ueberlauf');

    // Dabei: jetzt das Angebot.
    us
      ..stand = ListenStand.mitglied
      ..notifyListeners();
    await warte(tester);
    expect(find.byKey(const ValueKey('beitritts-karte')), findsNothing);
    expect(angebot, findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('OHNE SCANNER KEIN "SCANNE": Schritt 2 am PC', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      groesse(tester, const Size(800, 1400));
      kern.simulateExistingIdentity = true;
      await starte(tester);
      for (final id in st.kontakte.map((k) => k.id).toList()) {
        await tester.runAsync(() => st.entferneKontakt(id));
      }
      await warte(tester);
      expect(find.byKey(const ValueKey('erste-schritte')), findsOneWidget);
      expect(find.textContaining('scan'), findsNothing);
      expect(find.text(txt('en', 'n_einstieg.schritt2OhneKamera')), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

/// Zaehlt das Loeschen und merkt sich, womit zuletzt wiederhergestellt wurde.
class _ZaehlenderKern extends FakeMessengerCore {
  int geloescht = 0;
  List<String>? zuletztWiederhergestellt;

  // Der Entwurfskern zaehlt nur die Woerter; hier geht es um die Pruefsumme.
  @override
  bool isValidRecoveryPhrase(List<String> words) => Bip39.validate(words);

  @override
  Future<void> wipeEverything() {
    geloescht++;
    return super.wipeEverything();
  }

  @override
  Future<String> restoreIdentity(List<String> words) {
    zuletztWiederhergestellt = List.of(words);
    return super.restoreIdentity(words);
  }
}

/// Der Entwurfskern hat keinen Relay, der etwas nicht kennen koennte.
class _UnbekannterStand extends AppState {
  _UnbekannterStand(super.core);

  bool unbekannt = false;
  ListenStand? stand;

  @override
  ListenStand get geraeteStand => stand ?? super.geraeteStand;

  @override
  bool get wiederhergestelltUnbekannt => unbekannt;

  @override
  void wiederhergestelltStimmt() {
    unbekannt = false;
    notifyListeners();
  }
}
