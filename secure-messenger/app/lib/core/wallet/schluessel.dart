// schluessel.dart — secp256k1, BIP32 und das Signieren einer Zahlung.
//
// ═══════════════════════════════════════════════════════════ WOHER DIE SCHLUESSEL
//
// Aus EIGENEN zwoelf Woertern der Wallet (wallet.dart), NIE aus denen der
// BitDM-Identitaet. Die Identitaet wird mit Kontakten, Zweitgeraeten und
// Teilgeheimnissen geteilt und wiederhergestellt; ein Geldschluessel daraus
// gaebe jedem, der sie je sah, auch das Geld. test/wallet/ prueft, dass hier
// nichts aus der Schluesselableitung der Identitaet eingebunden wird.
//
// WARUM KEIN PAKET (bdk, bitcoin_dart …): pointycastle ist schon da und
// liefert Kurve, HMAC, SHA-256/512 und RIPEMD-160. Was darueber liegt — BIP32,
// BIP143, Serialisierung — sind wenige hundert Zeilen, geprueft gegen die
// Testvektoren der BIPs, gegen embit (Python) Byte fuer Byte und gegen einen
// echten bitcoind im Regtest (test/wallet/, tool/wallet_regtest/). Ein
// Rust-Paket hiesse eine zweite native Bibliothek, die F-Droid aus dem
// Quelltext bauen muesste.
//
// NICHT AUDITIERT. Das steht auch in der Oberflaeche.

import 'dart:typed_data';

import 'package:pointycastle/export.dart';

final ECDomainParameters _kurve = ECCurve_secp256k1();
final BigInt _n = _kurve.n;

BigInt _alsZahl(List<int> b) {
  var z = BigInt.zero;
  for (final x in b) {
    z = (z << 8) | BigInt.from(x);
  }
  return z;
}

Uint8List _alsBytes(BigInt z, int laenge) {
  final aus = Uint8List(laenge);
  var r = z;
  for (var i = laenge - 1; i >= 0; i--) {
    aus[i] = (r & BigInt.from(0xff)).toInt();
    r = r >> 8;
  }
  return aus;
}

Uint8List sha256(List<int> d) => SHA256Digest().process(Uint8List.fromList(d));
Uint8List sha256d(List<int> d) => sha256(sha256(d));

/// RIPEMD-160(SHA-256(d)) — der Hash in P2WPKH- und P2PKH-Adressen.
Uint8List hash160(List<int> d) => RIPEMD160Digest().process(sha256(d));

Uint8List hmacSha512(List<int> schluessel, List<int> daten) {
  final mac = HMac(SHA512Digest(), 128)
    ..init(KeyParameter(Uint8List.fromList(schluessel)));
  return mac.process(Uint8List.fromList(daten));
}

/// Der oeffentliche Schluessel, komprimiert (33 Byte).
Uint8List oeffentlich(Uint8List privat) =>
    (_kurve.G * _alsZahl(privat))!.getEncoded(true);

/// Ein Schluessel im BIP32-Baum: privater Schluessel und Kettencode.
class HdSchluessel {
  HdSchluessel._(this.privat, this.kette);

  final Uint8List privat;
  final Uint8List kette;

  late final Uint8List oeffentlicherSchluessel = oeffentlich(privat);

  /// Der Wurzelschluessel aus dem 64-Byte-Seed (BIP32).
  factory HdSchluessel.ausSeed(Uint8List seed) {
    final i = hmacSha512('Bitcoin seed'.codeUnits, seed);
    final k = _alsZahl(i.sublist(0, 32));
    if (k == BigInt.zero || k >= _n) {
      throw StateError('ungueltiger Wurzelschluessel'); // Wahrscheinlichkeit < 2^-127
    }
    return HdSchluessel._(i.sublist(0, 32), i.sublist(32));
  }

  static const int gehaertet = 0x80000000;

