// passwort_staerke.dart — drei Stufen fuer die Anzeige der Passwortstaerke.
//
// NUR DIE ANZEIGE. Ob ein Passwort angenommen wird, entscheidet weiter allein
// PassphraseFactor.neueKdfParams() mit minimumBitsOhneGeraet. Die Stufen hier
// rechnen mit derselben Schaetzung (PassphraseFactor.schaetzeBits) und legen
// die Grenze "schwach/okay" auf genau diese Mindestanforderung — wer "okay"
// sieht, wird angenommen, wer "schwach" sieht, wird abgelehnt.
import 'unlock_factor.dart';

enum PasswortStufe { schwach, okay, stark }

/// Ab so vielen geschaetzten Bit gilt ein Passwort als "stark".
const int starkAbBits = 80;

/// Ordnet eine Bit-Schaetzung einer Stufe zu.
PasswortStufe stufeFuerBits(int bits) {
  if (bits < PassphraseFactor.minimumBitsOhneGeraet) return PasswortStufe.schwach;
  if (bits < starkAbBits) return PasswortStufe.okay;
  return PasswortStufe.stark;
}

/// Die Stufe eines eingetippten Passworts (leer = schwach).
PasswortStufe stufeFuerPasswort(String passwort) =>
    stufeFuerBits(PassphraseFactor.schaetzeBits(passwort));

/// Schluessel des Anzeigetexts zur Stufe (Texte: texte/passwort_staerke.dart).
String stufenSchluessel(PasswortStufe s) => 'passwort_staerke.${s.name}';

/// Schluessel des kurzen Tipps zur Stufe.
String tippSchluessel(PasswortStufe s) => 'passwort_staerke.tipp_${s.name}';

/// Derselbe Tipp, aber mit einem eigenen Satz, wenn jemand das Beispiel
/// abgetippt hat. "Nimm zum Beispiel Baum Lampe …" hilft ihm nicht weiter.
String tippFuerPasswort(String passwort) {
  final stufe = stufeFuerPasswort(passwort);
  return stufe == PasswortStufe.schwach && PassphraseFactor.enthaeltBeispiel(passwort)
      ? 'passwort_staerke.beispiel'
      : tippSchluessel(stufe);
}

/// Und dasselbe fuer die Meldung nach dem Ablehnen.
String ablehnungFuerPasswort(String passwort) =>
    PassphraseFactor.enthaeltBeispiel(passwort)
        ? 'passwort_staerke.beispiel'
        : 'passwort_staerke.zuSchwach';
