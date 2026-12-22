// eigenes_netz.dart — wohin BitDM unverschluesselt reden darf.
//
// docs.html verspricht: http:// und ws:// nur im eigenen Netz. Bis 2.2.0 galt
// das nur fuer den Wallet-Server; ein selbst gebautes BitDM sprach mit jedem
// Relay auch im Klartext (Nachttest vom 22.12.2026). Seitdem fragen Relay,
// Zwischenlager und Wallet dieselbe Regel.
//
// OHNE dart:io, weil auch die Browser-Fassung diese Datei braucht.

/// Ob [host] dieses Geraet, das eigene Netz oder ein Onion-Dienst ist.
///
/// NUR ECHTE IP-ADRESSEN, keine Namen: "10.beispiel.org" faengt auch mit "10."
/// an, und wohin ein Name fuehrt, entscheidet jemand anderes.
bool hostImEigenenNetz(String host) {
  final h = host.toLowerCase();
  // .onion: Tor verschluesselt selbst bis zum Dienst.
  if (h == 'localhost' || h.endsWith('.onion')) return true;
  try {
    final a = Uri.parseIPv4Address(h);
    return a[0] == 127 ||
        a[0] == 10 ||
        (a[0] == 192 && a[1] == 168) ||
        (a[0] == 172 && a[1] >= 16 && a[1] <= 31);
  } on FormatException {
    // kein IPv4
  }
  try {
    final a = Uri.parseIPv6Address(h);
    final nurEins = a[15] == 1 && a.take(15).every((b) => b == 0); // ::1
    return nurEins ||
        (a[0] & 0xfe) == 0xfc || // fc00::/7, das Gegenstueck zu 10.x
        (a[0] == 0xfe && (a[1] & 0xc0) == 0x80); // fe80::/10, nur diese Leitung
  } on FormatException {
    return false;
  }
}

/// Ob [server] als Adresse eines Servers taugt: https ueberall, http nur dort,
/// wo [hostImEigenenNetz] gilt.
bool serverWegTaugt(Uri server) =>
    server.host.isNotEmpty &&
    (server.scheme == 'https' ||
        (server.scheme == 'http' && hostImEigenenNetz(server.host)));

/// Der Grund fuer den Verbindungstest. Den sieht nur, wer BitDM selbst gebaut
/// hat — darum mit dem Weg, wie es richtig geht.
const String serverWegGrund =
    'http geht nur zu diesem Geraet, zu einer IP-Adresse im eigenen Netz oder '
    'zu .onion, sonst https (siehe BITDM_RELAY)';
