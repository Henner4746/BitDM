// Texte fuer das Paket "web_einstieg" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "web_einstieg." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('web_einstieg.…') bzw. textFuer().
const Map<String, Map<String, String>> texteWebEinstieg = {
  'en': <String, String>{
    'web_einstieg.homeHinweis':
        'First "Share" › "Add to Home Screen", or Safari deletes your chats after 7 days.',
    'web_einstieg.homeHinweisZu': 'Close tip',
  },
  'de': <String, String>{
    'web_einstieg.homeHinweis':
        'Erst „Teilen“ › „Zum Home-Bildschirm“, sonst löscht Safari nach 7 Tagen deine Chats.',
    'web_einstieg.homeHinweisZu': 'Hinweis schließen',
  },
};
