// Texte fuer das, was der Server der App sagt (Nacht vom 22.12.2026).
//
// Jeder neue Schluessel beginnt mit "relay." und steht in 'en' UND 'de'.
//
// "SERVER" UND NICHT "RELAY": wer das liest, hat gerade ein Problem und will
// kein Fachwort lernen. KEIN "Telefon"/"phone" — "Geraet" stimmt ueberall.
const Map<String, Map<String, String>> texteRelay = {
  'en': <String, String>{
    // Kurz, fuer die Zeile neben dem Punkt in der Kopfzeile.
    'relay.kurzGebremst': 'too many requests',
    'relay.kurzNeueKonten': 'too many new IDs',
    'relay.kurzGesperrt': 'ID blocked',
    'relay.kurzRelayVoll': 'server full',
    'relay.kurzUeberlastet': 'server busy',

    // Die Karte darunter: was los ist und was zu tun ist.
    'relay.gebremst':
        'Too many requests are coming from your connection right now. BitDM reconnects by itself in a moment.',
    'relay.neueKonten':
        'Too many new IDs were created from this connection. BitDM keeps trying by itself. On another network, such as mobile data, it often works right away.',
    'relay.gesperrt':
        'The server has blocked your ID. You cannot send or receive messages through it. Your chats on this device stay. If you think this is a mistake, write to kontakt@bitdm.net.',
    'relay.geraeteVoll':
        'Your ID already has 5 devices. Sign one out on one of them: Settings › My ID › Devices.',
    'relay.relayVoll':
        'The server is not taking any new IDs at the moment. Your device is fine. BitDM keeps trying by itself.',
    'relay.ueberlastet':
        'The server is busy or restarting. Your messages go out as soon as it is back.',
    'relay.naechster': 'Next try at {zeit}.',
    'relay.jetzt': 'Try now',

    // An einer eigenen Nachricht, die nach vierzehn Tagen niemand abgeholt
    // hat (Message.nichtAngekommen).
    'relay.nichtDa': 'Not delivered',
    'relay.nochmal': 'Send again',
    'relay.anhangFehlt':
        'BitDM no longer has this file. Pick it again and send it.',

    // Ein selbst betriebener Server ohne Zwischenlager.
    'relay.lagerFehlt':
        'This server does not take attachments. Text messages work.',
  },
  'de': <String, String>{
    'relay.kurzGebremst': 'zu viele Anfragen',
    'relay.kurzNeueKonten': 'zu viele neue IDs',
    'relay.kurzGesperrt': 'ID gesperrt',
    'relay.kurzRelayVoll': 'Server voll',
    'relay.kurzUeberlastet': 'Server ausgelastet',

    'relay.gebremst':
        'Von deinem Anschluss kommen gerade zu viele Anfragen. BitDM verbindet sich gleich von selbst wieder.',
    'relay.neueKonten':
        'Von diesem Anschluss kamen zu viele neue IDs. BitDM versucht es von selbst weiter. In einem anderen Netz, zum Beispiel über mobile Daten, geht es oft sofort.',
    'relay.gesperrt':
        'Der Server hat deine ID gesperrt. Du kannst darüber nichts senden und nichts empfangen. Deine Chats auf diesem Gerät bleiben. Wenn du das für einen Irrtum hältst, schreib an kontakt@bitdm.net.',
    'relay.geraeteVoll':
        'Deine ID hat schon 5 Geräte. Melde auf einem davon eines ab: Einstellungen › Meine ID › Geräte.',
    'relay.relayVoll':
        'Der Server nimmt gerade keine neuen IDs mehr auf. An deinem Gerät liegt es nicht. BitDM versucht es von selbst weiter.',
    'relay.ueberlastet':
        'Der Server ist gerade ausgelastet oder startet neu. Deine Nachrichten gehen hinaus, sobald er wieder da ist.',
    'relay.naechster': 'Nächster Versuch um {zeit} Uhr.',
    'relay.jetzt': 'Jetzt versuchen',

    'relay.nichtDa': 'Nicht angekommen',
    'relay.nochmal': 'Noch einmal senden',
    'relay.anhangFehlt':
        'Die Datei liegt nicht mehr in BitDM. Wähl sie noch einmal aus und schick sie neu.',

    'relay.lagerFehlt':
        'Dieser Server nimmt keine Anhänge an. Textnachrichten gehen.',
  },
};
