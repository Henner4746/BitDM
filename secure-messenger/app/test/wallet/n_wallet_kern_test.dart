// n_wallet_kern_test.dart — was die Wallet ueber den Server und ueber sich
// selbst weiss (Nachttest vom 22.12.2026, t03 Funde 1, 2, 8, 11).
//
// Nur Regtest und Attrappen; die HTTP-Teile gegen einen Server auf diesem
// Rechner.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/core/wallet/esplora_takt.dart';
import 'package:bitdm/core/wallet/sendefehler.dart';
import 'package:bitdm/core/wallet/vermerk.dart';
import 'package:bitdm/core/wallet/wallet.dart';
import 'package:bitdm/core/wallet/woerter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/esplora_attrappe.dart';

const testWoerter =
    'abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about';

/// Zaehlt mit und antwortet auf "senden", wie der Test es will.
class _Netz extends EsploraAttrappe {
  _Netz() {
    echo = true;
  }
  Object? sendeFehler;
  final gefragt = <String>[];
  Completer<void>? halt;

  @override
  Future<int> anzahlTransaktionen(String a) async {
    gefragt.add(a);
    return super.anzahlTransaktionen(a);
  }

  @override
  Future<List<Utxo>> utxos(String a) async {
    final da = await super.utxos(a);
    if (halt != null) await halt!.future;
    return da;
  }

  @override
  Future<String> senden(String roh) async {
    gesendet.add(roh);
    if (sendeFehler != null) throw sendeFehler!;
    return txidAusRoh(roh);
  }
}

/// Nennt die ersten [bis] Adressen je Kette benutzt; ohne [wallet] alle.
class _AllesBenutzt extends _Netz {
  _AllesBenutzt(this.bis);
  int bis;
  final buchungen = <String, Map<String, Object?>>{};
  Wallet? wallet;
  Set<String>? _menge;
  Set<String> _benutzt(Wallet w) => _menge ??= {
        for (var i = 0; i < bis; i++) ...[w.adresse(0, i), w.adresse(1, i)],
      };

  @override
  Future<int> anzahlTransaktionen(String a) async {
    gefragt.add(a);
    final w = wallet;
    if (w == null) return bis > 0 ? 1 : 0;
    return _benutzt(w).contains(a) ? 1 : 0;
  }

  @override
  Future<List<Map<String, Object?>>> transaktionen(String a) async =>
      [?buchungen[a]];
}

Future<Wallet> _wallet(EsploraZugang netz) => Wallet.aus(
    WalletDaten(woerter: testWoerter.split(' '), netz: BitcoinNetz.regtest, esplora: 'x'),
    zugang: netz);

