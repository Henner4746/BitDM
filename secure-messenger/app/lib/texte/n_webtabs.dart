// Texte fuer das Paket "webtabs" (Nachtreparatur vom 22.12.2026): was es nur im
// Browser gibt, und ganz unten ([browserFassung]) was dort anders ist.
//
// Jeder Schluessel beginnt mit "n_webtabs." und steht in 'en' UND 'de'.
const Map<String, Map<String, String>> texteNWebtabs = {
  'en': <String, String>{
    'n_webtabs.tabTitel': 'BitDM is already open in another tab',
    'n_webtabs.tabText':
        'BitDM is already running in another tab. If you go on here, it is closed '
            'there.',
    'n_webtabs.tabHier': 'Use it here',
    'n_webtabs.tabMoment': 'One moment …',
    'n_webtabs.tabLinkDort':
        'Your invite link is waiting in the other tab, under "Add contact".',
    'n_webtabs.tabLinkHier':
        'Your invite link is kept. It opens as soon as BitDM runs here.',
    'n_webtabs.tabOhnePasswort':
        'Without an app password, your identity in the other tab is then gone. Set one '
            'there first, or you need your 12 words.',
    'n_webtabs.tabTrotzdem': 'Use it here anyway',
    'n_webtabs.tabFrageTitel': 'Do you have your 12 words?',
    'n_webtabs.tabFrageText':
        'Without your 12 words your identity is lost for good once the other '
            'tab closes BitDM.',
    'n_webtabs.tabFrageJa': 'I have them, continue here',
    'n_webtabs.tabFrageNein': 'Cancel',
    'n_webtabs.macHinweis':
        'First File › "Add to Dock", or Safari deletes your chats after 7 days.',
    'n_webtabs.pruefKeinFunk': 'Not available in the browser, only in the app.',

    'n_webtabs.anhangKlemmt':
        'The browser does not hand out the saved files right now. Reload the '
            'page to get them back.',
    'n_webtabs.teilenNochmal':
        'The file is ready now. Tap “Share” once more.',
    // Unter einer Sprachnachricht: abspielen kann BitDM sie im Browser nicht.
    'n_webtabs.sprachSpeichern':
        'This does not work in the browser. Save it and open it with another program.',

    // Meldungen bei geschlossenem BitDM (core/web_push.dart). {dienst} ist
    // Apple, Google oder Mozilla.
    'n_webtabs.pushTitel': 'Notify me while BitDM is closed',
    'n_webtabs.pushSub': '{dienst} wakes this device and sees that you use BitDM, and when.',
    // In der Hilfe, hinter der Antwort zum Hintergrund.
    'n_webtabs.pushHilfe':
        'Your browser can also notify you while BitDM is closed. You turn that '
            'on under Settings › Notifications & receiving.',
    'n_webtabs.pushRuhe':
        'With BitDM closed, an alert still appears during quiet hours, without sound.',
    'n_webtabs.pushHome': 'Put BitDM on your Home Screen first: "Share", then "Add to Home Screen".',
    'n_webtabs.pushPasswort': 'Needs an app password first',
    'n_webtabs.pushVerboten':
        'The browser does not allow alerts from BitDM. Change that in the settings of '
            'the page and try again.',
    'n_webtabs.pushGescheitert':
        'Registering with {dienst} did not work. Try again later.',
    'n_webtabs.pushMeldung': 'A new message may be waiting.',
    'n_webtabs.empfangPush': 'At once while the tab is open. After that you get an alert.',
  },
  'de': <String, String>{
    'n_webtabs.tabTitel': 'BitDM ist schon in einem anderen Tab offen',
    'n_webtabs.tabText':
        'BitDM läuft schon in einem anderen Tab. Machst du hier weiter, wird es dort '
            'geschlossen.',
    'n_webtabs.tabHier': 'Hier benutzen',
    'n_webtabs.tabMoment': 'Einen Moment …',
    'n_webtabs.tabLinkDort':
        'Dein Einladungslink wartet im anderen Tab unter „Kontakt hinzufügen“.',
    'n_webtabs.tabLinkHier':
        'Dein Einladungslink bleibt erhalten. Er geht auf, sobald BitDM hier '
            'läuft.',
    'n_webtabs.tabOhnePasswort':
        'Ohne App-Passwort ist deine Identität im anderen Tab dann weg. Leg dort '
            'zuerst eins fest, sonst brauchst du deine 12 Wörter.',
    'n_webtabs.tabTrotzdem': 'Trotzdem hier benutzen',
    'n_webtabs.tabFrageTitel': 'Hast du deine 12 Wörter?',
    'n_webtabs.tabFrageText':
        'Ohne deine 12 Wörter ist deine Identität für immer weg, sobald BitDM '
            'im anderen Tab geschlossen wird.',
    'n_webtabs.tabFrageJa': 'Ja, hier weitermachen',
    'n_webtabs.tabFrageNein': 'Abbrechen',
    'n_webtabs.macHinweis':
        'Erst Ablage › „Zum Dock hinzufügen“, sonst löscht Safari nach 7 Tagen deine Chats.',
    'n_webtabs.pruefKeinFunk': 'Gibt es im Browser nicht, nur in der App.',

    'n_webtabs.anhangKlemmt':
        'Der Browser gibt die gespeicherten Dateien gerade nicht her. Lade die '
            'Seite neu, dann sind sie wieder da.',
    'n_webtabs.teilenNochmal':
        'Die Datei ist jetzt bereit. Tippe noch einmal auf „Teilen“.',
    'n_webtabs.sprachSpeichern':
        'Im Browser geht das nicht. Speichere sie und öffne sie mit einem anderen '
            'Programm.',

    'n_webtabs.pushTitel': 'Melden, wenn BitDM geschlossen ist',
    'n_webtabs.pushSub':
        '{dienst} weckt dieses Gerät und sieht dabei, dass du BitDM benutzt und wann.',
    'n_webtabs.pushHilfe':
        'Dein Browser kann dir auch Bescheid sagen, wenn BitDM geschlossen ist. '
            'Einschalten kannst du das unter Einstellungen › Meldungen & Empfang.',
    'n_webtabs.pushRuhe': 'Ist BitDM zu, kommt in der Ruhezeit trotzdem ein Hinweis, ohne Ton.',
    'n_webtabs.pushHome':
        'Leg BitDM erst auf den Home-Bildschirm: „Teilen“, dann „Zum Home-Bildschirm“.',
    'n_webtabs.pushPasswort': 'Braucht erst ein App-Passwort',
    'n_webtabs.pushVerboten':
        'Der Browser erlaubt BitDM keine Hinweise. Ändere das in den Einstellungen der '
            'Seite und versuch es noch einmal.',
    'n_webtabs.pushGescheitert':
        'Die Anmeldung bei {dienst} hat nicht geklappt. Versuch es später noch einmal.',
    'n_webtabs.pushMeldung': 'Vielleicht wartet eine neue Nachricht.',
    'n_webtabs.empfangPush': 'Sofort, solange der Tab offen ist. Danach bekommst du einen Hinweis.',
  },
};

