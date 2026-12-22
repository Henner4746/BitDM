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

/// Der Weblink fuer [id].
///
/// OHNE BINDESTRICHE (seit 22.12.2026): 78 statt 91 Zeichen. Damit bricht ihn
/// kein Mailprogramm nach 78 Zeichen an einem Strich um, und im QR-Code
/// ("Freund einladen") werden die Punkte groesser. Zum Vergleichen gibt es die
/// Gruppen auf der Einladungsseite und unter "Meine ID". Gelesen werden beide
/// Schreibweisen, von jeder Fassung, die Links kennt.
String einladungsLink(String id) =>
    '$einladungsWebBasis${BitdmAddress.normalize(id)}';

/// Der App-Link fuer [id].
String einladungsAppLink(String id) =>
    '$einladungsAppBasis${BitdmAddress.format(id)}';

/// Trennt ab, was ein Link hinter der ID noch mitbringt: alles ab dem ersten
/// '&' oder '?'.
///
/// FUER SPAETERE FASSUNGEN. Ein Name, ein Einmal-Code oder eine Gruppe haengen
/// einmal dort (`#<ID>&n=...`). Bis 22.12.2026 erkannte die App einen solchen
/// Link gar nicht mehr. Gedeutet wird der Zusatz hier NICHT, er wird nur
/// uebergangen: angezeigt und angefragt wird allein die ID.
String ohneZusatz(String s) {
  final i = s.indexOf(RegExp(r'[&?]'));
  return i < 0 ? s : s.substring(0, i);
}

/// Holt die ID aus einem Einladungslink, einem App-Link oder rohem Text
/// (z. B. eingefuegt oder aus einem QR-Code). Gibt die normalisierte ID
/// zurueck (klein, ohne '-' und Leerzeichen) oder null, wenn der Text keine
/// dieser Formen hat. Ob die ID gueltig ist (Pruefsumme), prueft das nicht:
/// Dafuer gibt es AppState.adresseGueltig.
///
/// Zusaetze hinter der ID ([ohneZusatz]) und das, was manche Apps VOR dem #
/// anhaengen (`/add?fbclid=...#<ID>`), stoeren nicht. Bei rohem Text bleibt es
/// streng: dort waere "&" ein Zeichen, das in keine ID gehoert.
String? idAusEinladung(String text) {
  var s = text.trim();
  if (s.isEmpty) return null;
  final web = RegExp(r'^https?://(www\.)?bitdm\.net/add/?(?:\?[^#]*)?#(.+)$',
      caseSensitive: false);
  final app = RegExp(r'^bitdm://add/(.+)$', caseSensitive: false);
  final w = web.firstMatch(s);
  final a = app.firstMatch(s);
  if (w != null) {
    s = _idTeil(w.group(2)!);
  } else if (a != null) {
    s = _idTeil(a.group(1)!);
  } else if (s.contains('://') || s.contains('/') || s.contains('#')) {
    return null;
  }
  final id = BitdmAddress.normalize(s);
  if (id.isEmpty || !RegExp(r'^[a-z0-9]+$').hasMatch(id)) return null;
  return id;
}

/// Der Teil eines Links, in dem die ID steht. ERST ABSCHNEIDEN, DANN
/// ENTSCHLUESSELN: ein kaputtes %-Zeichen im Zusatz soll die ID nicht
/// mitnehmen. Eines in der ID selbst ergibt '' (keine ID) statt eines Wurfs:
/// der Text kommt aus fremder Hand, auch aus Kamera und Zwischenablage. Ein
/// '/' am Ende haengen manche Programme an.
String _idTeil(String roh) {
  try {
    return Uri.decodeComponent(ohneZusatz(roh))
        .replaceFirst(RegExp(r'/+$'), '');
  } catch (_) {
    return '';
  }
}
