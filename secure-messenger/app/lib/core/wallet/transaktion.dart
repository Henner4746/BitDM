// transaktion.dart — eine Zahlung bauen, Gebuehr rechnen, signieren.
//
// Nur P2WPKH-Eingaenge (die Wallet hat nur solche Adressen), beliebige
// Standard-Ausgaenge (adresse.dart skriptFuer). Signiert nach BIP143, mit
// RBF-Kennung (nSequence 0xfffffffd), damit eine haengende Zahlung sich mit
// hoeherer Gebuehr ersetzen laesst.

import 'dart:typed_data';

import 'schluessel.dart';

/// Ein Betrag in Satoshi, der der Wallet gehoert.
class Muenze {
  const Muenze({
    required this.txid,
    required this.vout,
    required this.wert,
    required this.schluessel,
    this.bestaetigt = true,
  });

  /// Hex, wie Explorer ihn zeigen (umgekehrte Byte-Reihenfolge).
  final String txid;
  final int vout;
  final int wert;
  final HdSchluessel schluessel;
  final bool bestaetigt;
}

class Ausgang {
  const Ausgang(this.skript, this.wert);
  final Uint8List skript;
  final int wert;
}

/// Warum eine Zahlung nicht zustande kommt.
enum BauFehler { zuWenig, unterStaubgrenze, keineMuenzen }

class BauFehlerException implements Exception {
  const BauFehlerException(this.fehler);
  final BauFehler fehler;
  @override
  String toString() => 'BauFehlerException(${fehler.name})';
}

/// Eine fertige, signierte Zahlung.
class GebauteZahlung {
  const GebauteZahlung({
    required this.roh,
    required this.txid,
    required this.gebuehr,
    required this.vbytes,
    required this.betrag,
    required this.wechselgeld,
    required this.eingaenge,
  });

  final Uint8List roh;
  final String txid;
  final int gebuehr;
  final int vbytes;
  final int betrag;
  final int wechselgeld;
  final List<Muenze> eingaenge;

  String get hex => _hex(roh);
}

/// Unter diesem Wert nimmt ein Knoten einen P2WPKH-Ausgang nicht weiter
/// (Bitcoin Core: dust bei 3 sat/vB Relaygebuehr).
const int staubgrenze = 294;

/// vBytes: 10,5 fester Anteil (Fassung, Zaehler, Sperrzeit, SegWit-Marke),
/// 68 je P2WPKH-Eingang (41 Byte + 107 Wu Zeuge, aufgerundet), dazu die
/// Ausgaenge.
int schaetzeVbytes(int eingaenge, List<Uint8List> ausgangsSkripte) {
  final wu = 42 + eingaenge * 272 +
      ausgangsSkripte.fold<int>(0, (s, k) => s + (8 + 1 + k.length) * 4);
  return (wu + 3) ~/ 4;
}

/// Waehlt Muenzen, rechnet die Gebuehr und signiert.
///
/// [betrag] null heisst "alles": ein Ausgang an [ziel], ohne Wechselgeld.
/// [satProVbyte] ist der Gebuehrensatz. Bestaetigte Muenzen zuerst, groesste
/// zuerst — so werden es wenige Eingaenge, und unbestaetigte (die verfallen
/// koennten) nur, wenn es nicht anders geht.
GebauteZahlung baueZahlung({
  required List<Muenze> muenzen,
  required Uint8List ziel,
  required int? betrag,
  required Uint8List wechselSkript,
  required num satProVbyte,
  int sperrzeit = 0,
}) {
  if (muenzen.isEmpty) throw const BauFehlerException(BauFehler.keineMuenzen);
  if (betrag != null && betrag < staubgrenze) {
    throw const BauFehlerException(BauFehler.unterStaubgrenze);
  }
  final sortiert = [...muenzen]..sort((a, b) {
      if (a.bestaetigt != b.bestaetigt) return a.bestaetigt ? -1 : 1;
      return b.wert.compareTo(a.wert);
    });
  int gebuehrFuer(int ein, List<Uint8List> aus) =>
      (schaetzeVbytes(ein, aus) * satProVbyte).ceil();

  if (betrag == null) {
    final summe = sortiert.fold<int>(0, (s, m) => s + m.wert);
    final gebuehr = gebuehrFuer(sortiert.length, [ziel]);
    final rest = summe - gebuehr;
    if (rest < staubgrenze) throw const BauFehlerException(BauFehler.zuWenig);
    return _signiere(sortiert, [Ausgang(ziel, rest)], gebuehr, rest, 0, sperrzeit);
  }

  final gewaehlt = <Muenze>[];
  var summe = 0;
  for (final m in sortiert) {
    gewaehlt.add(m);
    summe += m.wert;
    final mitWechsel = gebuehrFuer(gewaehlt.length, [ziel, wechselSkript]);
    if (summe >= betrag + mitWechsel) {
      final wechsel = summe - betrag - mitWechsel;
      if (wechsel >= staubgrenze) {
        return _signiere(gewaehlt,
            [Ausgang(ziel, betrag), Ausgang(wechselSkript, wechsel)],
            mitWechsel, betrag, wechsel, sperrzeit);
      }
      // Wechselgeld waere Staub: es geht als Gebuehr mit, ohne zweiten
      // Ausgang. Die Gebuehr steigt damit um weniger als die Staubgrenze.
      return _signiere(gewaehlt, [Ausgang(ziel, betrag)], summe - betrag,
          betrag, 0, sperrzeit);
    }
    final ohneWechsel = gebuehrFuer(gewaehlt.length, [ziel]);
    if (summe >= betrag + ohneWechsel) {
      return _signiere(gewaehlt, [Ausgang(ziel, betrag)], summe - betrag,
          betrag, 0, sperrzeit);
    }
  }
  throw const BauFehlerException(BauFehler.zuWenig);
}