/// Vorhandene Texte, die im Browser etwas ANDERES sagen muessen. Der Schluessel
/// ist der aus data.dart oder lib/texte/; textFuer() nimmt im Browser den Text
/// von hier.
///
/// Dort stehen sie fuer die App und waren im Browser falsch: ohne App-Passwort
/// liegt nichts "im Schluesselbund", und BitDM "oeffnet" auch nicht "ohne
/// Rueckfrage" — die Identitaet ist nach dem Neuladen weg (main.dart, `basis:`).
///
/// NUR, WO DIE AUSSAGE ANDERS IST. Fuer ein anderes Wort ("Geraet" statt
/// "Telefon") gibt es [geraetErsetzungen] in data.dart.
const Map<String, Map<String, String>> browserFassung = {
  'en': <String, String>{
    'lockedSub': 'Open BitDM with your app password or your 12 words.',
    'n_sicher.alteDatenTitel': 'Delete the old identity?',
    'n_sicher.alteDatenFrage':
        'There are still chats of your earlier identity here. If you start over, they '
            'are deleted, and nobody reaches you under your old ID any more.',
    'minOne':
        'Without an app password your identity is gone once you reload or close the '
            'tab.',
    'n_notfall.letzteText':
        'Without this lock your identity is gone once you reload or close the tab. '
            'Only your 12 words bring it back.',
    'n_anhang.keinPlatz':
        'The browser gives BitDM no more space. Delete old files here or free '
            'up space on this device.',
    'hilfe.hintergrund.antwort':
        'In the browser BitDM only receives while its tab is open and '
            'unlocked. A red dot on the tab icon and the number in the tab '
            'title tell you that messages are new. If you allow notifications, '
            'your browser shows them too, but only during that time. '
            'Nothing is lost meanwhile: '
            'the relay keeps messages for up to 14 days.\n\n'
            'BitDM always works in one tab only. If you open it a second '
            'time, you can choose which tab goes on.\n\n'
            'To receive messages all the time, use the app for Android, '
            'Windows or Linux from bitdm.net. Voice messages and nearby radio '
            'are app-only as well.\n\n'
            'Safari may delete your chats if you do not open BitDM for 7 days. '
            'Not if it is on your Home Screen or in the Dock: set it up there. '
            'No “Add to Dock” (before macOS 14)? Then open BitDM at least once '
            'a week.',
    'hilfe.updates.antwort':
        'In the browser there is nothing to install: loading the page always '
            'gives you the newest version. If the tab has been open for a '
            'long time, reload it.\n\n'
            'Without an app password your identity is gone after that. So set '
            'one first under Settings › App lock.\n\n'
            'The app for Android, Windows and Linux is on bitdm.net.',
  },
  'de': <String, String>{
    'lockedSub': 'Öffne BitDM mit deinem App-Passwort oder deinen 12 Wörtern.',
    'n_sicher.alteDatenTitel': 'Alte Identität löschen?',
    'n_sicher.alteDatenFrage':
        'Hier liegen noch Chats deiner früheren Identität. Fängst du neu an, sind sie '
            'gelöscht, und unter deiner alten ID erreicht dich niemand mehr.',
    'minOne':
        'Ohne App-Passwort ist deine Identität weg, sobald du neu lädst oder den Tab '
            'schließt.',
    'n_notfall.letzteText':
        'Ohne diese Sperre ist deine Identität weg, sobald du neu lädst oder den Tab '
            'schließt. Zurück holen sie nur deine 12 Wörter.',
    'n_anhang.keinPlatz':
        'Der Browser gibt BitDM keinen Platz mehr. Lösche hier alte Dateien '
            'oder schaff Platz auf dem Gerät.',
    'hilfe.hintergrund.antwort':
        'Im Browser empfängt BitDM nur, solange der Tab offen und entsperrt '
            'ist. Ein roter Punkt am Symbol und die Zahl im Namen des Tabs '
            'zeigen, dass Nachrichten neu sind. Erlaubst du Hinweise, zeigt sie '
            'auch dein Browser, aber nur in dieser Zeit. Verloren geht in der '
            'Zwischenzeit nichts: Der Relay hält Nachrichten bis zu 14 '
            'Tage.\n\n'
            'BitDM arbeitet immer nur in einem Tab. Öffnest du es ein zweites '
            'Mal, kannst du wählen, in welchem es weitergeht.\n\n'
            'Willst du ständig erreichbar sein, nimm die App für Android, '
            'Windows oder Linux von bitdm.net. Sprachnachrichten und Nahfunk '
            'gibt es ebenfalls nur dort.\n\n'
            'Safari kann deine Chats löschen, wenn du BitDM 7 Tage lang nicht '
            'öffnest. Nicht, wenn es auf dem Home-Bildschirm oder im Dock '
            'liegt: Richte es dort ein. Fehlt „Zum Dock hinzufügen“ (vor macOS '
            '14), öffne BitDM mindestens einmal pro Woche.',
    'hilfe.updates.antwort':
        'Im Browser musst du nichts installieren: Beim Laden der Seite kommt '
            'immer die neueste Version. Ist der Tab schon lange offen, lade '
            'ihn neu.\n\n'
            'Ohne App-Passwort ist deine Identität danach weg. Leg also vorher '
            'unter Einstellungen › App-Sperre eins fest.\n\n'
            'Die App für Android, Windows und Linux gibt es auf bitdm.net.',
  },
};
