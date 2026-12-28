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
        'Nothing from this person arrives any more. BitDM does not tell them, but they '
            'may notice.',
    'blockieren.chatWeg': 'The whole chat is deleted on this device. This cannot be undone.',
    'blockieren.anfrageWeg':
        'The request is deleted. No refusal is sent.',
    'blockieren.gruppen': 'In groups you share, they still read what you write.',
    'blockieren.tun': 'BLOCK',
    'blockieren.erledigt': 'Blocked.',
    'blockieren.fehler': 'Blocking did not work. Please try again.',
    'blockieren.liste': 'Blocked',
    'blockieren.listeSub': 'Nothing from them arrives any more',
    'blockieren.leer': 'You have not blocked anyone.',
    'blockieren.aufheben': 'Unblock',
    'blockieren.aufgehoben':
        'Unblocked. This address can write to you again. The old chat does not come back.',
    // Kontakt hinzufuegen mit einer blockierten ID (eingetippt, eingefuegt
    // oder aus einem Einladungslink): erst fragen, dann aufheben.
    'blockieren.hinzufuegenTitel': 'You blocked this ID',
    'blockieren.hinzufuegenText':
        'The request lifts the block. This ID can then write to you again.',
    'blockieren.hinzufuegenName': 'When you blocked it, the contact was called "{name}".',
    'blockieren.hinzufuegenTun': 'UNBLOCK AND SEND',
    'blockieren.einladungBlockiert':
        'You blocked this ID. BitDM asks again before sending the request.',
  },
  'de': <String, String>{
    'blockieren.knopf': 'Blockieren',
    'blockieren.ablehnenUndBlockieren': 'Ablehnen und blockieren',
    'blockieren.titel': 'Kontakt blockieren?',
    'blockieren.anfrageTitel': 'Ablehnen und blockieren?',
    'blockieren.wirkung':
        'Von dieser Person kommt nichts mehr an. BitDM sagt es ihr nicht, aber sie '
            'kann es merken.',
    'blockieren.chatWeg':
        'Der ganze Chat wird auf diesem Gerät gelöscht. Das lässt sich nicht '
            'rückgängig machen.',
    'blockieren.anfrageWeg':
        'Die Anfrage wird gelöscht. Eine Absage geht nicht hinaus.',
    'blockieren.gruppen': 'In gemeinsamen Gruppen liest sie weiter mit, was du schreibst.',
    'blockieren.tun': 'BLOCKIEREN',
    'blockieren.erledigt': 'Blockiert.',
    'blockieren.fehler': 'Das Blockieren hat nicht geklappt. Versuch es noch einmal.',
    'blockieren.liste': 'Blockiert',
    'blockieren.listeSub': 'Von ihnen kommt nichts mehr an',
    'blockieren.leer': 'Du hast niemanden blockiert.',
    'blockieren.aufheben': 'Aufheben',
    'blockieren.aufgehoben':
        'Aufgehoben. Diese Adresse kann dir wieder schreiben. Der alte Chat kommt nicht zurück.',
    'blockieren.hinzufuegenTitel': 'Diese ID hast du blockiert',
    'blockieren.hinzufuegenText':
        'Die Anfrage hebt die Blockierung auf. Dann kann dir diese ID wieder schreiben.',
    'blockieren.hinzufuegenName': 'Beim Blockieren hieß der Kontakt „{name}“.',
    'blockieren.hinzufuegenTun': 'AUFHEBEN UND SENDEN',
    'blockieren.einladungBlockiert':
        'Diese ID hast du blockiert. Vor der Anfrage fragt BitDM noch einmal nach.',
  },
};
