// Texte fuer iPhone und Mac (docs/APPLE.md), wo dort etwas anders ist als
// anderswo. Jeder Schluessel beginnt mit "n_apple." und steht in 'en' UND 'de'.
const Map<String, Map<String, String>> texteNApple = {
  'en': <String, String>{
    'n_apple.empfangIphone':
        'Only while BitDM is open on the screen. The rest waits until you open it '
            'again.',
    'n_apple.empfangMac': 'As long as BitDM is running, even with the window closed.',
    'n_apple.leiste': 'Keep running in the menu bar',
    'n_apple.leisteSub': 'Receives even with the window closed',
    // Mit App-Passwort: dort endet der Empfang mit der Sperrfrist.
    'n_apple.leisteSubFrist': 'Close the window or lock the Mac, and it receives for {frist} more',
    'n_apple.leisteSubSofort': 'Close the window or lock the Mac, and nothing arrives any more',
    'n_apple.pwLeiste':
        'If you close the window or lock the Mac, BitDM only receives for {frist} more.',
    'n_apple.frist60': '1 minute',
    'n_apple.frist300': '5 minutes',
    'n_apple.leisteGesperrt': 'Locked: messages arrive once you unlock',
    'n_apple.leisteOhneNetz': 'No connection since {zeit}',
    'n_apple.leisteOeffnen': 'Open BitDM',
    // "Später senden" in "Liquid Glass" (home/apple_zeit.dart).
    'n_apple.planen': 'Schedule',
    'n_apple.planHeuteAbend': 'This evening',
    'n_apple.planHeuteFrueh': 'This morning',
    'n_apple.planMorgenFrueh': 'Tomorrow morning',
    'n_apple.planMorgenAbend': 'Tomorrow evening',
    'n_apple.planTag': 'Date',
    'n_apple.planUhr': 'Time',
    'n_apple.planSpaeter': 'later',
    'n_apple.planFrueher': 'earlier',
    'n_apple.planFalsch': 'Enter the date like 2026-12-31 and the time like 20:00.',
    'n_apple.planUhrFalsch': 'Enter the time like 20:00.',
    'n_apple.leisteBeenden': 'Quit BitDM',
    'n_apple.screenshotIphone': 'No app can block screenshots here',
    // Ohne Sperre, oder mit "Wieder sperren nach: Nie"
    'n_apple.screenshotIphoneOffen':
        'Not on iOS. The app switcher can show content.',
    'n_apple.screenshotMac': 'May not work before macOS 27.3',
    'n_apple.schluesselbundIphone':
        'The keychain is not answering. Unlock the iPhone and try again, or restart it.',
    'n_apple.schluesselbundMac':
        'BitDM cannot get into the keychain. If the Mac asks, enter your Mac password '
            'and choose "Always Allow".',
    'n_apple.offenText':
        'BitDM is already open in another window. Use that one, or quit BitDM in '
            'Activity Monitor.',
    'n_apple.torIphone': 'Hides your IP address. Not yet tested here',
    // Auf dem iPhone statt der Saetze, die von Orbot oder einem Rechner sprechen.
    'n_apple.torBeimStart':
        'Needs a Tor proxy on this iPhone (not tested yet), otherwise no connection.',
    'n_apple.torKarte': 'Tor is on, but nothing answers on this iPhone',
    'n_apple.torKarteSub':
        'Nothing goes out until a Tor proxy runs on port {port}. Or switch Tor off.',
    'n_apple.ratTor':
        'Switch off “Connect via Tor” in the settings. Tor has not been tested on the iPhone yet.',
    // Unter dem Feld fuer das App-Passwort: Sicherheitsschluessel gibt es dort nicht.
    'n_apple.pwHinweisHand': 'Your BitDM app password, not the passcode of your iPhone.',
    'n_apple.kameraMac':
        'BitDM may not use the camera. Allow it in System Settings under Privacy & '
            'Security.',
    'n_apple.fingerFehlt': 'No finger set up. Add one in System Settings under Touch ID & Password.',
    'n_apple.fingerGesperrt':
        'Too many attempts. Lock the Mac and log in with your password, then Touch ID '
            'works again.',
    'n_apple.glasSub': 'Follows light and dark of your Mac',
    'n_apple.folgtMac': 'Follows your Mac',
    'n_apple.glasSubHand': 'Follows light and dark of your iPhone',
    'n_apple.folgtHand': 'Follows your iPhone',
    'n_apple.willSchreiben': 'Wants to write to you',
    'n_apple.mehr': 'More actions',
    'n_apple.standardMit': 'Default ({frist})',
    'n_apple.nachrichten': 'Messages',
    // Haengt am Mac an der Antwort auf "Was BitDM nicht kann" (home/hilfe.dart).
    'n_apple.geoeffnet':
        '\n• When you open a file from a chat, the app that opens it may remember its name, also under Recent Items in the Apple menu. BitDM cannot delete that.',
    // Touch ID am Mac: dort gibt es kein Gesicht, und der Grund steht in Apples Dialog
    // hinter '"BitDM" is trying to'.
    'n_apple.bio': 'Touch ID',
    'n_apple.bioSub': 'Unlock with your finger on this Mac',
    'n_apple.bioAuf': 'Unlock with Touch ID',
    'n_apple.bioGrund': 'unlock with your fingerprint',
    'n_apple.bioUngueltig':
        'The fingerprints on this Mac were changed. To be safe, Touch ID no longer '
            'counts here.',
    'n_apple.bioAnderer': 'Use another method or your 12 words, then set up Touch ID again.',
    'n_apple.bioWoerter':
        'Open BitDM with your 12 words, then set up Touch ID again. Your messages are still here.',
    'n_apple.bioFertig': 'Touch ID works again.',
    'n_apple.bioNeuNach': 'BitDM is open. Touch ID only works again once you set it up anew.',
    'n_apple.bioNeu': 'Set up Touch ID again',
    'n_apple.bioNur':
        'After a new finger, only your 12 words still help. Set up an app password too.',
    // Face ID und Touch ID auf dem iPhone. {bio} ist einer der beiden Namen (home.dart, t).
    'n_apple.bioHand': '{bio}',
    'n_apple.bioHandSub': 'Unlock BitDM with {bio}',
    'n_apple.bioHandAuf': 'Unlock with {bio}',
    'n_apple.bioHandGrund': 'Unlock BitDM',
    'n_apple.bioHandUngueltig':
        '{bio} was changed on this iPhone. To be safe, it no longer counts here.',
    'n_apple.bioHandAnderer': 'Use another method or your 12 words, then set up {bio} again.',
    'n_apple.bioHandWoerter':
        'Open BitDM with your 12 words, then set up {bio} again. Your messages are still here.',
    'n_apple.bioHandFertig': '{bio} works again.',
    'n_apple.bioHandNeuNach': 'BitDM is open. {bio} only works again once you set it up anew.',
    'n_apple.bioHandNeu': 'Set up {bio} again',
    'n_apple.bioHandNur':
        'If {bio} changes, only your 12 words still help. Set up an app password too.',
    'n_apple.bioHandFehlt':
        '{bio} is not set up on this iPhone. Set it up in Settings, then try again.',
    'n_apple.bioHandGesperrt':
        '{bio} is locked after too many attempts. Lock the iPhone and enter its passcode once, then it works again.',
    'n_apple.bioHandAus': 'BitDM may not use {bio}. Allow it in Settings under Apps, BitDM.',
    'n_apple.gesperrtKurz': 'BitDM is locked. New messages arrive once you unlock it.',
    'n_apple.panikOhnePwHand':
        'For that, tap "App password" at the lock screen, even if you have none.',
    'n_apple.panikOhnePw':
        'For that, click "App password" at the lock screen, even if you have none.',
    'n_apple.einsetzenNein': 'iOS did not allow pasting. Try again, or press and hold the field.',
    'n_apple.einsetzenNeinLink': 'iOS did not allow pasting. Try again and allow it.',
    'n_apple.stickHand': 'Security keys do not work on the iPhone yet.',
    'n_apple.meldungenHand': 'Notifications',
    'n_apple.meldungenHandSub': 'Not available on the iPhone yet',
    'n_apple.naheHand': 'Without internet, over Bluetooth',
    'n_apple.naheHandSub': 'Does not work on the iPhone, only on Android',
  },
  'de': <String, String>{
    'n_apple.empfangIphone':
        'Nur, solange BitDM offen auf dem Bildschirm ist. Der Rest wartet bis zum '
            'nächsten Öffnen.',
    'n_apple.empfangMac': 'Solange BitDM läuft, auch bei geschlossenem Fenster.',
    'n_apple.leiste': 'In der Menüleiste weiterlaufen',
    'n_apple.leisteSub': 'Empfängt auch bei geschlossenem Fenster',
    'n_apple.leisteSubFrist':
        'Schließt du das Fenster oder sperrst du den Mac, empfängt es noch {frist}',
    'n_apple.leisteSubSofort':
        'Schließt du das Fenster oder sperrst du den Mac, kommt nichts mehr an',
    'n_apple.pwLeiste':
        'Schließt du das Fenster oder sperrst du den Mac, empfängt BitDM nur noch '
            '{frist}.',
    'n_apple.frist60': '1 Minute',
    'n_apple.frist300': '5 Minuten',
    'n_apple.leisteGesperrt': 'Gesperrt: Nachrichten kommen nach dem Entsperren',
    'n_apple.leisteOhneNetz': 'Keine Verbindung seit {zeit}',
    'n_apple.leisteOeffnen': 'BitDM öffnen',
    'n_apple.planen': 'Planen',
    'n_apple.planHeuteAbend': 'Heute Abend',
    'n_apple.planHeuteFrueh': 'Heute früh',
    'n_apple.planMorgenFrueh': 'Morgen früh',
    'n_apple.planMorgenAbend': 'Morgen Abend',
    'n_apple.planTag': 'Datum',
    'n_apple.planUhr': 'Uhrzeit',
    'n_apple.planSpaeter': 'später',
    'n_apple.planFrueher': 'früher',
    'n_apple.planFalsch': 'Schreib das Datum wie 31.12.2026 und die Uhrzeit wie 20:00.',
    'n_apple.planUhrFalsch': 'Schreib die Uhrzeit wie 20:00.',
    'n_apple.leisteBeenden': 'BitDM beenden',
    'n_apple.screenshotIphone': 'Bildschirmfotos kann hier keine App verhindern',
    'n_apple.screenshotIphoneOffen':
        'Nicht unter iOS. Die App-Übersicht zeigt Inhalte.',
    'n_apple.screenshotMac': 'Wirkt vor macOS 27.3 vielleicht nicht',
    'n_apple.schluesselbundIphone':
        'Der Schlüsselbund antwortet nicht. Entsperre das iPhone und versuch es noch '
            'einmal, oder starte es neu.',
    'n_apple.schluesselbundMac':
        'BitDM kommt nicht in den Schlüsselbund. Fragt der Mac danach, gib dein '
            'Mac-Passwort ein und wähle „Immer erlauben“.',
    'n_apple.offenText':
        'BitDM ist schon in einem anderen Fenster offen. Nimm das andere, oder beende '
            'BitDM in der Aktivitätsanzeige.',
    'n_apple.torIphone': 'Verbirgt deine IP-Adresse. Hier noch ungeprüft',
    'n_apple.torBeimStart':
        'Braucht einen Tor-Proxy auf diesem iPhone (noch ungeprüft), sonst keine Verbindung.',
    'n_apple.torKarte': 'Tor ist an, aber auf diesem iPhone antwortet nichts',
    'n_apple.torKarteSub':
        'Bis auf Port {port} ein Tor-Proxy läuft, geht nichts hinaus. Oder schalte Tor '
            'aus.',
    'n_apple.ratTor':
        'Schalte „Über Tor verbinden“ in den Einstellungen aus. Auf dem iPhone ist Tor noch nicht geprüft.',
    'n_apple.pwHinweisHand': 'Dein BitDM-Passwort, nicht der Code deines iPhones.',
    'n_apple.kameraMac':
        'BitDM darf die Kamera nicht benutzen. Erlaube es in den Systemeinstellungen '
            'unter Datenschutz & Sicherheit.',
    'n_apple.fingerFehlt':
        'Kein Finger eingerichtet. Füge einen in den Systemeinstellungen unter Touch '
            'ID & Passwort hinzu.',
    'n_apple.fingerGesperrt':
        'Zu viele Versuche. Sperre den Mac und melde dich mit deinem Passwort an, dann '
            'geht Touch ID wieder.',
    'n_apple.glasSub': 'Folgt Hell und Dunkel deines Macs',
    'n_apple.folgtMac': 'Folgt deinem Mac',
    'n_apple.glasSubHand': 'Folgt Hell und Dunkel deines iPhones',
    'n_apple.folgtHand': 'Folgt deinem iPhone',
    'n_apple.willSchreiben': 'Möchte dir schreiben',
    'n_apple.mehr': 'Weitere Aktionen',
    'n_apple.standardMit': 'Standard ({frist})',
    'n_apple.nachrichten': 'Nachrichten',
    'n_apple.geoeffnet':
        '\n• Öffnest du eine Datei aus einem Chat, merkt sich das Programm dafür vielleicht ihren Namen, auch unter „Benutzte Objekte“ im Apple-Menü. Das kann BitDM nicht löschen.',
    'n_apple.bio': 'Touch ID',
    'n_apple.bioSub': 'Mit dem Finger auf diesem Mac entsperren',
    'n_apple.bioAuf': 'Mit Touch ID entsperren',
    'n_apple.bioGrund': 'mit deinem Finger entsperren',
    'n_apple.bioUngueltig':
        'Die Fingerabdrücke auf diesem Mac wurden geändert. Zur Sicherheit gilt Touch '
            'ID hier nicht mehr.',
    'n_apple.bioAnderer': 'Nimm eine andere Methode oder deine 12 Wörter und richte Touch ID dann neu ein.',
    'n_apple.bioWoerter':
        'Öffne BitDM mit deinen 12 Wörtern und richte Touch ID dann neu ein. Deine Nachrichten sind noch da.',
    'n_apple.bioFertig': 'Touch ID öffnet BitDM wieder.',
    'n_apple.bioNeuNach': 'BitDM ist offen. Touch ID geht erst wieder, wenn du es neu einrichtest.',
    'n_apple.bioNeu': 'Touch ID neu einrichten',
    'n_apple.bioNur':
        'Nach einem neuen Finger helfen nur noch deine 12 Wörter. Richte auch ein '
            'App-Passwort ein.',
    'n_apple.bioHand': '{bio}',
    'n_apple.bioHandSub': 'BitDM mit {bio} entsperren',
    'n_apple.bioHandAuf': 'Mit {bio} entsperren',
    'n_apple.bioHandGrund': 'BitDM entsperren',
    'n_apple.bioHandUngueltig':
        '{bio} wurde auf diesem iPhone geändert. Zur Sicherheit gilt der Zugang nicht '
            'mehr.',
    'n_apple.bioHandAnderer': 'Nimm eine andere Methode oder deine 12 Wörter und richte {bio} dann neu ein.',
    'n_apple.bioHandWoerter':
        'Öffne BitDM mit deinen 12 Wörtern und richte {bio} dann neu ein. Deine Nachrichten sind noch da.',
    'n_apple.bioHandFertig': '{bio} öffnet BitDM wieder.',
    'n_apple.bioHandNeuNach': 'BitDM ist offen. {bio} geht erst wieder, wenn du es neu einrichtest.',
    'n_apple.bioHandNeu': '{bio} neu einrichten',
    'n_apple.bioHandNur':
        'Ändert sich {bio}, helfen nur noch deine 12 Wörter. Richte auch ein '
            'App-Passwort ein.',
    'n_apple.bioHandFehlt':
        '{bio} ist auf diesem iPhone nicht eingerichtet. Richte es in den Einstellungen ein und versuch es dann noch einmal.',
    'n_apple.bioHandGesperrt':
        '{bio} ist nach zu vielen Versuchen gesperrt. Sperre das iPhone und gib einmal den Code ein, dann geht es wieder.',
    'n_apple.bioHandAus':
        'BitDM darf {bio} nicht benutzen. Erlaube es in den Einstellungen unter Apps, '
            'BitDM.',
    'n_apple.gesperrtKurz': 'BitDM ist verschlossen. Neue Nachrichten kommen an, sobald du entsperrst.',
    'n_apple.panikOhnePwHand':
        'Tippe dafür am Sperrbildschirm auf „App-Passwort“, auch wenn du keines hast.',
    'n_apple.panikOhnePw':
        'Klick dafür am Sperrbildschirm auf „App-Passwort“, auch wenn du keines hast.',
    'n_apple.einsetzenNein':
        'iOS hat das Einsetzen nicht erlaubt. Versuch es noch einmal, oder halte das '
            'Feld gedrückt.',
    'n_apple.einsetzenNeinLink':
        'iOS hat das Einsetzen nicht erlaubt. Versuch es noch einmal und erlaube es.',
    'n_apple.stickHand': 'Sicherheitsschlüssel gehen auf dem iPhone noch nicht.',
    'n_apple.meldungenHand': 'Benachrichtigungen',
    'n_apple.meldungenHandSub': 'Gibt es auf dem iPhone noch nicht',
    'n_apple.naheHand': 'Ohne Internet, über Bluetooth',
    'n_apple.naheHandSub': 'Geht auf dem iPhone nicht, nur unter Android',
  },
};
