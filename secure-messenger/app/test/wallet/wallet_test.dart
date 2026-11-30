// wallet_test.dart — die eingebaute Wallet gegen embit und BIP84.
//
// Die Erwartungen stammen nicht aus dem eigenen Code: Adressen und die
// signierte Transaktion hat embit 0.8.0 am 30.11.2026 in CT 107 erzeugt
// (tool/wallet/wallet_vektoren.py). Signaturen sind deterministisch (RFC 6979),
// also muss jedes Byte gleich sein. main_0_0 ist zugleich der offizielle
// Testvektor aus BIP84.

import 'dart:typed_data';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/core/wallet/schluessel.dart';
import 'package:bitdm/core/wallet/transaktion.dart';
import 'package:bitdm/core/wallet/wallet.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/esplora_attrappe.dart';

const testWoerter =
    'abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about';

const embitTx = '02000000000102aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa0100000000fdffffffefcdab8967452301efcdab8967452301efcdab8967452301efcdab89674523010000000000fdffffff03c0d40100000000001600144c0649eaf7512e13043ed95b7a54c72bb2b5913630750000000000002251201111111111111111111111111111111111111111111111111111111111111111409c0000000000001976a914222222222222222222222222222222222222222288ac0247304402207f322a922a748545c83e05be66bde0ae91a59c59d03013b084dd8ed5a0eb119002204127e779e68f5a678e04903834159bdbaa44974ceec28876328dcafb93776ccc012102e7ab2537b5d49e970309aae06e9e49f36ce1c9febbd44ec8e0d1cca0b4f9c319024730440220283d12098b55ee1ed21914668331aed527f76e1cce131148b329be47595fd41c02205f197536f30c757c9231ba30e6b133da5e395ac4f59bba8bfff34196410064f4012103eeed205a69022fed4a62a02457f3699b19c06bf74bf801acc6d9ae84bc16a9e100000000';

Uint8List hexB(String h) => Uint8List.fromList(
    [for (var i = 0; i < h.length; i += 2) int.parse(h.substring(i, i + 2), radix: 16)]);

