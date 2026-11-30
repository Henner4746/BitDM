// zahlung_hilfe.dart — Testdaten fuer Zahlungsanfragen.
//
// Die Adressen stammen NICHT aus dem eigenen Code: sie kommen aus den
// offiziellen Testvektoren (BIP173/BIP350, BOLT11) oder wurden am 30.11.2026
// in CT 107 mit unabhaengigen Bibliotheken erzeugt und gegengeprueft
// (PyPI: bech32 1.2.0 fuer SegWit v0, embit 0.8.0 fuer Taproot, base58 2.1.1,
// monero 1.1.1, pycryptodomex 3.24.2). Schluessel und Hashes darin sind SHA-256 von festen
// Woertern ("bitdm-spend" usw.) — zu keiner dieser Adressen gibt es einen
// privaten Schluessel, den irgendwer kennt.

import 'dart:convert';

import 'package:bitdm/core/zahlung/bech32.dart';

/// Bitcoin, Mainnet.
const btcP2wpkh = 'bc1qcatvy7ed622ax47g3vkq93ch45tcem9lwp0czh';
const btcP2wsh = 'bc1qfvvsr7yc9x7e5a9ds9rryetas7jrxg8jg2mf05s4jzntgncqy6gsx6skrv';
const btcP2tr = 'bc1ptyzugfzj0fwg7788dgh25hz4n2nn7j3fxnzeqxwxdy5q8dc27jeqgvy3p8';

/// Dasselbe Programm, aber mit der ALTEN Bech32-Pruefsumme — so, wie das
/// PyPI-Paket bech32 1.2.0 es fuer v1 kodiert (es kennt kein Bech32m). Nach
/// BIP350 ungueltig; die Pruefung hat genau das am 30.11.2026 gefunden, als
/// dieser Wert noch als "gueltig" in dieser Datei stand. Taproot-Vektoren
/// deshalb aus embit 0.8.0.
const btcP2trAltePruefsumme = 'bc1ptyzugfzj0fwg7788dgh25hz4n2nn7j3fxnzeqxwxdy5q8dc27jeqas5ay9';
const btcP2pkh = '1AMysFZ6j9XruTkZ5SRhJEATibz393oyRT';
const btcP2sh = '32nQwNMU7DJUPkDCTufKdWqoALfVCNT5Um';

/// Bitcoin, Testnetz und Regtest.
const btcP2trTest = 'tb1ptyzugfzj0fwg7788dgh25hz4n2nn7j3fxnzeqxwxdy5q8dc27jeqlyj7mg';
const btcRegtest = 'bcrt1qcatvy7ed622ax47g3vkq93ch45tcem9lxwdxwd';
const btcP2pkhTest = 'mpswAJe5YAy7gaEAo1Q589Nnabak5irfQP';
const btcP2shTest = '2N2cCrXyZtWMbCR5XsfiALoWf5UUvWidr5X';

/// Monero, Mainnet (Haupt-, Unter-, integrierte Adresse).
const xmrHaupt =
    '43QoJnmd8utiUDe78SAofe6AaAEZqE3osQNRyH1CZFfQXb8vGwKNuhJKNbLbmpcEzV1yK2tgDDuSpiYB6deWzW6EDc4BYam';
const xmrUnter =
    '84EweARTjLJiUDe78SAofe6AaAEZqE3osQNRyH1CZFfQXb8vGwKNuhJKNbLbmpcEzV1yK2tgDDuSpiYB6deWzW6EDcdf8xC';
const xmrIntegriert =
    '4D7UKbb7kBQiUDe78SAofe6AaAEZqE3osQNRyH1CZFfQXb8vGwKNuhJKNbLbmpcEzV1yK2tgDDuSpiYB6deWzW6EKh2YRBAhLv3HkGXQ6K';

/// Die Spendenadresse des Monero-Projekts (General Fund) — eine echte,
/// veroeffentlichte Adresse; von der Monero-Bibliothek als Mainnet bestaetigt.
const xmrSpendenkonto =
    '44AFFq5kSiGBoZ4NMDwYtN18obc8AemS33DBLWs3H7otXft3XjrpDtQGv7SqSsaBYBb98uNbr2VBBEt7f2wfn3RVGQBEP3A';

/// Monero, Testnet und Stagenet.
const xmrTestnet =
    '9txLo3RtRGziUDe78SAofe6AaAEZqE3osQNRyH1CZFfQXb8vGwKNuhJKNbLbmpcEzV1yK2tgDDuSpiYB6deWzW6EDXYtZdT';
const xmrStagenet =
    '53cqPdganWziUDe78SAofe6AaAEZqE3osQNRyH1CZFfQXb8vGwKNuhJKNbLbmpcEzV1yK2tgDDuSpiYB6deWzW6EDZj9Kdm';
const xmrStagenetUnter =
    '742uZKWW5jCiUDe78SAofe6AaAEZqE3osQNRyH1CZFfQXb8vGwKNuhJKNbLbmpcEzV1yK2tgDDuSpiYB6deWzW6EDdRUVv8';