void main() {
  group('Takt', () {
    test('hoechstens zwei Anfragen zugleich', () async {
      final takt = EsploraTakt();
      var laufend = 0, meiste = 0;
      await Future.wait([
        for (var i = 0; i < 40; i++)
          takt.nimm(() async {
            laufend++;
            if (laufend > meiste) meiste = laufend;
            await Future<void>.delayed(const Duration(milliseconds: 1));
            laufend--;
          }),
      ]);
      expect(meiste, 2);
    });

    test('429: wachsende Pause fuer alle, dann geht es weiter', () async {
      final pausen = <int>[];
      final takt = EsploraTakt(warte: (d) async => pausen.add(d.inSeconds));
      var n = 0;
      final r = await Future.wait([
        for (var i = 0; i < 10; i++)
          takt.nimm(() async {
            await null;
            if (n++ < 6) throw const EsploraFehler('<html>', 429);
            return i;
          }),
      ]);
      expect(r, [for (var i = 0; i < 10; i++) i]);
      expect(pausen, [2, 5, 10], reason: 'je Runde EINE Pause, nicht je Anfrage');
    });

    test('bleibt es bei 429, geben alle zusammen auf — nicht vierzigmal nacheinander', () async {
      final pausen = <int>[];
      final takt = EsploraTakt(warte: (d) async => pausen.add(d.inSeconds));
      var n = 0;
      final r = await Future.wait([
        for (var i = 0; i < 40; i++)
          takt.nimm<Object>(() async {
            n++;
            throw const EsploraFehler('<html>', 429);
          }).catchError((Object e) => e),
      ]);
      expect(r.every((e) => e is EsploraFehler && e.status == 429), isTrue);
      expect(pausen, [2, 5, 10, 20]);
      expect(n, lessThan(15));
      // Danach faengt es von vorn an.
      expect(await takt.nimm(() async => 7), 7);
    });

    test('antwortet der Server nicht, warten die uebrigen nicht je dreissig Sekunden', () async {
      final takt = EsploraTakt();
      var n = 0;
      final r = await Future.wait([
        for (var i = 0; i < 10; i++)
          takt.nimm<Object>(() async {
            n++;
            await null;
            throw TimeoutException('zu');
          }).catchError((Object e) => e),
      ]);
      expect(n, lessThanOrEqualTo(2));
      expect(r.whereType<EsploraUnerreichbar>(), hasLength(greaterThanOrEqualTo(8)),
          reason: 'wer nichts abgeschickt hat, bekommt genau das gesagt');
    });
  });

  group('EsploraHttp gegen einen Server auf diesem Rechner', () {
    late HttpServer server;
    late void Function(HttpRequest) antworte;
    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((r) => antworte(r));
    });
    tearDown(() => server.close(force: true));
    String basis() => 'http://127.0.0.1:${server.port}';

    test('429 mit Retry-After: so lange wartet BitDM', () async {
      var n = 0;
      antworte = (r) {
        r.response.statusCode = n++ == 0 ? 429 : 200;
        r.response.headers.set('Retry-After', '7');
        r.response.write(n == 1 ? '<html>Too Many Requests</html>' : '812');
        r.response.close();
      };
      final pausen = <int>[];
      final e = EsploraHttp(basis(),
          takt: EsploraTakt(warte: (d) async => pausen.add(d.inSeconds)));
      expect(await e.blockhoehe(), 812);
      expect(pausen, [7]);
    });

    test('keine Verbindung ist etwas anderes als keine Antwort', () async {
      final zu = basis();
      await server.close(force: true);
      final e = EsploraHttp(zu);
      await expectLater(e.senden('00'), throwsA(isA<EsploraUnerreichbar>()));

      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((r) async {
        // Angenommen und aufgelegt: niemand weiss, was daraus wurde.
        await r.drain<void>();
        (await r.response.detachSocket(writeHeaders: false)).destroy();
      });
      await expectLater(
          EsploraHttp(basis()).senden('00'),
          throwsA(isNot(isA<EsploraUnerreichbar>())));
    });
  });

  group('Senden: drei Ausgaenge', () {
    late _Netz netz;
    late Wallet w;
    setUp(() async {
      netz = _Netz();
      w = await _wallet(netz);
      final a0 = w.adresse(0, 0);
      netz.anzahl[a0] = 1;
      netz.muenzen[a0] = [Utxo('11' * 32, 0, 100000, true), Utxo('22' * 32, 0, 90000, true)];
      await w.aktualisiere();
    });
    Future<Object?> sende() async {
      final z = w.baue(ziel: w.adresse(0, 7), betrag: 50000, satProVbyte: 2);
      try {
        await w.sende(z);
        return null;
      } on Object catch (e) {
        return e;
      }
    }

    test('abgelehnt: der Server hat geantwortet', () async {
      netz.sendeFehler = const EsploraFehler(
          'sendrawtransaction RPC error: {"code":-26,"message":"min relay fee not met, 0 < 141"}', 400);
      final e = await sende();
      expect(e, isA<ZahlungAbgelehnt>());
      expect(ablehnungAus((e as ZahlungAbgelehnt).text), Ablehnung.gebuehr);
      expect(knotenMeldung(e.text), 'min relay fee not met, 0 < 141');
      expect(w.stand!.muenzen, hasLength(2), reason: 'das Geld ist noch da');
    });

    test('"insufficient fee" beim ERSETZEN heisst: das Geld ist schon unterwegs', () {
      // Bitcoin Core sagt das, wenn dieselben Muenzen schon in einer anderen
      // Zahlung stecken. "Waehle eine schnellere" waere hier der falsche Rat:
      // mit hoeherer Gebuehr verdraengte die zweite Zahlung die erste.
      expect(
          ablehnungAus('sendrawtransaction RPC error: {"code":-26,"message":"insufficient fee, '
              'rejecting replacement ${'ab' * 32}, less fees than conflicting txs; '
              '0.00000141 < 0.00000282"}'),
          Ablehnung.schonAusgegeben);
      expect(ablehnungAus('replacement-adds-unconfirmed'), Ablehnung.schonAusgegeben);
      expect(ablehnungAus('mempool min fee not met, 141 < 300'), Ablehnung.gebuehr);
    });

    test('keine Verbindung oder 429: sicher nicht gesendet', () async {
      netz.sendeFehler = const EsploraUnerreichbar('zu');
      expect(await sende(), isA<ZahlungNichtGesendet>());
      netz.sendeFehler = const EsploraFehler('<html>', 429);
      expect(await sende(), isA<ZahlungNichtGesendet>());
    });

    test('alles andere ist UNKLAR, nie "nicht gesendet"', () async {
      for (final f in <Object>[
        TimeoutException('30 s'),
        const SocketException('abgerissen'),
        const EsploraFehler('Bad Gateway', 502),
        const EsploraFehler('Request Timeout', 408),
        const FormatException('?'),
      ]) {
        netz.sendeFehler = f;
        expect(await sende(), isA<ZahlungUnklar>(), reason: '$f');
      }
      netz.sendeFehler = null;
      netz.echo = false;
    });

    test('kam nur die Antwort nicht an, hilft Nachfragen', () async {
      final z = w.baue(ziel: w.adresse(0, 7), betrag: 50000, satProVbyte: 2);
      netz.sendeFehler = TimeoutException('30 s');
      netz.txs[z.txid] = {'txid': z.txid};
      expect(await w.sende(z), z.txid);
    });

    test('"schon da" ist kein Fehler', () async {
      netz.sendeFehler = const EsploraFehler(
          'sendrawtransaction RPC error: {"code":-27,"message":"Transaction already in block chain"}', 400);
      expect(await sende(), isNull);
      netz.sendeFehler = const EsploraFehler('txn-already-in-mempool', 400);
      expect(await sende(), isNull);
    });

    test('eine Abfrage von VOR der Zahlung bringt das ausgegebene Geld nicht zurueck', () async {
      netz.halt = Completer<void>();
      final laeuft = w.aktualisiere(schnell: true);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final z = w.baue(ziel: w.adresse(0, 7), betrag: 50000, satProVbyte: 2);
      await w.sende(z);
      netz.halt!.complete();
      final s = await laeuft;
      final weg = z.eingaenge.single.txid;
      expect(s.muenzen.map((m) => m.txid), isNot(contains(weg)),
          reason: 'sonst verdraengte die naechste Zahlung diese');
    });
  });

  test('Fragen: erst die ganze Luecke, danach nur das Noetige', () async {
    final netz = _Netz();
    final w = await _wallet(netz);
    netz.anzahl.addAll({w.adresse(0, 0): 1, w.adresse(0, 12): 1, w.adresse(1, 0): 1});
    netz.muenzen[w.adresse(0, 12)] = [Utxo('11' * 32, 0, 5000, true)];
    // Auch "schnell" ist beim ersten Mal gruendlich.
    await w.aktualisiere(schnell: true);
    expect(netz.gefragt.length, greaterThanOrEqualTo(40));
    netz.gefragt.clear();
    final s = await w.aktualisiere(schnell: true);
    expect(netz.gefragt.length, lessThan(30));
    expect(netz.gefragt, isNot(contains(w.adresse(0, 0))), reason: 'benutzt bleibt benutzt');
    expect(s.bestaetigt, 5000, reason: 'auch hinter einem Loch');
    expect(s.empfangsAdresse, w.adresse(0, 13));
    netz.gefragt.clear();
    await w.aktualisiere();
    expect(netz.gefragt.length, greaterThanOrEqualTo(37), reason: 'der Knopf sucht ganz');
  });

  group('Der Server sagt, welche Adressen benutzt sind', () {
    test('IMMER "BENUTZT": die Suche hoert auf, mit einem Fehler', () async {
      final netz = _AllesBenutzt(1 << 30);
      final w = await _wallet(netz);
      await expectLater(w.aktualisiere(), throwsA(isA<EsploraFehler>()));
      expect(netz.gefragt.length, lessThanOrEqualTo(2000));
      // Danach gilt nichts davon als bekannt.
      netz.bis = 0;
      netz.gefragt.clear();
      final s = await w.aktualisiere();
      expect(s.empfangsAdresse, w.adresse(0, 0));
      expect(netz.gefragt.length, lessThanOrEqualTo(60));
    });

    test('OHNE BUCHUNG bleibt die Empfangsadresse in Reichweite', () async {
      final netz = _AllesBenutzt(100);
      final w = netz.wallet = await _wallet(netz);
      final s = await w.aktualisiere();
      // Zwanzig unbenutzte in Folge sucht jede Wallet ab: 0 bis 19.
      expect(s.empfangsAdresse, w.adresse(0, 19));
      expect(s.wechselAdresse, w.adresse(1, 19));
    });

    test('mit Buchungen geht sie so weit wie noetig', () async {
      final netz = _AllesBenutzt(100);
      final w = netz.wallet = await _wallet(netz);
      netz.buchungen[w.adresse(0, 60)] = {
        'txid': 'aa' * 32,
        'vout': [
          {'scriptpubkey_address': w.adresse(0, 60), 'value': 5},
        ],
        'vin': [
          {
            'prevout': {'scriptpubkey_address': w.adresse(1, 90), 'value': 9},
          },
          null,
        ],
      };
      final s = await w.aktualisiere();
      expect(s.empfangsAdresse, w.adresse(0, 80));
      expect(s.wechselAdresse, w.adresse(1, 100), reason: 'gleich nach der letzten');
    });

    test('WILL SIE NIEMAND MEHR, hoert die Suche auf', () async {
      final netz = _AllesBenutzt(1 << 30);
      final w = await _wallet(netz);
      await expectLater(w.aktualisiere(gilt: () => netz.gefragt.length < 30),
          throwsA(isA<AbfrageAbgebrochen>()));
      expect(netz.gefragt.length, 30);
    });
  });

  test('eigenes Wechselgeld zaehlt zum Guthaben, fremdes Unbestaetigtes nicht', () async {
    final netz = _Netz();
    final w = await _wallet(netz);
    netz.anzahl.addAll({w.adresse(0, 0): 1, w.adresse(1, 0): 1});
    netz.muenzen[w.adresse(0, 0)] = [Utxo('11' * 32, 0, 700, false)];
    netz.muenzen[w.adresse(1, 0)] = [Utxo('22' * 32, 1, 3000, false)];
    final s = await w.aktualisiere();
    expect([s.bestaetigt, s.unbestaetigt, s.wechselUnterwegs], [0, 3700, 3000]);
  });

  group('Woerter', () {
    ({WoerterFehler art, int stelle, String wort})? pruefe(String s) =>
        pruefeWalletWoerter(walletWoerterAus(s));

    test('nur Laengen, die es gibt', () {
      // Beide gingen bis 2.2.0 durch: die Pruefsumme stimmt.
      for (final kurz in ['abandon abandon ability', 'abandon abandon abandon abandon abandon able']) {
        expect(Bip39.validate(kurz.split(' ')), isTrue);
        expect(pruefe(kurz)!.art, WoerterFehler.anzahl, reason: kurz);
      }
      expect(pruefe('abandon ' * 3)!.art, WoerterFehler.anzahl);
      expect(pruefe('abandon ' * 3)!.stelle, 3);
      expect(pruefe(testWoerter), isNull);
      expect(pruefe('${'abandon ' * 23}art'), isNull, reason: '24 Woerter');
      expect(pruefe('  ')!.art, WoerterFehler.leer);
    });

    test('nennt das falsche Wort und seine Stelle', () {
      final e = pruefe(testWoerter.replaceFirst('abandon abandon', 'abandon abandn'))!;
      expect([e.art, e.stelle, e.wort], [WoerterFehler.unbekanntesWort, 2, 'abandn']);
      expect(pruefe('abandon ' * 12)!.art, WoerterFehler.pruefsumme);
    });

    test('Nummern vom Zettel und Grossschreibung stoeren nicht', () {
      final w = testWoerter.split(' ');
      expect(pruefe([for (var i = 0; i < 12; i++) '${i + 1}. ${w[i].toUpperCase()}'].join('\n')), isNull);
    });
  });

  group('Vermerke', () {
    WalletVermerk v(int i, {String? hex}) => WalletVermerk(
        txid: '$i', ziel: 'z', sat: i, netz: 'regtest', chat: 'c', anfrage: 'a$i', hex: hex,
        zeit: DateTime.utc(2026, 12, 22));

    test('Rundlauf; Unbekanntes und Kaputtes schadet nicht', () {
      final l = WalletVermerk.liesAlle(WalletVermerk.alsJson([v(1, hex: 'ab'), v(2).angekommen(beleg: true)]));
      expect([l[0].unklar, l[0].hex, l[0].anfrage, l[0].zeit], [true, 'ab', 'a1', DateTime.utc(2026, 12, 22)]);
      expect([l[1].unklar, l[1].beleg, l[1].sat], [false, true, 2]);
      expect(WalletVermerk.liesAlle(null), isEmpty);
      expect(WalletVermerk.liesAlle('kaputt'), isEmpty);
      final j = jsonDecode(WalletVermerk.alsJson([v(1)])) as List;
      expect(WalletVermerk.liesAlle(jsonEncode([...j, {'neu': 1}])), hasLength(1));
    });

    test('wird die Liste lang, fallen alte weg — unklare nie', () {
      final l = WalletVermerk.liesAlle(
          WalletVermerk.alsJson([v(0, hex: 'ab'), for (var i = 1; i <= 400; i++) v(i)]));
      expect(l, hasLength(300));
      expect(l.first.unklar, isTrue);
      expect(l.last.sat, 400);
    });
  });
}