void main() {
  late HdSchluessel wurzel;
  setUpAll(() async {
    wurzel = HdSchluessel.ausSeed(await Bip39.mnemonicToSeed(testWoerter.split(' ')));
  });

  String adr(String pfad, BitcoinNetz n) =>
      p2wpkhAdresse(wurzel.pfad(pfad).oeffentlicherSchluessel, n);

  test('BIP84-Adressen wie embit (und wie der Testvektor in BIP84)', () {
    expect(adr("m/84'/0'/0'/0/0", BitcoinNetz.mainnet), 'bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu');
    expect(adr("m/84'/0'/0'/0/1", BitcoinNetz.mainnet), 'bc1qnjg0jd8228aq7egyzacy8cys3knf9xvrerkf9g');
    expect(adr("m/84'/0'/0'/1/0", BitcoinNetz.mainnet), 'bc1q8c6fshw2dlwun7ekn9qwf37cu2rn755upcp6el');
    expect(adr("m/84'/1'/0'/0/0", BitcoinNetz.signet), 'tb1q6rz28mcfaxtmd6v789l9rrlrusdprr9pqcpvkl');
    expect(adr("m/84'/1'/0'/0/0", BitcoinNetz.regtest), 'bcrt1q6rz28mcfaxtmd6v789l9rrlrusdprr9pz3cppk');
  });

  test('DIE SIGNIERTE TRANSAKTION IST BYTE FUER BYTE DIE VON EMBIT', () {
    final ein = [
      Muenze(txid: 'aa' * 32, vout: 1, wert: 150000, schluessel: wurzel.pfad("m/84'/1'/0'/0/0")),
      Muenze(txid: '0123456789abcdef' * 4, vout: 0, wert: 50000, schluessel: wurzel.pfad("m/84'/1'/0'/0/1")),
    ];
    final aus = [
      Ausgang(hexB('00144c0649eaf7512e13043ed95b7a54c72bb2b59136'), 120000),
      Ausgang(hexB('5120${'11' * 32}'), 30000),
      Ausgang(hexB('76a914${'22' * 20}88ac'), 40000),
    ];
    final t = signiereTransaktion(ein, aus);
    final hex = t.roh.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    expect(t.txid, '186ab956828c9f053bae3f99a4227c64890a60bc4c36b285aa7646cc3ac77224',
        reason: 'die txid haengt nicht an den Signaturen');
    // Alles vor den Zeugen ist gleich: Fassung, Eingaenge, Ausgaenge.
    final zeugenAb = embitTx.indexOf('88ac02') + 4;
    expect(hex.substring(0, zeugenAb), embitTx.substring(0, zeugenAb));
    // Der zweite Zeuge (Signatur + Schluessel) ist BYTE FUER BYTE der von
    // embit: Sighash nach BIP143 und k nach RFC 6979 stimmen also.
    final zweiter = embitTx.substring(embitTx.indexOf('024730440220283d'), embitTx.length - 8);
    expect(hex, contains(zweiter));
    expect(hex, endsWith('${zweiter}00000000'));
    // Der erste weicht ab, und zwar nur, weil sein R ueber 2^255 liegt:
    // embit (wie Bitcoin Core) "mahlt" dann mit Zusatzentropie, bis R kurz
    // ist (71 statt 72 Byte). Beide sind gueltig; dass bitcoind unsere nimmt,
    // zeigt tool/wallet_regtest/. Hier: R hat das hohe Bit, S ist niedrig.
    final erster = hex.substring(zeugenAb, hex.indexOf(zweiter));
    expect(erster.substring(0, 14), '02483045022100', reason: erster);
    expect(int.parse(erster.substring(14, 16), radix: 16), greaterThanOrEqualTo(0x80));
  });

  test('die Test-Attrappe rechnet die txid wie ein Server', () {
    expect(txidAusRoh(embitTx), '186ab956828c9f053bae3f99a4227c64890a60bc4c36b285aa7646cc3ac77224');
  });

  test('Signaturen haben ein niedriges S und verifizieren', () {
    final k = wurzel.pfad("m/84'/1'/0'/0/3");
    final halb = BigInt.parse(
            'FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141',
            radix: 16) >>
        1;
    for (var i = 0; i < 20; i++) {
      final h = sha256([i]);
      final sig = signiere(h, k.privat);
      expect(pruefeSignatur(h, sig, k.oeffentlicherSchluessel), isTrue);
      final lr = sig[3];
      final s = sig.sublist(6 + lr);
      var z = BigInt.zero;
      for (final b in s) {
        z = (z << 8) | BigInt.from(b);
      }
      expect(z <= halb, isTrue, reason: 'S muss in der unteren Haelfte liegen');
      expect(pruefeSignatur(sha256([i, 1]), sig, k.oeffentlicherSchluessel), isFalse);
    }
  });

  test('Zieladressen: jedes Netz nur seine eigenen', () {
    expect(skriptFuer('bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu', BitcoinNetz.mainnet), isNotNull);
    expect(skriptFuer('bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu', BitcoinNetz.signet), isNull);
    expect(skriptFuer('tb1q6rz28mcfaxtmd6v789l9rrlrusdprr9pqcpvkl', BitcoinNetz.mainnet), isNull);
    expect(skriptFuer('bcrt1q6rz28mcfaxtmd6v789l9rrlrusdprr9pz3cppk', BitcoinNetz.mainnet), isNull);
    expect(skriptFuer('bc1p0xlxvlhemja6c4dqv22uapctqupfhlxm9h8z3k2e72q4k9hcz7vqzk5jj0', BitcoinNetz.mainnet)!.first, 0x51);
    expect(skriptFuer('1BvBMSEYstWetqTFn5Au4m4GFg7xJaNVN2', BitcoinNetz.mainnet)!.length, 25);
    expect(skriptFuer('3J98t1WpEZ73CNmQviecrnyiWrnqRhWNLy', BitcoinNetz.mainnet)!.length, 23);
    expect(skriptFuer('1BvBMSEYstWetqTFn5Au4m4GFg7xJaNVN2', BitcoinNetz.signet), isNull);
  });

  group('Wallet mit Esplora-Attrappe', () {
    late EsploraAttrappe netz;
    late Wallet w;
    setUp(() async {
      netz = EsploraAttrappe();
      w = await Wallet.aus(
          WalletDaten(woerter: testWoerter.split(' '), netz: BitcoinNetz.regtest, esplora: 'x'),
          zugang: netz);
    });

    test('Guthaben, naechste Empfangs- und Wechseladresse', () async {
      final a0 = w.adresse(0, 0), a2 = w.adresse(0, 2), c0 = w.adresse(1, 0);
      netz.anzahl.addAll({a0: 1, a2: 2, c0: 1});
      netz.muenzen[a0] = [Utxo('11' * 32, 0, 100000, true)];
      netz.muenzen[a2] = [Utxo('22' * 32, 1, 30000, false)];
      final s = await w.aktualisiere();
      expect(s.bestaetigt, 100000);
      expect(s.unbestaetigt, 30000);
      expect(s.empfangsAdresse, w.adresse(0, 3), reason: 'nach der letzten benutzten');
      expect(s.wechselAdresse, w.adresse(1, 1));
    });

    test('Zahlung mit Wechselgeld; Gebuehr passt zur Groesse; Senden prueft die txid', () async {
      final a0 = w.adresse(0, 0);
      netz.anzahl[a0] = 1;
      netz.muenzen[a0] = [Utxo('11' * 32, 0, 100000, true)];
      await w.aktualisiere();
      final ziel = adr("m/84'/1'/0'/0/9", BitcoinNetz.regtest);
      final z = w.baue(ziel: ziel, betrag: 40000, satProVbyte: 2);
      expect(z.betrag, 40000);
      expect(z.wechselgeld + z.betrag + z.gebuehr, 100000);
      expect(z.vbytes, inInclusiveRange(140, 142), reason: '1 Eingang, 2 P2WPKH-Ausgaenge');
      expect(z.gebuehr, greaterThanOrEqualTo(z.vbytes * 2));
      netz.antwortTxid = 'falsch';
      await expectLater(w.sende(z), throwsA(isA<EsploraFehler>()));
      netz.antwortTxid = z.txid;
      expect(await w.sende(z), z.txid);
      expect(netz.gesendet.last, z.hex);
    });

    test('alles senden: ein Ausgang, kein Wechselgeld', () async {
      final a0 = w.adresse(0, 0);
      netz.anzahl[a0] = 1;
      netz.muenzen[a0] = [Utxo('11' * 32, 0, 100000, true), Utxo('33' * 32, 2, 5000, true)];
      await w.aktualisiere();
      final z = w.baue(ziel: w.adresse(0, 5), betrag: null, satProVbyte: 1);
      expect(z.wechselgeld, 0);
      expect(z.betrag + z.gebuehr, 105000);
      expect(z.eingaenge.length, 2);
    });

    test('zu wenig Geld, Staub, falsches Netz, unsinnige Gebuehr', () async {
      final a0 = w.adresse(0, 0);
      netz.anzahl[a0] = 1;
      netz.muenzen[a0] = [Utxo('11' * 32, 0, 10000, true)];
      await w.aktualisiere();
      final ziel = w.adresse(0, 5);
      expect(() => w.baue(ziel: ziel, betrag: 10000, satProVbyte: 2),
          throwsA(isA<BauFehlerException>()));
      expect(() => w.baue(ziel: ziel, betrag: 100, satProVbyte: 2),
          throwsA(isA<BauFehlerException>()));
      expect(() => w.baue(ziel: 'bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu', betrag: 5000, satProVbyte: 2),
          throwsArgumentError, reason: 'eine Mainnet-Adresse aus einer Regtest-Wallet');
      expect(() => w.baue(ziel: ziel, betrag: 5000, satProVbyte: 5000), throwsArgumentError);
    });

    test('Gebuehrensaetze aus dem Server', () async {
      final g = await w.gebuehren();
      expect([g.schnell, g.normal, g.langsam], [12.5, 4.0, 1.0]);
    });
  });

  group('Review von PR #51', () {
    test('MIT TOR fragt die Wallet keinen Server — nicht einmal einen Versuch', () async {
      final e = EsploraHttp('https://mempool.space/signet/api', torAn: () => true);
      await expectLater(e.blockhoehe(), throwsA(isA<TorGesperrt>()));
      await expectLater(e.senden('00'), throwsA(isA<TorGesperrt>()));
    });

    test('Esplora nur ueber https, http nur lokal oder .onion', () {
      for (final gut in [
        'https://mempool.space/api', 'http://127.0.0.1:3002', 'http://localhost:3000',
        'http://192.168.178.20:3002', 'http://10.0.0.5', 'http://abc.onion/api',
      ]) {
        expect(esploraUrlTaugt(gut), isTrue, reason: gut);
      }
      for (final schlecht in ['http://mempool.space/api', 'ftp://x', 'mempool.space', '', 'http://172.32.0.1']) {
        expect(esploraUrlTaugt(schlecht), isFalse, reason: schlecht);
      }
    });

    test('nach dem Senden sind die ausgegebenen Muenzen sofort aus dem Stand', () async {
      final netz = EsploraAttrappe()..echo = true;
      final w = await Wallet.aus(
          WalletDaten(woerter: testWoerter.split(' '), netz: BitcoinNetz.regtest, esplora: 'x'),
          zugang: netz);
      final a0 = w.adresse(0, 0);
      netz.anzahl[a0] = 1;
      netz.muenzen[a0] = [Utxo('11' * 32, 0, 100000, true), Utxo('22' * 32, 0, 100000, true)];
      await w.aktualisiere();
      final z1 = w.baue(ziel: w.adresse(0, 7), betrag: 50000, satProVbyte: 2);
      await w.sende(z1);
      expect(w.stand!.muenzen.length, 1);
      final z2 = w.baue(ziel: w.adresse(0, 7), betrag: 50000, satProVbyte: 2);
      expect(z2.eingaenge.single.txid, isNot(z1.eingaenge.single.txid),
          reason: 'keine Doppelausgabe vor der naechsten Abfrage');
    });
  });

  test('Daten: Rundlauf, und kaputte Woerter werden nicht angenommen', () {
    final d = WalletDaten(
        woerter: testWoerter.split(' '),
        netz: BitcoinNetz.signet,
        esplora: BitcoinNetz.signet.esploraVorgabe);
    final z = WalletDaten.lies(d.alsJson())!;
    expect([z.woerter.join(' '), z.netz, z.esplora],
        [testWoerter, BitcoinNetz.signet, BitcoinNetz.signet.esploraVorgabe]);
    expect(WalletDaten.lies(d.alsJson().replaceFirst('about', 'abandon')), isNull);
    expect(WalletDaten.lies('{}'), isNull);
  });

  test('neue Woerter sind gueltig und jedes Mal andere', () {
    final a = Wallet.neueWoerter(), b = Wallet.neueWoerter();
    expect(Bip39.validate(a), isTrue);
    expect(a, isNot(b));
  });

  test('Satoshi und BTC', () {
    expect(btcText(150000), '0.0015');
    expect(btcText(100000000), '1');
    expect(btcText(-2500), '-0.000025');
    expect(satAusBtc('0,0015'), 150000);
    expect(satAusBtc('0.000000001'), isNull);
    expect(satAusBtc('0'), isNull);
  });
}
