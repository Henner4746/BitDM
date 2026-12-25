// wallet_anmeldung_test.dart — echtes Geld geht nur nach frischer Anmeldung
// hinaus, und auch das Loeschen der Wallet verlangt sie.
//
// Nur Attrappen, nie ein echtes Netz.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/esplora_attrappe.dart';

const _passwort = 'Kupfer-Regen-Turm-Zaun-9042';

String en(String k) => textFuer('en', k);

void main() {
  late Directory ordner;
  late AppState st;
  late FakeMessengerCore kern;
  late EsploraAttrappe netz;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    ordner = Directory.systemTemp.createTempSync('bitdm_anmeldung');
    kern = FakeMessengerCore()..simulateExistingIdentity = true;
    netz = EsploraAttrappe()..echo = true;
    final basis = InMemorySecretStore();
    await basis.write(Uint8List.fromList(List.generate(16, (i) => i + 7)));
    st = AppState(kern,
        tresor: VaultSecretStore(
            datei: vaultDateiIn(ordner.path), basis: basis, jetzt: () => 1000))
      ..walletAblage = SpeicherWalletAblage()
      ..walletZugang = ((_) => netz);
  });

  tearDown(() {
    st.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    ordner.deleteSync(recursive: true);
  });

  Future<void> warte(WidgetTester tester, [int runden = 4]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Finder k(String s) => find.byKey(ValueKey(s));

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await warte(tester);
  }

  Future<void> starte(WidgetTester tester, BitcoinNetz welches, {bool sperre = true}) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1400);
    tester.platformDispatcher.localeTestValue = const Locale('en');
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(() => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await tester.runAsync(() async {
      if (sperre) await st.fuegePasswortHinzu(_passwort);
      await st.legeWalletAn(welches);
      final a0 = st.wallet!.adresse(0, 0);
      netz.anzahl[a0] = 1;
      netz.muenzen[a0] = [Utxo('11' * 32, 0, 25000000, true)];
      await st.aktualisiereWallet();
    });
    await warte(tester);
  }

  /// Bis zu dem Tipp auf "Senden" fuer eine Anfrage im Chat.
  Future<void> sende(WidgetTester tester, String ziel, {String? testnetz}) async {
    final chat = st.aktiveKontakte.firstWhere((c) => c.id.endsWith('q2lx')).id;
    await tester.tap(
        find.byWidgetPredicate((x) => x is Text && (x.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await warte(tester);
    final m = kern.simuliereZahlungsanfrage(
        chat,
        Zahlungsanfrage.pruefe(Waehrung.bitcoin, ziel, betragEingabe: '0.001', testnetz: testnetz)
            .anfrage!);
    await warte(tester);
    await tippe(tester, k('zahlung-wallet-${m.id}'));
    await tippe(tester, k('wallet-jetzt-senden'));
  }

  const echt = 'bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu';
  final ausweis = find.text(en('freshAuthTitle'));

  testWidgets('ECHTES GELD: abgebrochen heisst nichts gesendet, mit Passwort geht es',
      (tester) async {
    await starte(tester, BitcoinNetz.mainnet);
    await sende(tester, echt);
    expect(ausweis, findsOneWidget);
    await tester.tap(find.text(en('cancel')).last);
    await warte(tester);
    expect(netz.gesendet, isEmpty);
    expect(k('wallet-jetzt-senden'), findsOneWidget, reason: 'die Zahlung steht noch da');
    expect(find.text(en('n_wallet.nichtsGesendet')), findsOneWidget);

    await tippe(tester, k('wallet-jetzt-senden'));
    await tester.enterText(find.byType(TextField).last, _passwort);
    await tester.tap(find.text(en('n_notfall.bestaetigen')));
    for (var i = 0; i < 60 && netz.gesendet.isEmpty; i++) {
      await warte(tester, 1); // Argon2id rechnet in echter Zeit
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    }
    await warte(tester);
    expect(netz.gesendet, hasLength(1));
    expect(k('wallet-ergebnis-gesendet'), findsOneWidget);
    await warte(tester, 12);
  });

  testWidgets('SPIELGELD UND OHNE SPERRE: kein Schritt mehr', (tester) async {
    await starte(tester, BitcoinNetz.regtest);
    await sende(tester, 'bcrt1q6rz28mcfaxtmd6v789l9rrlrusdprr9pz3cppk', testnetz: 'regtest');
    expect(ausweis, findsNothing);
    expect(netz.gesendet, hasLength(1));
    await warte(tester, 12);
  });

  testWidgets('ohne eingerichtete Sperre fragt auch echtes Geld nicht', (tester) async {
    await starte(tester, BitcoinNetz.mainnet, sperre: false);
    await sende(tester, echt);
    expect(ausweis, findsNothing);
    expect(netz.gesendet, hasLength(1));
    await warte(tester, 12);
  });

  testWidgets('WALLET LOESCHEN verlangt sie auch', (tester) async {
    await starte(tester, BitcoinNetz.regtest);
    await tester.tap(find.text(en('navSet').toUpperCase()).last);
    await warte(tester);
    await tippe(tester, k('wallet-zeile'));
    await tippe(tester, find.text(en('walletDelete').toUpperCase()));
    await tester.tap(find.text(en('walletDelete')).last);
    await warte(tester);
    expect(ausweis, findsOneWidget);
    await tester.tap(find.text(en('cancel')).last);
    await warte(tester);
    expect(st.wallet, isNotNull);
    expect(await tester.runAsync(() => st.walletAblage.lies()), isNotNull);
    await warte(tester, 12);
  });
}
