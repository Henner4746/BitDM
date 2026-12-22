// Texte fuer das Paket "web_einstieg" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "web_einstieg." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('web_einstieg.…') bzw. textFuer().
const Map<String, Map<String, String>> texteWebEinstieg = {
  'en': <String, String>{
    'web_einstieg.homeHinweis':
        'On the iPhone, put BitDM on your Home Screen first and set it up '
            'there: tap the Share button in Safari, then "Add to Home '
            'Screen". Otherwise Safari may delete your chats if you do not '
            'open BitDM for 7 days. Got an invite link? Copy it first and '
            'paste it there, BitDM on the Home Screen does not know it.',
    'web_einstieg.homeHinweisZu': 'Close tip',
  },
  'de': <String, String>{
    'web_einstieg.homeHinweis':
        'Leg BitDM auf dem iPhone zuerst auf den Home-Bildschirm und richte '
            'es erst dort ein: Tippe in Safari auf „Teilen“ und dann auf „Zum '
            'Home-Bildschirm“. Sonst kann Safari deine Chats löschen, wenn du '
            'BitDM 7 Tage lang nicht öffnest. Hast du einen Einladungslink? '
            'Kopier ihn vorher und füg ihn dort ein, BitDM auf dem '
            'Home-Bildschirm kennt ihn nicht.',
    'web_einstieg.homeHinweisZu': 'Hinweis schließen',
  },
};
