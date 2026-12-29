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
    'relay.gebremst': 'Too many requests right now. BitDM reconnects by itself shortly.',
    'relay.neueKonten':
        'Too many new IDs came from here. On another network it often works at once.',
    'relay.gesperrt':
        'The server has blocked your ID. Nothing goes out or comes in any more. A '
            'mistake? kontakt@bitdm.net',
    'relay.geraeteVoll':
        'Your ID already has 5 devices. Sign one out on one of them: Settings › Identity & devices.',
    'relay.relayVoll':
        'The server is not taking new IDs right now. BitDM keeps trying by itself.',
    'relay.ueberlastet':
        'The server is overloaded. Your messages go out as soon as it works again.',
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

    'relay.gebremst': 'Gerade zu viele Anfragen. BitDM verbindet sich gleich von selbst wieder.',
    'relay.neueKonten':
        'Von hier kamen zu viele neue IDs. In einem anderen Netz geht es oft sofort.',
    'relay.gesperrt':
        'Der Server hat deine ID gesperrt. Nichts geht mehr hinaus oder herein. Ein '
            'Irrtum? kontakt@bitdm.net',
    'relay.geraeteVoll':
        'Deine ID hat schon 5 Geräte. Melde auf einem davon eines ab: Einstellungen › Identität & Geräte.',
    'relay.relayVoll':
        'Der Server nimmt gerade keine neuen IDs auf. BitDM versucht es von selbst '
            'weiter.',
    'relay.ueberlastet':
        'Der Server ist ausgelastet. Deine Nachrichten gehen hinaus, sobald es wieder '
            'geht.',
    'relay.naechster': 'Nächster Versuch um {zeit} Uhr.',
    'relay.jetzt': 'Jetzt versuchen',

    'relay.nichtDa': 'Nicht angekommen',
    'relay.nochmal': 'Erneut senden',
    'relay.anhangFehlt':
        'Die Datei liegt nicht mehr in BitDM. Wähl sie noch einmal aus und schick sie neu.',

    'relay.lagerFehlt':
        'Dieser Server nimmt keine Anhänge an. Textnachrichten gehen.',
  },
};
