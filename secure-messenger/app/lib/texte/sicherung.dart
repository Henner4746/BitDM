// Texte fuer das Paket "sicherung" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "sicherung." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('sicherung.…') bzw. textFuer().
const Map<String, Map<String, String>> texteSicherung = {
  'en': <String, String>{
    // Unter "Backup" in den Einstellungen; ersetzt dort 'backupSub'. Der alte
    // Text sagte "Attachments themselves are not included", obwohl es
    // "With files" gibt, und nannte die Gruppen nicht.
    'sicherung.untertitel':
        'Contacts, groups and history as an encrypted file. It only opens with your 12 words. Keys are never included, attachments only if you choose "With files".',
    'sicherung.einspielenFehler':
        'The backup could not be restored.',
    // "Mit Dateien", und die Grenze war erreicht.
    'sicherung.ohneTitel': 'Not all files are included',
    'sicherung.ohneText':
        'These files are missing: either they did not fit, since a backup holds only 100 MB of files, or the copy on this device is damaged. If you still need them, save them separately or get them again:',
    'sicherung.ohneMehr': 'and {n} more',
    'sicherung.laeuftEin':
        'Restoring the backup … With many files this can take a while. Please leave BitDM open.',
    'sicherung.erinnernTitel': 'Backup reminder',
    'sicherung.erinnernSub':
        'Once, after 7 days without a backup. Only on this device.',
    // Karte ueber der Chatliste, gleich nach dem Wiederherstellen.
    'sicherung.angebotText':
        'Do you have a backup from your old device? It is a file like "bitdm-sicherung-….bitdm". Restore it now to get back what it holds: contacts, groups and messages. You can also do this later in Settings under Backup.',
    'sicherung.angebotEinspielen': 'Restore backup',
    'sicherung.nichtJetzt': 'Not now',
    // Karte ueber der Chatliste, einmal nach 7 Tagen ohne Sicherung.
    'sicherung.erinnerungText':
        'You haven\'t made a backup in over a week. If you lose this device, your 12 words alone won\'t bring your chats back. A backup is an encrypted file that only opens with your 12 words. You can turn this reminder off in Settings under Backup.',
    'sicherung.erinnerungSichern': 'Back up now',
  },
  'de': <String, String>{
    'sicherung.untertitel':
        'Kontakte, Gruppen und Verlauf als verschlüsselte Datei. Sie geht nur mit deinen 12 Wörtern auf. Schlüssel sind nie darin, Anhänge nur, wenn du „Mit Dateien“ wählst.',
    'sicherung.einspielenFehler':
        'Die Sicherung ließ sich nicht einspielen.',
    'sicherung.ohneTitel': 'Nicht alle Dateien sind dabei',
    'sicherung.ohneText':
        'Diese Dateien fehlen darin: Entweder passten sie nicht mehr hinein, denn es gehen nur 100 MB an Dateien, oder die Kopie auf diesem Gerät ist beschädigt. Brauchst du sie noch, speichere sie einzeln oder hol sie neu:',
    'sicherung.ohneMehr': 'und {n} weitere',
    'sicherung.laeuftEin':
        'Sicherung wird eingespielt … Mit vielen Dateien dauert das etwas. Lass BitDM so lange offen.',
    'sicherung.erinnernTitel': 'An die Sicherung erinnern',
    'sicherung.erinnernSub':
        'Einmal, nach 7 Tagen ohne Sicherung. Nur auf diesem Gerät.',
    'sicherung.angebotText':
        'Hast du eine Sicherung von deinem alten Gerät? Das ist eine Datei wie „bitdm-sicherung-….bitdm“. Spiel sie jetzt ein, dann kommt zurück, was darin gesichert ist: Kontakte, Gruppen und Nachrichten. Das geht auch später in den Einstellungen unter Sicherung.',
    'sicherung.angebotEinspielen': 'Sicherung einspielen',
    'sicherung.nichtJetzt': 'Nicht jetzt',
    'sicherung.erinnerungText':
        'Seit über einer Woche hast du keine Sicherung gemacht. Geht dein Gerät verloren, bringen die 12 Wörter allein deine Chats nicht zurück. Eine Sicherung ist eine verschlüsselte Datei, die nur mit deinen 12 Wörtern aufgeht. Die Erinnerung kannst du in den Einstellungen unter Sicherung abschalten.',
    'sicherung.erinnerungSichern': 'Jetzt sichern',
  },
};