  /// CKDpriv aus BIP32.
  HdSchluessel kind(int index) {
    final daten = <int>[
      if (index >= gehaertet) ...[0, ...privat] else ...oeffentlicherSchluessel,
      (index >> 24) & 0xff,
      (index >> 16) & 0xff,
      (index >> 8) & 0xff,
      index & 0xff,
    ];
    final i = hmacSha512(kette, daten);
    final il = _alsZahl(i.sublist(0, 32));
    final k = (il + _alsZahl(privat)) % _n;
    if (il >= _n || k == BigInt.zero) {
      // BIP32: dann mit dem naechsten Index weiter. Kommt praktisch nie vor.
      return kind(index + 1);
    }
    return HdSchluessel._(_alsBytes(k, 32), i.sublist(32));
  }

  /// "m/84'/0'/0'/0/5".
  HdSchluessel pfad(String p) {
    final teile = p.split('/');
    if (teile.first != 'm') throw ArgumentError.value(p, 'pfad');
    var s = this;
    for (final t in teile.skip(1)) {
      final hart = t.endsWith("'") || t.endsWith('h');
      final zahl = int.parse(hart ? t.substring(0, t.length - 1) : t);
      if (zahl < 0 || zahl >= gehaertet) throw ArgumentError.value(p, 'pfad');
      s = s.kind(hart ? zahl + gehaertet : zahl);
    }
    return s;
  }
}

/// Signiert den 32-Byte-[hash] mit [privat]: ECDSA, k nach RFC 6979, mit
/// niedrigem S (BIP62/BIP146 — sonst nimmt kein Knoten die Transaktion
/// weiter) und DER-kodiert, OHNE das Sighash-Byte.
///
/// DETERMINISTISCH: dieselben Eingaben ergeben dieselbe Signatur. Genau das
/// macht den Vergleich mit embit Byte fuer Byte moeglich — und schuetzt vor
/// dem Fehler, der Schluessel verraet, wenn zwei Signaturen dasselbe k haben.
Uint8List signiere(Uint8List hash, Uint8List privat) {
  if (hash.length != 32) throw ArgumentError.value(hash.length, 'hash');
  final signer = ECDSASigner(null, HMac(SHA256Digest(), 64))
    ..init(true, PrivateKeyParameter(ECPrivateKey(_alsZahl(privat), _kurve)));
  final sig = signer.generateSignature(hash) as ECSignature;
  var s = sig.s;
  if (s > _n >> 1) s = _n - s;
  return _der(sig.r, s);
}

/// Prueft eine DER-Signatur (fuer Tests und als Selbstkontrolle vor dem
/// Senden: was nicht verifiziert, geht nicht hinaus).
bool pruefeSignatur(Uint8List hash, Uint8List der, Uint8List oeffentlicherSchluessel) {
  final rs = _ausDer(der);
  if (rs == null) return false;
  final punkt = _kurve.curve.decodePoint(oeffentlicherSchluessel);
  final v = ECDSASigner(null)
    ..init(false, PublicKeyParameter(ECPublicKey(punkt, _kurve)));
  return v.verifySignature(hash, ECSignature(rs.$1, rs.$2));
}

Uint8List _derZahl(BigInt z) {
  var b = _alsBytes(z, 32).toList();
  while (b.length > 1 && b[0] == 0 && b[1] < 0x80) {
    b = b.sublist(1);
  }
  if (b[0] >= 0x80) b = [0, ...b];
  return Uint8List.fromList([0x02, b.length, ...b]);
}

Uint8List _der(BigInt r, BigInt s) {
  final rb = _derZahl(r);
  final sb = _derZahl(s);
  return Uint8List.fromList([0x30, rb.length + sb.length, ...rb, ...sb]);
}

(BigInt, BigInt)? _ausDer(Uint8List d) {
  if (d.length < 8 || d[0] != 0x30 || d[1] != d.length - 2 || d[2] != 0x02) {
    return null;
  }
  final lr = d[3];
  if (4 + lr + 2 > d.length || d[4 + lr] != 0x02) return null;
  final ls = d[5 + lr];
  if (6 + lr + ls != d.length) return null;
  return (_alsZahl(d.sublist(4, 4 + lr)), _alsZahl(d.sublist(6 + lr)));
}
