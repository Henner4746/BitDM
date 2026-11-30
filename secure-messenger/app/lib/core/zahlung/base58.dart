// base58.dart — Base58 lesen, in den Spielarten von Bitcoin und Monero.
//
// Bitcoin: alte Adressen (1…, 3…) sind Base58Check — eine Zahl im
// 58er-System, vorne ein Fassungsbyte, hinten vier Byte doppeltes SHA-256.
//
// Monero schreibt dasselbe Alphabet, aber in BLOECKEN: je 8 Byte werden zu
// genau 11 Zeichen, der letzte, kuerzere Block zu weniger. Wer eine
// Monero-Adresse als eine einzige grosse Zahl liest, bekommt Unsinn — die
// beiden Verfahren teilen sich nur das Alphabet.
//
// NUR LESEN, wie in bech32.dart: BitDM erzeugt keine Adressen.

import 'dart:typed_data';

import 'package:pointycastle/digests/keccak.dart';
import 'package:pointycastle/digests/sha256.dart';

/// Das Alphabet: Ziffern und Buchstaben ohne 0, O, I, l.
const String base58Alphabet =
    '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz';

final BigInt _achtundfuenfzig = BigInt.from(58);

/// SHA-256 — synchron, aus pointycastle (das Paket ist schon da, siehe
/// pubspec.yaml). package:cryptography rechnet asynchron, und eine Pruefung
/// beim Tippen soll nicht auf eine Zukunft warten.
Uint8List sha256(List<int> daten) =>
    SHA256Digest().process(Uint8List.fromList(daten));

/// Keccak-256 in der URSPRUENGLICHEN Form (Auffuellung 0x01), wie Monero
/// sie benutzt — NICHT das spaetere SHA3-256 (Auffuellung 0x06). Die beiden
/// unterscheiden sich in jedem Ergebnis; mit SHA3 ginge keine einzige
/// Monero-Adresse durch die Pruefung.
Uint8List keccak256(List<int> daten) =>
    KeccakDigest(256).process(Uint8List.fromList(daten));

/// Bitcoin-Base58 zu Bytes — oder null bei einem fremden Zeichen.
Uint8List? base58Lesen(String s) {
  if (s.isEmpty) return null;
  var zahl = BigInt.zero;
  for (final c in s.split('')) {
    final w = base58Alphabet.indexOf(c);
    if (w < 0) return null;
    zahl = zahl * _achtundfuenfzig + BigInt.from(w);
  }
  final bytes = <int>[];
  while (zahl > BigInt.zero) {
    bytes.add((zahl & BigInt.from(0xff)).toInt());
    zahl = zahl >> 8;
  }
  // Jede fuehrende "1" steht fuer ein fuehrendes Null-Byte.
  for (var i = 0; i < s.length && s[i] == '1'; i++) {
    bytes.add(0);
  }
  return Uint8List.fromList(bytes.reversed.toList());
}

/// Base58Check: die Nutzbytes ohne die vier Pruefbytes — oder null, wenn
/// die Pruefsumme nicht passt.
Uint8List? base58CheckLesen(String s) {
  final roh = base58Lesen(s);
  if (roh == null || roh.length < 5) return null;
  final nutz = roh.sublist(0, roh.length - 4);
  final pruef = sha256(sha256(nutz));
  for (var i = 0; i < 4; i++) {
    if (pruef[i] != roh[roh.length - 4 + i]) return null;
  }
  return nutz;
}

/// Wie viele Zeichen ein Block von 0..8 Byte bei Monero belegt.
const List<int> _moneroBlockZeichen = [0, 2, 3, 5, 6, 7, 9, 10, 11];

/// Monero-Base58 zu Bytes — oder null.
///
/// Null auch, wenn ein Block mehr Wert traegt, als in seine Bytes passt: das
/// waere eine zweite Schreibweise derselben Bytes, und die Referenz
/// (src/common/base58.cpp, decode_block) lehnt sie genauso ab.
Uint8List? moneroBase58Lesen(String s) {
  final volle = s.length ~/ 11;
  final restZeichen = s.length % 11;
  final restBytes = _moneroBlockZeichen.indexOf(restZeichen);
  if (restBytes < 0) return null;
  final aus = <int>[];
  final max64 = BigInt.one << 64;
  for (var b = 0; b <= volle; b++) {
    final anfang = b * 11;
    final zeichen = b < volle ? 11 : restZeichen;
    final bytes = b < volle ? 8 : restBytes;
    if (zeichen == 0) continue;
    var zahl = BigInt.zero;
    for (var i = anfang; i < anfang + zeichen; i++) {
      final w = base58Alphabet.indexOf(s[i]);
      if (w < 0) return null;
      zahl = zahl * _achtundfuenfzig + BigInt.from(w);
    }
    if (zahl >= max64) return null;
    if (bytes < 8 && zahl >= (BigInt.one << (8 * bytes))) return null;
    for (var i = bytes - 1; i >= 0; i--) {
      aus.add(((zahl >> (8 * i)) & BigInt.from(0xff)).toInt());
    }
  }
  return Uint8List.fromList(aus);
}
