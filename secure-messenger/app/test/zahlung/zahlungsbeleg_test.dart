// zahlungsbeleg_test.dart — Belege und Anfragen aus Testnetzen.

import 'dart:convert';
import 'dart:typed_data';

import 'package:bitdm/core/net/payload.dart';
import 'package:bitdm/core/zahlung/zahlungsanfrage.dart';
import 'package:bitdm/core/zahlung/zahlungsbeleg.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/zahlung_hilfe.dart';

const txid = '186ab956828c9f053bae3f99a4227c64890a60bc4c36b285aa7646cc3ac77224';
const regtestAdr = 'bcrt1q6rz28mcfaxtmd6v789l9rrlrusdprr9pz3cppk';
const signetAdr = 'tb1q6rz28mcfaxtmd6v789l9rrlrusdprr9pqcpvkl';

void main() {
  group('Anfragen aus Testnetzen', () {
    test('nur mit ausdruecklicher Kennung, und dann nur Adressen dieses Netzes', () {
      expect(Zahlungsanfrage.pruefe(Waehrung.bitcoin, regtestAdr).fehler,
          ZahlungsFehler.testnetz, reason: 'ohne Kennung wie bisher abgewiesen');
      final r = Zahlungsanfrage.pruefe(Waehrung.bitcoin, regtestAdr, testnetz: 'regtest');
      expect(r.ok, isTrue);
      expect(r.anfrage!.testnetz, 'regtest');
      expect(Zahlungsanfrage.pruefe(Waehrung.bitcoin, signetAdr, testnetz: 'signet').ok, isTrue);
      expect(Zahlungsanfrage.pruefe(Waehrung.bitcoin, btcP2pkhTest, testnetz: 'test').ok, isTrue);
      expect(Zahlungsanfrage.pruefe(Waehrung.bitcoin, btcP2wpkh, testnetz: 'signet').ok, isFalse,
          reason: 'eine Mainnet-Adresse auf einer Anfrage, die "Testnetz" sagt');
      expect(Zahlungsanfrage.pruefe(Waehrung.bitcoin, signetAdr, testnetz: 'regtest').ok, isFalse);
      expect(() => Zahlungsanfrage.pruefe(Waehrung.monero, xmrHaupt, testnetz: 'signet'),
          throwsArgumentError);
    });

    test('Format: "t" reist mit, die Karte und der Text sagen es', () {
      final a = Zahlungsanfrage.pruefe(Waehrung.bitcoin, signetAdr,
              betragEingabe: '0.01', testnetz: 'signet')
          .anfrage!;
      final j = jsonDecode(a.alsJson()) as Map;
      expect(j['t'], 'signet');
      expect(Zahlungsanfrage.lies(a.alsJson())!.testnetz, 'signet');
      expect(a.alsKlartext(), contains('TESTNET'));
      // Mainnet-Adresse mit "t", "t" bei Monero, unbekanntes Netz: abgewiesen.
      for (final schlecht in [
        {'v': 1, 'w': 'btc', 'a': btcP2wpkh, 't': 'signet'},
        {'v': 1, 'w': 'xmr', 'a': xmrHaupt, 't': 'signet'},
        {'v': 1, 'w': 'btc', 'a': signetAdr, 't': 'mainnet'},
      ]) {
        expect(Zahlungsanfrage.lies(jsonEncode(schlecht)), isNull, reason: '$schlecht');
      }
    });
  });

  group('Beleg', () {
    test('baut, liest, und prueft wie eine Anfrage', () {
      final b = Zahlungsbeleg.baue(adresse: btcP2wpkh, sat: 150000, txid: txid, anfrage: 'm1')!;
      final z = Zahlungsbeleg.lies(b.alsJson())!;
      expect([z.adresse, z.sat, z.txid, z.anfrage, z.testnetz], [btcP2wpkh, 150000, txid, 'm1', null]);
      expect(z.betragText, '0.0015 BTC');
      expect(Zahlungsbeleg.baue(adresse: btcP2wpkh, sat: 0, txid: txid), isNull);
      expect(Zahlungsbeleg.baue(adresse: btcP2wpkh, sat: 1, txid: 'xyz'), isNull);
      expect(Zahlungsbeleg.baue(adresse: regtestAdr, sat: 1, txid: txid), isNull);
      expect(Zahlungsbeleg.baue(adresse: regtestAdr, sat: 1, txid: txid, testnetz: 'regtest'), isNotNull);
      expect(Zahlungsbeleg.baue(adresse: btcP2wpkh, sat: 1, txid: txid, anfrage: '../x'), isNull);
    });

    test('EIN BELEG IST NIE EINE ANFRAGE — auch nicht fuer eine App, die nur Anfragen kennt', () {
      final b = Zahlungsbeleg.baue(adresse: btcP2wpkh, sat: 150000, txid: txid)!;
      expect(Zahlungsanfrage.lies(b.alsJson()), isNull);
      final p = Payload.fromBytes(Payload.beleg('m2', b, DateTime.utc(2026, 11, 30)).toBytes());
      expect(p.zahlung, isNull, reason: 'er reist in "zb", nicht in "z"');
      expect(p.zahlungsanfrage, isNull);
      expect(p.zahlungsbeleg!.txid, txid);
      expect(p.text, contains('Payment sent'));
      expect(p.text, contains(txid));
    });

    test('ein kaputtes "zb" faellt still weg', () {
      final j = {'id': 'm1', 't': 1, 'x': 'hallo', 'zb': '{"v":1,"a":"x","s":1,"x":"y"}'};
      final p = Payload.fromBytes(
          Uint8List.fromList([1, ...utf8.encode(jsonEncode(j)), 0x80]));
      expect(p.beleg, isNull);
      expect(p.text, 'hallo');
    });
  });
}
