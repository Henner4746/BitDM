// Texte fuer das Paket "blockieren" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "blockieren." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('blockieren.…') bzw. textFuer().
//
// EHRLICH BLEIBEN: Blockieren wirkt auf allen eigenen Geraeten (ab dieser
// Fassung, core/eigene_geraete.dart), geloescht wird nur hier. Der andere bekommt
// keine Nachricht darueber — er kann aber merken, dass seine Nachrichten nie
// als zugestellt erscheinen. Das steht so in der Rueckfrage.
const Map<String, Map<String, String>> texteBlockieren = {
  'en': <String, String>{
    'blockieren.knopf': 'Block',
    'blockieren.ablehnenUndBlockieren': 'Decline and block',
    'blockieren.titel': 'Block this contact?',
    'blockieren.anfrageTitel': 'Decline and block?',
    'blockieren.wirkung':
        'From now on, BitDM quietly drops everything from this address: messages, contact requests and receipts. You get no notification, and the sender gets no delivery receipt.',
    'blockieren.chatWeg':
        'The contact and the whole chat are deleted from this device. This cannot be undone. On your other devices the chat stays, but nothing new arrives there either.',
    'blockieren.anfrageWeg':
        'The request is deleted. No refusal is sent.',
    'blockieren.gruppen':
        'In groups you share, you no longer see their new messages. The others still do, and what you write in the group still reaches them.',
    'blockieren.ehrlich':
        'They are not told that you blocked them. They may notice that their messages never show as delivered. Blocking applies on all your devices that run this version or newer. You can undo it in Settings under "Privacy".',
    'blockieren.tun': 'BLOCK',
    'blockieren.erledigt': 'Blocked.',
    'blockieren.fehler': 'Blocking did not work. Please try again.',
    'blockieren.liste': 'Blocked',
    'blockieren.listeSub':
        'BitDM quietly drops messages and requests from these addresses, on all your devices.',
    'blockieren.leer': 'You have not blocked anyone.',
    'blockieren.aufheben': 'Unblock',
    'blockieren.aufgehoben':
        'Unblocked. This address can write to you again. The old chat does not come back.',
    // Kontakt hinzufuegen mit einer blockierten ID (eingetippt, eingefuegt
    // oder aus einem Einladungslink): erst fragen, dann aufheben.
    'blockieren.hinzufuegenTitel': 'You blocked this ID',
    'blockieren.hinzufuegenText':
        'If you send the request, you unblock this ID. It can then write to you again. The old chat does not come back.',
    'blockieren.hinzufuegenName': 'When you blocked it, the contact was called "{name}".',
    'blockieren.hinzufuegenTun': 'UNBLOCK AND SEND',
    'blockieren.einladungBlockiert':
        'You blocked this ID. Before a request goes out, BitDM asks whether you want to unblock it.',
  },
  'de': <String, String>{
    'blockieren.knopf': 'Blockieren',
    'blockieren.ablehnenUndBlockieren': 'Ablehnen und blockieren',
    'blockieren.titel': 'Kontakt blockieren?',
    'blockieren.anfrageTitel': 'Ablehnen und blockieren?',
    'blockieren.wirkung':
        'Ab jetzt verwirft BitDM alles von dieser Adresse still: Nachrichten, Kontaktanfragen und Bestätigungen. Du bekommst keine Benachrichtigung, und die Person bekommt keine Empfangsbestätigung.',
    'blockieren.chatWeg':
        'Der Kontakt und der ganze Chat werden von diesem Gerät gelöscht. Das lässt sich nicht rückgängig machen. Auf deinen anderen Geräten bleibt der Chat, aber auch dort kommt nichts Neues mehr an.',
    'blockieren.anfrageWeg':
        'Die Anfrage wird gelöscht. Eine Absage geht nicht hinaus.',
    'blockieren.gruppen':
        'In gemeinsamen Gruppen siehst du die neuen Nachrichten dieser Person nicht mehr. Die anderen sehen sie weiter, und was du in die Gruppe schreibst, bekommt sie weiter.',
    'blockieren.ehrlich':
        'Die Person erfährt nicht, dass du sie blockiert hast. Sie kann aber merken, dass ihre Nachrichten nie als zugestellt erscheinen. Das Blockieren gilt auf allen deinen Geräten, die diese Version oder eine neuere haben. Aufheben kannst du es in den Einstellungen unter „Privatsphäre“.',
    'blockieren.tun': 'BLOCKIEREN',
    'blockieren.erledigt': 'Blockiert.',
    'blockieren.fehler': 'Das Blockieren hat nicht geklappt. Versuch es noch einmal.',
    'blockieren.liste': 'Blockiert',
    'blockieren.listeSub':
        'Nachrichten und Anfragen von diesen Adressen verwirft BitDM still, auf allen deinen Geräten.',
    'blockieren.leer': 'Du hast niemanden blockiert.',
    'blockieren.aufheben': 'Aufheben',
    'blockieren.aufgehoben':
        'Aufgehoben. Diese Adresse kann dir wieder schreiben. Der alte Chat kommt nicht zurück.',
    'blockieren.hinzufuegenTitel': 'Diese ID hast du blockiert',
    'blockieren.hinzufuegenText':
        'Wenn du die Anfrage sendest, hebst du die Blockierung auf. Dann kann dir diese ID wieder schreiben. Der alte Chat kommt nicht zurück.',
    'blockieren.hinzufuegenName': 'Beim Blockieren hieß der Kontakt „{name}“.',
    'blockieren.hinzufuegenTun': 'AUFHEBEN UND SENDEN',
    'blockieren.einladungBlockiert':
        'Diese ID hast du blockiert. Bevor eine Anfrage hinausgeht, fragt BitDM, ob du die Blockierung aufheben willst.',
  },
};
