// Meldungen bei geschlossener Web-App: AB WERK AUS, nur wenn der Relay sie
// anbietet, und der Schalter nennt den fremden Dienst, bevor er angeht.
//
// Push-Dienst und Service Worker selbst: server/tools/push_bote_probe.py und
// tools/web_zwei_browser.py.

import 'dart:typed_data';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/dateisystem.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/key_vault.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/web_push.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';

class Browser implements WebPush {
  @override
  WebPushLage lage = WebPushLage.geht;
  @override
  String dienst = 'Apple';
  @override
  bool erlaubt = true;
  WebPushHindernis? hindernis;
  final rufe = <String>[];

  @override
  Future<String> melde(String schluessel) async {
    rufe.add('melde $schluessel');
    if (hindernis case final h?) throw WebPushException(h);
    return 'https://web.push.apple.com/abc';
  }

  @override
  Future<String?> aktuell(String schluessel) async => 'https://web.push.apple.com/abc';
  @override
  Future<void> meldeAb() async => rufe.add('ab');
  @override
  Future<void> setzeMeldung(String text,
      {required int ruheVon, required int ruheBis}) async {
    rufe.add('text');
    hinterlegt.add((text, ruheVon, ruheBis));
  }

  final hinterlegt = <(String, int, int)>[];
  @override
  Future<void> raeumeAuf() async {}
}

class Kern extends FakeMessengerCore {
  Object? loeschenWirft;
  @override
  Future<void> wipeEverything() async {
    await super.wipeEverything();
    if (loeschenWirft case final w?) throw w;
  }

  final endpunkte = <String?>[];
  @override
  Future<void> setPushEndpoint(String? endpoint) async => endpunkte.add(endpoint);
}

final fach = KeySlot(
  id: 'eins',
  kind: UnlockFactorKind.passphrase,
  label: 'Passwort',
  createdAt: 1000,
  nonce: Uint8List(12),
  cipherText: Uint8List(16),
  mac: Uint8List(16),
);

