// wallet_ui_test.dart — die eingebaute Wallet (Stufe 3) und das Bezahlen aus
// dem Chat (Stufe 4) in der Oberflaeche, gegen einen Esplora ohne Netz.

import 'dart:convert';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/esplora_attrappe.dart';
import '../support/woerter_probe_hilfe.dart';

class FunkAttrappe implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);
  @override
  Future<Rechtelage> fordereRechte() async => Rechtelage.erteilt;
  @override
  Future<void> oeffneEinstellungen() async {}
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

void main() {
  late AppState st;
  late FakeMessengerCore kern;
  late EsploraAttrappe netz;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = FakeMessengerCore();
    netz = EsploraAttrappe()..echo = true;
    st = AppState(kern)
      ..funk = FunkAttrappe()
      ..walletAblage = SpeicherWalletAblage()
      ..walletZugang = (_) => netz;
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Finder textEgalWie(String teil) => find.byWidgetPredicate((w) =>
      w is Text && (w.data ?? '').toUpperCase().contains(teil.toUpperCase()));

  Future<void> starte(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await warte(tester, 600);
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    // Seit 23.11.2026 fragt die App, bevor es ohne Schutz weitergeht (SEC-H1).
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await warte(tester);
  }

  Future<void> ende(WidgetTester tester) => warte(tester, 2400);

  testWidgets('STUFE 3: Wallet anlegen, eigene Woerter, Guthaben, Empfangsadresse',
      (tester) async {
    await starte(tester);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await tippe(tester, find.byKey(const ValueKey('wallet-zeile')));
    expect(find.byKey(const ValueKey('wallet-seite')), findsOneWidget);
    expect(textEgalWie('EXPERIMENTAL'), findsOneWidget);

    // Mainnet nur mit Haken.
    await tippe(tester, find.byKey(const ValueKey('wallet-wahl-main')));
    expect(find.byKey(const ValueKey('wallet-mainnet-ok')), findsOneWidget);
    await tippe(tester, find.byKey(const ValueKey('wallet-wahl-regtest')));

    await tippe(tester, textEgalWie('Create new wallet'));
    expect(textEgalWie('Write down these 12 words'), findsOneWidget);
    final woerter = st.walletWoerter!;
    expect(woerter.length, 12);
    expect(woerter, isNot(await kern.getRecoveryPhrase()),
        reason: 'NIE die Woerter der Identitaet');
    await tippe(tester, textEgalWie('I wrote them down'));

    // bitcoind waere jetzt dran: hier zahlt die Attrappe 0,25 BTC ein.
    final a0 = st.wallet!.adresse(0, 0);
    netz.anzahl[a0] = 1;
    netz.muenzen[a0] = [Utxo('11' * 32, 0, 25000000, true)];
    await tippe(tester, find.byKey(const ValueKey('wallet-aktualisieren')));
    await warte(tester, 600);
    expect(tester.widget<Text>(find.byKey(const ValueKey('wallet-guthaben'))).data, '0.25 BTC');
    expect(tester.widget<Text>(find.byKey(const ValueKey('wallet-empfangsadresse'))).data!
        .replaceAll(' ', ''), st.wallet!.adresse(0, 1));
    expect(find.byKey(const ValueKey('wallet-netz-regtest')), findsOneWidget);
    await ende(tester);
  });

  testWidgets('STUFE 3: die Woerter der Identitaet lassen sich nicht als Wallet einspielen',
      (tester) async {
    await starte(tester);
    final eigene = (await kern.getRecoveryPhrase()).join(' ');
    expect(await st.spieleWalletEin(eigene, BitcoinNetz.regtest), 'walletIdentitaetsWoerter');
    expect(st.wallet, isNull);
    expect(await st.spieleWalletEin('abandon ' * 12, BitcoinNetz.regtest), 'walletWoerterFalsch');
    await ende(tester);
  });

  testWidgets('STUFE 4: eine Anfrage im Chat mit der eigenen Wallet bezahlen, Beleg geht hin',
      (tester) async {
    await starte(tester);
    await tester.runAsync(() => st.legeWalletAn(BitcoinNetz.regtest));
    final w = st.wallet!;
    final a0 = w.adresse(0, 0);
    netz.anzahl[a0] = 1;
    netz.muenzen[a0] = [Utxo('11' * 32, 0, 25000000, true)];
    await tester.runAsync(() => st.aktualisiereWallet());

    await tester.tap(find.text('CHATS').last);
    await warte(tester);
    await tester.tap(
        find.byWidgetPredicate((x) => x is Text && (x.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await warte(tester, 600);
    final cid = st.aktiveKontakte.firstWhere((k) => k.id.endsWith('q2lx')).id;

    // Die Gegenstelle fordert 0,001 BTC an ihre Regtest-Adresse an.
    const ziel = 'bcrt1q6rz28mcfaxtmd6v789l9rrlrusdprr9pz3cppk';
    final anfrage = Zahlungsanfrage.pruefe(Waehrung.bitcoin, ziel,
            betragEingabe: '0.001', testnetz: 'regtest')
        .anfrage!;
    final m = kern.simuliereZahlungsanfrage(cid, anfrage);
    await warte(tester, 600);
    expect(find.byKey(const ValueKey('zahlung-testnetz')), findsOneWidget,
        reason: 'die Karte sagt "Testnetz, kein echtes Geld"');

    await tippe(tester, find.byKey(ValueKey('zahlung-wallet-${m.id}')));
    await warte(tester, 600);
    expect(tester.widget<Text>(find.byKey(const ValueKey('wallet-frage-ziel'))).data!
        .replaceAll(' ', ''), ziel);
    expect(tester.widget<Text>(find.byKey(const ValueKey('wallet-frage-betrag'))).data, '0.001 BTC');
    expect(netz.gesendet, isEmpty, reason: 'erst nach "Jetzt senden"');

    await tester.tap(find.byKey(const ValueKey('wallet-jetzt-senden')));
    await warte(tester, 800);
    expect(netz.gesendet, hasLength(1));

    // Der Beleg steht im Chat — mit der txid, die der Server bestaetigt hat.
    final beleg = st.verlaufVon(cid).last;
    expect(beleg.kind, MessageKind.zahlungsbeleg);
    final b = Zahlungsbeleg.lies(beleg.text)!;
    expect([b.adresse, b.sat, b.testnetz, b.anfrage], [ziel, 100000, 'regtest', m.id]);
    expect(b.txid, txidAusRoh(netz.gesendet.single));
    expect(find.byKey(ValueKey('beleg-${beleg.id}')), findsOneWidget);
    await ende(tester);
  });

  testWidgets('STUFE 4: ein erhaltener Beleg wird mit der eigenen Wallet geprueft', (tester) async {
    await starte(tester);
    await tester.runAsync(() => st.legeWalletAn(BitcoinNetz.regtest));
    await tester.tap(find.text('CHATS').last);
    await warte(tester);
    await tester.tap(
        find.byWidgetPredicate((x) => x is Text && (x.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await warte(tester, 600);
    final cid = st.aktiveKontakte.firstWhere((k) => k.id.endsWith('q2lx')).id;

    final meine = st.wallet!.adresse(0, 0);
    const txid = '186ab956828c9f053bae3f99a4227c64890a60bc4c36b285aa7646cc3ac77224';
    // Behauptet: 0,002 BTC. Angekommen: 0,002 BTC in Block 99 (Hoehe 100 → 2 Bestaetigungen).
    netz.txs[txid] = jsonDecode(jsonEncode({
      'txid': txid,
      'vout': [{'scriptpubkey_address': meine, 'value': 200000}],
      'status': {'confirmed': true, 'block_height': 99},
    })) as Map<String, Object?>;
    final b = Zahlungsbeleg.baue(adresse: meine, sat: 200000, txid: txid, testnetz: 'regtest')!;
    final m = Message(id: 'b1', chatId: cid, senderId: cid, text: b.alsJson(),
        isMine: false, timestamp: DateTime.now().toUtc(), kind: MessageKind.zahlungsbeleg);
    kern.simuliereNachricht(m);
    await warte(tester, 600);
    expect(tester.widget<Text>(find.byKey(const ValueKey('beleg-stand-b1'))).data,
        contains('According to the sender'));
    await tippe(tester, find.byKey(const ValueKey('beleg-pruefen-b1')));
    await warte(tester, 600);
    expect(tester.widget<Text>(find.byKey(const ValueKey('beleg-stand-b1'))).data,
        '2 confirmations, 0.002 BTC to this address');

    // Eine ALTE Transaktion als Beleg fuer eine neue Anfrage faellt auf.
    final alt = 'cd' * 32;
    netz.txs[alt] = jsonDecode(jsonEncode({
      'txid': alt,
      'vout': [{'scriptpubkey_address': meine, 'value': 200000}],
      'status': {'confirmed': true, 'block_height': 50, 'block_time': 1700000000},
    })) as Map<String, Object?>;
    final alterBeleg = Zahlungsbeleg.baue(adresse: meine, sat: 200000, txid: alt, testnetz: 'regtest')!;
    kern.simuliereNachricht(Message(id: 'b3', chatId: cid, senderId: cid, text: alterBeleg.alsJson(),
        isMine: false, timestamp: DateTime.now().toUtc(), kind: MessageKind.zahlungsbeleg));
    await warte(tester, 600);
    await tippe(tester, find.byKey(const ValueKey('beleg-pruefen-b3')));
    await warte(tester, 600);
    expect(tester.widget<Text>(find.byKey(const ValueKey('beleg-stand-b3'))).data,
        contains('older than the request'));

    // Und eine Luege faellt auf: behauptet 0,005, angekommen 0,002.
    final luege = Zahlungsbeleg.baue(adresse: meine, sat: 500000, txid: txid, testnetz: 'regtest')!;
    kern.simuliereNachricht(Message(id: 'b2', chatId: cid, senderId: cid, text: luege.alsJson(),
        isMine: false, timestamp: DateTime.now().toUtc(), kind: MessageKind.zahlungsbeleg));
    await warte(tester, 600);
    await tippe(tester, find.byKey(const ValueKey('beleg-pruefen-b2')));
    await warte(tester, 600);
    expect(tester.widget<Text>(find.byKey(const ValueKey('beleg-stand-b2'))).data,
        contains('Less arrived'));
    await ende(tester);
  });
}
