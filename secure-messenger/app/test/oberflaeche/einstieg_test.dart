// einstieg_test.dart — der Einstieg in drei Schritten (27.12.2026) und was danach noch
// aussteht.
//
//   * 1 Identitaet, 2 Woerter, 3 erster Kontakt; keine Abfrage, keine Rueckfrage, je Schritt
//     ein Satz;
//   * "Spaeter": die Karte ueber den Chats, bei jedem Start wieder, und EINE Frage nach dem
//     ersten Austausch;
//   * wer wiederherstellt oder ein weiteres Geraet dazuholt, kommt an Schritt 2 und 3 nicht
//     vorbei, sondern gleich in die Chatliste;
//   * wer ueber einen Einladungslink kam, sieht in Schritt 3 diesen Kontakt;
//   * die Wortabfrage steht in den Einstellungen;
//   * alles in jedem Thema, 320 breit, mit Schrift 2,0, mit Tastatur und Vorlesehilfe.
//
// Der Browser ohne Passwort: test/web/browser_start_test.dart. Nach dem Panik-Wort:
// panik_spurlos_test.dart. Passwortmanager: passwortmanager_test.dart.
//
// Die Woerter sind die des Entwurfskerns ("abandon … about"); kein Geheimnis.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/einladung_eingang.dart';
import 'package:bitdm/core/lock/key_vault.dart';
import 'package:bitdm/core/messenger_core.dart'
    show AppPreferences, Contact, ContactState;
import 'package:bitdm/core/net/geraeteliste.dart' show ListenStand;
import 'package:bitdm/core/qr_bild.dart';
import 'package:bitdm/core/webseite.dart';
import 'package:bitdm/data.dart' show strings, textFuer;
import 'package:bitdm/texte/alle.dart' show zusatzTexte;
import 'package:bitdm/fassung.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart' show liquidGlassId;
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/themen.dart' show bauThemen;
import 'package:bitdm/oberflaeche/m3_teile.dart' show M3Knopf;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/einst.dart';
import '../support/glas_buehne.dart';
import '../support/woerter_probe_hilfe.dart';
import '../support/zeichen_finder.dart';

String en(String k) => textFuer('en', k, telefon: true);

/// Der Hinweis nach einer Abfrage, bei der ALLE Antworten falsch waren.
final Finder probeFalsch = find.textContaining("don't match. Compare your note");

/// Ein Kern ohne die Kontakte des Entwurfs, wie bei einem neuen Menschen.
class _LeererKern extends FakeMessengerCore {
  final eigene = <String>{};
  @override
  Future<Contact> addContact(String address, {String? displayName}) {
    eigene.add(address.trim());
    return super.addContact(address, displayName: displayName);
  }

  @override
  Future<List<Contact>> getContacts() async =>
      [for (final k in await super.getContacts()) if (eigene.contains(k.id)) k];
}

/// Mit einem Faktor, ohne Argon2id, und mit einem Stand der Geraeteliste nach Wahl.
class _Stand extends AppState {
  _Stand(super.core);
  ListenStand? stand;

  @override
  ListenStand get geraeteStand => stand ?? super.geraeteStand;

