// browser_start_test.dart — der Einstieg im Browser, so wie ihn ein iPhone sieht
// (Nachttest vom 22.12.2026, k4-browser-iphone; drei Schritte seit 27.12.2026).
//
//   * nach einem Verlust sagt Schritt 1, dass es hier schon jemanden gab;
//   * "Los geht’s" liegt im Bild, nicht anderthalb Bildschirme tief;
//   * SCHRITT 2 sagt in einem Satz, dass ohne App-Passwort nach dem Neuladen
//     alles weg ist, und bietet es an;
//   * wer es auslaesst, sieht ueber den Chats die Karte, die nicht weggeht;
//   * nach dem Wiederherstellen ist das Passwort eine eigene Seite, ohne geht
//     es dort nur mit Rueckfrage;
//   * jeder Bildschirm faengt oben an.
//
// kIsWeb ist hier immer false; die Weiche ist core/browser/im_browser.dart.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/einladung_eingang.dart';
import 'package:bitdm/core/errors.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/key_vault.dart';
import 'package:bitdm/core/lock/passwort_staerke.dart';
import 'package:bitdm/core/lock/unlock_factor.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/home/ios_hinweis.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/echte_schriften.dart';
import '../support/woerter_probe_hilfe.dart';

/// Gibt vor, dass noch Daten daliegen, bis jemand zugestimmt hat.
class _Kern extends FakeMessengerCore {
  bool alteDaten = false;
  int angelegt = 0;

  @override
  Future<List<String>> createIdentity() async {
    if (alteDaten && ++angelegt == 1) throw const AlteDatenException();
    return super.createIdentity();
  }
}

/// Mit App-Passwort, aber ohne Argon2id: hier geht es um die Oberflaeche.
class _Zustand extends AppState {
  _Zustand(super.core);
  int festgelegt = 0;

  @override
  Future<void> fuegePasswortHinzu(String passwort) async {
    if (stufeFuerPasswort(passwort) == PasswortStufe.schwach) {
      throw const WeakPassphraseException(10, 60);
    }
    festgelegt++;
    faktoren = [
      KeySlot(
        id: 'eins',
        kind: UnlockFactorKind.passphrase,
        label: 'Passwort',
        createdAt: 1000,
        nonce: Uint8List(12),
        cipherText: Uint8List(16),
        mac: Uint8List(16),
      ),
    ];
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ladeAppSchriften);

