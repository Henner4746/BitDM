// sprach_ort.dart — Sprache und Region fuer das, was Flutter selbst
// beschriftet: Kalender, Uhr, die Knoepfe darin und die Ansagen der
// Vorlesefunktion.
//
// BIS 2.2.0 STAND DORT NICHTS, und Flutter nahm sein eingebautes Englisch: wer
// in der deutschen App "Spaeter senden" waehlte, sah "Cancel", AM/PM und eine
// Woche, die mit Sonntag anfaengt (Funde t13-15 und t11 der Nacht
// 2026-12-22).

import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Die Regionen, fuer die Flutter ein eigenes Englisch kennt — mit ihrer Uhr
/// und ihrem Wochenanfang.
const _englischIn = ['US', 'GB', 'AU', 'CA', 'IE', 'IN', 'NZ', 'SG', 'ZA'];

/// Was die App kann. Die erste gilt, wenn nichts passt.
final List<Locale> appSprachen = [
  const Locale('en', 'US'),
  const Locale('de'),
  for (final r in _englischIn.skip(1)) Locale('en', r),
];

/// Flutters eigene Texte in diesen Sprachen, aus dem SDK.
const appSprachpakete = GlobalMaterialLocalizations.delegates;

/// Sprache und Region der Oberflaeche.
///
/// [gewaehlt] ist die Einstellung ('de', 'en' oder null fuer "wie das
/// Geraet") — dieselbe Regel wie `lang` in home.dart, damit ein Kalender nie
/// anders spricht als die App um ihn herum.
///
/// DIE REGION ENTSCHEIDET UEBER UHR UND WOCHENANFANG, nicht die Sprache:
/// Englisch in den USA heisst AM/PM und Sonntag, Englisch auf einem Geraet in
/// Deutschland heisst 24 Stunden und Montag. Fuer Letzteres steht das britische
/// Englisch. Deutsch hat ueberall 24 Stunden und Montag.
Locale sprachOrt(String? gewaehlt, Locale geraet) {
  if ((gewaehlt ?? geraet.languageCode) == 'de') return const Locale('de');
  final region = geraet.countryCode;
  if (_englischIn.contains(region)) return Locale('en', region);
  // Ein Geraet ohne Region: auf Englisch gilt Flutters Vorgabe (USA), in jeder
  // anderen Sprache steht es sicher nicht dort.
  if ((region == null || region.isEmpty) && geraet.languageCode == 'en') {
    return const Locale('en', 'US');
  }
  return const Locale('en', 'GB');
}
