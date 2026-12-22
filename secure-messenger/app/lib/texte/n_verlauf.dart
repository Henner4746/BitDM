// Texte fuer das Paket "verlauf" (Nacht vom 22.12.2026): der Chat selbst.
//
// Jeder neue Schluessel beginnt mit "n_verlauf." und steht in 'en' UND 'de'.
// KEIN "Telefon"/"phone": diese Texte stehen auch am Rechner und im Browser.
const Map<String, Map<String, String>> texteNVerlauf = {
  'en': <String, String>{
    // Was nicht hinausging, steht noch im Feld — und das sagen wir auch.
    'n_verlauf.nichtGesendet':
        'Not sent. Your text is still in the field. Please try again.',
    'n_verlauf.zuLang':
        'That message is too long. Shorten it by about {n} characters.',
    // Tageszeilen im Verlauf.
    'n_verlauf.heute': 'Today',
    'n_verlauf.gestern': 'Yesterday',
    'n_verlauf.tag': '{w}, {t} {m}',
    'n_verlauf.tagMitJahr': '{w}, {t} {m} {j}',
    'n_verlauf.wochentage':
        'Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday',
    'n_verlauf.monate':
        'January|February|March|April|May|June|July|August|September|October|November|December',
    'n_verlauf.neue': 'New messages',
    // Der Knopf nach unten — nur fuer das Vorlesen.
    'n_verlauf.nachUnten': 'Go to the newest message',
    'n_verlauf.nachUntenEine': '1 new message. Go to the newest',
    'n_verlauf.nachUntenNeue': '{n} new messages. Go to the newest',
    'n_verlauf.nachrichtWeg': 'This message is no longer here.',
  },
  'de': <String, String>{
    'n_verlauf.nichtGesendet':
        'Nicht gesendet. Dein Text steht noch im Feld. Versuch es bitte noch einmal.',
    'n_verlauf.zuLang':
        'Diese Nachricht ist zu lang. Kürze sie um etwa {n} Zeichen.',
    'n_verlauf.heute': 'Heute',
    'n_verlauf.gestern': 'Gestern',
    'n_verlauf.tag': '{w}, {t}. {m}',
    'n_verlauf.tagMitJahr': '{w}, {t}. {m} {j}',
    'n_verlauf.wochentage':
        'Montag|Dienstag|Mittwoch|Donnerstag|Freitag|Samstag|Sonntag',
    'n_verlauf.monate':
        'Januar|Februar|März|April|Mai|Juni|Juli|August|September|Oktober|November|Dezember',
    'n_verlauf.neue': 'Neue Nachrichten',
    'n_verlauf.nachUnten': 'Zur neuesten Nachricht',
    'n_verlauf.nachUntenEine': '1 neue Nachricht. Zur neuesten',
    'n_verlauf.nachUntenNeue': '{n} neue Nachrichten. Zur neuesten',
    'n_verlauf.nachrichtWeg': 'Diese Nachricht gibt es hier nicht mehr.',
  },
};
