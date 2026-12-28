// Texte fuer das Paket "vorlesen" (Nacht vom 22.12.2026): was TalkBack und die
// Bildschirmleser am Rechner sagen.
//
// Jeder neue Schluessel beginnt mit "n_vorlesen." und steht in 'en' UND 'de'.
// Platzhalter: {n}, {m}.
const Map<String, Map<String, String>> texteNVorlesen = {
  'en': <String, String>{
    // Wer eine Nachricht geschrieben hat
    'n_vorlesen.du': 'You',
    'n_vorlesen.gegenueber': 'The other person',
    'n_vorlesen.stern': 'Starred',
    // In einer Gruppe, im Aktionsmenue der Vorlesefunktion
    'n_vorlesen.werIstDas': 'Who is this?',
    // Laenge einer Sprachnachricht
    'n_vorlesen.sekunden': '{n} sec.',
    'n_vorlesen.minuten': '{m} min. {n} sec.',
    // "Double-tap and hold to …" / "Zum … doppeltippen und halten"
    'n_vorlesen.menue': 'open the menu',
    // Der Reiter CHATS: "Chats, 2 new"
    'n_vorlesen.reiterNeu': '{n} new',
    // Nur am Mac, der Wert eines gewaehlten Knopfs
    'n_vorlesen.gewaehlt': 'selected',
    'n_vorlesen.qrMeineId': 'QR code with my BitDM ID',
    'n_vorlesen.qrPruefnummer': 'QR code with the safety number',
    'n_vorlesen.qrWallet': 'QR code with the receiving address',
    'n_vorlesen.qrZahlung': 'QR code for paying',
  },
  'de': <String, String>{
    'n_vorlesen.du': 'Du',
    'n_vorlesen.gegenueber': 'Gegenüber',
    'n_vorlesen.stern': 'Mit Stern',
    'n_vorlesen.werIstDas': 'Wer ist das?',
    'n_vorlesen.sekunden': '{n} Sek.',
    'n_vorlesen.minuten': '{m} Min. {n} Sek.',
    'n_vorlesen.menue': 'Menü öffnen',
    'n_vorlesen.reiterNeu': '{n} neu',
    'n_vorlesen.gewaehlt': 'ausgewählt',
    'n_vorlesen.qrMeineId': 'QR-Code mit meiner BitDM-ID',
    'n_vorlesen.qrPruefnummer': 'QR-Code mit der Prüfnummer',
    'n_vorlesen.qrWallet': 'QR-Code mit der Empfangsadresse',
    'n_vorlesen.qrZahlung': 'QR-Code zum Bezahlen',
  },
};
