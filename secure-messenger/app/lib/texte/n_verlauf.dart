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
    'n_verlauf.befehlPlanen': 'Commands cannot be scheduled.',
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
    // Eine Nachricht, die nicht hinausging.
    'n_verlauf.gescheitert': 'Not sent',
    'n_verlauf.nochmal': 'Send again',
    'n_verlauf.nichtNochmal':
        'This cannot be sent again. Please send it as a new message.',
    // "Fuer mich loeschen" und eine geplante, die noch nicht draussen ist.
    'n_verlauf.geplantWeg': 'Delete and do not send',
    'n_verlauf.wegFrage': 'Delete this message?',
    'n_verlauf.wegNurHier':
        'It disappears only on this device.',
    'n_verlauf.wegGeplant': 'It will not be sent.',
    // Links. {seite} ist der Name der Seite, z. B. bitdm.net.
    'n_verlauf.linkMenue': 'Open link: {seite}',
    'n_verlauf.linkEinladung': 'Invitation',
    'n_verlauf.linkFrage': 'Open this link?',
    'n_verlauf.linkFuehrtZu': 'It leads to this site:',
    'n_verlauf.linkGanz': 'Full address:',
    'n_verlauf.linkName':
        'Careful: this link pretends to be another site. Everything before the @ is only a name. The real site is the one shown above.',
    'n_verlauf.linkZeichen':
        'Careful: this address contains special letters. Above you see what the site is really called. It may imitate another one.',
    'n_verlauf.linkOffen':
        'This address is not encrypted. Others on the network can see what you do there.',
    'n_verlauf.linkBrowser': 'Open in browser',
    'n_verlauf.linkKopieren': 'Copy',
    'n_verlauf.linkKopiert': 'Address copied.',
    'n_verlauf.linkFehler': 'No browser opened. You can copy the address instead.',
    'n_verlauf.leerBearbeitet':
        'A message cannot be empty. To delete it, use its menu.',
    'n_verlauf.aufnahmeKurz': 'That recording was too short. Nothing was sent.',
    'n_verlauf.kopierFehler': 'Could not copy.',
  },
  'de': <String, String>{
    'n_verlauf.nichtGesendet':
        'Nicht gesendet. Dein Text steht noch im Feld. Versuch es bitte noch einmal.',
    'n_verlauf.zuLang':
        'Diese Nachricht ist zu lang. Kürze sie um etwa {n} Zeichen.',
    'n_verlauf.befehlPlanen': 'Befehle lassen sich nicht planen.',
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
    'n_verlauf.gescheitert': 'Nicht gesendet',
    'n_verlauf.nochmal': 'Erneut senden',
    'n_verlauf.nichtNochmal':
        'Das lässt sich nicht noch einmal senden. Schick es bitte neu.',
    'n_verlauf.geplantWeg': 'Löschen und nicht senden',
    'n_verlauf.wegFrage': 'Diese Nachricht löschen?',
    'n_verlauf.wegNurHier':
        'Sie verschwindet nur auf diesem Gerät.',
    'n_verlauf.wegGeplant':
        'Sie wird dann nicht gesendet.',
    'n_verlauf.linkMenue': 'Link öffnen: {seite}',
    'n_verlauf.linkEinladung': 'Einladung',
    'n_verlauf.linkFrage': 'Diesen Link öffnen?',
    'n_verlauf.linkFuehrtZu': 'Er führt zu dieser Seite:',
    'n_verlauf.linkGanz': 'Die ganze Adresse:',
    'n_verlauf.linkName':
        'Vorsicht: Dieser Link gibt sich als andere Seite aus. Alles vor dem @ ist nur ein Name. Die echte Seite steht oben.',
    'n_verlauf.linkZeichen':
        'Vorsicht: In dieser Adresse stehen besondere Buchstaben. Oben siehst du, wie die Seite wirklich heißt. Sie kann eine andere nachahmen.',
    'n_verlauf.linkOffen':
        'Diese Adresse ist nicht verschlüsselt. Andere im selben Netz können sehen, was du dort tust.',
    'n_verlauf.linkBrowser': 'Im Browser öffnen',
    'n_verlauf.linkKopieren': 'Kopieren',
    'n_verlauf.linkKopiert': 'Adresse kopiert.',
    'n_verlauf.linkFehler':
        'Es ging kein Browser auf. Du kannst die Adresse stattdessen kopieren.',
    'n_verlauf.leerBearbeitet':
        'Leer geht nicht. Löschen kannst du die Nachricht über ihr Menü.',
    'n_verlauf.aufnahmeKurz': 'Die Aufnahme war zu kurz. Es wurde nichts gesendet.',
    'n_verlauf.kopierFehler': 'Das ließ sich nicht kopieren.',
  },
};
