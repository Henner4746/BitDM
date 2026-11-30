// adresse.dart — Netze, eigene Adressen und Zieladressen als Skript.
//
// Die Pruefung einer Adresse FUER EINE ANFRAGE steht in
// lib/core/zahlung/zahlungsanfrage.dart (nur Mainnet, streng). Hier geht es
// um die eigene Wallet: sie laeuft auch in Testnetzen, und sie muss aus einer
// Adresse das Ausgabeskript machen, an das sie zahlt.

import 'dart:typed_data';

import '../zahlung/base58.dart' show base58CheckLesen;
import '../zahlung/bech32.dart';
import 'schluessel.dart';

/// In welchem Netz die Wallet laeuft.
///
/// MAINNET IST ECHTES GELD. Die Oberflaeche verlangt dafuer eine eigene
/// Bestaetigung (nicht auditiert); Vorgabe ist Signet.
enum BitcoinNetz {
  mainnet('main', 'bc', 0, 0x00, 0x05, 'https://mempool.space/api'),
  testnet('test', 'tb', 1, 0x6f, 0xc4, 'https://mempool.space/testnet4/api'),
  signet('signet', 'tb', 1, 0x6f, 0xc4, 'https://mempool.space/signet/api'),
  regtest('regtest', 'bcrt', 1, 0x6f, 0xc4, 'http://127.0.0.1:3002');

  const BitcoinNetz(this.code, this.hrp, this.coinTyp, this.p2pkh, this.p2sh,
      this.esploraVorgabe);

  /// Steht in Einstellungen und in Anfragen aus Testnetzen.
  final String code;
  final String hrp;

  /// BIP44 coin_type: 0 Mainnet, 1 alle Testnetze.
  final int coinTyp;
  final int p2pkh;
  final int p2sh;
  final String esploraVorgabe;

  bool get echtesGeld => this == mainnet;

  /// Der Pfad des ersten Kontos nach BIP84 (Native SegWit).
  String get kontoPfad => "m/84'/$coinTyp'/0'";

  static BitcoinNetz? vonCode(Object? c) {
    for (final n in values) {
      if (n.code == c) return n;
    }
    return null;
  }
}

String bech32Kodieren(String hrp, List<int> woerter, Bech32Art art) {
  final pruef = bech32Pruefsumme(hrp, woerter, art);
  return '${hrp}1${[...woerter, ...pruef].map((w) => bech32Alphabet[w]).join()}';
}

/// Die P2WPKH-Adresse (bc1q…/tb1q…/bcrt1q…) zu einem oeffentlichen Schluessel.
String p2wpkhAdresse(Uint8List oeffentlicherSchluessel, BitcoinNetz netz) =>
    bech32Kodieren(
        netz.hrp,
        [0, ...bitsUmpacken(hash160(oeffentlicherSchluessel), 8, 5, auffuellen: true)!],
        Bech32Art.bech32);

/// Das Ausgabeskript zu [adresse] in [netz] — oder null, wenn die Adresse
/// nicht in dieses Netz gehoert oder keine gueltige ist.
///
/// Unterstuetzt: P2WPKH, P2WSH (v0), P2TR (v1, 32 Byte), P2PKH, P2SH.
Uint8List? skriptFuer(String adresse, BitcoinNetz netz) {
  final k = adresse.toLowerCase();
  if (k.startsWith('${netz.hrp}1')) {
    final t = bech32Lesen(adresse);
    if (t == null || t.hrp != netz.hrp || t.woerter.isEmpty) return null;
    // "tb1…" ist Testnet UND Signet; "bcrt1…" darf nicht als "bc1…" durchgehen
    // und umgekehrt — die hrp oben vergleicht genau.
    final fassung = t.woerter.first;
    final p = bitsUmpacken(t.woerter.sublist(1), 5, 8);
    if (p == null) return null;
    if (fassung == 0 && t.art == Bech32Art.bech32 && (p.length == 20 || p.length == 32)) {
      return Uint8List.fromList([0x00, p.length, ...p]);
    }
    if (fassung == 1 && t.art == Bech32Art.bech32m && p.length == 32) {
      return Uint8List.fromList([0x51, 0x20, ...p]);
    }
    return null;
  }
  final roh = base58CheckLesen(adresse);
  if (roh == null || roh.length != 21) return null;
  final h = roh.sublist(1);
  if (roh[0] == netz.p2pkh) {
    return Uint8List.fromList([0x76, 0xa9, 0x14, ...h, 0x88, 0xac]);
  }
  if (roh[0] == netz.p2sh) return Uint8List.fromList([0xa9, 0x14, ...h, 0x87]);
  return null;
}

/// Wie viele vBytes ein Ausgang mit diesem Skript belegt (8 Wert + Laenge +
/// Skript) — fuer die Gebuehr.
int ausgangVbytes(Uint8List skript) => 8 + 1 + skript.length;
