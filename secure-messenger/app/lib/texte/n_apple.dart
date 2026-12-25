// Texte fuer iPhone und Mac (docs/APPLE.md), wo dort etwas anders ist als
// anderswo. Jeder Schluessel beginnt mit "n_apple." und steht in 'en' UND 'de'.
const Map<String, Map<String, String>> texteNApple = {
  'en': <String, String>{
    'n_apple.empfangIphone':
        'On the iPhone messages only arrive while BitDM is open on the screen. If you leave the app, iOS stops it after a few seconds. Then there is no notification either. Everything that was waiting comes in as soon as you open BitDM again.',
    'n_apple.empfangMac':
        'As long as BitDM is running, even with its window closed. After you quit BitDM, messages arrive the next time you open it.',
    'n_apple.leiste': 'Keep running in the menu bar',
    'n_apple.leisteSub':
        'When you close the window, BitDM stays at the top of the screen in the menu bar and keeps receiving. To quit it, press Command-Q or choose "Quit BitDM" there.',
    // Mit App-Passwort: dort endet der Empfang mit der Sperrfrist.
    'n_apple.leisteSubFrist':
        'When you close the window or lock the Mac, BitDM stays at the top of the screen in the menu bar and keeps receiving for {frist}. Then it locks, and messages only arrive once you unlock BitDM. The icon shows a lock then. To receive all the time, set "Lock again after" to "Never". To quit it, press Command-Q.',
    'n_apple.leisteSubSofort':
        'When you close the window or lock the Mac, BitDM stays at the top of the screen in the menu bar, but it locks right away and receives nothing more. To keep receiving, set "Lock again after" to 5 minutes or "Never". To quit it, press Command-Q.',
    'n_apple.pwLeiste':
        'If you close the window or lock the Mac, BitDM locks after {frist} and receives nothing more until you unlock BitDM. You can change this in the settings under "Lock again after".',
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
    'n_apple.screenshotIphone':
        'iOS gives no app a way to block screenshots. BitDM does cover its content in the app switcher.',
    'n_apple.screenshotMac':
        'Only tested from macOS 27.3 on. On this Mac, programs you allow to record the screen may see what BitDM shows.',
    'n_apple.schluesselbundIphone':
        'The iPhone keychain did not answer. BitDM keeps the key to your identity there and cannot open without it.\n\nIt only opens while the iPhone is unlocked. Try again. If it keeps failing, restart the iPhone.',
    'n_apple.schluesselbundMac':
        'The keychain of this Mac is locked, or BitDM was not allowed in. BitDM keeps the key to your identity there and cannot open without it.\n\nAfter an update macOS asks once whether BitDM may use the entry "BitDM": enter the password you use to sign in to this Mac and choose "Always Allow". Then try again.',
    'n_apple.offenText':
        'BitDM is already open in another window on this Mac. Two at once would lose messages, so this one stops here.\n\nUse the other window. If you cannot find it, quit BitDM in Activity Monitor and try again.',
    'n_apple.torIphone':
        'Everything to the relay and the attachment store goes through a Tor proxy (SOCKS5 on 127.0.0.1:{port}). Not tested on the iPhone yet. If no proxy answers there, BitDM does not connect at all instead of going around Tor.',
    // Auf dem iPhone statt der Saetze, die von Orbot oder einem Rechner sprechen.
    'n_apple.torBeimStart':
        'BitDM then only connects through a Tor proxy on this iPhone. That has not been tested here yet. Without one there is no connection.',
    'n_apple.torKarte': 'Tor is on, but nothing answers on this iPhone',
    'n_apple.torKarteSub':
        'BitDM sends and receives nothing until a Tor proxy runs on port {port}. Tor has not been tested on the iPhone yet. You can turn it off in the settings.',
    'n_apple.ratTor':
        'Switch off “Connect via Tor” in the settings. Tor has not been tested on the iPhone yet.',
    // Unter dem Feld fuer das App-Passwort: Sicherheitsschluessel gibt es dort nicht.
    'n_apple.pwHinweisHand': 'Your BitDM app password, not the passcode of your iPhone.',
    'n_apple.kameraMac':
        'BitDM may not use the camera. Allow it in System Settings under Privacy & Security, Camera. Or have the ID sent to you.',
    'n_apple.fingerFehlt':
        'No finger is set up on this Mac. Add one in System Settings under Touch ID & Password, then try again.',
    'n_apple.fingerGesperrt':
        'Touch ID is locked after too many attempts. Lock the Mac and sign in with your password once, then it works again.',
    'n_apple.glasSub': 'Apple’s own glass and type. Follows light and dark on your Mac.',
    'n_apple.folgtMac': 'Follows your Mac',
    'n_apple.glasSubHand': 'Apple’s own glass and type. Follows light and dark on your iPhone.',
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
        'The fingerprints on this Mac were changed. So that nobody can add their own finger and get in, BitDM no longer accepts the old access.',
    'n_apple.bioAnderer': 'Use another method or your 12 words, then set up Touch ID again.',
    'n_apple.bioWoerter':
        'Open BitDM with your 12 words, then set up Touch ID again. Your messages are still here.',
    'n_apple.bioFertig': 'Touch ID works again.',
    'n_apple.bioNeuNach': 'BitDM is open. Touch ID only works again once you set it up anew.',
    'n_apple.bioNeu': 'Set up Touch ID again',
    'n_apple.bioNur':
        'If a new finger is added to this Mac, this access stops working. Set up an app password as well. Otherwise only your 12 words help.',
    // Face ID und Touch ID auf dem iPhone. {bio} ist einer der beiden Namen (home.dart, t).
    'n_apple.bioHand': '{bio}',
    'n_apple.bioHandSub': 'Unlock BitDM with {bio}',
    'n_apple.bioHandAuf': 'Unlock with {bio}',
    'n_apple.bioHandGrund': 'Unlock BitDM',
    'n_apple.bioHandUngueltig':
        '{bio} was changed on this iPhone. So that nobody can add their own face or finger and get in, BitDM no longer accepts the old access.',
    'n_apple.bioHandAnderer': 'Use another method or your 12 words, then set up {bio} again.',
    'n_apple.bioHandWoerter':
        'Open BitDM with your 12 words, then set up {bio} again. Your messages are still here.',
    'n_apple.bioHandFertig': '{bio} works again.',
    'n_apple.bioHandNeuNach': 'BitDM is open. {bio} only works again once you set it up anew.',
    'n_apple.bioHandNeu': 'Set up {bio} again',
    'n_apple.bioHandNur':
        'If {bio} is changed on this iPhone, this access stops working. Set up an app password as well. Otherwise only your 12 words help.',
    'n_apple.bioHandFehlt':
        '{bio} is not set up on this iPhone. Set it up in Settings, then try again.',
    'n_apple.bioHandGesperrt':
        '{bio} is locked after too many attempts. Lock the iPhone and enter its passcode once, then it works again.',
    'n_apple.bioHandAus':
        'BitDM may not use {bio}. Allow it in Settings under Apps, BitDM. The iPhone also needs a passcode.',
    'n_apple.gesperrtKurz': 'BitDM is locked. New messages arrive once you unlock it.',
    'n_apple.panikOhnePwHand':
        'You unlock with {bio} only? The lock screen still shows the "App password" button. Type the panic word there.',
    'n_apple.panikOhnePw':
        'You unlock with Touch ID only? The lock screen still shows the "App password" button. Type the panic word there.',
    'n_apple.einsetzenNein':
        'iOS did not give BitDM the clipboard. Try again and allow pasting, or hold the field and choose "Paste".',
    'n_apple.einsetzenNeinLink':
        'iOS did not give BitDM the clipboard. Try again and allow pasting.',
    'n_apple.stickHand':
        'Security keys do not work on the iPhone yet: Apple only gives apps access to them with a paid developer account.',
    'n_apple.meldungenHand': 'Notifications',
    'n_apple.meldungenHandSub':
        'There are none on the iPhone. iOS stops BitDM a few seconds after you leave it, and waking it up would take Apple’s push service, which needs a paid developer account. That is why there are no quiet hours here either.',
    'n_apple.naheHand': 'Without internet, over Bluetooth',
    'n_apple.naheHandSub':
        'Does not work on the iPhone, and neither does passing on messages for others. iOS does not let an app send the signal by which BitDM devices find each other. Between Android phones it works.',
  },
  'de': <String, String>{
    'n_apple.empfangIphone':
        'Auf dem iPhone kommen Nachrichten nur an, solange BitDM offen auf dem Bildschirm ist. Verlässt du die App, hält iOS sie nach ein paar Sekunden an. Dann gibt es auch keine Benachrichtigung. Was gewartet hat, kommt, sobald du BitDM wieder öffnest.',
    'n_apple.empfangMac':
        'Solange BitDM läuft, auch bei geschlossenem Fenster. Hast du BitDM beendet, kommen Nachrichten beim nächsten Öffnen an.',
    'n_apple.leiste': 'In der Menüleiste weiterlaufen',
    'n_apple.leisteSub':
        'Schließt du das Fenster, bleibt BitDM oben in der Menüleiste und empfängt weiter. Ganz beenden: Befehl-Q, oder dort „BitDM beenden“.',
    'n_apple.leisteSubFrist':
        'Schließt du das Fenster oder sperrst du den Mac, bleibt BitDM oben in der Menüleiste und empfängt noch {frist} weiter. Dann sperrt es sich, und Nachrichten kommen erst an, wenn du BitDM entsperrst. Das Zeichen zeigt dann ein Schloss. Soll immer etwas ankommen, stell „Wieder sperren nach“ auf „Nie“. Ganz beenden: Befehl-Q.',
    'n_apple.leisteSubSofort':
        'Schließt du das Fenster oder sperrst du den Mac, bleibt BitDM oben in der Menüleiste, sperrt sich aber sofort und empfängt nichts mehr. Soll weiter etwas ankommen, stell „Wieder sperren nach“ auf 5 Minuten oder „Nie“. Ganz beenden: Befehl-Q.',
    'n_apple.pwLeiste':
        'Schließt du das Fenster oder sperrst du den Mac, sperrt sich BitDM nach {frist} und empfängt dann nichts mehr, bis du BitDM entsperrst. Das änderst du in den Einstellungen unter „Wieder sperren nach“.',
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
    'n_apple.screenshotIphone':
        'iOS gibt keiner App ein Mittel gegen Bildschirmfotos. In der App-Übersicht verdeckt BitDM seinen Inhalt.',
    'n_apple.screenshotMac':
        'Geprüft erst ab macOS 27.3. Auf diesem Mac sehen Programme, denen du die Bildschirmaufnahme erlaubst, vielleicht, was BitDM zeigt.',
    'n_apple.schluesselbundIphone':
        'Der Schlüsselbund des iPhones hat nicht geantwortet. BitDM legt den Schlüssel deiner Identität dort ab und kann ohne ihn nicht öffnen.\n\nEr geht nur auf, solange das iPhone entsperrt ist. Versuch es noch einmal. Klappt es dauerhaft nicht, starte das iPhone neu.',
    'n_apple.schluesselbundMac':
        'Der Schlüsselbund dieses Macs ist gesperrt, oder BitDM durfte nicht hinein. BitDM legt den Schlüssel deiner Identität dort ab und kann ohne ihn nicht öffnen.\n\nNach einer neuen Fassung fragt macOS einmal, ob BitDM den Eintrag „BitDM“ benutzen darf: Gib das Passwort ein, mit dem du dich an diesem Mac anmeldest, und wähle „Immer erlauben“. Dann versuch es erneut.',
    'n_apple.offenText':
        'BitDM ist an diesem Mac schon in einem anderen Fenster offen. Mit zweien gleichzeitig gingen Nachrichten verloren, deshalb hält dieses hier an.\n\nNimm das andere Fenster. Findest du keines, beende BitDM in der Aktivitätsanzeige und versuch es noch einmal.',
    'n_apple.torIphone':
        'Alles zum Relay und ins Zwischenlager geht über einen Tor-Proxy (SOCKS5 auf 127.0.0.1:{port}). Auf dem iPhone ist das noch nicht geprüft. Antwortet dort keiner, verbindet sich BitDM gar nicht, statt an Tor vorbeizugehen.',
    'n_apple.torBeimStart':
        'BitDM verbindet sich dann nur über einen Tor-Proxy auf diesem iPhone. Geprüft ist das hier noch nicht. Ohne ihn gibt es keine Verbindung.',
    'n_apple.torKarte': 'Tor ist an, aber auf diesem iPhone antwortet nichts',
    'n_apple.torKarteSub':
        'BitDM sendet und empfängt nichts, bis auf Port {port} ein Tor-Proxy läuft. Auf dem iPhone ist Tor noch nicht geprüft. Ausschalten kannst du es in den Einstellungen.',
    'n_apple.ratTor':
        'Schalte „Über Tor verbinden“ in den Einstellungen aus. Auf dem iPhone ist Tor noch nicht geprüft.',
    'n_apple.pwHinweisHand': 'Dein BitDM-Passwort, nicht der Code deines iPhones.',
    'n_apple.kameraMac':
        'BitDM darf die Kamera nicht benutzen. Erlaube es in den Systemeinstellungen unter Datenschutz & Sicherheit, Kamera. Oder lass dir die ID schicken.',
    'n_apple.fingerFehlt':
        'Auf diesem Mac ist kein Finger eingerichtet. Füge einen in den Systemeinstellungen unter Touch ID & Passwort hinzu und versuch es dann noch einmal.',
    'n_apple.fingerGesperrt':
        'Touch ID ist nach zu vielen Versuchen gesperrt. Sperre den Mac und melde dich einmal mit deinem Passwort an, dann geht es wieder.',
    'n_apple.glasSub': 'Apples eigenes Glas und seine Schrift. Folgt Hell und Dunkel deines Macs.',
    'n_apple.folgtMac': 'Folgt deinem Mac',
    'n_apple.glasSubHand': 'Apples eigenes Glas und seine Schrift. Folgt Hell und Dunkel deines iPhones.',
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
        'Die Fingerabdrücke auf diesem Mac wurden geändert. Damit niemand seinen eigenen Finger hinterlegen und hineinkommen kann, nimmt BitDM den alten Zugang nicht mehr an.',
    'n_apple.bioAnderer': 'Nimm eine andere Methode oder deine 12 Wörter und richte Touch ID dann neu ein.',
    'n_apple.bioWoerter':
        'Öffne BitDM mit deinen 12 Wörtern und richte Touch ID dann neu ein. Deine Nachrichten sind noch da.',
    'n_apple.bioFertig': 'Touch ID öffnet BitDM wieder.',
    'n_apple.bioNeuNach': 'BitDM ist offen. Touch ID geht erst wieder, wenn du es neu einrichtest.',
    'n_apple.bioNeu': 'Touch ID neu einrichten',
    'n_apple.bioNur':
        'Kommt auf diesem Mac ein neuer Finger dazu, gilt dieser Zugang nicht mehr. Richte zusätzlich ein App-Passwort ein. Sonst helfen nur deine 12 Wörter.',
    'n_apple.bioHand': '{bio}',
    'n_apple.bioHandSub': 'BitDM mit {bio} entsperren',
    'n_apple.bioHandAuf': 'Mit {bio} entsperren',
    'n_apple.bioHandGrund': 'BitDM entsperren',
    'n_apple.bioHandUngueltig':
        '{bio} wurde auf diesem iPhone geändert. Damit niemand sein eigenes Gesicht oder seinen Finger hinterlegen und hineinkommen kann, nimmt BitDM den alten Zugang nicht mehr an.',
    'n_apple.bioHandAnderer': 'Nimm eine andere Methode oder deine 12 Wörter und richte {bio} dann neu ein.',
    'n_apple.bioHandWoerter':
        'Öffne BitDM mit deinen 12 Wörtern und richte {bio} dann neu ein. Deine Nachrichten sind noch da.',
    'n_apple.bioHandFertig': '{bio} öffnet BitDM wieder.',
    'n_apple.bioHandNeuNach': 'BitDM ist offen. {bio} geht erst wieder, wenn du es neu einrichtest.',
    'n_apple.bioHandNeu': '{bio} neu einrichten',
    'n_apple.bioHandNur':
        'Wird {bio} auf diesem iPhone geändert, gilt dieser Zugang nicht mehr. Richte zusätzlich ein App-Passwort ein. Sonst helfen nur deine 12 Wörter.',
    'n_apple.bioHandFehlt':
        '{bio} ist auf diesem iPhone nicht eingerichtet. Richte es in den Einstellungen ein und versuch es dann noch einmal.',
    'n_apple.bioHandGesperrt':
        '{bio} ist nach zu vielen Versuchen gesperrt. Sperre das iPhone und gib einmal den Code ein, dann geht es wieder.',
    'n_apple.bioHandAus':
        'BitDM darf {bio} nicht benutzen. Erlaube es in den Einstellungen unter Apps, BitDM. Das iPhone braucht dafür auch einen Code.',
    'n_apple.gesperrtKurz': 'BitDM ist verschlossen. Neue Nachrichten kommen an, sobald du entsperrst.',
    'n_apple.panikOhnePwHand':
        'Du entsperrst nur mit {bio}? Der Sperrbildschirm zeigt trotzdem den Knopf „App-Passwort“. Dort tippst du das Panik-Wort ein.',
    'n_apple.panikOhnePw':
        'Du entsperrst nur mit Touch ID? Der Sperrbildschirm zeigt trotzdem den Knopf „App-Passwort“. Dort tippst du das Panik-Wort ein.',
    'n_apple.einsetzenNein':
        'iOS hat BitDM die Zwischenablage nicht gegeben. Versuch es noch einmal und erlaube das Einsetzen, oder halte das Feld gedrückt und wähle „Einsetzen“.',
    'n_apple.einsetzenNeinLink':
        'iOS hat BitDM die Zwischenablage nicht gegeben. Versuch es noch einmal und erlaube das Einsetzen.',
    'n_apple.stickHand':
        'Sicherheitsschlüssel gehen auf dem iPhone noch nicht: Apple lässt Apps nur mit einem bezahlten Entwicklerkonto daran.',
    'n_apple.meldungenHand': 'Benachrichtigungen',
    'n_apple.meldungenHandSub':
        'Auf dem iPhone gibt es keine. iOS hält BitDM ein paar Sekunden nach dem Verlassen an. Zum Wecken bräuchte es Apples Push-Dienst, und den gibt es nur mit einem bezahlten Entwicklerkonto. Deshalb fehlen hier auch die Ruhezeiten.',
    'n_apple.naheHand': 'Ohne Internet, über Bluetooth',
    'n_apple.naheHandSub':
        'Geht auf dem iPhone nicht, auch nicht das Weiterreichen für andere. iOS lässt keine App das Signal senden, an dem sich BitDM-Geräte finden. Zwischen Android-Handys geht es.',
  },
};
