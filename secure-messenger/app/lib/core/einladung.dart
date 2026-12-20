// Einladungslinks (Erstnutzer-Paket, Dezember 2026).
//
// Ein Link hat eine von zwei Formen:
//   https://bitdm.net/add#<ID>   Webseite; der Teil nach # geht nie an den
//                                Server, er bleibt im Browser.
//   bitdm://add/<ID>             oeffnet die App direkt (Android, Linux, Windows).
//
// Ein Link fuegt NIE von selbst jemanden hinzu: Er fuellt nur das Feld
// "Kontakt hinzufuegen" vor, bestaetigen muss der Mensch.
import 'crypto/address.dart';

const einladungsWebBasis = 'https://bitdm.net/add#';
const einladungsAppBasis = 'bitdm://add/';

/// Der Weblink fuer [id], mit der lesbaren Schreibweise (Gruppen mit '-').
String einladungsLink(String id) =>
    '$einladungsWebBasis${BitdmAddress.format(id)}';

/// Der App-Link fuer [id].
String einladungsAppLink(String id) =>
    '$einladungsAppBasis${BitdmAddress.format(id)}';

/// Holt die ID aus einem Einladungslink, einem App-Link oder rohem Text
/// (z. B. eingefuegt oder aus einem QR-Code). Gibt die normalisierte ID
/// zurueck (klein, ohne '-' und Leerzeichen) oder null, wenn der Text keine
/// dieser Formen hat. Ob die ID gueltig ist (Pruefsumme), prueft das nicht:
/// Dafuer gibt es AppState.adresseGueltig.
String? idAusEinladung(String text) {
  var s = text.trim();
  if (s.isEmpty) return null;
  final web = RegExp(r'^https?://(www\.)?bitdm\.net/add/?#(.+)$',
      caseSensitive: false);
  final app = RegExp(r'^bitdm://add/(.+)$', caseSensitive: false);
  final w = web.firstMatch(s);
  final a = app.firstMatch(s);
  if (w != null) {
    s = Uri.decodeComponent(w.group(2)!);
  } else if (a != null) {
    s = Uri.decodeComponent(a.group(1)!);
  } else if (s.contains('://') || s.contains('/') || s.contains('#')) {
    return null;
  }
  final id = BitdmAddress.normalize(s);
  if (id.isEmpty || !RegExp(r'^[a-z0-9]+$').hasMatch(id)) return null;
  return id;
}
