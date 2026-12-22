// bit_hash.dart — eine kleine Quersumme (FNV-1a, 32 Bit) fuer Muster.
//
// KEIN SCHUTZ und kein Geheimnis: sie waehlt die Farben des Kontaktmusters
// ([Identicon], painters.dart). Ohne Flutter, damit sie sich auch fuer sich
// allein nach JavaScript uebersetzen und dort nachrechnen laesst.

/// FNV-1a ueber die Zeichen von [s], am Handy und im Browser dieselbe Zahl.
///
/// IN ZWEI HAELFTEN MALNEHMEN. Der Faktor ist 16777619 = 2^24 + 0x193. Am
/// Stueck wird `h * 16777619` bis zu 2^56 gross, und im Browser rechnet Dart
/// mit Kommazahlen, die nur bis 2^53 genau sind: dort kam seit jeher ein
/// anderes Muster heraus als am Handy, und wer die beiden verglich, musste an
/// Betrug denken (Nachttest 22.12.2026, k1-5). `h * 0x193` bleibt unter 2^41,
/// und von `h * 2^24` ueberleben die 32 Bit nur die untersten acht von [h].
int bitHash(String s) {
  int h = 2166136261;
  for (int i = 0; i < s.length; i++) {
    h ^= s.codeUnitAt(i);
    h = (h * 0x193 + ((h & 0xFF) << 24)) & 0xFFFFFFFF;
  }
  return h;
}