/// BOLT11, Beispiele aus der Spezifikation (11-payment-encoding.md).
///
/// "Please send $3 for a cup of coffee to the same peer, within one minute":
/// 2500u, Beschreibung "1 cup coffee", Frist 60 s, Zeitstempel 1496314658.
const lnKaffee =
    'lnbc2500u1pvjluezsp5zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zygspp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdq5xysxxatsyp3k7enxv4jsxqzpu9qrsgquk0rl77nj30yxdy8j9vdx85fkpmdla2087ne0xh8nhedh8w27kyke0lp53ut353s06fv3qfegext0eh0ymjpf39tuven09sam30g4vgpfna3rh';

/// "Please make a donation of any amount": ohne Betrag.
const lnSpende =
    'lnbc1pvjluezsp5zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zygspp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdpl2pkx2ctnv5sxxmmwwd5kgetjypeh2ursdae8g6twvus8g6rfwvs8qun0dfjkxaq9qrsgq357wnc5r2ueh7ck6q93dj32dlqnls087fxdwk8qakdyafkq3yap9us6v52vjjsrvywa6rt52cm9r9zqt8r2t7mlcwspyetp5h2tztugp9lfyql';

/// "nonsense (ナンセンス 1杯)": Beschreibung in UTF-8.
const lnNonsens =
    'lnbc2500u1pvjluezsp5zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zygspp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdpquwpc4curk03c9wlrswe78q4eyqc7d8d0xqzpu9qrsgqhtjpauu9ur7fw2thcl4y9vfvh4m9wlfyz2gem29g5ghe2aak2pm3ps8fdhtceqsaagty2vph7utlgj48u0ged6a337aewvraedendscp573dxr';

/// "$24 for an entire list of things (hashed)": nur Beschreibungs-Hash.
const lnGehasht =
    'lnbc20m1pvjluezsp5zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zygspp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqhp58yjmdan79s6qqdhdzgynm4zwqd5d7xmw5fk98klysy043l2ahrqs9qrsgq7ea976txfraylvgzuxs8kgcw23ezlrszfnh8r6qtfpr6cxga50aj6txm9rxrydzd06dfeawfk6swupvz4erwnyutnjq7x39ymw6j38gp7ynn44';

/// Dieselbe auf dem Testnet.
const lnTestnet =
    'lntb20m1pvjluezsp5zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zygshp58yjmdan79s6qqdhdzgynm4zwqd5d7xmw5fk98klysy043l2ahrqspp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqfpp3x9et2e20v6pu37c5d9vax37wxq72un989qrsgqdj545axuxtnfemtpwkc45hx9d2ft7x04mt8q7y6t0k2dge9e7h8kpy9p34ytyslj3yu569aalz2xdk8xkd7ltxqld94u8h2esmsmacgpghe9k8';

/// "0.00967878534 BTC ... amount in pico-BTC".
const lnPico =
    'lnbc9678785340p1pwmna7lpp5gc3xfm08u9qy06djf8dfflhugl6p7lgza6dsjxq454gxhj9t7a0sd8dgfkx7cmtwd68yetpd5s9xar0wfjn5gpc8qhrsdfq24f5ggrxdaezqsnvda3kkum5wfjkzmfqf3jkgem9wgsyuctwdus9xgrcyqcjcgpzgfskx6eqf9hzqnteypzxz7fzypfhg6trddjhygrcyqezcgpzfysywmm5ypxxjemgw3hxjmn8yptk7untd9hxwg3q2d6xjcmtv4ezq7pqxgsxzmnyyqcjqmt0wfjjq6t5v4khxsp5zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zygsxqyjw5qcqp2rzjq0gxwkzc8w6323m55m4jyxcjwmy7stt9hwkwe2qxmy8zpsgg7jcuwz87fcqqeuqqqyqqqqlgqqqqn3qq9q9qrsgqrvgkpnmps664wgkp43l22qsgdw4ve24aca4nymnxddlnp8vh9v2sdxlu5ywdxefsfvm0fq3sesf08uf6q9a2ke0hc9j6z6wlxg5z5kqpu2v9wz';

/// "Same, but all upper case."
const lnGross =
    'LNBC25M1PVJLUEZPP5QQQSYQCYQ5RQWZQFQQQSYQCYQ5RQWZQFQQQSYQCYQ5RQWZQFQYPQDQ5VDHKVEN9V5SXYETPDEESSP5ZYG3ZYG3ZYG3ZYG3ZYG3ZYG3ZYG3ZYG3ZYG3ZYG3ZYG3ZYG3ZYGS9Q5SQQQQQQQQQQQQQQQQSGQ2A25DXL5HRNTDTN6ZVYDT7D66HYZSYHQS4WDYNAVYS42XGL6SGX9C4G7ME86A27T07MDTFRY458RTJR0V92CNMSWPSJSCGT2VCSE3SGPZ3UAPA';

/// Ungueltige aus der Spezifikation.
const lnFalschePruefsumme =
    'lnbc2500u1pvjluezpp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdpquwpc4curk03c9wlrswe78q4eyqc7d8d0xqzpuyk0sg5g70me25alkluzd2x62aysf2pyy8edtjeevuv4p2d5p76r4zkmneet7uvyakky2zr4cusd45tftc9c5fh0nnqpnl2jfll544esqchsrnt';