void main() {
  late AppState st;
  late Kern kern;
  late Browser browser;

  setUp(() {
    kern = Kern()..simulateExistingIdentity = true;
    browser = Browser();
    st = AppState(kern)
      ..webPush = browser
      ..webPushSchluessel = 'k';
  });
  tearDown(() {
    imBrowserFuerTests = null;
    st.dispose();
  });

  test('AB WERK AUS', () {
    expect(const AppPreferences().webPush, isFalse);
  });

  test('ohne Angebot des Relays gibt es nichts einzuschalten', () {
    st.webPushSchluessel = null;
    expect(st.webPushAngeboten, isFalse);
    st.webPushSchluessel = 'k';
    expect(st.webPushAngeboten, isTrue);
    browser.lage = WebPushLage.gehtNicht;
    expect(st.webPushAngeboten, isFalse);
  });

  test('ein: anmelden, beim Relay eintragen, merken. aus: umgekehrt', () async {
    await st.boot();
    await st.setzeWebPush(true);
    expect(browser.rufe, ['melde k', 'text']);
    expect(kern.endpunkte, ['https://web.push.apple.com/abc']);
    expect((await kern.getPreferences()).webPush, isTrue);

    browser.rufe.clear();
    await st.setzeWebPush(false);
    expect(kern.endpunkte.last, isNull);
    expect(browser.rufe, ['ab']);
    expect((await kern.getPreferences()).webPush, isFalse);
  });

  test('sagt der Browser Nein, bleibt es aus', () async {
    await st.boot();
    browser.hindernis = WebPushHindernis.keineErlaubnis;
    await expectLater(st.setzeWebPush(true), throwsA(isA<WebPushException>()));
    expect(st.einstellungen.webPush, isFalse);
    expect(kern.endpunkte, isEmpty);
  });

  test('"Alles loeschen" meldet auch beim Push-Dienst ab', () async {
    await st.boot();
    await st.allesLoeschen();
    expect(browser.rufe, contains('ab'));
  });

  test('blieben Dateien im Browser liegen, ist trotzdem alles andere weg', () async {
    await st.boot();
    kern.loeschenWirft = const BrowserDateienNochDa('haengt');
    await st.allesLoeschen();
    expect(st.dateienNochDa, isTrue);
    expect(st.hatIdentitaet, isFalse);
    kern.loeschenWirft = null;
    await st.allesLoeschen();
    expect(st.dateienNochDa, isFalse);
  });

  test('abgemeldet von einem anderen Geraet: auch beim Push-Dienst', () async {
    await st.boot();
    await st.nachAbmeldung();
    expect(browser.rufe, contains('ab'));
  });

  // Beim Loeschen wartet niemand auf den Push-Dienst. Kam das Abmelden nicht durch, oder
  // ging die Seite vorher zu, muss es spaeter noch einmal versucht werden.
  test('OHNE IDENTITAET meldet jeder Start noch einmal ab', () async {
    kern.simulateExistingIdentity = false;
    await st.boot();
    expect(browser.rufe, ['ab']);
  });

  test('MIT IDENTITAET beruehrt der Start die Anmeldung nicht', () async {
    await st.boot();
    expect(browser.rufe, isEmpty);
  });

  group('nach jeder Anmeldung beim Relay', () {
    setUp(() async {
      await st.boot();
      st.faktoren = [fach];
      await st.setzeWebPush(true);
      kern.endpunkte.clear();
    });

    test('an: die Adresse geht noch einmal hin', () async {
      expect(st.webPushAn, isTrue);
      await st.webPushNachAnmeldung('k');
      expect(kern.endpunkte, ['https://web.push.apple.com/abc']);
    });

    test('SPRACHE UND RUHEZEIT gehen bei jeder Aenderung mit', () async {
      browser.hinterlegt.clear();
      final e = st.einstellungen;
      await st.setzeEinstellungen(e.copyWith(ruheAn: true, ruheVon: 1320, ruheBis: 420));
      expect(browser.hinterlegt.single, (st.meldetexte.webPush, 1320, 420));
      await st.setzeEinstellungen(st.einstellungen.copyWith(autoScroll: !e.autoScroll));
      expect(browser.hinterlegt, hasLength(1), reason: 'daran hat sich nichts geaendert');
      st.meldetexte = const Meldetexte(webPush: 'anders');
      expect(browser.hinterlegt.last, ('anders', 1320, 420));
      await st.setzeEinstellungen(st.einstellungen.copyWith(ruheAn: false));
      expect(browser.hinterlegt.last, ('anders', -1, -1));
      await st.setzeWebPush(false);
      browser.hinterlegt.clear();
      await st.setzeEinstellungen(st.einstellungen.copyWith(ruheAn: true));
      expect(browser.hinterlegt, isEmpty, reason: 'aus: nichts mehr im Browser');
    });

    test('OHNE NETZ ABGESCHALTET: jetzt wird sie geloescht', () async {
      await st.setzeWebPush(false);
      kern.endpunkte.clear();
      browser.rufe.clear();
      await st.webPushNachAnmeldung('k');
      expect(kern.endpunkte, [null]);
      expect(browser.rufe, contains('ab'), reason: 'auch beim Browser bleibt keine uebrig');
    });

    test('Erlaubnis im Browser entzogen: der Schalter steht auf aus', () async {
      browser.erlaubt = false;
      expect(st.webPushAn, isFalse);
      await st.webPushNachAnmeldung('k');
      expect(kern.endpunkte, [null]);
    });

    test('App-Passwort entfernt: ebenso', () async {
      st.faktoren = const [];
      expect(st.webPushAn, isFalse);
      await st.webPushNachAnmeldung('k');
      expect(kern.endpunkte, [null]);
    });

    test('der Betreiber hat es abgeschaltet: der Schalter verschwindet', () async {
      await st.webPushNachAnmeldung(null);
      expect(st.webPushAngeboten, isFalse);
      expect(kern.endpunkte, isEmpty);
    });
  });

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> einstellungen(WidgetTester tester) async {
    imBrowserFuerTests = true;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1280, 6000);
    addTearDown(tester.view.reset);
    await tester.runAsync(() => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await tester.tap(find.text('SETTINGS').last);
    await warte(tester);
    await oeffneGruppe(tester, 'meldungen');
  }

  final zeile = find.byKey(const ValueKey('web-push'));

  testWidgets('ohne App-Passwort steht da, warum es nicht geht', (tester) async {
    await einstellungen(tester);
    expect(zeile, findsOneWidget);
    expect(find.descendant(of: zeile, matching: find.text(textFuer('en', 'n_webtabs.pushPasswort'))),
        findsOneWidget);
    await tester.tap(zeile);
    await warte(tester);
    expect(browser.rufe, isEmpty);
  });

  testWidgets('iPhone ohne Home-Bildschirm: der Weg dorthin', (tester) async {
    browser.lage = WebPushLage.erstHomeBildschirm;
    await einstellungen(tester);
    expect(find.descendant(of: zeile, matching: find.text(textFuer('en', 'n_webtabs.pushHome'))),
        findsOneWidget);
  });

  testWidgets('RUHEZEIT AN: es steht da, dass der Hinweis trotzdem kommt', (tester) async {
    final satz = textFuer('en', 'n_webtabs.pushRuhe');
    await einstellungen(tester);
    st.faktoren = [fach];
    await tester.runAsync(() => st.setzeWebPush(true));
    await warte(tester);
    // Neben der Ruhezeit steht es, sobald der Push an ist, neben dem Push erst,
    // wenn es auch eine Ruhezeit gibt.
    expect(find.textContaining(satz), findsOneWidget);
    expect(find.descendant(of: zeile, matching: find.textContaining(satz)), findsNothing);
    await tester.runAsync(
        () => st.setzeEinstellungen(st.einstellungen.copyWith(ruheAn: true)));
    await warte(tester);
    expect(find.descendant(of: zeile, matching: find.textContaining(satz)), findsOneWidget);
  });

  test('der Satz nennt den Dienst und was er sieht', () {
    for (final (l, sieht, hilfe) in [
      ('de', 'sieht dabei, dass du BitDM benutzt und wann', 'kein Absender, kein Text'),
      ('en', 'sees that you use BitDM, and when', 'no sender, no text'),
    ]) {
      expect(textFuer(l, 'n_webtabs.pushSub'), allOf(startsWith('{dienst} '), contains(sieht)));
      expect(textFuer(l, 'hilfe.push.antwort'), contains(hilfe));
    }
  });

  testWidgets('ohne Angebot gibt es die Zeile nicht', (tester) async {
    st.webPushSchluessel = null;
    await einstellungen(tester);
    expect(zeile, findsNothing);
  });
}
