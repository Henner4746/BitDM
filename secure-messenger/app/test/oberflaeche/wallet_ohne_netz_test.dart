// wallet_ohne_netz_test.dart — "Nur in der Naehe" haelt auch die Wallet an
// (Nachttest vom 22.12.2026, g6-vertrauen Fund 7).
//
// Mit dem ECHTEN Weg ins Netz (EsploraHttp, so verdrahtet wie in der App) und
// einem HttpClient, der nur zaehlt: eine Attrappe an der Stelle des Zugangs
// ginge an der Sperre vorbei.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';

class _Zaehler extends HttpOverrides {
  int anfragen = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client(this);
}

class _Client implements HttpClient {
  _Client(this._z);
  final _Zaehler _z;
  Future<HttpClientRequest> _nein() {
    _z.anfragen++;
    throw const SocketException('hier gibt es kein Netz');
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => _nein();
  @override
  Future<HttpClientRequest> postUrl(Uri url) => _nein();
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  setUpAll(ladeAppSchriften);

  late AppState st;
  late _Zaehler netz;
  HttpOverrides? vorher;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    vorher = HttpOverrides.current;
    HttpOverrides.global = netz = _Zaehler();
    st = AppState(FakeMessengerCore()..simulateExistingIdentity = true)
      ..walletAblage = SpeicherWalletAblage();
  });

  tearDown(() {
    st.dispose();
    HttpOverrides.global = vorher;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
  });

  Future<void> nurNahbereich(bool an) =>
      st.setzeEinstellungen(st.einstellungen.copyWith(nurNahbereich: an));

  testWidgets('kein Weg der Wallet fuehrt ins Netz, solange der Schalter an ist',
      (tester) async {
    await tester.runAsync(() async {
      await st.boot();
      await nurNahbereich(true);
      await st.legeWalletAn(BitcoinNetz.signet);
      final w = st.wallet!;
      await st.aktualisiereWallet();
      expect(st.walletFehler, isNull, reason: 'eine Einstellung ist kein Netzfehler');
      expect(st.walletLaedt, isFalse);
      await expectLater(w.gebuehren(), throwsA(isA<NahbereichGesperrt>()));
      await expectLater(w.pruefeZahlung('aa' * 32, w.adresse(0, 0)),
          throwsA(isA<NahbereichGesperrt>()));
      await expectLater(w.zugang.senden('00'), throwsA(isA<NahbereichGesperrt>()));
      expect(netz.anfragen, 0);

      // Sofort, ohne Neustart — in beide Richtungen.
      await nurNahbereich(false);
      await st.aktualisiereWallet();
      expect(netz.anfragen, greaterThan(0), reason: 'der Zaehler zaehlt ueberhaupt');
      expect(st.walletFehler, isNotNull);
    });
  });

  for (final sprache in const ['en', 'de']) {
    for (final (groesse, schrift) in const [
      (Size(360, 640), 2.0),
      (Size(411, 891), 1.0),
      (Size(1280, 800), 1.5),
    ]) {
      testWidgets('Die Wallet-Seite geht auf und sagt es: $sprache '
          '${groesse.width.toInt()}x${groesse.height.toInt()} Schrift $schrift',
          (tester) async {
        String t(String k) => textFuer(sprache, k);
        // Der Weg dorthin in gewoehnlicher Groesse; gemessen wird diese Seite.
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(411, 891);
        tester.platformDispatcher.localeTestValue = Locale(sprache);
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);

        Future<void> warte() async {
          for (var i = 0; i < 4; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
            await tester.pump(const Duration(milliseconds: 300));
          }
        }

        await tester.pumpWidget(BitApp(state: st));
        await warte();
        await tester.runAsync(() async {
          await nurNahbereich(true);
          await st.legeWalletAn(BitcoinNetz.signet);
        });
        await tester.tap(find.text(t('navSet').toUpperCase()).last);
        await warte();
        final zeile = find.byKey(const ValueKey('wallet-zeile'));
        await tester.ensureVisible(zeile);
        await tester.pump();
        await tester.tap(zeile);
        await warte();
        tester.view.physicalSize = groesse;
        tester.platformDispatcher.textScaleFactorTestValue = schrift;
        await warte();

        expect(find.text(t('n_sicher.walletNahbereich')), findsOneWidget);
        expect(tester.widget<Text>(find.byKey(const ValueKey('wallet-guthaben'))).data, '–',
            reason: '"…" hiesse, es werde noch geladen');
        // Woerter und Loeschen bleiben erreichbar.
        expect(find.text(t('walletShowWords').toUpperCase()), findsOneWidget);
        expect(netz.anfragen, 0);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