const int _sequenz = 0xfffffffd;

GebauteZahlung _signiere(List<Muenze> ein, List<Ausgang> aus, int gebuehr,
    int betrag, int wechsel, int sperrzeit) {
  final roh = signiereTransaktion(ein, aus, sperrzeit: sperrzeit);
  return GebauteZahlung(
    roh: roh.roh,
    txid: roh.txid,
    gebuehr: gebuehr,
    vbytes: roh.vbytes,
    betrag: betrag,
    wechselgeld: wechsel,
    eingaenge: ein,
  );
}

/// Baut und signiert die Transaktion genau so, wie sie ist — ohne Auswahl.
/// Oeffentlich fuer die Gegenprobe mit embit (test/wallet/).
({Uint8List roh, String txid, int vbytes}) signiereTransaktion(
    List<Muenze> ein, List<Ausgang> aus,
    {int sperrzeit = 0}) {
  final version = _u32(2);
  final prevouts = <int>[for (final m in ein) ..._outpoint(m)];
  final hashPrevouts = sha256d(prevouts);
  final hashSequence = sha256d([for (final _ in ein) ..._u32(_sequenz)]);
  final ausgaenge = <int>[for (final a in aus) ..._ausgang(a)];
  final hashOutputs = sha256d(ausgaenge);

  final zeugen = <List<int>>[];
  for (final m in ein) {
    final pub = m.schluessel.oeffentlicherSchluessel;
    // BIP143: scriptCode eines P2WPKH = das P2PKH-Skript des Schluessels.
    final scriptCode = [0x19, 0x76, 0xa9, 0x14, ...hash160(pub), 0x88, 0xac];
    final vorbild = <int>[
      ...version,
      ...hashPrevouts,
      ...hashSequence,
      ..._outpoint(m),
      ...scriptCode,
      ..._u64(m.wert),
      ..._u32(_sequenz),
      ...hashOutputs,
      ..._u32(sperrzeit),
      ..._u32(1), // SIGHASH_ALL
    ];
    final hash = sha256d(vorbild);
    final sig = signiere(hash, m.schluessel.privat);
    // SELBSTKONTROLLE: was nicht verifiziert, geht nicht hinaus.
    if (!pruefeSignatur(hash, sig, pub)) {
      throw StateError('Signatur verifiziert nicht');
    }
    zeugen.add([
      2,
      ..._varint(sig.length + 1),
      ...sig,
      1,
      ..._varint(pub.length),
      ...pub,
    ]);
  }

  final eingaenge = <int>[
    ..._varint(ein.length),
    for (final m in ein) ...[..._outpoint(m), 0, ..._u32(_sequenz)],
  ];
  final ohneZeugen = <int>[
    ...version,
    ...eingaenge,
    ..._varint(aus.length),
    ...ausgaenge,
    ..._u32(sperrzeit),
  ];
  final mitZeugen = <int>[
    ...version,
    0x00,
    0x01,
    ...eingaenge,
    ..._varint(aus.length),
    ...ausgaenge,
    for (final z in zeugen) ...z,
    ..._u32(sperrzeit),
  ];
  final txid = _hex(sha256d(ohneZeugen).reversed.toList());
  final gewicht = ohneZeugen.length * 3 + mitZeugen.length;
  return (
    roh: Uint8List.fromList(mitZeugen),
    txid: txid,
    vbytes: (gewicht + 3) ~/ 4,
  );
}

List<int> _outpoint(Muenze m) => [..._ausHex(m.txid).reversed, ..._u32(m.vout)];

List<int> _ausgang(Ausgang a) =>
    [..._u64(a.wert), ..._varint(a.skript.length), ...a.skript];

List<int> _u32(int v) => [v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff];

List<int> _u64(int v) {
  final b = BigInt.from(v);
  return [for (var i = 0; i < 8; i++) ((b >> (8 * i)) & BigInt.from(0xff)).toInt()];
}

List<int> _varint(int n) {
  if (n < 0xfd) return [n];
  if (n <= 0xffff) return [0xfd, n & 0xff, (n >> 8) & 0xff];
  return [0xfe, ..._u32(n)];
}

String _hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

List<int> _ausHex(String h) {
  if (h.length != 64 || !RegExp(r'^[0-9a-fA-F]+$').hasMatch(h)) {
    throw ArgumentError.value(h, 'txid');
  }
  return [for (var i = 0; i < 64; i += 2) int.parse(h.substring(i, i + 2), radix: 16)];
}
