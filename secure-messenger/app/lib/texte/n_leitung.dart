// Texte fuer das Paket "leitung" (Nachtreparatur vom 22.12.2026): steht die
// Verbindung, was ist sonst los, und was hilft.
//
// Jeder Schluessel beginnt mit "n_leitung." und steht in 'en' UND 'de'.
// "SERVER" UND NICHT "RELAY", wie in n_relay.dart.
const Map<String, Map<String, String>> texteNLeitung = {
  'en': <String, String>{
    // Am wartenden Kontakt.
    'n_leitung.idUnbekannt':
        'The server does not know this ID (yet). BitDM keeps trying. Check the ID.',

    // Ueber dem Eingabefeld.
    'n_leitung.keineVerbindung':
        'No connection. Messages go out as soon as it is back.',

    // "Nur in der Naehe" in der Liste.
    'n_leitung.nurNahe':
        '“Nearby only” is on. BitDM contacts no server.',
    'n_leitung.nurNaheAus': 'Switch off',

    // Das Blatt hinter dem Verbindungsstand.
    'n_leitung.blattTitel': 'Connection',
    'n_leitung.standDa': 'You are connected.',
    'n_leitung.standBaut': 'BitDM is connecting …',
    'n_leitung.standWeg':
        'No connection right now. BitDM keeps trying by itself.',
    'n_leitung.gehoert': 'Last heard from the server: {n} s ago',
    'n_leitung.neuVerbinden': 'Reconnect',

    // Der Verbindungstest.
    'n_leitung.pruefInternet': 'Internet',
    'n_leitung.keinNetz': 'This device is not connected to any network.',
    'n_leitung.ratNetz':
        'Turn on Wi-Fi or another connection. Is flight mode on?',
    'n_leitung.keinInternet':
        'There is a network, but the server cannot be found. Usually that means there is no internet.',
    'n_leitung.ratInternet':
        'Open any website. If that fails too, it is your Wi-Fi or provider: restart the router or use another network.',
    'n_leitung.keineAntwort': 'No answer within {sek} seconds.',
    'n_leitung.serverWeg': 'The BitDM server cannot be reached.',
    'n_leitung.ratServer':
        'BitDM keeps trying by itself. If other websites work, this network may be blocking BitDM (work, school, hotel): try another one.',
    'n_leitung.leitungTot':
        'The connection was dead. BitDM is setting it up again.',
    'n_leitung.ratGleich': 'Run the test again in a few seconds.',
    'n_leitung.nurHttps':
        'This server is only allowed over https. Without it, only servers in your own network work.',
    'n_leitung.idWeg':
        'The server does not know your ID right now. Others cannot add you like this.',
    'n_leitung.ratIdWeg':
        'Tap “Connected” above the chat list and then “Reconnect”. BitDM signs in again.',
    'n_leitung.lagerWeg': 'Photos and files do not work right now.',
    'n_leitung.lagerVoll': 'The storage for photos and files is full.',
    'n_leitung.ratLager': 'Text messages still work. Try again later.',
    'n_leitung.keineIdentitaet':
        'There is no identity on this device yet.',
    'n_leitung.funk': 'Contacts: {n}, in range: {m}',
    'n_leitung.funkTot': 'Switched on, but not running.',
    'n_leitung.ratFunk':
        'Turn on Bluetooth on this device and allow BitDM to use nearby devices. Then switch “Nearby” off and on again in the settings.',
    'n_leitung.torDa': 'Tor answers at {wo}.',
    'n_leitung.torWeg': 'Tor is on, but nothing answers at {wo}.',
    'n_leitung.torFremd':
        'Something answers at {wo}, but it is not a Tor proxy.',
    'n_leitung.ratTor':
        'Start Tor (on Android: the Orbot app), or switch off “Connect via Tor” in the settings.',
    'n_leitung.kopieren': 'Copy result',
  },
  'de': <String, String>{
    'n_leitung.idUnbekannt':
        'Der Server kennt diese ID (noch) nicht. BitDM versucht es weiter. Prüfe die ID.',

    'n_leitung.keineVerbindung':
        'Keine Verbindung. Nachrichten gehen hinaus, sobald sie wieder da ist.',

    'n_leitung.nurNahe':
        '„Nur in der Nähe“ ist an. BitDM spricht keinen Server an.',
    'n_leitung.nurNaheAus': 'Ausschalten',

    'n_leitung.blattTitel': 'Verbindung',
    'n_leitung.standDa': 'Du bist verbunden.',
    'n_leitung.standBaut': 'BitDM verbindet sich …',
    'n_leitung.standWeg':
        'Gerade keine Verbindung. BitDM versucht es von selbst weiter.',
    'n_leitung.gehoert': 'Zuletzt vom Server gehört: vor {n} s',
    'n_leitung.neuVerbinden': 'Neu verbinden',

    'n_leitung.pruefInternet': 'Internet',
    'n_leitung.keinNetz': 'Dieses Gerät ist mit keinem Netz verbunden.',
    'n_leitung.ratNetz':
        'Schalte WLAN oder eine andere Verbindung ein. Ist der Flugmodus an?',
    'n_leitung.keinInternet':
        'Ein Netz ist da, aber der Server lässt sich nicht finden. Meistens fehlt dann das Internet.',
    'n_leitung.ratInternet':
        'Öffne irgendeine Webseite. Geht das auch nicht, liegt es am WLAN oder am Anbieter: Starte den Router neu oder nimm ein anderes Netz.',
    'n_leitung.keineAntwort': 'Keine Antwort innerhalb von {sek} Sekunden.',
    'n_leitung.serverWeg': 'Der BitDM-Server ist nicht erreichbar.',
    'n_leitung.ratServer':
        'BitDM versucht es von selbst weiter. Gehen andere Webseiten, sperrt vielleicht dieses Netz BitDM (Arbeit, Schule, Hotel): Nimm ein anderes.',
    'n_leitung.leitungTot':
        'Die Verbindung war tot. BitDM baut sie gerade neu auf.',
    'n_leitung.ratGleich': 'Prüfe es in ein paar Sekunden noch einmal.',
    'n_leitung.nurHttps':
        'Dieser Server ist nur über https erlaubt. Ohne geht es nur im eigenen Netz.',
    'n_leitung.idWeg':
        'Der Server kennt deine ID gerade nicht. So kann dich niemand hinzufügen.',
    'n_leitung.ratIdWeg':
        'Tippe über der Chatliste auf „Verbunden“ und dann auf „Neu verbinden“. BitDM meldet sich dann neu an.',
    'n_leitung.lagerWeg': 'Fotos und Dateien gehen gerade nicht.',
    'n_leitung.lagerVoll': 'Der Speicher für Fotos und Dateien ist voll.',
    'n_leitung.ratLager':
        'Textnachrichten gehen weiter. Versuch es später noch einmal.',
    'n_leitung.keineIdentitaet':
        'Auf diesem Gerät gibt es noch keine Identität.',
    'n_leitung.funk': 'Kontakte: {n}, in Reichweite: {m}',
    'n_leitung.funkTot': 'Eingeschaltet, läuft aber nicht.',
    'n_leitung.ratFunk':
        'Schalte Bluetooth am Gerät ein und erlaube BitDM Geräte in der Nähe. Schalte „In der Nähe“ dann in den Einstellungen aus und wieder an.',
    'n_leitung.torDa': 'Tor antwortet auf {wo}.',
    'n_leitung.torWeg': 'Tor ist an, aber auf {wo} antwortet nichts.',
    'n_leitung.torFremd':
        'Auf {wo} antwortet etwas, aber kein Tor-Proxy.',
    'n_leitung.ratTor':
        'Starte Tor (auf Android die App Orbot) oder schalte „Über Tor verbinden“ in den Einstellungen aus.',
    'n_leitung.kopieren': 'Ergebnis kopieren',
  },
};
