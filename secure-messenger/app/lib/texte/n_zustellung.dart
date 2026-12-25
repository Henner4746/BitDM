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
    'n_zustellung.geplantWartet': 'Open BitDM: a message is waiting to be sent',

    // Steht beim Planen dabei ("Spaeter senden").
    'n_zustellung.geplantAndroid':
        'Goes out shortly after this time, even if BitDM is closed.',
    'n_zustellung.geplantGesperrt':
        'Goes out shortly after this time. If BitDM is locked then, it goes out once you unlock.',
    'n_zustellung.geplantRechner':
        'Goes out if BitDM is open and unlocked then. Otherwise the next time you open it.',

    // Zwei Geraete haben nicht mehr dieselbe Sitzung
    // (core/sitzung_gestoert.dart).
    'n_zustellung.gestoert':
        'You and {name} cannot read each other’s messages right now. This '
            'happens when one of the two devices holds an older copy of its '
            'data. Renew the encryption and it works again. What did not '
            'arrive is sent once more.',
    'n_zustellung.erneuern': 'Renew encryption',
    'n_zustellung.erneuertGerade': 'One moment …',
    'n_zustellung.erneuert': 'Renewed. Messages arrive again.',
    'n_zustellung.erneuernGehtNicht':
        'That did not work. BitDM has to be connected for it.',

    // Was nicht in die Sicherung kommt.
    'n_zustellung.sicherungOhne':
        'Self-destructing messages are not included in the backup.',
  },
  'de': <String, String>{
    'n_zustellung.oeffnen': 'BitDM einmal öffnen, damit Nachrichten ankommen',
    'n_zustellung.geplantWartet':
        'BitDM öffnen: Nachricht wartet aufs Senden',

    'n_zustellung.geplantAndroid':
        'Geht kurz nach dieser Zeit hinaus, auch wenn BitDM zu ist.',
    'n_zustellung.geplantGesperrt':
        'Geht kurz nach dieser Zeit hinaus. Ist BitDM dann gesperrt, erst nach dem Entsperren.',
    'n_zustellung.geplantRechner':
        'Geht hinaus, wenn BitDM dann offen und entsperrt ist. Sonst beim nächsten Öffnen.',

    'n_zustellung.gestoert':
        'Du und {name} könnt eure Nachrichten gerade nicht lesen. Das kommt '
            'vor, wenn auf einem der beiden Geräte ein älterer Stand liegt. '
            'Erneuere die Verschlüsselung, dann geht es wieder. Was nicht '
            'ankam, wird noch einmal geschickt.',
    'n_zustellung.erneuern': 'Verschlüsselung erneuern',
    'n_zustellung.erneuertGerade': 'Einen Moment …',
    'n_zustellung.erneuert': 'Erneuert. Nachrichten kommen wieder an.',
    'n_zustellung.erneuernGehtNicht':
        'Das ging gerade nicht. BitDM muss dafür verbunden sein.',

    'n_zustellung.sicherungOhne':
        'Selbstlöschende Nachrichten kommen nicht in die Sicherung.',
  },
};
