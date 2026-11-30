// zahlungsanfrage_test.dart — Adressen und Rechnungen streng pruefen.
//
// Die guten wie die schlechten Beispiele kommen aus den offiziellen
// Testvektoren (BIP173/BIP350, BOLT11) oder aus unabhaengigen Bibliotheken
// (test/support/zahlung_hilfe.dart). Ein Test, der nur prueft, dass der
// eigene Kodierer zum eigenen Dekodierer passt, saehe einen gemeinsamen
// Denkfehler nicht.

import 'dart:convert';
import 'dart:typed_data';

import 'package:bitdm/core/qr_bild.dart';
import 'package:bitdm/core/qr_leser.dart';
import 'package:bitdm/core/zahlung/base58.dart';
import 'package:bitdm/core/zahlung/zahlungsanfrage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/zahlung_hilfe.dart';

String hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

ZahlungsPruefung btc(String s, {String betrag = '', String notiz = ''}) =>
    Zahlungsanfrage.pruefe(Waehrung.bitcoin, s,
        betragEingabe: betrag, notizEingabe: notiz);
ZahlungsPruefung xmr(String s, {String betrag = ''}) =>
    Zahlungsanfrage.pruefe(Waehrung.monero, s, betragEingabe: betrag);
ZahlungsPruefung ln(String s, {DateTime? jetzt}) =>
    Zahlungsanfrage.pruefe(Waehrung.lightning, s,
        jetzt: jetzt ?? DateTime.utc(2017, 6, 1, 10, 57, 40));

/// Ein Zeichen in der Mitte gegen ein anderes erlaubtes tauschen — der
/// haeufigste Tippfehler.
String vertippt(String s, String alphabet) {
  final i = s.length ~/ 2;
  final neu = alphabet[(alphabet.indexOf(s[i]) + 1) % alphabet.length];
  return s.substring(0, i) + neu + s.substring(i + 1);
}

const bech32Zeichen = 'qpzry9x8gf2tvdw0s3jn54khce6mua7l';

