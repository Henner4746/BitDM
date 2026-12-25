// Texte fuer das Paket "kontaktweg" (Nachtlauf, Dezember 2026): eigene
// Anfragen, Name beim Hinzufuegen, Hinweis an nicht zugestellten Nachrichten.
//
// Jeder neue Schluessel beginnt mit "n_kontaktweg." und steht in 'en' UND
// 'de'.
//
// UEBER EINE ABSAGE STEHT HIER MIT ABSICHT NICHTS. Kommt eine, bleibt die
// Anfrage stehen und wartet (RealMessengerCore._lehnteAb, dort steht auch,
// warum). Ein Text wie "wurde vielleicht abgelehnt" verriete es doch.
const Map<String, Map<String, String>> texteKontaktweg = {
  'en': <String, String>{
    // {wann}: heute, gestern oder ein Datum.
    'n_kontaktweg.wartetSeit': 'Waiting since {wann}',
    'n_kontaktweg.heute': 'today',
    'n_kontaktweg.gestern': 'yesterday',
    'n_kontaktweg.anfrageTitel': 'Your request',
    'n_kontaktweg.anfrageHilfe':
        'As soon as the other person accepts, the chat appears in your list. '
            'If nothing happens for a while, send them your invitation once '
            'more, for example by email.',
    'n_kontaktweg.nochEinladen': 'Send invitation again',
    'n_kontaktweg.zurueckziehen': 'Withdraw request',
    'n_kontaktweg.zurueckziehenFrage': 'Withdraw this request?',
    'n_kontaktweg.zurueckziehenText':
        'The entry disappears from your list. The request may still be visible '
            'on the other device. You can ask again at any time.',
    'n_kontaktweg.zurueckziehenJa': 'Withdraw',
    // Nur wenn mit der Person schon geschrieben wurde.
    'n_kontaktweg.ablehnenTitel': 'Decline and delete the chat?',
    'n_kontaktweg.ablehnenText':
        'You have already written with this person. If you decline, all '
            'messages with them are deleted from this device. This cannot be '
            'undone.',
    'n_kontaktweg.ablehnenJa': 'Decline and delete',
    'n_kontaktweg.nameFeld': 'Name (optional, only you see it)',
    'n_kontaktweg.wartetAufNetz':
        'Saved, but not sent yet. The request goes out as soon as you are '
            'connected.',
    'n_kontaktweg.nochNichtGesendet': 'Not sent yet',
    'n_kontaktweg.wartetAufPlatz':
        'Not sent yet, because this browser cannot save anything right now. '
            'The request goes out by itself as soon as there is space again.',
    // Am eigenen einzelnen Haken nach einem Tag (oberflaeche/
    // zustellhinweis.dart). "Bestaetigt" und nicht "angekommen": mehr weiss
    // die App nicht.
    'n_kontaktweg.nochNicht':
        'Not confirmed yet. The other device may be off or offline.',
    'n_kontaktweg.uebersprungen':
        'No confirmation for this one, though later messages arrived. If it '
            'matters, send it again.',
  },
  'de': <String, String>{
    'n_kontaktweg.wartetSeit': 'Wartet seit {wann}',
    'n_kontaktweg.heute': 'heute',
    'n_kontaktweg.gestern': 'gestern',
    'n_kontaktweg.anfrageTitel': 'Deine Anfrage',
    'n_kontaktweg.anfrageHilfe':
        'Sobald die andere Person annimmt, erscheint der Chat in deiner Liste. '
            'Tut sich länger nichts, schick ihr deine Einladung noch einmal, '
            'zum Beispiel per E-Mail.',
    'n_kontaktweg.nochEinladen': 'Einladung noch einmal schicken',
    'n_kontaktweg.zurueckziehen': 'Anfrage zurückziehen',
    'n_kontaktweg.zurueckziehenFrage': 'Anfrage zurückziehen?',
    'n_kontaktweg.zurueckziehenText':
        'Der Eintrag verschwindet aus deiner Liste. Auf dem anderen Gerät kann '
            'die Anfrage noch zu sehen sein. Du kannst jederzeit neu anfragen.',
    'n_kontaktweg.zurueckziehenJa': 'Zurückziehen',
    'n_kontaktweg.ablehnenTitel': 'Ablehnen und Chat löschen?',
    'n_kontaktweg.ablehnenText':
        'Mit dieser Person hast du schon geschrieben. Lehnst du ab, werden '
            'alle Nachrichten mit ihr auf diesem Gerät gelöscht. Das lässt '
            'sich nicht rückgängig machen.',
    'n_kontaktweg.ablehnenJa': 'Ablehnen und löschen',
    'n_kontaktweg.nameFeld': 'Name (freiwillig, siehst nur du)',
    'n_kontaktweg.wartetAufNetz':
        'Gespeichert, aber noch nicht gesendet. Die Anfrage geht hinaus, '
            'sobald du verbunden bist.',
    'n_kontaktweg.nochNichtGesendet': 'Noch nicht gesendet',
    'n_kontaktweg.wartetAufPlatz':
        'Noch nicht gesendet, weil dieser Browser gerade nichts speichern kann. '
            'Die Anfrage geht von selbst hinaus, sobald wieder Platz ist.',
    // Am eigenen einzelnen Haken nach einem Tag (oberflaeche/
    // zustellhinweis.dart). "Bestaetigt" und nicht "angekommen": mehr weiss
    // die App nicht.
    'n_kontaktweg.nochNicht':
        'Noch nicht bestätigt. Vielleicht ist das andere Gerät aus oder '
            'offline.',
    'n_kontaktweg.uebersprungen':
        'Hier fehlt die Bestätigung, spätere Nachrichten kamen an. Ist sie '
            'wichtig, schick sie noch einmal.',
  },
};
