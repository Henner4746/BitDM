// bech32.dart — Bech32 (BIP173) und Bech32m (BIP350) lesen.
//
// Gebraucht fuer zwei Dinge: Bitcoin-Adressen der Form bc1… (SegWit, Taproot)
// und Lightning-Rechnungen lnbc… (BOLT11). Beide tragen eine Pruefsumme, die
// bis zu vier vertauschte oder falsche Zeichen sicher erkennt. Genau deshalb
// wird sie hier geprueft und nicht nur das Alphabet: eine Adresse mit einem
// Tippfehler soll gar nicht erst als Zahlungsanfrage hinausgehen koennen.
//
// NUR LESEN. BitDM baut keine Adressen und keine Rechnungen — es reicht sie
// nur weiter. Ein Kodierer steht deshalb nur in den Tests.
//
// AUCH IM BROWSER RICHTIG: alle Zwischenwerte bleiben unter 2^30, die
// 32-Bit-Bitoperationen von JavaScript schneiden also nichts ab.

/// Die beiden Pruefsummen-Arten. Bech32 fuer SegWit v0 und Lightning,
/// Bech32m fuer Taproot (v1) und alles Spaetere.
enum Bech32Art { bech32, bech32m }

/// Eine zerlegte Bech32-Zeichenkette: Praefix, 5-Bit-Woerter ohne
/// Pruefsumme, und welche Pruefsumme gepasst hat.
class Bech32Teile {
  const Bech32Teile(this.hrp, this.woerter, this.art);
  final String hrp;
  final List<int> woerter;
  final Bech32Art art;
}

/// Das Alphabet: 32 Zeichen ohne 1, b, i, o (zu leicht zu verwechseln).
const String bech32Alphabet = 'qpzry9x8gf2tvdw0s3jn54khce6mua7l';

const int _konstBech32 = 1;
const int _konstBech32m = 0x2bc830a3;

int _polymod(Iterable<int> werte) {
  const gen = [0x3b6a57b2, 0x26508e6d, 0x1ea119fa, 0x3d4233dd, 0x2a1462b3];
  var chk = 1;
  for (final v in werte) {
    final b = chk >> 25;
    chk = ((chk & 0x1ffffff) << 5) ^ v;
    for (var i = 0; i < 5; i++) {
      if ((b >> i) & 1 == 1) chk ^= gen[i];
    }
  }
  return chk;
}

List<int> _hrpAusgedehnt(String hrp) => [
      for (final c in hrp.codeUnits) c >> 5,
      0,
      for (final c in hrp.codeUnits) c & 31,
    ];

/// Die Pruefsumme ueber [hrp] und [woerter] — nur fuer die Tests (Kodierer).
List<int> bech32Pruefsumme(String hrp, List<int> woerter, Bech32Art art) {
  final konst = art == Bech32Art.bech32 ? _konstBech32 : _konstBech32m;
  final p = _polymod([..._hrpAusgedehnt(hrp), ...woerter, 0, 0, 0, 0, 0, 0]) ^
      konst;
  return [for (var i = 0; i < 6; i++) (p >> (5 * (5 - i))) & 31];
}

/// Zerlegt [s] — oder null, wenn es keine gueltige Bech32(m)-Zeichenkette ist.
///
/// Abgelehnt wird: gemischte Gross- und Kleinschreibung (BIP173 verbietet
/// sie, und sie ist ein Zeichen fuer eine zusammengesetzte Faelschung),
/// Zeichen ausserhalb von ASCII 33..126, ein fehlendes Trennzeichen, Zeichen
/// ausserhalb des Alphabets, eine falsche Pruefsumme und alles ueber
/// [hoechstens] Zeichen. Adressen haben 90 als Grenze, Lightning-Rechnungen
/// keine — dort setzt der Aufrufer sie.
Bech32Teile? bech32Lesen(String s, {int hoechstens = 90}) {
  if (s.length > hoechstens || s.length < 8) return null;
  var klein = false;
  var gross = false;
  for (final c in s.codeUnits) {
    if (c < 33 || c > 126) return null;
    if (c >= 0x61 && c <= 0x7a) klein = true;
    if (c >= 0x41 && c <= 0x5a) gross = true;
  }
  if (klein && gross) return null;
  final t = s.toLowerCase();
  final trenn = t.lastIndexOf('1');
  if (trenn < 1 || trenn + 7 > t.length) return null;
  final hrp = t.substring(0, trenn);
  final woerter = <int>[];
  for (final c in t.substring(trenn + 1).split('')) {
    final w = bech32Alphabet.indexOf(c);
    if (w < 0) return null;
    woerter.add(w);
  }
  final p = _polymod([..._hrpAusgedehnt(hrp), ...woerter]);
  final art = p == _konstBech32
      ? Bech32Art.bech32
      : (p == _konstBech32m ? Bech32Art.bech32m : null);
  if (art == null) return null;
  return Bech32Teile(hrp, woerter.sublist(0, woerter.length - 6), art);
}

/// Wandelt Gruppen von [von] Bit in Gruppen von [nach] Bit.
///
/// Ohne [auffuellen] (Lesen) muss der Rest null sein und kuerzer als eine
/// Quellgruppe — sonst null. Das ist BIP173 woertlich: ueberzaehlige Bits
/// waeren eine zweite Schreibweise derselben Adresse.
List<int>? bitsUmpacken(List<int> daten, int von, int nach,
    {bool auffuellen = false}) {
  var acc = 0;
  var bits = 0;
  final aus = <int>[];
  final maxv = (1 << nach) - 1;
  for (final w in daten) {
    if (w < 0 || (w >> von) != 0) return null;
    acc = ((acc << von) | w) & 0xffffff;
    bits += von;
    while (bits >= nach) {
      bits -= nach;
      aus.add((acc >> bits) & maxv);
    }
  }
  if (auffuellen) {
    if (bits > 0) aus.add((acc << (nach - bits)) & maxv);
  } else if (bits >= von || ((acc << (nach - bits)) & maxv) != 0) {
    return null;
  }
  return aus;
}
