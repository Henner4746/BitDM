// Texte fuer das Paket "dialoge" (Dezember 2026): Tastenkuerzel am PC und im
// Browser, Zahl der Mitglieder.
//
// `hilfe.k7` bis `hilfe.k9` setzen die Uebersicht aus hilfe.dart fort
// (hilfeKuerzelAnzahl). Alles andere beginnt mit "n_dialoge.".
const Map<String, Map<String, String>> texteNDialoge = {
  'en': <String, String>{
    'hilfe.k7.taste': 'Ctrl + F',
    'hilfe.k7.was': 'Jumps to the search above the chat list.',
    'hilfe.k8.taste': 'Ctrl + N',
    // Im Browser oeffnet Strg + N ein neues Fenster, das laesst er sich nicht
    // nehmen.
    'n_dialoge.k8.tasteWeb': 'Alt + N',
    'hilfe.k8.was': 'Adds a new contact.',
    'hilfe.k9.taste': 'Alt + arrow key',
    'hilfe.k9.was': 'Up or down: the previous or next chat in the list.',

    'n_dialoge.funkAus': 'Off in Settings.',

    'n_dialoge.mitgliedEins': '1 member',
    'n_dialoge.mitgliederViele': '{n} members',
  },
  'de': <String, String>{
    'hilfe.k7.taste': 'Strg + F',
    'hilfe.k7.was': 'Springt in die Suche über der Chatliste.',
    'hilfe.k8.taste': 'Strg + N',
    'n_dialoge.k8.tasteWeb': 'Alt + N',
    'hilfe.k8.was': 'Fügt einen neuen Kontakt hinzu.',
    'hilfe.k9.taste': 'Alt + Pfeiltaste',
    'hilfe.k9.was': 'Hoch oder runter: der vorige oder nächste Chat in der Liste.',

    'n_dialoge.funkAus': 'In den Einstellungen aus.',

    'n_dialoge.mitgliedEins': '1 Mitglied',
    'n_dialoge.mitgliederViele': '{n} Mitglieder',
  },
};
