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
        'Your earlier identity is still in this browser: your twelve words bring it back.',
    'n_browser.neuAnfangen': 'Start over',
    // In der Rueckfrage zu "Alles loeschen", wenn der Browser nicht mitspielte.
    'n_browser.dateienNochDa':
        'Deleting did not finish, there is still data here. Try again or reload the '
            'page.',

    // Der Schritt nach den zwoelf Woertern (home/browser_start.dart).
    'n_browser.passwortText':
        'With an app password your identity stays in this browser.',
    'n_browser.passwortKnopf': 'Set password',
    'n_browser.passwortLaeuft': 'One moment …',
    'n_browser.passwortDa':
        'Your app password is set. Your identity stays in this browser.',
    'n_browser.nurProbieren': 'Just trying it out, tomorrow everything is gone',
    // Auch im Blatt der App: was ein Passwort koennen muss, vor dem Feld.
    'n_browser.passwortKurz':
        'Take four or more words that have nothing to do with each other.',
    'n_browser.passwortJetzt': 'Set a password now',

    'n_browser.linkKopieren':
        'Copy invitation first',
    'n_browser.linkKopiert': 'Copied',

    // Der Browser speichert nichts mehr (core/store/speicherlage.dart): in der
    // Liste, im Chat, und an der Schreibzeile, wenn jemand trotzdem sendet.
    'n_browser.speicherVoll':
        'No space left, BitDM sends nothing. Free some space. If you reload the page, '
            'your latest text is lost.',
    'n_browser.speicherVollNicht': 
        'Not sent. It stays here until something can be saved again.',

    // Einstellungen > Zugriff: was der Browser zum Speicher gesagt hat.
    'n_browser.speicherJa': 'This browser has promised to keep your data until you delete it.',
    'n_browser.speicherNein':
        'If space runs low, this browser may delete everything. Make a backup now and '
            'then.',
  },
  'de': <String, String>{
    'n_browser.verlust':
        'In diesem Browser liegt noch deine frühere Identität: Deine zwölf Wörter holen sie zurück.',
    'n_browser.neuAnfangen': 'Neu anfangen',
    'n_browser.dateienNochDa':
        'Das Löschen wurde nicht fertig, hier liegen noch Daten. Versuch es noch '
            'einmal oder lade die Seite neu.',

    'n_browser.passwortText':
        'Mit einem App-Passwort bleibt deine Identität in diesem Browser.',
    'n_browser.passwortKnopf': 'Passwort festlegen',
    'n_browser.passwortLaeuft': 'Einen Moment …',
    'n_browser.passwortDa':
        'Dein App-Passwort ist festgelegt. Deine Identität bleibt in diesem '
            'Browser.',
    'n_browser.nurProbieren': 'Nur ausprobieren, morgen ist alles weg',
    'n_browser.passwortKurz':
        'Nimm vier oder mehr Wörter, die nichts miteinander zu tun haben.',
    'n_browser.passwortJetzt': 'Passwort jetzt festlegen',

    'n_browser.linkKopieren':
        'Einladung vorher kopieren',
    'n_browser.linkKopiert': 'Kopiert',

    'n_browser.speicherVoll':
        'Kein Platz mehr, BitDM sendet nichts. Mach Platz frei. Lädst du die Seite '
            'neu, ist dein letzter Text weg.',
    'n_browser.speicherVollNicht': 
        'Nicht gesendet. Es bleibt hier, bis wieder etwas gespeichert werden kann.',

    'n_browser.speicherJa':
        'Dieser Browser hat zugesagt, deine Daten zu behalten, bis du sie löschst.',
    'n_browser.speicherNein':
        'Wird der Platz knapp, darf dieser Browser alles löschen. Mach ab und zu eine '
            'Sicherung.',
  },
};