void main() {
  group('Hashes', () {
    test('Keccak-256 ist das URSPRUENGLICHE Keccak, nicht SHA3-256', () {
      // Der Wert fuer die leere Eingabe; unabhaengig erzeugt (pycryptodomex)
      // und als Ethereum-Konstante weithin bekannt.
      expect(hex(keccak256(const [])),
          'c5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470');
      expect(hex(keccak256(const [])),
          isNot('a7ffc6f8bf1ed76651c14756a061d662f580ff4de43b49fa82d80a4b80f8434a'),
          reason: 'das waere SHA3-256 — damit ginge keine Monero-Adresse durch');
    });

    test('SHA-256 der leeren Eingabe', () {
      expect(hex(sha256(const [])),
          'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
    });
  });

  group('Bitcoin', () {
    test('gueltige Mainnet-Adressen aus BIP173/BIP350 und unabhaengig erzeugt', () {
      for (final a in [
        'BC1QW508D6QEJXTDG4Y5R3ZARVARY0C5XW7KV8F3T4', // BIP350, P2WPKH
        'bc1p0xlxvlhemja6c4dqv22uapctqupfhlxm9h8z3k2e72q4k9hcz7vqzk5jj0', // P2TR
        btcP2wpkh, btcP2wsh, btcP2tr, btcP2pkh, btcP2sh,
        '1BvBMSEYstWetqTFn5Au4m4GFg7xJaNVN2', // Bitcoin-Wiki
        '3J98t1WpEZ73CNmQviecrnyiWrnqRhWNLy',
      ]) {
        final p = btc(a);
        expect(p.ok, isTrue, reason: '$a: ${p.fehler}');
        expect(p.anfrage!.waehrung, Waehrung.bitcoin);
      }
    });

    test('Bech32 wird kanonisch klein geschrieben, Base58 bleibt, wie es ist', () {
      expect(btc('BC1QW508D6QEJXTDG4Y5R3ZARVARY0C5XW7KV8F3T4').anfrage!.ziel,
          'bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t4');
      expect(btc(btcP2pkh).anfrage!.ziel, btcP2pkh);
    });

    test('Testnetz und Regtest werden abgewiesen, mit eigenem Grund', () {
      for (final a in [
        'tb1qrp33g0q5c5txsp9arysrx4k6zdkfs4nce4xj0gdcccefvpysxf3q0sl5k7',
        btcP2trTest, btcRegtest, btcP2pkhTest, btcP2shTest,
      ]) {
        expect(btc(a).fehler, ZahlungsFehler.testnetz, reason: a);
      }
    });

    test('die ungueltigen Adressen aus BIP350 gehen alle nicht durch', () {
      for (final a in [
        'tc1p0xlxvlhemja6c4dqv22uapctqupfhlxm9h8z3k2e72q4k9hcz7vq5zuyut',
        'bc1p0xlxvlhemja6c4dqv22uapctqupfhlxm9h8z3k2e72q4k9hcz7vqh2y7hd',
        'BC1S0XLXVLHEMJA6C4DQV22UAPCTQUPFHLXM9H8Z3K2E72Q4K9HCZ7VQ54WELL',
        'bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kemeawh',
        'bc1p38j9r5y49hruaue7wxjce0updqjuyyx0kh56v8s25huc6995vvpql3jow4',
        'BC130XLXVLHEMJA6C4DQV22UAPCTQUPFHLXM9H8Z3K2E72Q4K9HCZ7VQ7ZWS8R',
        'bc1pw5dgrnzv',
        'bc1p0xlxvlhemja6c4dqv22uapctqupfhlxm9h8z3k2e72q4k9hcz7v8n0nx0muaewav253zgeav',
        'BC1QR508D6QEJXTDG4Y5R3ZARVARYV98GJ9P',
        'bc1p0xlxvlhemja6c4dqv22uapctqupfhlxm9h8z3k2e72q4k9hcz7v07qwwzcrf',
        'bc1gmk9yu',
        btcP2trAltePruefsumme,
      ]) {
        expect(btc(a).ok, isFalse, reason: a);
      }
    });

    test('gueltig nach BIP350, aber heute nicht ausgebbar: v1 mit 40 Byte, v2, v16', () {
      for (final a in [
        'bc1pw508d6qejxtdg4y5r3zarvary0c5xw7kw508d6qejxtdg4y5r3zarvary0c5xw7kt5nd6y',
        'bc1zw508d6qejxtdg4y5r3zarvaryvaxxpcs',
        'BC1SW50QGDZ25J',
      ]) {
        expect(btc(a).fehler, ZahlungsFehler.unbekannt, reason: a);
      }
    });

    test('EIN TIPPFEHLER FAELLT AUF (Pruefsumme)', () {
      expect(btc(vertippt(btcP2wpkh, bech32Zeichen)).fehler, ZahlungsFehler.pruefsumme);
      expect(btc(vertippt(btcP2tr, bech32Zeichen)).fehler, ZahlungsFehler.pruefsumme);
      expect(btc(vertippt(btcP2pkh, base58Alphabet)).fehler, ZahlungsFehler.pruefsumme);
    });

    test('gemischte Gross- und Kleinschreibung ist keine Adresse', () {
      expect(btc('bc1qcatvy7ed622ax47g3vkq93ch45tcem9lwp0cZH').ok, isFalse);
    });
  });

  group('Monero', () {
    test('Haupt-, Unter- und integrierte Adresse, dazu das Spendenkonto des Projekts', () {
      for (final a in [xmrHaupt, xmrUnter, xmrIntegriert, xmrSpendenkonto]) {
        final p = xmr(a);
        expect(p.ok, isTrue, reason: '$a: ${p.fehler}');
        expect(p.anfrage!.ziel, a);
      }
    });

    test('Testnet und Stagenet werden abgewiesen', () {
      for (final a in [xmrTestnet, xmrStagenet, xmrStagenetUnter]) {
        expect(xmr(a).fehler, ZahlungsFehler.testnetz, reason: a);
      }
    });

    test('ein Tippfehler bricht die Keccak-Pruefsumme', () {
      expect(xmr(vertippt(xmrHaupt, base58Alphabet)).fehler, ZahlungsFehler.pruefsumme);
      expect(xmr(vertippt(xmrIntegriert, base58Alphabet)).fehler, ZahlungsFehler.pruefsumme);
    });

    test('falsche Laenge ist keine Monero-Adresse', () {
      expect(xmr(xmrHaupt.substring(1)).fehler, ZahlungsFehler.unbekannt);
      expect(xmr('${xmrHaupt}1').fehler, ZahlungsFehler.unbekannt);
    });

    test('der Block-Dekodierer liest 95 Zeichen zu 69 Byte (8×11 + 7 Zeichen)', () {
      expect(moneroBase58Lesen(xmrHaupt)!.length, 69);
      expect(moneroBase58Lesen(xmrIntegriert)!.length, 77);
      // Ein letzter Block aus 7 Zeichen traegt hoechstens 5 Byte; "zzzzzzz"
      // waere mehr — keine gueltige Schreibweise.
      expect(moneroBase58Lesen('${xmrHaupt.substring(0, 88)}zzzzzzz'), isNull);
    });
  });

  group('Lightning (BOLT11)', () {
    test('die Beispiele der Spezifikation: Betrag, Beschreibung, Frist', () {
      final kaffee = LightningRechnung.lies(lnKaffee).rechnung!;
      expect(kaffee.betragMsat, BigInt.from(250000000)); // 2500u = 250 000 sat
      expect(kaffee.beschreibung, '1 cup coffee');
      expect(kaffee.gueltig, const Duration(seconds: 60));
      expect(kaffee.erstellt, DateTime.fromMillisecondsSinceEpoch(1496314658000, isUtc: true));

      final spende = LightningRechnung.lies(lnSpende).rechnung!;
      expect(spende.betragMsat, isNull);
      expect(spende.beschreibung, 'Please consider supporting this project');
      expect(spende.gueltig, const Duration(hours: 1), reason: 'Vorgabe ohne x');

      expect(LightningRechnung.lies(lnNonsens).rechnung!.beschreibung, 'ナンセンス 1杯');

      final gehasht = LightningRechnung.lies(lnGehasht).rechnung!;
      expect(gehasht.betragMsat, BigInt.from(2000000000)); // 20m
      expect(gehasht.beschreibung, isNull);

      // pico-BTC: 9678785340p = 967878534 msat = 0.00967878534 BTC
      expect(LightningRechnung.lies(lnPico).rechnung!.betragMsat, BigInt.from(967878534));
    });

    test('Grossbuchstaben (wie im QR-Code) gehen, kanonisch wird klein', () {
      final p = ln(lnGross);
      expect(p.ok, isTrue, reason: '${p.fehler}');
      expect(p.anfrage!.ziel, lnGross.toLowerCase());
      expect(p.anfrage!.betragText, '0.025 BTC');
    });

    test('Testnet-Rechnung wird abgewiesen', () {
      expect(ln(lnTestnet).fehler, ZahlungsFehler.testnetz);
      expect(ln('lnbcrt${lnKaffee.substring(4)}').fehler, ZahlungsFehler.testnetz,
          reason: '"lnbcrt" beginnt mit "lnbc" und ist doch Regtest');
    });

    test('die ungueltigen Rechnungen der Spezifikation gehen nicht durch', () {
      for (final r in [
        lnFalschePruefsumme, lnOhneTrenner, lnGemischt, lnZuKurz,
        lnFalscherFaktor, lnUnterMsat, lnOhneP, lnZweiP,
      ]) {
        expect(ln(r).ok, isFalse, reason: r.substring(0, 24));
      }
    });

    test('eine abgelaufene Rechnung geht nicht hinaus', () {
      final erstellt = DateTime.fromMillisecondsSinceEpoch(1496314658000, isUtc: true);
      expect(ln(lnKaffee, jetzt: erstellt.add(const Duration(seconds: 30))).ok, isTrue);
      expect(ln(lnKaffee, jetzt: erstellt.add(const Duration(seconds: 60))).fehler,
          ZahlungsFehler.abgelaufen);
    });

    test('der Betrag kommt aus der Rechnung, ein eingetippter zaehlt nicht', () {
      final p = Zahlungsanfrage.pruefe(Waehrung.lightning, lnKaffee,
          betragEingabe: '5', jetzt: DateTime.utc(2017, 6, 1, 10, 57, 40));
      expect(p.anfrage!.betrag, isNull);
      expect(p.anfrage!.betragText, '0.0025 BTC');
      expect(p.anfrage!.satText, '250 000 sat');
    });

    test('die Testhilfe baut Rechnungen, die der Leser versteht', () {
      final r = LightningRechnung.lies(testRechnung(betrag: '1500n', beschreibung: 'Brot')).rechnung!;
      expect(r.betragMsat, BigInt.from(150000));
      expect(r.beschreibung, 'Brot');
      expect(r.abgelaufen(DateTime.now()), isFalse);
    });
  });

  group('Eingabe bereinigen', () {
    test('Leerzeichen, Umbrueche und unsichtbare Zeichen in der Adresse fallen weg', () {
      final zerlegt = '  bc1qcatvy7ed\n622ax47g3vkq\u200B93ch45tcem\u202E9lwp0czh\uFEFF ';
      final p = btc(zerlegt);
      expect(p.ok, isTrue, reason: '${p.fehler}');
      expect(p.anfrage!.ziel, btcP2wpkh);
    });

    test('ein eingefuegter Zahlungslink: Schema ab, Betrag aus dem Link', () {
      final p = btc('BITCOIN:$btcP2wpkh?amount=0.0015&label=Foo');
      expect(p.ok, isTrue, reason: '${p.fehler}');
      expect(p.anfrage!.ziel, btcP2wpkh);
      expect(p.anfrage!.betrag, '0.0015');
      final m = xmr('monero:$xmrHaupt?tx_amount=2.5');
      expect(m.anfrage!.betrag, '2.5');
      expect(ln('lightning:$lnKaffee').ok, isTrue);
    });

    test('ein kyrillisches "\u0430" in der Adresse ist kein "a"', () {
      expect(btc(btcP2wpkh.replaceFirst('a', '\u0430')).fehler, ZahlungsFehler.unbekannt);
    });

    test('eine Adresse der falschen Waehrung sagt, welche es ist', () {
      final p = btc(xmrHaupt);
      expect(p.fehler, ZahlungsFehler.falscheWaehrung);
      expect(p.erkannt, Waehrung.monero);
      expect(btc(lnKaffee).erkannt, Waehrung.lightning);
      expect(xmr(btcP2tr).fehler, ZahlungsFehler.falscheWaehrung);
    });

    test('leer ist leer', () {
      expect(btc('   ').fehler, ZahlungsFehler.leer);
      expect(btc('bitcoin:').fehler, ZahlungsFehler.leer);
    });
  });

  group('Betrag', () {
    String? b(String e, [Waehrung w = Waehrung.bitcoin]) => Zahlungsanfrage.pruefe(
            w, w == Waehrung.monero ? xmrHaupt : btcP2wpkh,
            betragEingabe: e)
        .anfrage
        ?.betrag;

    test('normalisiert: Komma, fuehrende und folgende Nullen', () {
      expect(b('0,0015'), '0.0015');
      expect(b('00.50000'), '0.5');
      expect(b('21000000'), '21000000');
      expect(b('0.100000000'), '0.1', reason: 'Nullen hinter der 8. Stelle sind keine Genauigkeit');
      expect(b('0.000000000001', Waehrung.monero), '0.000000000001');
    });

    test('abgewiesen: null, negativ, Exponent, zu genau, zu viel, mehrdeutig', () {
      for (final e in [
        '0', '0.0', '-1', '+1', '1e-3', '0.000000001', '21000000.00000001',
        '1.000,5', '1,000,000', 'abc', '١٢', '0x10',
      ]) {
        expect(
            Zahlungsanfrage.pruefe(Waehrung.bitcoin, btcP2wpkh, betragEingabe: e).fehler,
            ZahlungsFehler.betrag,
            reason: e);
      }
      expect(
          Zahlungsanfrage.pruefe(Waehrung.monero, xmrHaupt, betragEingabe: '0.0000000000001')
              .fehler,
          ZahlungsFehler.betrag);
      expect(
          Zahlungsanfrage.pruefe(Waehrung.monero, xmrHaupt, betragEingabe: '18446745').fehler,
          ZahlungsFehler.betrag,
          reason: 'mehr als 2^64 Piconero');
    });
  });

  group('Notiz', () {
    test('Richtungs- und Steuerzeichen fallen weg, Umbrueche werden Leerzeichen', () {
      final p = btc(btcP2wpkh, notiz: 'Pizza\u202Egpj.exe\nund\tGetränke\u0007 \u200F');
      expect(p.anfrage!.notiz, 'Pizzagpj.exe und Getränke');
    });

    test('zusammengesetzte Emoji bleiben ganz', () {
      expect(btc(btcP2wpkh, notiz: 'Danke 👨‍👩‍👧 ❤️').anfrage!.notiz, 'Danke 👨‍👩‍👧 ❤️');
    });

    test('zu lang wird abgewiesen, leer wird null', () {
      expect(btc(btcP2wpkh, notiz: 'x' * 141).fehler, ZahlungsFehler.notiz);
      expect(btc(btcP2wpkh, notiz: 'x' * 140).ok, isTrue);
      expect(btc(btcP2wpkh, notiz: ' \u200B ').anfrage!.notiz, isNull);
    });
  });

  group('Wiederherstellungswoerter', () {
    test('zwoelf Woerter im Adressfeld oder in der Notiz gehen nicht hinaus', () {
      expect(btc(zwoelfWoerter).fehler, ZahlungsFehler.woerter);
      expect(btc(btcP2wpkh, notiz: zwoelfWoerter).fehler, ZahlungsFehler.woerter);
      expect(btc(zwoelfWoerter.toUpperCase().replaceAll(' ', ', ')).fehler,
          ZahlungsFehler.woerter);
    });

    test('eine gewoehnliche Notiz loest es nicht aus', () {
      expect(btc(btcP2wpkh, notiz: 'Pizza und Getränke von gestern Abend, danke!').ok, isTrue);
      expect(btc(btcP2wpkh, notiz: 'for the concert tickets and the bus').ok, isTrue);
    });
  });

  group('Format', () {
    test('Rundlauf durch alsJson und lies', () {
      for (final p in [
        btc(btcP2wpkh, betrag: '0.0015', notiz: 'Pizza'),
        btc(btcP2pkh),
        xmr(xmrUnter, betrag: '1.25'),
        ln(lnKaffee),
      ]) {
        final a = p.anfrage!;
        final b = Zahlungsanfrage.lies(a.alsJson())!;
        expect([b.waehrung, b.ziel, b.betrag, b.notiz], [a.waehrung, a.ziel, a.betrag, a.notiz]);
      }
    });

    test('lies glaubt nichts: Fassung, Waehrung, Schreibweise, Betrag, Notiz', () {
      String j(Map<String, Object?> m) => jsonEncode(m);
      final gut = {'v': 1, 'w': 'btc', 'a': btcP2wpkh};
      expect(Zahlungsanfrage.lies(j(gut)), isNotNull);
      for (final schlecht in [
        {...gut, 'v': 2},
        {...gut, 'v': '1'},
        {...gut, 'w': 'eth'},
        {...gut, 'a': btcP2wpkh.toUpperCase()},
        {...gut, 'a': ' $btcP2wpkh'},
        {...gut, 'a': '$btcP2wpkh\u200B'},
        {...gut, 'a': btcRegtest},
        {...gut, 'a': xmrHaupt},
        {...gut, 'b': '0.10'},
        {...gut, 'b': 0.1},
        {...gut, 'n': 'x' * 141},
        {...gut, 'n': 5},
        {'v': 1, 'w': 'ln', 'a': lnKaffee, 'b': '1'},
      ]) {
        expect(Zahlungsanfrage.lies(j(schlecht)), isNull, reason: '$schlecht');
      }
      for (final kaputt in ['', 'null', '[]', '{', '"x"', j({...gut, 'n': 'x' * 5000})]) {
        expect(Zahlungsanfrage.lies(kaputt), isNull, reason: kaputt);
      }
    });

    test('eine abgelaufene Rechnung bleibt lesbar — die Karte sagt es dann', () {
      final a = Zahlungsanfrage.lies(jsonEncode({'v': 1, 'w': 'ln', 'a': lnKaffee}));
      expect(a, isNotNull);
      expect(a!.rechnung!.abgelaufen(DateTime.now()), isTrue);
    });

    test('die Notiz bekommt beim Lesen dieselbe Reinigung', () {
      final a = Zahlungsanfrage.lies(
          jsonEncode({'v': 1, 'w': 'btc', 'a': btcP2wpkh, 'n': 'A\u202EB\u2066C'}))!;
      expect(a.notiz, 'ABC');
    });

    test('Zahlungslinks: BIP21, lightning:, monero: — ohne Notiz', () {
      expect(btc(btcP2wpkh, betrag: '0.0015', notiz: 'geheim').anfrage!.bezahlLink.toString(),
          'bitcoin:$btcP2wpkh?amount=0.0015');
      expect(btc(btcP2wpkh).anfrage!.bezahlLink.toString(), 'bitcoin:$btcP2wpkh');
      expect(xmr(xmrHaupt, betrag: '1.5').anfrage!.bezahlLink.toString(),
          'monero:$xmrHaupt?tx_amount=1.5');
      expect(ln(lnKaffee).anfrage!.bezahlLink.toString(), 'lightning:$lnKaffee');
    });

    test('Lightning im QR-Code in Grossbuchstaben (alphanumerischer Modus)', () {
      expect(ln(lnKaffee).anfrage!.qrInhalt, 'LIGHTNING:${lnKaffee.toUpperCase()}');
    });

    test('die Fassung fuer aeltere Apps: zweisprachig, mit Link in fester Schrift', () {
      final text = btc(btcP2wpkh, betrag: '0.0015', notiz: 'Pizza').anfrage!.alsKlartext();
      expect(text, contains('Zahlungsanfrage / Payment request'));
      expect(text, contains('Bitcoin · 0.0015 BTC'));
      expect(text, contains('Pizza'));
      expect(text, contains('`bitcoin:$btcP2wpkh?amount=0.0015`'));
      expect(text, isNot(contains('—')), reason: 'keine Gedankenstriche in App-Texten');
    });
  });

  group('QR-Code', () {
    // Derselbe Weg wie test/core/qr_rundlauf_test.dart: Matrix → Bild → Leser.
    String? rundlauf(String inhalt) {
      final feld = QrBild.matrixVon(inhalt)!;
      const modul = 4, rand = 4;
      final n = feld.length;
      final kante = (n + 2 * rand) * modul;
      final bild = Uint8List(kante * kante)..fillRange(0, kante * kante, 235);
      for (var y = 0; y < n; y++) {
        for (var x = 0; x < n; x++) {
          if (!feld[y][x]) continue;
          for (var dy = 0; dy < modul; dy++) {
            for (var dx = 0; dx < modul; dx++) {
              bild[((y + rand) * modul + dy) * kante + (x + rand) * modul + dx] = 20;
            }
          }
        }
      }
      return QrLeser().lies(bild, kante, kante, kante);
    }

    test('was die Karte zeigt, liest ein Scanner zurueck — fuer alle drei Waehrungen', () {
      for (final a in [
        btc(btcP2tr, betrag: '0.0015').anfrage!,
        xmr(xmrIntegriert, betrag: '0.000000000001').anfrage!,
        ln(lnPico).anfrage!,
      ]) {
        expect(rundlauf(a.qrInhalt), a.qrInhalt);
      }
    });
  });
}
