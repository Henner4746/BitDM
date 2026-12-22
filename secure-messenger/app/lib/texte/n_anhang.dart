// Texte fuer das Paket "anhang" (Nachtlauf vom 22.12.2026): Anhaenge, Fotos
// und Sprachnachrichten.
//
// Jeder neue Schluessel beginnt mit "n_anhang." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('n_anhang.…') bzw. textFuer().
//
// KEIN "Telefon"/"phone" in diesen Texten: "Geraet" stimmt ueberall.
const Map<String, Map<String, String>> texteNAnhang = {
  'en': <String, String>{
    // Warum etwas nicht hinausging
    'n_anhang.leer': 'This file is empty (0 bytes). There is nothing to send.',
    'n_anhang.dateiFehler':
        'BitDM cannot read this file. It may have been moved or deleted.',
    'n_anhang.keinPlatz': 'There is not enough free space on this device.',
    'n_anhang.teils': 'Not sent: {liste}. The rest went out.',
    'n_anhang.keins': 'Not sent: {liste}.',
    'n_anhang.rest': 'Not sent yet: {n} of {m} photos.',
    'n_anhang.grundLeer': 'empty',
    'n_anhang.grundZuGross': 'too large',
    'n_anhang.grundDatei': 'cannot be read',
    'n_anhang.undWeitere': 'and {n} more',

    // Abbrechen
    'n_anhang.wirdAbgebrochen': 'Stopping …',
    'n_anhang.holenAbbrechen': 'Stop fetching',

    // Eine Aufnahme, die noch nicht hinaus ist
    'n_anhang.aufnahmeOffen': 'Voice message not sent yet ({dauer})',
    'n_anhang.aufnahmeHinweis':
        'It stays here until you send or discard it, or until BitDM locks.',
    'n_anhang.aufnahmeSenden': 'Send',
    'n_anhang.aufnahmeVerwerfen': 'Discard',
  },
  'de': <String, String>{
    // Warum etwas nicht hinausging
    'n_anhang.leer': 'Diese Datei ist leer (0 Byte). Da gibt es nichts zu senden.',
    'n_anhang.dateiFehler':
        'BitDM kann diese Datei nicht lesen. Vielleicht wurde sie verschoben oder gelöscht.',
    'n_anhang.keinPlatz': 'Auf diesem Gerät ist nicht genug Platz frei.',
    'n_anhang.teils': 'Nicht gesendet: {liste}. Der Rest ist raus.',
    'n_anhang.keins': 'Nicht gesendet: {liste}.',
    'n_anhang.rest': 'Noch nicht gesendet: {n} von {m} Fotos.',
    'n_anhang.grundLeer': 'leer',
    'n_anhang.grundZuGross': 'zu groß',
    'n_anhang.grundDatei': 'nicht lesbar',
    'n_anhang.undWeitere': 'und {n} weitere',

    // Abbrechen
    'n_anhang.wirdAbgebrochen': 'Wird abgebrochen …',
    'n_anhang.holenAbbrechen': 'Holen abbrechen',

    // Eine Aufnahme, die noch nicht hinaus ist
    'n_anhang.aufnahmeOffen': 'Sprachnachricht noch nicht gesendet ({dauer})',
    'n_anhang.aufnahmeHinweis':
        'Sie bleibt hier, bis du sie sendest oder verwirfst, oder bis BitDM sperrt.',
    'n_anhang.aufnahmeSenden': 'Senden',
    'n_anhang.aufnahmeVerwerfen': 'Verwerfen',
  },
};
