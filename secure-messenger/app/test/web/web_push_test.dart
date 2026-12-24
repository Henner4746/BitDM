// Meldungen bei geschlossener Web-App: AB WERK AUS, nur wenn der Relay sie
// anbietet, und der Schalter nennt den fremden Dienst, bevor er angeht.
//
// Push-Dienst und Service Worker selbst: server/tools/push_bote_probe.py und
// tools/web_zwei_browser.py.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/web_push.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class Browser implements WebPush {
  @override
  WebPushLage lage = WebPushLage.geht;
  @override
  String dienst = 'Apple';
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
  Future<void> setzeText(String text) async => rufe.add('text');
  @override
  Future<void> raeumeAuf() async {}
}

class Kern extends FakeMessengerCore {
  final endpunkte = <String?>[];
  @override
  Future<void> setPushEndpoint(String? endpoint) async => endpunkte.add(endpoint);
}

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

  test('der Satz nennt den Dienst und was er sieht', () {
    for (final l in ['de', 'en']) {
      final s = textFuer(l, 'n_webtabs.pushSub');
      expect('{dienst}'.allMatches(s), hasLength(2));
    }
  });

  testWidgets('ohne Angebot gibt es die Zeile nicht', (tester) async {
    st.webPushSchluessel = null;
    await einstellungen(tester);
    expect(zeile, findsNothing);
  });
}
