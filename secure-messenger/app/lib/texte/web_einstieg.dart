// Texte fuer das Paket "web_einstieg" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "web_einstieg." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('web_einstieg.…') bzw. textFuer().
const Map<String, Map<String, String>> texteWebEinstieg = {
  'en': <String, String>{
    'web_einstieg.homeHinweis':
        'Tip for iPhone: tap the Share button in Safari, then "Add to Home '
            'Screen". BitDM then opens like an app, in its own window.',
    'web_einstieg.homeHinweisZu': 'Close tip',
  },
  'de': <String, String>{
    'web_einstieg.homeHinweis':
        'Tipp fürs iPhone: Tippe in Safari auf „Teilen“ und dann auf „Zum '
            'Home-Bildschirm“. Dann öffnet sich BitDM wie eine App, in einem '
            'eigenen Fenster.',
    'web_einstieg.homeHinweisZu': 'Hinweis schließen',
  },
};
