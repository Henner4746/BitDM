// Texte fuer das Paket "zustellung" (Dezember 2026): was ankommt und hinausgeht,
// auch wenn niemand die App oeffnet.
//
// Jeder neue Schluessel beginnt mit "n_zustellung." und steht in 'en' UND 'de'.
//
// KEIN "Telefon"/"phone" in Texten, die auch am PC erscheinen.
const Map<String, Map<String, String>> texteZustellung = {
  'en': <String, String>{
    // Meldungen, wenn BitDM mit einem Passwort zu ist (Oeffnungshinweis.kt).
    // Neutral: sie stehen auf dem Sperrbildschirm.
    'n_zustellung.oeffnen': 'Open BitDM once so that messages arrive',
    'n_zustellung.geplantWartet': 'Open BitDM once so that a message goes out',

    // Steht beim Planen dabei ("Spaeter senden").
    'n_zustellung.geplantAndroid':
        'Goes out shortly after this time, even if BitDM is closed.',
    'n_zustellung.geplantGesperrt':
        'Goes out shortly after this time. If BitDM is locked then, it goes out once you unlock.',
    'n_zustellung.geplantRechner':
        'Goes out if BitDM is open and unlocked then. Otherwise the next time you open it.',

    // Was nicht in die Sicherung kommt.
    'n_zustellung.sicherungOhne':
        'Self-destructing messages are not included in the backup.',
  },
  'de': <String, String>{
    'n_zustellung.oeffnen': 'BitDM einmal öffnen, damit Nachrichten ankommen',
    'n_zustellung.geplantWartet':
        'BitDM einmal öffnen, damit eine Nachricht hinausgeht',

    'n_zustellung.geplantAndroid':
        'Geht kurz nach dieser Zeit hinaus, auch wenn BitDM zu ist.',
    'n_zustellung.geplantGesperrt':
        'Geht kurz nach dieser Zeit hinaus. Ist BitDM dann gesperrt, erst nach dem Entsperren.',
    'n_zustellung.geplantRechner':
        'Geht hinaus, wenn BitDM dann offen und entsperrt ist. Sonst beim nächsten Öffnen.',

    'n_zustellung.sicherungOhne':
        'Selbstlöschende Nachrichten kommen nicht in die Sicherung.',
  },
};
