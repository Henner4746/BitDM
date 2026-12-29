// Texte fuer das Paket "dialoge" (Dezember 2026): Tastenkuerzel am PC und im
// Browser, Zahl der Mitglieder.
//
// `hilfe.k7` bis `hilfe.k10` setzen die Uebersicht aus hilfe.dart fort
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
    'hilfe.k10.taste': 'Arrow key',
    'hilfe.k10.was':
        'Up or down from message to message, once Tab has reached one. Enter opens its menu.',

    // Am Mac heissen die Tasten anders (AP-028)
    'n_dialoge.mac.titel': 'Keyboard shortcuts on the Mac',
    'n_dialoge.mac.k4': 'Command + Enter',
    'n_dialoge.mac.k7': 'Command + F',
    'n_dialoge.mac.k8': 'Command + N',
    'n_dialoge.mac.k8Web': 'Option + N',
    'n_dialoge.mac.k9': 'Option + arrow key',
    'n_dialoge.mac.k11': 'Command + ,',
    'n_dialoge.mac.k11Was': 'Opens the settings.',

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
    'hilfe.k10.taste': 'Pfeiltaste',
    'hilfe.k10.was':
        'Hoch oder runter von Nachricht zu Nachricht, sobald du mit Tab auf einer stehst. Die Eingabetaste öffnet ihr Menü.',

    'n_dialoge.mac.titel': 'Tastenkürzel am Mac',
    'n_dialoge.mac.k4': 'Befehl + Eingabe',
    'n_dialoge.mac.k7': 'Befehl + F',
    'n_dialoge.mac.k8': 'Befehl + N',
    'n_dialoge.mac.k8Web': 'Wahltaste + N',
    'n_dialoge.mac.k9': 'Wahltaste + Pfeiltaste',
    'n_dialoge.mac.k11': 'Befehl + ,',
    'n_dialoge.mac.k11Was': 'Öffnet die Einstellungen.',

    'n_dialoge.funkAus': 'In den Einstellungen aus.',

    'n_dialoge.mitgliedEins': '1 Mitglied',
    'n_dialoge.mitgliederViele': '{n} Mitglieder',
  },
};