  @override
  Future<void> fuegePasswortHinzu(String passwort) async {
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
  setUpAll(() async {
    await ladeAppSchriften();
    // GLEICH ZU ANFANG: die Schrift wird einmal je Programm geladen. Faengt "Retro" damit in der
    // stehenden Uhr eines Tests an, wartet der naechste ("Glas") fuer immer darauf.
    await GlasSchriften.lade();
  });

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

  Finder k(String s) => find.byKey(ValueKey(s));

  Future<void> starte(WidgetTester tester,
      {AppState? mit, Einladungseingang? einladungen, Size groesse = const Size(420, 1400)}) async {
    final s = mit ?? st;
    await tester.binding.setSurfaceSize(groesse);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async => s.boot());
    await tester.pumpWidget(BitApp(state: s, einladungen: einladungen));
    await warte(tester);
  }

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(f);
    await warte(tester);
  }

  /// Ein neuer Start auf demselben "Geraet": neuer Kern mit der Identitaet und
  /// den Einstellungen des alten (die Speicherschicht prueft
  /// test/store/woerter_pruefen_einstellung_test.dart).
  Future<AppState> neustart(WidgetTester tester) async {
    await warte(tester);
    final prefs = await kern.getPreferences();
    await tester.pumpWidget(const SizedBox());
    kern = FakeMessengerCore()..simulateExistingIdentity = true;
    await kern.setPreferences(prefs);
    final neu = AppState(kern);
    addTearDown(neu.dispose);
    await starte(tester, mit: neu);
    return neu;
  }

  /// Bis der Verbindungsversuch der Attrappe ausgelaufen ist: ein Timer, der den
  /// Test ueberlebt, gilt flutter_test als Fehler.
  Future<void> auslaufen(WidgetTester tester) => tester.pump(const Duration(seconds: 3));

  final pruefen = k('probe-pruefen');
  final karte = k('woerter-karte');
  final frage = k('woerter-erinnerung');

  group('ANFANG', () {
    testWidgets('DER ERSTE BILDSCHIRM raet nicht von BitDM ab', (tester) async {
      await starte(tester);
      expect(find.text('GET STARTED'), findsOneWidget);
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

    testWidgets('"I ALREADY USE BITDM" fuehrt zur Wiederherstellung und '
        'laesst sich treffen', (tester) async {
      await starte(tester);
      final zurueck = find.text('I ALREADY USE BITDM');
      expect(zurueck, findsOneWidget);
      // Klein gesetzt, aber mit voller Trefferflaeche.
      expect(
          tester
              .getSize(find.ancestor(of: zurueck, matching: find.byType(inMaterial ? M3Knopf : Container)).first)
              .height,
          greaterThanOrEqualTo(48));
      await tippe(tester, zurueck);
      expect(find.text('RESTORE IDENTITY'), findsOneWidget);
    });

    test('JE SCHRITT EIN SATZ BIS 80 ZEICHEN, je Karte bis 90', () {
      for (final sprache in ['de', 'en']) {
        for (final (schluessel, laenge) in const [
          ('n_einstieg.s1Satz', 80), ('n_einstieg.s2Satz', 80), ('n_einstieg.s3Satz', 80),
          ('n_einstieg.s3Einladung', 80), ('n_einstieg.s2Passwort', 80),
          ('n_einstieg.wiederherstellen', 80), ('einstieg.erinnerungText', 80),
          ('n_einstieg.karteWoerterSub', 90), ('n_einstieg.karteSchutzSub', 90),
          ('webVolatile', 90), ('n_sicher.alteDaten', 90), ('n_sicher.alteDatenWoerter', 90),
          ('n_browser.verlust', 90), ('n_browser.passwortText', 80), ('wiped', 90),
          ('einladungslink_app.wartetEinrichtung', 90), ('web_einstieg.homeHinweis', 90),
          ('n_webtabs.macHinweis', 90), ('n_sicher.torBeimStart', 90), ('n_apple.torBeimStart', 90),
        ]) {
          final text = textFuer(sprache, schluessel);
          expect(text.length, lessThanOrEqualTo(laenge), reason: '$sprache/$schluessel: $text');
          // "Alles geloescht" sagt zweierlei: was weg ist und was es zurueckholt.
          if (schluessel == 'wiped') continue;
          expect(RegExp(r'[.!?](\s|$)').allMatches(text), hasLength(1),
              reason: '$sprache/$schluessel: $text');
        }
      }
    });
  });

  group('DREI SCHRITTE', () {
    testWidgets('NEU: von "Get started" in drei Tipps in die Chatliste, ohne Abfrage und ohne '
        'Rueckfrage', (tester) async {
      await kern.setPreferences(const AppPreferences(blockScreenshots: false));
      await starte(tester);
      expect(k('schritt-1'), findsOneWidget);
      await tippe(tester, find.text('GET STARTED'));

      expect(k('schritt-2'), findsOneWidget);
      expect(find.text('YOUR TWELVE WORDS'), findsOneWidget);
      expect(find.text('about'), findsOneWidget);
      // SCREENSHOT-SCHUTZ in den Einstellungen AUS: Schritt 2 erzwingt ihn trotzdem.
      expect(schutz.last, isTrue, reason: 'die Woerter stehen ohne Schutz da');

      await tippe(tester, find.text('I WROTE THEM DOWN'));
      expect(probeFragen, findsNothing, reason: 'die Wortabfrage steht wieder im Einstieg');
      expect(k('schritt-3'), findsOneWidget);
      expect(st.frischePhrase, isNull);
      expect(schutz.last, isFalse, reason: 'der Schutz blieb nach den Woertern');
      expect((await kern.getPreferences()).woerterPruefen, isFalse);
      // Der Code zeigt den LINK: wer BitDM noch nicht hat, landet auf der Einladungsseite.
      expect(tester.widget<QrBild>(k('erstkontakt-qr')).inhalt, einladungsLink(st.meineAdresse));

      await tippe(tester, k('erstkontakt-weiter'));
      expect(k('filter-alle'), findsOneWidget, reason: '"Skip" fuehrt in die Chatliste');
      expect(find.byType(AlertDialog), findsNothing);
      expect(karte, findsNothing);
      expect(k('schutz-karte'), findsNothing, reason: 'nicht eine Minute nach dem Einrichten');
      await auslaufen(tester);
    });

    testWidgets('EIN DOPPELKLICK AUF "GET STARTED" behauptet nicht, die Woerter staenden auf '
        'Papier', (tester) async {
      await starte(tester, groesse: const Size(360, 640));
      final los = tester.getCenter(find.text('GET STARTED'));
      await tester.tapAt(los);
      for (var i = 0; i < 60 && k('schritt-2').evaluate().isEmpty; i++) {
        await tester.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(k('schritt-2'), findsOneWidget);
      await tester.tapAt(los);
      await warte(tester);
      expect(k('schritt-2'), findsOneWidget);
      expect(st.frischePhrase, isNotNull);
      expect(st.einstellungen.woerterPruefen, isTrue);
      await auslaufen(tester);
    });

    testWidgets('"MEHR DAZU" legt die Hilfe ueber Schritt 2, danach stehen die Woerter noch da',
        (tester) async {
      await starte(tester);
      await tippe(tester, find.text('GET STARTED'));
      expect(k('hilfe-woerter-antwort'), findsNothing);
      await tippe(tester, k('mehr-dazu-woerter'));
      expect(k('hilfe-woerter-antwort'), findsOneWidget);
      expect(schutz.last, isTrue, reason: 'die Woerter stehen dahinter');
      await tippe(tester, find.text(en('close')));
      expect(k('hilfe-fenster'), findsNothing);
      expect(find.text('about'), findsOneWidget);
      for (final sprache in ['de', 'en']) {
        final hilfe = textFuer(sprache, 'hilfe.woerter.antwort');
        for (final wort in sprache == 'de'
            ? ['Papier', 'Reihenfolge', 'Fotografiere sie nie', 'Sicherung', 'kein Server']
            : ['paper', 'in this order', 'never photograph', 'backup', 'no server']) {
          expect(hilfe, contains(wort), reason: '$sprache: "$wort" ging beim Kuerzen verloren');
        }
      }
      await auslaufen(tester);
    });

    testWidgets('SCHRITT 3: ID eingeben, zurueck, und erst nach der Anfrage in die Chatliste',
        (tester) async {
      kern = _LeererKern();
      st.dispose();
      st = AppState(kern);
      await starte(tester);
      await tippe(tester, find.text('GET STARTED'));
      await woerterNotiert(tester);
      await warte(tester);

      await tippe(tester, k('erstkontakt-id'));
      expect(find.text('ADD CONTACT'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await warte(tester);
      expect(k('schritt-3'), findsOneWidget, reason: 'zurueck fuehrte nicht zu Schritt 3');

      await tippe(tester, k('erstkontakt-id'));
      await tester.enterText(k('neue-id'), 'bitdmneuerfreund234567abcdefghijklmnop');
      await tester.pump();
      await tippe(tester, find.text('SEND REQUEST'));
      await tester.binding.handlePopRoute();
      await warte(tester);
      if (find.byType(AlertDialog).evaluate().isNotEmpty) {
        await tester.binding.handlePopRoute();
        await warte(tester);
      }
      expect(k('schritt-3'), findsNothing, reason: 'die Anfrage ist hinaus, der Einstieg vorbei');
      expect(k('filter-alle'), findsOneWidget);
      await auslaufen(tester);
    });
  });

  group('UEBER EINEN EINLADUNGSLINK', () {
    const wer = 'bitdmneuerfreund234567abcdefghijklmnop';
    late Einladungseingang eingang;

    Future<void> bisSchritt3(WidgetTester tester, {String id = wer}) async {
      kern = _LeererKern();
      st.dispose();
      st = AppState(kern);
      eingang = Einladungseingang()..nimmId(id);
      await starte(tester, einladungen: eingang);
      expect(find.text(en('einladungslink_app.wartetEinrichtung')), findsOneWidget);
      await tippe(tester, find.text('GET STARTED'));
      expect(k('schritt-2'), findsOneWidget, reason: 'die Woerter werden nicht uebersprungen');
      await woerterNotiert(tester);
      await warte(tester);
      expect(k('schritt-3'), findsOneWidget);
    }

    testWidgets('SCHRITT 3 ZEIGT DIESEN KONTAKT; gesendet wird erst auf Tipp', (tester) async {
      await bisSchritt3(tester);
      expect(k('erstkontakt-wer'), findsOneWidget);
      expect(find.text(adresseFormatiert(wer)), findsOneWidget);
      expect(k('erstkontakt-qr'), findsNothing);
      expect(st.kontakte, isEmpty, reason: 'ein Link darf nichts von selbst senden');

      await tippe(tester, k('erstkontakt-senden'));
      expect(st.kontakte.single.id.toLowerCase(), wer);
      // Die Zusage kommt: ein Tipp in den Chat.
      await tester.pump(const Duration(seconds: 2));
      await warte(tester);
      if (find.byType(AlertDialog).evaluate().isNotEmpty) {
        await tester.binding.handlePopRoute();
        await warte(tester);
      }
      expect(st.kontakte.single.state, ContactState.active);
      await tippe(tester, find.text('OPEN CHAT'));
      expect(st.offeneUnterhaltung?.toLowerCase(), wer);
      await auslaufen(tester);
    });

    testWidgets('"SKIP" vergisst sie: die Chatliste ist leer, und nichts springt auf',
        (tester) async {
      await bisSchritt3(tester);
      await tippe(tester, k('erstkontakt-weiter'));
      await warte(tester);
      expect(find.text('ADD CONTACT'), findsNothing);
      expect(k('erste-schritte'), findsOneWidget);
      expect(eingang.wartend, isNull);
      expect(st.kontakte, isEmpty);
      await auslaufen(tester);
    });

    testWidgets('EIN KAPUTTER LINK: das steht da, mit den gewoehnlichen Wegen', (tester) async {
      await bisSchritt3(tester, id: 'zukurz');
      expect(find.text(en('einladungslink_app.linkKaputt')), findsOneWidget);
      expect(k('erstkontakt-teilen'), findsOneWidget);
      expect(k('erstkontakt-senden'), findsNothing);
      await auslaufen(tester);
    });
  });

  group('WIEDERHERSTELLEN', () {
    Future<void> stelleWieder(WidgetTester tester, AppState s) async {
      await starte(tester, mit: s);
      await tippe(tester, find.text('I ALREADY USE BITDM'));
      await tester.enterText(find.byType(TextField).first, Bip39.generate().join(' '));
      await tester.pump(const Duration(milliseconds: 100));
      await tippe(tester, find.text(en('restoreDo').toUpperCase()).last);
      await warte(tester, 1600);
    }

    testWidgets('GLEICH IN DIE CHATLISTE, ohne Schritt 2 und 3 und ohne Karte zu den Woertern',
        (tester) async {
      await stelleWieder(tester, st);
      expect(k('filter-alle'), findsOneWidget);
      expect(k('sicherung-angebot'), findsOneWidget);
      expect(karte, findsNothing, reason: 'wer sie eben eintippte, hat sie');
      expect(st.einstellungen.schutzAnbieten, isTrue,
          reason: 'das App-Passwort bietet der naechste Start an');
      await auslaufen(tester);
    });

    testWidgets('EIN WEITERES GERAET: danach steht der Platz fuer den Code da', (tester) async {
      final s = _Stand(kern)..stand = ListenStand.beitrittNoetig;
      addTearDown(s.dispose);
      await stelleWieder(tester, s);
      expect(k('beitritts-karte'), findsOneWidget);
      expect(k('schritt-3'), findsNothing);
      await auslaufen(tester);
    });
  });

  group('"LATER"', () {
    Future<void> spaeter(WidgetTester tester) async {
      await starte(tester);
      await tippe(tester, find.text('GET STARTED'));
      await tippe(tester, k('woerter-spaeter'));
      expect(find.byType(AlertDialog), findsNothing, reason: '"Later" fragt nichts nach');
      expect(k('schritt-3'), findsOneWidget);
      expect(st.frischePhrase, isNull);
      await tippe(tester, k('erstkontakt-weiter'));
    }

    testWidgets('DIE KARTE STEHT DA, geht mit ×, kommt beim naechsten Start wieder und '
        'verschwindet, sobald sie aufgeschrieben sind', (tester) async {
      await spaeter(tester);
      expect(karte, findsOneWidget);
      await tippe(tester, find.descendant(of: karte, matching: k('karte-zu')));
      expect(karte, findsNothing);
      expect((await kern.getPreferences()).woerterPruefen, isTrue,
          reason: 'weggetippt heisst nicht gesichert');

      final zweiter = await neustart(tester);
      expect(karte, findsOneWidget, reason: 'beim naechsten Start gehoert sie wieder her');
      expect(k('schutz-karte'), findsNothing, reason: 'hoechstens eine Aufgabe auf einmal');

      await tippe(tester, find.text(en('n_einstieg.karteWoerter')));
      expect(k('woerter-dialog'), findsOneWidget);
      expect(schutz.last, isTrue);
      await tippe(tester, k('woerter-aufgeschrieben'));
      expect(k('woerter-dialog'), findsNothing);
      expect(karte, findsNothing);
      expect(zweiter.einstellungen.woerterPruefen, isFalse);

      await neustart(tester);
      expect(karte, findsNothing);
      // JETZT DAS APP-PASSWORT, ruhig und einmal wegzutippen.
      expect(k('schutz-karte'), findsOneWidget);
      await tippe(tester, find.descendant(of: k('schutz-karte'), matching: k('karte-zu')));
      await neustart(tester);
      expect(k('schutz-karte'), findsNothing);
      await auslaufen(tester);
    });

    testWidgets('NACH DEM ERSTEN AUSTAUSCH FRAGT BITDM GENAU EINMAL, und nicht im Chat',
        (tester) async {
      await spaeter(tester);
      expect(frage, findsNothing, reason: 'noch hat niemand geschrieben');
      // Der Entwurfskern bringt einen Chat mit, in dem beide geschrieben haben.
      await tippe(tester,
          find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X')).first);
      expect(find.text('Yes, everything arrived.'), findsOneWidget);
      expect(frage, findsNothing, reason: 'mitten im Chat');
      await tester.binding.handlePopRoute();
      await warte(tester);
      expect(frage, findsOneWidget);
      expect(st.einstellungen.woerterGefragt, isTrue);
      await tippe(tester, k('erinnerung-nein'));
      expect(karte, findsOneWidget, reason: 'die Karte bleibt nach dem Nein');

      await tippe(tester,
          find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X')).first);
      await tester.binding.handlePopRoute();
      await warte(tester);
      expect(frage, findsNothing, reason: 'ein zweites Mal');
      await auslaufen(tester);
    });

    testWidgets('"SAVE THEM NOW" fuehrt zu den Woertern', (tester) async {
      await spaeter(tester);
      await tippe(tester,
          find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X')).first);
      await tester.binding.handlePopRoute();
      await warte(tester);
      await tippe(tester, k('erinnerung-jetzt'));
      expect(k('woerter-dialog'), findsOneWidget);
      await tippe(tester, k('woerter-aufgeschrieben'));
      expect(karte, findsNothing);
      await auslaufen(tester);
    });

    testWidgets('APP AUF DEN WOERTERN GESCHLOSSEN: die Karte steht trotzdem da', (tester) async {
      await starte(tester);
      await tippe(tester, find.text('GET STARTED'));
      await neustart(tester);
      expect(karte, findsOneWidget);
      await auslaufen(tester);
    });

    testWidgets('IM BROWSER GESPERRT, WAEHREND DIE WOERTER DASTEHEN: weiter mit Schritt 3 statt '
        'einer leeren Seite', (tester) async {
      imBrowserFuerTests = true;
      addTearDown(() => imBrowserFuerTests = null);
      final s = _Stand(kern);
      addTearDown(s.dispose);
      await starte(tester, mit: s);
      await tippe(tester, find.text('GET STARTED'));
      await tester.runAsync(() => s.fuegePasswortHinzu('x'));
      await warte(tester);
      expect(find.text(textFuer('en', 'n_browser.passwortDa')), findsOneWidget);
      s
        ..gesperrt = true
        ..frischePhrase = null
        ..notifyListeners();
      await warte(tester);
      s
        ..gesperrt = false
        ..notifyListeners();
      await warte(tester);
      expect(k('schritt-3'), findsOneWidget);
      expect(s.einstellungen.woerterPruefen, isTrue);
      await auslaufen(tester);
    });
  });

  testWidgets('DIE WORTABFRAGE STEHT IN DEN EINSTELLUNGEN: falsch zeigt die Liste, richtig '
      'erledigt die Karte und nennt die Vertrauenspersonen', (tester) async {
    kern.simulateExistingIdentity = true;
    await kern.setPreferences(
        const AppPreferences(woerterPruefen: true, blockScreenshots: false));
    await starte(tester);
    expect(karte, findsOneWidget);
    await tippe(tester, find.text('SETTINGS'));
    await oeffneGruppe(tester, 'konto');
    expect(schutz.isEmpty || schutz.last == false, isTrue);
    await tippe(tester, k('woerter-pruefen'));

    final dialog = k('probe-dialog');
    expect(dialog, findsOneWidget);
    expect(schutz.last, isTrue, reason: 'Woerter zur Wahl ohne Screenshot-Schutz');
    expect(probeFragen, findsNWidgets(3));
    final woerter = await kern.getRecoveryPhrase();

    // Ohne Antworten tut "Pruefen" nichts.
    await tippe(tester, pruefen);
    expect(probeFragen, findsNWidgets(3));

    await beantworteProbe(tester, woerter, falsch: true);
    await tippe(tester, pruefen);
    expect(probeFalsch, findsOneWidget);
    expect(st.einstellungen.woerterPruefen, isTrue);
    expect(find.descendant(of: dialog, matching: find.text('about')), findsOneWidget,
        reason: 'nach dem Fehler stehen die Woerter nicht da');

    await tippe(tester, k('probe-nochmal'));
    await beantworteProbe(tester, woerter);
    await tippe(tester, pruefen);
    expect(k('probe-gut'), findsOneWidget);
    expect(st.einstellungen.woerterPruefen, isFalse);
    expect(
        find.descendant(
            of: k('vertrauen-hinweis'),
            matching: find.textContaining('Settings › Identity & devices › Split your 12 words')),
        findsOneWidget);

    await tippe(tester, k('probe-schliessen'));
    expect(dialog, findsNothing);
    expect(schutz.last, isFalse, reason: 'der Schutz blieb nach dem Dialog erzwungen');
    await auslaufen(tester);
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

  testWidgets('MIT DER TASTATUR: Eingabe geht von Schritt 1 los, bestaetigt aber nie von selbst '
      'die Woerter; mit Tab geht jeder Knopf', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async => st.boot());
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);

      Future<void> taste(LogicalKeyboardKey t) async {
        await tester.sendKeyEvent(t);
        await warte(tester);
      }

      Future<void> tabBis(String key) async {
        for (var i = 0; i < 12; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump(const Duration(milliseconds: 60));
          var da = false;
          FocusManager.instance.primaryFocus?.context
              ?.visitAncestorElements((e) => !(da = e.widget.key == ValueKey(key)));
          if (da) return;
        }
        fail('Tab erreicht "$key" nicht');
      }

      await taste(LogicalKeyboardKey.enter);
      expect(k('schritt-2'), findsOneWidget);
      await taste(LogicalKeyboardKey.enter);
      expect(k('schritt-2'), findsOneWidget,
          reason: 'ein zweites Eingabe behauptete, die Woerter seien aufgeschrieben');
      await tabBis('woerter-aufgeschrieben');
      await taste(LogicalKeyboardKey.enter);
      expect(k('schritt-3'), findsOneWidget);
      await taste(LogicalKeyboardKey.enter);
      expect(k('schritt-3'), findsOneWidget, reason: 'Eingabe teilte etwas von selbst');
      await tabBis('erstkontakt-weiter');
      await taste(LogicalKeyboardKey.enter);
      expect(k('filter-alle'), findsOneWidget);
      await auslaufen(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('VORLESEHILFE: Schritt, Titel und Knoepfe heissen, wie sie sind', (tester) async {
    final semantik = tester.ensureSemantics();
    await starte(tester, groesse: const Size(360, 780));
    expect(find.bySemanticsLabel('Step 1 of 3'), findsOneWidget);
    expect(tester.getSemantics(find.bySemanticsLabel('Your identity')),
        isSemantics(isHeader: true));
    expect(tester.getSemantics(find.bySemanticsLabel('Get started')),
        isSemantics(isButton: true, hasTapAction: true));
    await tippe(tester, find.text('GET STARTED'));
    expect(find.bySemanticsLabel('Step 2 of 3'), findsOneWidget);
    expect(tester.getSemantics(find.bySemanticsLabel('I wrote them down')),
        isSemantics(isButton: true, hasTapAction: true));
    await tippe(tester, k('woerter-spaeter'));
    expect(find.bySemanticsLabel('Step 3 of 3'), findsOneWidget);
    expect(find.bySemanticsLabel(en('n_einladen.qrAnsage')), findsOneWidget);
    await tippe(tester, k('erstkontakt-weiter'));
    expect(find.bySemanticsLabel(en('n_einstieg.karteZu')), findsOneWidget);
    await auslaufen(tester);
    semantik.dispose();
  });

  group('NICHTS LAEUFT UEBER', () {
    /// Alle drei Schritte; jeder Knopf muss zu erreichen sein.
    Future<void> alleSchritte(WidgetTester tester) async {
      Future<void> weiter(String key) async {
        expect(tester.takeException(), isNull, reason: 'Ueberlauf vor "$key"');
        await tester.ensureVisible(k(key));
        await tester.pump(const Duration(milliseconds: 400));
        expect(k(key).hitTestable(), findsOneWidget, reason: '"$key" ist nicht zu treffen');
        await tester.tap(k(key));
        await warte(tester);
      }

      await weiter('einstieg-los');
      expect(k('schritt-2'), findsOneWidget);
      expect(k('mehr-dazu-woerter'), findsOneWidget);
      await weiter('woerter-spaeter');
      expect(k('schritt-3'), findsOneWidget);
      await weiter('erstkontakt-weiter');
      expect(tester.takeException(), isNull);
    }

    for (final thema in bauThemen().map((t) => t.id)) {
      for (final (groesse, schrift) in const [
        (Size(320, 568), 1.0),
        (Size(320, 640), 2.0),
        (Size(640, 360), 1.3),
      ]) {
        testWidgets('$thema, ${groesse.width.toInt()}x${groesse.height.toInt()}, Schrift $schrift',
            (tester) async {
          tester.view
            ..devicePixelRatio = 1
            ..physicalSize = groesse;
          tester.platformDispatcher
            ..textScaleFactorTestValue = schrift
            ..localeTestValue = const Locale('de');
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          await tester.runAsync(() async {
            await kern.setPreferences(AppPreferences(thema: thema));
            await st.boot();
            st.einstellungen = st.einstellungen.copyWith(thema: thema);
          });
          await tester.pumpWidget(BitApp(state: st));
          st.notifyListeners();
          await warte(tester);
          await alleSchritte(tester);
          await auslaufen(tester);
        });
      }
    }

    for (final (groesse, hand) in const [
      (Size(320, 640), true),
      (Size(740, 360), true),
      (Size(700, 480), false),
      (Size(1280, 800), false),
    ]) {
      for (final schrift in const [1.0, 2.0]) {
        testWidgets('Glas, ${groesse.width.toInt()}x${groesse.height.toInt()}, Schrift $schrift',
            (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          await aufDerBuehne(tester, st, () => alleSchritte(tester),
              art: hand ? TargetPlatform.android : TargetPlatform.windows,
              hand: hand,
              groesse: groesse,
              thema: liquidGlassId);
        });
      }
    }
  });
}
