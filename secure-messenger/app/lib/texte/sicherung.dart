// Texte fuer das Paket "sicherung" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "sicherung." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('sicherung.…') bzw. textFuer().
const Map<String, Map<String, String>> texteSicherung = {
  'en': <String, String>{
    // Unter "Backup" in den Einstellungen; ersetzt dort 'backupSub'. Der alte
    // Text sagte "Attachments themselves are not included", obwohl es
    // "With files" gibt, und nannte die Gruppen nicht.
    'sicherung.untertitel': 'Encrypted. Only opens with your 12 words.',
    'sicherung.einspielenFehler':
        'The backup could not be restored.',
    // "Mit Dateien", und die Grenze war erreicht.
    'sicherung.ohneTitel': 'Not all files are included',
    'sicherung.ohneText':
        'These files are missing: no space was left (100 MB), or the copy is damaged. '
            'Save them one by one:',
    'sicherung.ohneMehr': 'and {n} more',
    'sicherung.laeuftEin': 'Restoring the backup … Keep BitDM open until it is done.',
    'sicherung.erinnernTitel': 'Backup reminder',
    'sicherung.erinnernSub': 'Once, after 7 days without a backup',
    // Karte ueber der Chatliste, gleich nach dem Wiederherstellen.
    'sicherung.angebotText': 'Do you have a backup? It brings back contacts, groups and messages.',
    'sicherung.angebotEinspielen': 'Restore backup',
    'sicherung.nichtJetzt': 'Not now',
    // Karte ueber der Chatliste, einmal nach 7 Tagen ohne Sicherung.
    'sicherung.erinnerungText':
        'No backup for a week. Without one your chats are gone if this device is gone.',
    'sicherung.erinnerungSichern': 'Back up now',
  },
  'de': <String, String>{
    'sicherung.untertitel': 'Verschlüsselt. Geht nur mit deinen 12 Wörtern auf.',
    'sicherung.einspielenFehler':
        'Die Sicherung ließ sich nicht einspielen.',
    'sicherung.ohneTitel': 'Nicht alle Dateien sind dabei',
    'sicherung.ohneText':
        'Diese Dateien fehlen: Es war kein Platz mehr (100 MB), oder die Kopie ist '
            'beschädigt. Speichere sie einzeln:',
    'sicherung.ohneMehr': 'und {n} weitere',
    'sicherung.laeuftEin': 'Sicherung wird eingespielt … Lass BitDM so lange offen.',
    'sicherung.erinnernTitel': 'An die Sicherung erinnern',
    'sicherung.erinnernSub': 'Einmal, nach 7 Tagen ohne Sicherung',
    'sicherung.angebotText':
        'Hast du eine Sicherung? Sie bringt Kontakte, Gruppen und Nachrichten zurück.',
    'sicherung.angebotEinspielen': 'Sicherung einspielen',
    'sicherung.nichtJetzt': 'Nicht jetzt',
    'sicherung.erinnerungText':
        'Seit einer Woche keine Sicherung. Ohne sie sind deine Chats weg, wenn das '
            'Gerät weg ist.',
    'sicherung.erinnerungSichern': 'Jetzt sichern',
  },
};