const lnOhneTrenner =
    'pvjluezpp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdpquwpc4curk03c9wlrswe78q4eyqc7d8d0xqzpuyk0sg5g70me25alkluzd2x62aysf2pyy8edtjeevuv4p2d5p76r4zkmneet7uvyakky2zr4cusd45tftc9c5fh0nnqpnl2jfll544esqchsrny';
const lnGemischt =
    'LNBC2500u1pvjluezpp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdpquwpc4curk03c9wlrswe78q4eyqc7d8d0xqzpuyk0sg5g70me25alkluzd2x62aysf2pyy8edtjeevuv4p2d5p76r4zkmneet7uvyakky2zr4cusd45tftc9c5fh0nnqpnl2jfll544esqchsrny';
const lnZuKurz =
    'lnbc1pvjluezpp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdpl2pkx2ctnv5sxxmmwwd5kgetjypeh2ursdae8g6na6hlh';
const lnFalscherFaktor =
    'lnbc2500x1pvjluezpp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdq5xysxxatsyp3k7enxv4jsxqzpusp5zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zygs9qrsgqrrzc4cvfue4zp3hggxp47ag7xnrlr8vgcmkjxk3j5jqethnumgkpqp23z9jclu3v0a7e0aruz366e9wqdykw6dxhdzcjjhldxq0w6wgqcnu43j';
const lnUnterMsat =
    'lnbc2500000001p1pvjluezpp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdq5xysxxatsyp3k7enxv4jsxqzpusp5zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zygs9qrsgq0lzc236j96a95uv0m3umg28gclm5lqxtqqwk32uuk4k6673k6n5kfvx3d2h8s295fad45fdhmusm8sjudfhlf6dcsxmfvkeywmjdkxcp99202x';
const lnOhneP =
    'lnbc25m1pvjluezdq5vdhkven9v5sxyetpdeessp5zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zygs9q5sqqqqqqqqqqqqqqqqsgqjy08jd52dtj25pefkh0enc54lxtjtr8wnum2msrq2d8uztp9vhhpccq93ljpff0kkjgzkzcp2czlyenjphf6upazjlc8uxw7za0ynusqrfhg8u';
const lnZweiP =
    'lnbc1pvjluezpp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqpp5lllllllllllllllllllllllllllllllllllllllllllllllllllsdpyv36hqmrfvdshgefqwpshjmt9de6zq6rpwd5qsp5zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zygs9g3f93cqturay6zk2fyfcmeflphlzew9wfq0n5nf9hqnlwxthtzqcljcuurljyd2vngkya5hndakf33ghly97qm5nc3umj7jep22nfsq3nr0w8';

/// Eine BOLT11-Rechnung mit FRISCHEM Zeitstempel — fuer Oberflaechentests,
/// in denen eine Rechnung noch gueltig sein muss.
///
/// Die Signatur sind 104 Null-Woerter: diese App prueft sie nicht (siehe
/// LightningRechnung), eine Wallet wuerde die Rechnung ablehnen. Kodiert mit
/// dem Bech32 aus lib/ — die Dekodierung dagegen ist an den Beispielen der
/// Spezifikation oben geprueft, nicht nur an dieser Hilfe.
String testRechnung({
  String betrag = '25u',
  String beschreibung = 'Kaffee',
  DateTime? erstellt,
  int frist = 3600,
}) {
  final zeit = (erstellt ?? DateTime.now()).toUtc().millisecondsSinceEpoch ~/ 1000;
  List<int> zahl(int wert, int woerter) =>
      [for (var i = woerter - 1; i >= 0; i--) (wert >> (5 * i)) & 31];
  List<int> feld(String typ, List<int> daten) => [
        bech32Alphabet.indexOf(typ),
        daten.length >> 5,
        daten.length & 31,
        ...daten,
      ];
  final hash = bitsUmpacken(List.filled(32, 7), 8, 5, auffuellen: true)!;
  final d = bitsUmpacken(utf8.encode(beschreibung), 8, 5, auffuellen: true)!;
  final woerter = <int>[
    ...zahl(zeit, 7),
    ...feld('p', hash),
    ...feld('s', bitsUmpacken(List.filled(32, 9), 8, 5, auffuellen: true)!),
    ...feld('d', d),
    ...feld('x', zahl(frist, 4)),
    ...List.filled(104, 0),
  ];
  final hrp = 'lnbc$betrag';
  final pruef = bech32Pruefsumme(hrp, woerter, Bech32Art.bech32);
  return '${hrp}1${[...woerter, ...pruef].map((w) => bech32Alphabet[w]).join()}';
}

/// Zwoelf Woerter aus der BIP39-Liste — KEINE echte Phrase, die Pruefsumme
/// des letzten Worts stimmt nicht einmal. Nur, um den Schutz auszuloesen.
const zwoelfWoerter =
    'abandon ability able about above absent absorb abstract absurd abuse access accident';
