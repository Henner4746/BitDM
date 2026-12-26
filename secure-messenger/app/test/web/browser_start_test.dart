// browser_start_test.dart — der Anfang im Browser, so wie ihn ein iPhone sieht
// (Nachttest vom 22.12.2026, k4-browser-iphone).
//
//   * nach einem Verlust sagt die Startseite, dass es hier schon jemanden gab;
//   * das App-Passwort ist der normale Schritt, ohne geht es klein;
//   * "Identitaet erstellen" liegt im Bild, nicht anderthalb Bildschirme tief;
//   * in der App vom Home-Bildschirm laesst sich der Einladungslink einfuegen;
//   * die Warnung ueber der Chatliste fuehrt zum Passwort;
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
    alsHomeAppFuerTests = null;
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

  Future<void> bisPasswort(WidgetTester tester) async {
    await starte(tester, sprache: 'en');
    await tester.tap(knopf('en', 'create'));
    await warte(tester, 1200);
    await tester.ensureVisible(knopf('en', 'phraseDone'));
    await tester.pump(const Duration(milliseconds: 100));
    await woerterNotiert(tester);
    await warte(tester);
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
      expect(txt('de', 'n_browser.verlust'),
          startsWith('In diesem Browser gab es schon eine Identität. Hol sie mit '
              'deinen 12 Wörtern zurück.'));
      imBild(tester, s('alte-daten-hinweis'));
      expect(knopf('de', 'create'), findsNothing,
          reason: 'sonst legt man ahnungslos eine zweite an');
      await tester.tap(knopf('de', 'n_sicher.mitWoertern'));
      await warte(tester);
      expect(knopf('de', 'restoreDo'), findsOneWidget);
      // Dort nicht zugleich "sind danach wieder da" und "kommen nicht mit".
      expect(find.text(txt('de', 'n_sicher.alteDatenWoerter')), findsOneWidget);
      expect(find.textContaining('kommen nicht mit'), findsNothing);
      expect(find.text(txt('de', 'restoreNote')), findsNothing);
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

    testWidgets('vom Home-Bildschirm: der Einladungslink laesst sich einfuegen', (tester) async {
      alsHomeAppFuerTests = true;
      final eingang = Einladungseingang();
      await starte(tester, einladungen: eingang);
      imBild(tester, s('browser-link-einfuegen'));
      expect(s('onboard-einladung'), findsNothing, reason: 'nicht zweimal derselbe Weg');
      ablage = einladungsLink('abcdefghijklmnopqrstuvwxyz0123456789');
      await tester.tap(s('browser-link-einfuegen'));
      await warte(tester);
      expect(eingang.wartend, isNotNull);
      expect(find.text(txt('de', 'einladungslink_app.wartetEinrichtung')), findsOneWidget);
      expect(s('browser-link-einfuegen'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
    });

    for (final sprache in ['de', 'en']) {
      for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
        for (final schrift in [1.0, 1.5, 2.0]) {
          testWidgets('kein Ueberlauf: $sprache ${groesse.width}x${groesse.height} x$schrift',
              (tester) async {
            alsHomeAppFuerTests = schrift == 1.5;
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

    test('er sagt, dass der Link vorher kopiert gehoert', () {
      expect(txt('de', 'web_einstieg.homeHinweis'), contains('Kopier ihn vorher'));
      expect(txt('en', 'web_einstieg.homeHinweis'), contains('Copy it first'));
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

  group('Der Passwort-Schritt', () {
    testWidgets('DAS FELD STEHT GLEICH DA, und danach geht es weiter', (tester) async {
      await bisPasswort(tester);
      imBild(tester, s('passwort-eins'));
      expect(knopf('en', 'secureSkip'), findsNothing, reason: '"Spaeter" war der Fehler');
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
      expect(find.textContaining('it is gone'), findsOneWidget);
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

    testWidgets('in der App bleibt der Schritt, wie er war', (tester) async {
      imBrowserFuerTests = null;
      await starte(tester, sprache: 'en', groesse: const Size(411, 891));
      await tester.tap(knopf('en', 'create'));
      await warte(tester, 1200);
      await woerterNotiert(tester);
      await warte(tester);
      expect(s('browser-schutz'), findsNothing);
      expect(knopf('en', 'secureSkip'), findsOneWidget);
    });

    for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
      for (final schrift in [1.0, 1.5, 2.0]) {
        testWidgets('kein Ueberlauf ${groesse.width}x${groesse.height} x$schrift', (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
          await bisPasswortGross(tester, starte, knopf, warte, groesse, schrift);
          expect(s('browser-schutz'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('NACH "HABE ICH NOTIERT" FAENGT DIE NAECHSTE SEITE OBEN AN', (tester) async {
    await starte(tester, sprache: 'en');
    await tester.tap(knopf('en', 'create'));
    await warte(tester, 1200);
    final notiert = knopf('en', 'phraseDone');
    await tester.ensureVisible(notiert);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(notiert);
    await warte(tester);
    final titel = knopf('en', 'einstieg.probeTitel').evaluate().isNotEmpty
        ? knopf('en', 'einstieg.probeTitel')
        : find.text(txt('en', 'einstieg.probeTitel'));
    imBild(tester, titel.first);
  });

  testWidgets('DIE WARNUNG UEBER DER CHATLISTE FUEHRT ZUM PASSWORTFELD', (tester) async {
    kern.simulateExistingIdentity = true;
    await starte(tester);
    expect(s('ohne-passwort'), findsOneWidget);
    await tester.tap(s('ohne-passwort'));
    await warte(tester);
    expect(s('passwort-eins'), findsOneWidget);
    // Fund 12: das Feld zuerst, die lange Erklaerung darunter.
    expect(tester.getTopLeft(s('passwort-eins')).dy,
        lessThan(tester.getTopLeft(find.text(txt('de', 'pwIntro'))).dy));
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

/// Bis zum Passwort-Schritt in einer beliebigen Groesse: dort sind Knoepfe
/// manchmal erst nach dem Rollen zu sehen.
Future<void> bisPasswortGross(
    WidgetTester tester,
    Future<void> Function(WidgetTester, {Size groesse, double schrift, String sprache}) starte,
    Finder Function(String, String) knopf,
    Future<void> Function(WidgetTester, [int]) warte,
    Size groesse,
    double schrift) async {
  await starte(tester, groesse: groesse, schrift: schrift, sprache: 'en');
  final anlegen = knopf('en', 'create');
  await tester.ensureVisible(anlegen);
  await tester.tap(anlegen);
  await warte(tester, 1200);
  final notiert = knopf('en', 'phraseDone');
  await tester.ensureVisible(notiert);
  await tester.pump(const Duration(milliseconds: 100));
  await woerterNotiert(tester);
  await warte(tester);
}
