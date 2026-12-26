// Texte fuer das Paket "webtabs" (Nachtreparatur vom 22.12.2026): was es nur im
// Browser gibt, und ganz unten ([browserFassung]) was dort anders ist.
//
// Jeder Schluessel beginnt mit "n_webtabs." und steht in 'en' UND 'de'.
const Map<String, Map<String, String>> texteNWebtabs = {
  'en': <String, String>{
    'n_webtabs.tabTitel': 'BitDM is already open in another tab',
    'n_webtabs.tabText':
        'BitDM always works in one tab only, so that no message gets lost. '
            'Go back to the other tab, or continue here. BitDM then closes '
            'over there.',
    'n_webtabs.tabHier': 'Use it here',
    'n_webtabs.tabMoment': 'One moment …',
    'n_webtabs.tabLinkDort':
        'Your invite link is waiting in the other tab, under "Add contact".',
    'n_webtabs.tabLinkHier':
        'Your invite link is kept. It opens as soon as BitDM runs here.',
    'n_webtabs.tabOhnePasswort':
        'Careful: you have not set an app password. Your identity exists only '
            'in the other tab. If you continue here, it is gone over there, '
            'and you need your 12 words to get it back. Better: go to the '
            'other tab and set an app password first.',
    'n_webtabs.tabTrotzdem': 'Use it here anyway',
    'n_webtabs.tabFrageTitel': 'Do you have your 12 words?',
    'n_webtabs.tabFrageText':
        'Without your 12 words your identity is lost for good once the other '
            'tab closes BitDM.',
    'n_webtabs.tabFrageJa': 'I have them, continue here',
    'n_webtabs.tabFrageNein': 'Cancel',
    'n_webtabs.macHinweis':
        'In Safari on the Mac, add BitDM to the Dock first and set it up '
            'there: File › Add to Dock. Otherwise Safari may delete your '
            'chats if you do not open BitDM for 7 days. No such menu item '
            '(before macOS 14)? Then open BitDM at least once a week. Got an '
            'invite link? Copy it first and paste it there.',
    'n_webtabs.pruefKeinFunk': 'Not available in the browser, only in the app.',

    'n_webtabs.anhangKlemmt':
        'The browser does not hand out the saved files right now. Reload the '
            'page to get them back.',
    'n_webtabs.teilenNochmal':
        'The file is ready now. Tap “Share” once more.',
    // Unter einer Sprachnachricht: abspielen kann BitDM sie im Browser nicht.
    'n_webtabs.sprachSpeichern':
        'BitDM cannot play it in the browser. Save it and open it with another '
            'program.',

    // Meldungen bei geschlossenem BitDM (core/web_push.dart). {dienst} ist
    // Apple, Google oder Mozilla.
    'n_webtabs.pushTitel': 'Notify me while BitDM is closed',
    'n_webtabs.pushSub':
        'If a message is waiting, {dienst} wakes this device. The signal is empty: '
            'no sender, no text, no count. But {dienst} sees that this device uses '
            'BitDM, and when it is woken. At most one signal every five minutes. '
            'Off unless you turn it on.',
    // In der Hilfe, hinter der Antwort zum Hintergrund.
    'n_webtabs.pushHilfe':
        'Your browser can also notify you while BitDM is closed. You turn that '
            'on under Settings › Notifications & receiving.',
    'n_webtabs.pushRuhe':
        'While BitDM is closed, a notification still appears during quiet hours, '
            'but without sound, even for pinned chats. The browser does not let '
            'BitDM hold it back.',
    'n_webtabs.pushHome':
        'On the iPhone this only works once BitDM is on your home screen. Tap '
            'Share, then "Add to Home Screen", and open BitDM from there.',
    'n_webtabs.pushPasswort':
        'Set an app password first. Without one your identity is gone as soon as '
            'you close BitDM, and then no message can arrive.',
    'n_webtabs.pushVerboten':
        'The browser does not allow notifications for BitDM. You can change that '
            'in the site settings, then try again.',
    'n_webtabs.pushGescheitert':
        'Registering with {dienst} did not work. Try again later.',
    'n_webtabs.pushMeldung': 'A new message may be waiting.',
    'n_webtabs.empfangPush':
        'Right away while this tab is open. Once you close it, you get a '
            'notification, and the messages arrive when you open BitDM.',
  },
  'de': <String, String>{
    'n_webtabs.tabTitel': 'BitDM ist schon in einem anderen Tab offen',
    'n_webtabs.tabText':
        'BitDM arbeitet immer nur in einem Tab, damit keine Nachricht '
            'verloren geht. Geh zurück in den anderen Tab oder mach hier '
            'weiter. Dort wird BitDM dann geschlossen.',
    'n_webtabs.tabHier': 'Hier benutzen',
    'n_webtabs.tabMoment': 'Einen Moment …',
    'n_webtabs.tabLinkDort':
        'Dein Einladungslink wartet im anderen Tab unter „Kontakt hinzufügen“.',
    'n_webtabs.tabLinkHier':
        'Dein Einladungslink bleibt erhalten. Er geht auf, sobald BitDM hier '
            'läuft.',
    'n_webtabs.tabOhnePasswort':
        'Achtung: Du hast kein App-Passwort festgelegt. Deine Identität gibt '
            'es nur im anderen Tab. Machst du hier weiter, ist sie dort weg, '
            'und du brauchst deine 12 Wörter, um sie zurückzuholen. Besser: '
            'Geh in den anderen Tab und leg zuerst ein App-Passwort fest.',
    'n_webtabs.tabTrotzdem': 'Trotzdem hier benutzen',
    'n_webtabs.tabFrageTitel': 'Hast du deine 12 Wörter?',
    'n_webtabs.tabFrageText':
        'Ohne deine 12 Wörter ist deine Identität für immer weg, sobald BitDM '
            'im anderen Tab geschlossen wird.',
    'n_webtabs.tabFrageJa': 'Ja, hier weitermachen',
    'n_webtabs.tabFrageNein': 'Abbrechen',
    'n_webtabs.macHinweis':
        'Leg BitDM in Safari am Mac zuerst ins Dock und richte es erst dort '
            'ein: Ablage › Zum Dock hinzufügen. Sonst kann Safari deine Chats '
            'löschen, wenn du BitDM 7 Tage lang nicht öffnest. Fehlt der '
            'Menüpunkt (vor macOS 14), öffne BitDM mindestens einmal pro '
            'Woche. Hast du einen Einladungslink? Kopier ihn vorher und füg '
            'ihn dort ein.',
    'n_webtabs.pruefKeinFunk': 'Gibt es im Browser nicht, nur in der App.',

    'n_webtabs.anhangKlemmt':
        'Der Browser gibt die gespeicherten Dateien gerade nicht her. Lade die '
            'Seite neu, dann sind sie wieder da.',
    'n_webtabs.teilenNochmal':
        'Die Datei ist jetzt bereit. Tippe noch einmal auf „Teilen“.',
    'n_webtabs.sprachSpeichern':
        'Im Browser kann BitDM sie nicht abspielen. Speichere sie und öffne sie '
            'mit einem anderen Programm.',

    'n_webtabs.pushTitel': 'Melden, wenn BitDM geschlossen ist',
    'n_webtabs.pushSub':
        'Wartet eine Nachricht, weckt {dienst} dieses Gerät. Der Anstoß ist leer: '
            'kein Absender, kein Text, keine Anzahl. {dienst} sieht aber, dass '
            'dieses Gerät BitDM benutzt und wann es geweckt wird. Höchstens ein '
            'Anstoß alle fünf Minuten. Aus, solange du es nicht einschaltest.',
    'n_webtabs.pushHilfe':
        'Dein Browser kann dir auch Bescheid sagen, wenn BitDM geschlossen ist. '
            'Einschalten kannst du das unter Einstellungen › Meldungen & Empfang.',
    'n_webtabs.pushRuhe':
        'Ist BitDM geschlossen, erscheint in der Ruhezeit trotzdem ein Hinweis, '
            'aber ohne Ton, auch bei angehefteten Chats. Ganz zurückhalten darf '
            'BitDM ihn im Browser nicht.',
    'n_webtabs.pushHome':
        'Auf dem iPhone geht das erst, wenn BitDM auf dem Home-Bildschirm liegt. '
            'Tippe auf Teilen, dann „Zum Home-Bildschirm“, und öffne BitDM von dort.',
    'n_webtabs.pushPasswort':
        'Richte zuerst ein App-Passwort ein. Ohne ist deine Identität weg, sobald '
            'du BitDM schließt, und dann kann auch nichts mehr ankommen.',
    'n_webtabs.pushVerboten':
        'Der Browser erlaubt BitDM keine Hinweise. Ändern kannst du das in den '
            'Einstellungen der Seite, danach versuch es noch einmal.',
    'n_webtabs.pushGescheitert':
        'Die Anmeldung bei {dienst} hat nicht geklappt. Versuch es später noch einmal.',
    'n_webtabs.pushMeldung': 'Vielleicht wartet eine neue Nachricht.',
    'n_webtabs.empfangPush':
        'Sofort, solange dieser Tab offen ist. Ist er zu, bekommst du einen '
            'Hinweis, und die Nachrichten kommen, wenn du BitDM öffnest.',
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
    'secureSub':
        'Your identity exists only in this tab. Without an app password it is '
            'gone as soon as you reload the page or close the tab. With an app '
            'password it stays in this browser, encrypted.',
    'lockedSub':
        'The identity in this browser is sealed. It opens only with your app '
            'password or your 12 words. The key is nowhere in readable form.',
    'secureSkipAsk': 'Just trying it out?',
    'secureSkipYes': 'Go on without a password',
    'n_sicher.alteDatenTitel': 'Delete the old identity?',
    'n_sicher.alteDatenFrage':
        'This browser still holds the contacts and messages of your earlier '
            'identity. With your 12 words you get everything back.\n\n'
            'If you start over, they are deleted, and nobody can reach you '
            'under your old ID any more. This cannot be undone.',
    'n_sicher.alteDatenWoerter':
        'This browser still holds encrypted messages. If they belong to your '
            '12 words, they will be back afterwards.',
    'secureSkipBody':
        'Without an app password your identity exists only in this tab. As '
            'soon as you reload the page or close the tab, it is gone, and '
            'you need your 12 words to get it back. You can set an app '
            'password later under Settings › App lock.',
    'minOne':
        'Without an app password your identity is gone as soon as you reload '
            'the page or close the tab.',
    'n_notfall.letzteText':
        'Without this lock, your identity exists only in this tab. As soon as '
            'you reload the page or close the tab, it is gone, and you need '
            'your 12 words to get it back.',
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
            'Windows or Linux from bitdm.net.',
    'hilfe.updates.antwort':
        'In the browser there is nothing to install: loading the page always '
            'gives you the newest version. If the tab has been open for a '
            'long time, reload it.\n\n'
            'Without an app password your identity is gone after that. So set '
            'one first under Settings › App lock.\n\n'
            'The app for Android, Windows and Linux is on bitdm.net.',
  },
  'de': <String, String>{
    'secureSub':
        'Deine Identität gibt es nur in diesem Tab. Ohne App-Passwort ist sie '
            'weg, sobald du die Seite neu lädst oder den Tab schließt. Mit '
            'App-Passwort bleibt sie in diesem Browser, verschlüsselt.',
    'lockedSub':
        'Die Identität in diesem Browser ist verschlossen. Sie geht nur mit '
            'deinem App-Passwort oder deinen 12 Wörtern auf. Der Schlüssel '
            'liegt nirgends lesbar.',
    'secureSkipAsk': 'Nur ausprobieren?',
    'secureSkipYes': 'Ohne Passwort weiter',
    'n_sicher.alteDatenTitel': 'Alte Identität löschen?',
    'n_sicher.alteDatenFrage':
        'In diesem Browser liegen noch Kontakte und Nachrichten deiner früheren '
            'Identität. Mit deinen 12 Wörtern bekommst du alles zurück.\n\n'
            'Fängst du neu an, werden sie gelöscht, und unter deiner alten ID '
            'erreicht dich niemand mehr. Das lässt sich nicht rückgängig '
            'machen.',
    'n_sicher.alteDatenWoerter':
        'In diesem Browser liegen noch verschlüsselte Nachrichten. Gehören sie '
            'zu deinen 12 Wörtern, sind sie danach wieder da.',
    'secureSkipBody':
        'Ohne App-Passwort gibt es deine Identität nur in diesem Tab. Sobald '
            'du die Seite neu lädst oder den Tab schließt, ist sie weg, und '
            'du brauchst deine 12 Wörter, um sie zurückzuholen. Ein '
            'App-Passwort kannst du später unter Einstellungen › App-Sperre '
            'festlegen.',
    'minOne':
        'Ohne App-Passwort ist deine Identität weg, sobald du die Seite neu '
            'lädst oder den Tab schließt.',
    'n_notfall.letzteText':
        'Ohne diese Sperre gibt es deine Identität nur noch in diesem '
            'Tab. Sobald du die Seite neu lädst oder den Tab schließt, ist sie '
            'weg, und du brauchst deine 12 Wörter, um sie zurückzuholen.',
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
            'Windows oder Linux von bitdm.net.',
    'hilfe.updates.antwort':
        'Im Browser musst du nichts installieren: Beim Laden der Seite kommt '
            'immer die neueste Version. Ist der Tab schon lange offen, lade '
            'ihn neu.\n\n'
            'Ohne App-Passwort ist deine Identität danach weg. Leg also vorher '
            'unter Einstellungen › App-Sperre eins fest.\n\n'
            'Die App für Android, Windows und Linux gibt es auf bitdm.net.',
  },
};