  late _Kern kern;
  late _Zustand st;
  String? ablage;

  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    imBrowserFuerTests = true;
    ablage = null;
    bote.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    bote.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') {
        ablage = (c.arguments as Map)['text'] as String?;
      }
      if (c.method == 'Clipboard.getData') return {'text': ablage};
      return null;
    });
    kern = _Kern();
    st = _Zustand(kern)..updateBenachrichtigen = false;
  });

  tearDown(() {
    imBrowserFuerTests = null;
    speicherZusage.value = null;
    bote.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    bote.setMockMethodCallHandler(SystemChannels.platform, null);
    st.dispose();
  });

  Finder s(String k) => find.byKey(ValueKey(k));
  String txt(String sprache, String k) => textFuer(sprache, k);
  Finder knopf(String sprache, String k) => find.text(txt(sprache, k).toUpperCase());

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Future<void> starte(WidgetTester tester,
      {Size groesse = const Size(393, 659),
      double schrift = 1.0,
      String sprache = 'de',
      bool alteDaten = false,
      Einladungseingang? einladungen}) async {
    kern.alteDaten = alteDaten;
    tester.view
      ..physicalSize = groesse
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = schrift;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(() async {
      await st.boot();
      st.einstellungen = st.einstellungen.copyWith(sprache: sprache);
    });
    // Was der echte Kern beim Start in IndexedDB findet.
    st.alteDaten = alteDaten;
    await tester.pumpWidget(BitApp(state: st, einladungen: einladungen));
    await warte(tester);
    st.einstellungen = st.einstellungen.copyWith(sprache: sprache);
    st.alteDaten = alteDaten;
    st.notifyListeners();
    await warte(tester);
  }

  /// Schritt 2: die zwoelf Woerter.
  Future<void> bisZuDenWoertern(WidgetTester tester,
      {Size groesse = const Size(393, 659), double schrift = 1.0}) async {
    await starte(tester, sprache: 'en', groesse: groesse, schrift: schrift);
    await tester.ensureVisible(knopf('en', 'create'));
    await tester.pump();
    await tester.tap(knopf('en', 'create'));
    await warte(tester, 1200);
    expect(s('schritt-2'), findsOneWidget);
  }

  /// Wiederherstellen fuehrt im Browser zur Seite mit dem Passwort.
  Future<void> bisPasswort(WidgetTester tester,
      {Size groesse = const Size(393, 659), double schrift = 1.0}) async {
    await starte(tester, sprache: 'en', groesse: groesse, schrift: schrift);
    await tester.ensureVisible(knopf('en', 'restoreLink'));
    await tester.pump();
    await tester.tap(knopf('en', 'restoreLink'));
    await warte(tester);
    await tester.enterText(find.byType(TextField).first, Bip39.generate().join(' '));
    await tester.pump();
    final los = knopf('en', 'restoreDo').last;
    await tester.ensureVisible(los);
    await tester.pump();
    await tester.tap(los);
    await warte(tester, 1600);
    expect(s('browser-schutz'), findsOneWidget);
  }

  /// Ob [f] ganz im sichtbaren Bild liegt.
  void imBild(WidgetTester tester, Finder f) {
    final r = tester.getRect(f);
    final h = tester.view.physicalSize.height;
    expect(r.top >= 0 && r.bottom <= h, isTrue, reason: '$f liegt bei $r, Bild $h');
  }

  group('Startseite', () {
    testWidgets('AUF DEM IPHONE LIEGT "IDENTITAET ERSTELLEN" IM BILD', (tester) async {
      await starte(tester);
      imBild(tester, knopf('de', 'create'));
      imBild(tester, knopf('de', 'restoreLink'));
      expect(find.textContaining('Offline möglich'), findsNothing);
      expect(s('alte-daten-hinweis'), findsNothing);
    });

    testWidgets('NACH DEM VERLUST: es gab hier schon jemanden, Woerter zuerst', (tester) async {
      await starte(tester, alteDaten: true);
      expect(find.text(txt('de', 'n_browser.verlust')), findsOneWidget);
      // Auf dem Home-Bildschirm laegen die alten Daten nicht.
      expect(find.byKey(const ValueKey('ios-home-hinweis')), findsNothing);
      expect(txt('de', 'n_browser.verlust'), contains('deine frühere Identität'));
      expect(txt('de', 'n_browser.verlust'), contains('zwölf Wörter'));
      imBild(tester, s('alte-daten-hinweis'));
      expect(knopf('de', 'create'), findsNothing,
          reason: 'sonst legt man ahnungslos eine zweite an');
      await tester.tap(knopf('de', 'n_sicher.mitWoertern'));
      await warte(tester);
      expect(knopf('de', 'restoreDo'), findsOneWidget);
      // Dort nicht zugleich "sind danach wieder da" und "kommen nicht mit".
      expect(find.text(txt('de', 'n_sicher.alteDatenWoerter')), findsOneWidget);
      expect(find.text(txt('de', 'n_einstieg.wiederherstellen')), findsNothing);
    });

    testWidgets('"Neu anfangen" loescht erst nach einem Ja', (tester) async {
      await starte(tester, alteDaten: true);
      // Der Verweis ist so breit wie sein Text, nicht wie die Zeile.
      final neu = find.descendant(
          of: s('browser-neu-anfangen'), matching: find.byType(Text));
      await tester.tap(neu);
      await warte(tester);
      expect(s('alte-daten-frage'), findsOneWidget);
      expect(find.text(txt('de', 'n_sicher.alteDatenTitel')), findsOneWidget);
      await tester.tap(find.text(txt('de', 'cancel')));
      await warte(tester);
      expect(st.hatIdentitaet, isFalse);
      expect(kern.angelegt, 1);

      kern.angelegt = 0;
      await tester.tap(neu);
      await warte(tester);
      await tester.tap(s('alte-daten-loeschen'));
      await warte(tester, 1200);
      expect(st.hatIdentitaet, isTrue);
    });

    testWidgets('Eingabetaste nach dem Verlust: zu den Woertern, nicht "neu"', (tester) async {
      await starte(tester, alteDaten: true);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await warte(tester);
      expect(knopf('de', 'restoreDo'), findsOneWidget);
      expect(kern.angelegt, 0);
    });

    // Funktionstest vom 25.12.2026, B-006: der Browser verweigert die
    // Zwischenablage, und "Einfuegen" tat wortlos nichts.
    testWidgets('EINFUEGEN DER WOERTER SAGT, WENN NICHTS KOMMT', (tester) async {
      await starte(tester);
      await tester.tap(knopf('de', 'restoreLink'));
      await warte(tester);
      bote.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'Clipboard.getData') {
          throw PlatformException(code: 'paste_fail');
        }
        return null;
      });
      final einfuegen = knopf('de', 'paste');
      await tester.ensureVisible(einfuegen);
      await tester.tap(einfuegen);
      await warte(tester);
      expect(find.text(txt('de', 'n_einstieg.ablageNichts')), findsOneWidget);

      bote.setMockMethodCallHandler(SystemChannels.platform,
          (c) async => c.method == 'Clipboard.getData' ? {'text': ' eins zwei '} : null);
      await tester.tap(einfuegen);
      await warte(tester);
      expect(find.text(txt('de', 'n_einstieg.ablageNichts')), findsNothing);
      expect(find.text('eins zwei'), findsOneWidget);
    });

    testWidgets('vom Home-Bildschirm: der Einladungslink laesst sich in Schritt 3 einfuegen',
        (tester) async {
      await bisZuDenWoertern(tester);
      await woerterNotiert(tester);
      await warte(tester);
      expect(knopf('en', 'n_einstieg.idOderLink'), findsOneWidget);
      ablage = einladungsLink('abcdefghijklmnopqrstuvwxyz0123456789');
      await tester.ensureVisible(s('erstkontakt-id'));
      await tester.tap(s('erstkontakt-id'));
      await warte(tester);
      await tester.tap(knopf('en', 'paste'));
      await warte(tester);
      expect(
          tester.widget<TextField>(s('neue-id')).controller!.text.replaceAll('-', '').toLowerCase(),
          'abcdefghijklmnopqrstuvwxyz0123456789');
      await tester.pump(const Duration(seconds: 5));
    });

    for (final sprache in ['de', 'en']) {
      for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
        for (final schrift in [1.0, 1.5, 2.0]) {
          testWidgets('kein Ueberlauf: $sprache ${groesse.width}x${groesse.height} x$schrift',
              (tester) async {
            await starte(tester,
                sprache: sprache,
                groesse: groesse,
                schrift: schrift,
                alteDaten: schrift == 2.0);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  });

  group('Der Hinweis "zuerst auf den Home-Bildschirm"', () {
    testWidgets('mit Knopf: kopiert, sagt es, bleibt stehen', (tester) async {
      var kopiert = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: IosHinweis(
            text: 'Hinweistext',
            schliessenText: 'zu',
            fuellung: Colors.black,
            rand: Colors.white,
            schrift: Colors.white,
            noetig: () => true,
            merken: () {},
            knopf: 'Einladung kopieren',
            knopfDanach: 'Kopiert',
            beiKnopf: () => kopiert++,
          ),
        ),
      ));
      await tester.tap(find.text('Einladung kopieren'));
      await tester.pump();
      expect(kopiert, 1);
      expect(find.text('Kopiert'), findsOneWidget);
      expect(find.text('Hinweistext'), findsOneWidget);
    });

    testWidgets('GESCHLOSSEN BLEIBT ER WEG, ABER NICHT NACH DEM LOESCHEN: Panik-Wort und Loeschen '
        'fuehren auf die Startseite einer frischen Installation', (tester) async {
      var geschlossen = false;
      st
        ..homeHinweisNoetig = (() => !geschlossen)
        ..homeHinweisMerken = (() => geschlossen = true)
        ..homeHinweisVergessen = (() => geschlossen = false);
      final hinweis = s('ios-home-hinweis');
      for (final still in [false, true]) {
        await starte(tester, sprache: 'en');
        expect(hinweis, findsOneWidget);
        await tester.ensureVisible(s('ios-home-hinweis-zu'));
        await tester.pump();
        await tester.tap(s('ios-home-hinweis-zu'));
        await warte(tester);
        expect(hinweis, findsNothing);
        expect(geschlossen, isTrue);

        await tester.ensureVisible(knopf('en', 'create'));
        await tester.pump();
        await tester.tap(knopf('en', 'create'));
        await warte(tester, 1200);
        await bisInDieChats(tester);
        await warte(tester);
        await tester.runAsync(() => st.allesLoeschen(still: still));
        await warte(tester);
        expect(s('schritt-1'), findsOneWidget);
        expect(hinweis, findsOneWidget, reason: 'still=$still: der Vermerk hat das Loeschen ueberlebt');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      }
    });

    test('die Handlung und die Folge, das Uebrige steht in der Hilfe', () {
      for (final (sprache, wort, tage) in [
        ('de', 'Zum Home-Bildschirm', '7 Tage'),
        ('en', 'Add to Home Screen', '7 days'),
      ]) {
        expect(txt(sprache, 'web_einstieg.homeHinweis'), allOf(contains(wort), contains(tage)));
        final hilfe = textFuer(sprache, 'hilfe.hintergrund.antwort', browser: true);
        expect(hilfe, allOf(contains('Safari'), contains(tage), contains('Dock'), contains('macOS')));
      }
    });
  });

  // Der Merker "Woerter noch nicht geprueft" liegt im Browser in der alten
  // Datenbank und kam mit ihr zurueck: gerade eingetippt, gleich gefragt.
  test('nach dem Zurueckholen fragt niemand mehr nach den 12 Woertern', () async {
    for (final lagNochHier in [true, false]) {
      final k = _Kern();
      final z = _Zustand(k)..updateBenachrichtigen = false;
      await z.boot();
      await k.setPreferences(
          (await k.getPreferences()).copyWith(woerterPruefen: true));
      z.alteDaten = lagNochHier;
      expect(await z.identitaetWiederherstellen(Bip39.generate()), isTrue);
      final p = await k.getPreferences();
      expect(p.woerterPruefen, isFalse);
      // "Hast du eine Sicherung?" nur, wenn hier wirklich nichts mehr lag.
      expect(p.sicherungAngebot, !lagNochHier);
      z.dispose();
    }
  });

  group('Schritt 2 und das App-Passwort', () {
    testWidgets('EIN SATZ UND EIN KNOPF, danach bleiben die Woerter stehen', (tester) async {
      await bisZuDenWoertern(tester);
      expect(find.text(txt('en', 'n_einstieg.s2Passwort')), findsOneWidget);
      await tester.ensureVisible(s('einstieg-passwort'));
      await tester.pump();
      await tester.tap(s('einstieg-passwort'));
      await warte(tester);
      await tester.enterText(s('passwort-eins'), 'Schwert Erste Garten Wert');
      await tester.enterText(s('passwort-zwei'), 'Schwert Erste Garten Wert');
      await tester.pump();
      final los = knopf('en', 'add');
      await tester.ensureVisible(los);
      await tester.tap(los);
      await warte(tester);
      expect(st.festgelegt, 1);
      expect(s('schritt-2'), findsOneWidget, reason: 'die Woerter sind noch nicht notiert');
      expect(find.text(txt('en', 'n_browser.passwortDa')), findsOneWidget);
      await woerterNotiert(tester);
      await warte(tester);
      await tester.ensureVisible(s('erstkontakt-weiter'));
      await tester.tap(s('erstkontakt-weiter'));
      await warte(tester);
      expect(s('ohne-passwort'), findsNothing);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('OHNE PASSWORT WEITER: keine Rueckfrage, aber die Karte ueber den Chats bleibt',
        (tester) async {
      await bisZuDenWoertern(tester);
      await bisInDieChats(tester, spaeter: true);
      await warte(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(s('ohne-passwort'), findsOneWidget);
      expect(find.descendant(of: s('ohne-passwort'), matching: s('karte-zu')), findsNothing,
          reason: 'sie laesst sich nicht wegtippen');
      expect(find.text(txt('en', 'webVolatile')), findsOneWidget);
      expect(s('woerter-karte'), findsOneWidget);
      // Die ruhige Karte der App waere hier zu leise.
      expect(s('schutz-karte'), findsNothing);
      await tester.pump(const Duration(seconds: 2));
    });
  });

  group('Der Passwort-Schritt nach dem Wiederherstellen', () {
    testWidgets('DAS FELD STEHT GLEICH DA, und danach geht es weiter', (tester) async {
      await bisPasswort(tester);
      imBild(tester, s('passwort-eins'));
      await tester.enterText(s('passwort-eins'), 'Schwert Erste Garten Wert');
      await tester.enterText(s('passwort-zwei'), 'Schwert Erste Garten Wert');
      await tester.pump();
      final los = knopf('en', 'n_browser.passwortKnopf');
      await tester.ensureVisible(los);
      await tester.tap(los);
      await tester.pump();
      expect(knopf('en', 'n_browser.passwortLaeuft'), findsOneWidget,
          reason: 'Argon2id haelt den Browser ein paar Sekunden an');
      await warte(tester);
      expect(st.festgelegt, 1);
      expect(s('browser-schutz'), findsNothing);
    });

    testWidgets('"ZURUECK", WAEHREND ES FESTGELEGT WIRD: keine Frage ueber der fertigen App',
        (tester) async {
      await bisPasswort(tester);
      await tester.enterText(s('passwort-eins'), 'Schwert Erste Garten Wert');
      await tester.enterText(s('passwort-zwei'), 'Schwert Erste Garten Wert');
      await tester.pump();
      await tester.ensureVisible(knopf('en', 'n_browser.passwortKnopf'));
      await tester.pump();
      await tester.tap(knopf('en', 'n_browser.passwortKnopf'));
      await tester.pump(const Duration(milliseconds: 10));
      expect(st.festgelegt, 0, reason: 'Voraussetzung: es laeuft noch');
      await tester.binding.handlePopRoute();
      await warte(tester, 800);
      expect(st.festgelegt, 1);
      expect(find.text(txt('en', 'secureSkipAsk')), findsNothing);
      expect(s('browser-schutz'), findsNothing, reason: 'es ging weiter');
    });

    testWidgets('das Beispiel aus der App wird nicht angenommen', (tester) async {
      await bisPasswort(tester);
      await tester.enterText(s('passwort-eins'), 'tree lamp river cloud');
      await tester.enterText(s('passwort-zwei'), 'tree lamp river cloud');
      await tester.pump();
      expect(find.text(txt('en', 'passwort_staerke.beispiel')), findsOneWidget);
      final los = knopf('en', 'n_browser.passwortKnopf');
      await tester.ensureVisible(los);
      await tester.tap(los);
      await warte(tester);
      expect(st.faktoren, isEmpty);
      expect(find.text(txt('en', 'passwort_staerke.beispiel')), findsNWidgets(2));
      expect(s('browser-schutz'), findsOneWidget);
    });

    testWidgets('ohne Passwort nur klein und mit Rueckfrage', (tester) async {
      await bisPasswort(tester);
      final klein = find.text(txt('en', 'n_browser.nurProbieren').toUpperCase());
      await tester.ensureVisible(klein);
      await tester.tap(klein);
      await warte(tester);
      expect(find.text(txt('en', 'secureSkipBody')), findsOneWidget);
      await tester.tap(s('schutz-zurueck'));
      await warte(tester);
      expect(s('browser-schutz'), findsOneWidget);
      await tester.ensureVisible(klein);
      await tester.tap(klein);
      await warte(tester);
      await tester.tap(s('ohne-schutz-weiter'));
      await warte(tester);
      expect(s('browser-schutz'), findsNothing);
    });

    testWidgets('in der App gibt es weder den Schritt noch den Satz', (tester) async {
      imBrowserFuerTests = null;
      await starte(tester, sprache: 'en', groesse: const Size(411, 891));
      await tester.tap(knopf('en', 'create'));
      await warte(tester, 1200);
      expect(s('einstieg-passwort'), findsNothing);
      await woerterNotiert(tester);
      await warte(tester);
      expect(s('browser-schutz'), findsNothing);
      expect(s('schritt-3'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });

    for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
      for (final schrift in [1.0, 1.5, 2.0]) {
        testWidgets('kein Ueberlauf ${groesse.width}x${groesse.height} x$schrift', (tester) async {
          await bisPasswort(tester, groesse: groesse, schrift: schrift);
          expect(s('browser-schutz'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('NACH DEN WOERTERN FAENGT DIE NAECHSTE SEITE OBEN AN', (tester) async {
    await bisZuDenWoertern(tester, groesse: const Size(360, 560));
    await tester.ensureVisible(s('woerter-spaeter'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(s('woerter-spaeter'));
    await warte(tester);
    imBild(tester, s('schritt-3'));
    imBild(tester, knopf('en', 'n_einstieg.s3Titel'));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('DIE WARNUNG UEBER DER CHATLISTE FUEHRT ZUM PASSWORTFELD', (tester) async {
    kern.simulateExistingIdentity = true;
    await starte(tester);
    expect(s('ohne-passwort'), findsOneWidget);
    await tester.tap(s('ohne-passwort'));
    await warte(tester);
    expect(s('passwort-eins'), findsOneWidget);
    // Fund 12: das Feld zuerst, die Erklaerung darunter.
    expect(tester.getTopLeft(s('passwort-eins')).dy,
        lessThan(tester.getTopLeft(find.text(txt('de', 'pwLostNote'))).dy));
  });

  testWidgets('was der Browser zum Speicher sagte, steht beim Zugriff', (tester) async {
    kern.simulateExistingIdentity = true;
    speicherZusage.value = false;
    await starte(tester);
    await tester.runAsync(() => st.fuegePasswortHinzu('Schwert Erste Garten Wert'));
    await warte(tester);
    expect(s('ohne-passwort'), findsNothing);
    await tester.tap(knopf('de', 'navSet'));
    await warte(tester);
    await oeffneGruppe(tester, 'sperre');
    await tester.scrollUntilVisible(s('speicher-zusage'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text(txt('de', 'n_browser.speicherNein')), findsOneWidget);
    speicherZusage.value = true;
    await tester.pump();
    expect(find.text(txt('de', 'n_browser.speicherJa')), findsOneWidget);
  });
}
