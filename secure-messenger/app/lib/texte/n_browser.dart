// Texte fuer das Paket "browser" (Nacht vom 22.12.2026): BitDM im Browser, vor
// allem am iPhone.
//
// Jeder Schluessel beginnt mit "n_browser." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('n_browser.…') bzw. textFuer().
// Vorhandene Texte, die im Browser etwas anderes sagen muessen, stehen in
// n_webtabs.dart (browserFassung).
const Map<String, Map<String, String>> texteNBrowser = {
  'en': <String, String>{
    // Startseite, wenn hier noch Daten einer frueheren Identitaet liegen.
    'n_browser.verlust':
        'There was already an identity in this browser. Get it back with your '
            '12 words. Contacts and messages come back with it.',
    'n_browser.neuAnfangen': 'Start over',
    // In der Rueckfrage zu "Alles loeschen", wenn der Browser nicht mitspielte.
    'n_browser.dateienNochDa':
        'Deleting did not finish. Encrypted BitDM data is still in this browser. '
            'Try again, or reload the page and BitDM deletes the rest.',

    // Der Schritt nach den zwoelf Woertern (home/browser_start.dart).
    'n_browser.passwortText':
        'With an app password your identity stays in this browser, encrypted. '
            'You type it in every time you open BitDM here.',
    'n_browser.passwortKnopf': 'Set password',
    'n_browser.passwortLaeuft': 'One moment …',
    'n_browser.passwortDa':
        'Your app password is set. Your identity stays in this browser.',
    'n_browser.nurProbieren': 'Just trying it out, tomorrow everything is gone',
    // Auch im Blatt der App: was ein Passwort koennen muss, vor dem Feld.
    'n_browser.passwortKurz':
        'Take four or more words that have nothing to do with each other.',
    'n_browser.passwortJetzt': 'Set a password now',

    // Vom Home-Bildschirm geoeffnet, noch keine Identitaet.
    'n_browser.linkFrage':
        'Did someone send you an invite link? Copy it and paste it here.',
    'n_browser.linkEinfuegen': 'Paste invite link',
    'n_browser.linkKopieren': 'Copy invitation',
    'n_browser.linkKopiert': 'Copied',

    // Der Browser speichert nichts mehr (core/store/speicherlage.dart): in der
    // Liste, im Chat, und an der Schreibzeile, wenn jemand trotzdem sendet.
    'n_browser.speicherVoll':
        'This browser cannot save anything right now, usually because the '
            'device is out of space. So BitDM is not sending anything. Free up '
            'some space and keep this page open, and it carries on by itself. '
            'If you reload before that, what you wrote last is gone. What '
            'others send you waits on the server.',
    'n_browser.speicherVollNicht': 
        'Not sent. It stays here until something can be saved again.',

    // Einstellungen > Zugriff: was der Browser zum Speicher gesagt hat.
    'n_browser.speicherJa':
        'This browser has agreed to keep your BitDM data. If you clear your '
            'browser data yourself, it is gone all the same.',
    'n_browser.speicherNein':
        'This browser has not agreed to keep your BitDM data. If it runs low '
            'on space, it may delete it. Keep your 12 words and make a backup '
            'now and then.',
  },
  'de': <String, String>{
    'n_browser.verlust':
        'In diesem Browser gab es schon eine Identität. Hol sie mit deinen 12 '
            'Wörtern zurück. Kontakte und Nachrichten kommen mit.',
    'n_browser.neuAnfangen': 'Neu anfangen',
    'n_browser.dateienNochDa':
        'Das Löschen wurde nicht fertig. In diesem Browser liegen noch '
            'verschlüsselte Daten von BitDM. Versuch es noch einmal oder lade die '
            'Seite neu, dann löscht BitDM den Rest.',

    'n_browser.passwortText':
        'Mit einem App-Passwort bleibt deine Identität in diesem Browser, '
            'verschlüsselt. Du tippst es jedes Mal ein, wenn du BitDM hier '
            'öffnest.',
    'n_browser.passwortKnopf': 'Passwort festlegen',
    'n_browser.passwortLaeuft': 'Einen Moment …',
    'n_browser.passwortDa':
        'Dein App-Passwort ist festgelegt. Deine Identität bleibt in diesem '
            'Browser.',
    'n_browser.nurProbieren': 'Nur ausprobieren, morgen ist alles weg',
    'n_browser.passwortKurz':
        'Nimm vier oder mehr Wörter, die nichts miteinander zu tun haben.',
    'n_browser.passwortJetzt': 'Passwort jetzt festlegen',

    'n_browser.linkFrage':
        'Hat dir jemand einen Einladungslink geschickt? Kopier ihn und füg ihn '
            'hier ein.',
    'n_browser.linkEinfuegen': 'Einladungslink einfügen',
    'n_browser.linkKopieren': 'Einladung kopieren',
    'n_browser.linkKopiert': 'Kopiert',

    'n_browser.speicherVoll':
        'Dieser Browser kann gerade nichts speichern, meist weil auf dem Gerät '
            'kein Platz mehr ist. BitDM sendet deshalb nichts. Mach Platz frei '
            'und lass diese Seite offen, dann geht es von selbst weiter. Lädst '
            'du sie vorher neu, ist weg, was du zuletzt geschrieben hast. Was '
            'andere dir schicken, wartet auf dem Server.',
    'n_browser.speicherVollNicht': 
        'Nicht gesendet. Es bleibt hier, bis wieder etwas gespeichert werden kann.',

    'n_browser.speicherJa':
        'Dieser Browser hat zugesagt, deine BitDM-Daten zu behalten. Löschst '
            'du selbst die Browserdaten, sind sie trotzdem weg.',
    'n_browser.speicherNein':
        'Dieser Browser hat nicht zugesagt, deine BitDM-Daten zu behalten. '
            'Wird der Platz knapp, darf er sie löschen. Heb deine 12 Wörter '
            'auf und mach ab und zu eine Sicherung.',
  },
};
