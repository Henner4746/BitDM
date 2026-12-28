// Texte zur eingebauten Wallet: schon bezahlt, Senden, Server, Woerter
// (Dezember 2026).
//
// Jeder Schluessel beginnt mit "n_wallet." und steht in 'en' UND 'de'.
const Map<String, Map<String, String>> texteNWallet = {
  'en': <String, String>{
    // Eine Anfrage, die schon bezahlt ist.
    'n_wallet.bezahltAm': 'Paid on {t}',
    'n_wallet.vielleichtBezahlt':
        'Maybe already paid on {t}. The server did not confirm it.',
    'n_wallet.nochmalTitel': 'Already paid',
    'n_wallet.nochmalText':
        'You already paid this request on {t}: {b}. If you pay again, the money goes out a second time. You cannot get it back.',
    'n_wallet.nochmalUnklarTitel': 'Maybe already paid',
    'n_wallet.nochmalUnklar':
        'On {t} you sent {b} for this, without confirmation. Sending the same payment '
            'again is safe. A new one may cost you twice.',
    'n_wallet.nochmalNein': 'Do not pay again',
    'n_wallet.nochmalJa': 'Pay again anyway',
    'n_wallet.selbeNochmal': 'Send the same one again',

    // Senden.
    'n_wallet.sendet': 'Sending …',
    'n_wallet.sendetText': 'Waiting for the server to answer.',
    'n_wallet.gesendet': 'Sent',
    'n_wallet.gesendetText':
        'Accepted. It counts once the network confirms it, often after 10 minutes or '
            'more.',
    'n_wallet.unklar': 'Unclear whether it was sent',
    'n_wallet.unklarText':
        'The payment may have gone out, so do not pay again. Sending the same one '
            'again is safe.',
    'n_wallet.nichtsGesendet': 'Nothing was sent.',
    'n_wallet.abgelehnt': 'The server did not accept the payment. Nothing was sent.',
    'n_wallet.selbeAbgelehnt': 'The server does not accept it right now.',
    'n_wallet.laeuftSchon': 'Another payment is going out right now. Wait a moment.',
    'n_wallet.nichtVermerkt':
        'BitDM could not note the payment on this device. That is why nothing was sent.',
    'n_wallet.grund_gebuehr': 'The fee is too low. Choose a faster one.',
    'n_wallet.grund_schonAusgegeben':
        'This money is already spent or on its way. BitDM is asking for your balance again.',
    'n_wallet.grund_staub': 'The amount is too small to send.',
    'n_wallet.grund_kette':
        'Too many of your payments are still unconfirmed. Wait until one is confirmed.',
    'n_wallet.grund_sonst': 'Reason given: {g}',

    // Unklare Zahlungen auf der Wallet-Seite.
    'n_wallet.unklarZeile': 'Unclear whether it was sent: {b} on {t}',
    'n_wallet.ansehen': 'Look at it',
    'n_wallet.vergessen': 'Remove entry',
    'n_wallet.vergessenFrage':
        'Remove this entry? BitDM then no longer warns you if you pay again. This does '
            'not stop the payment itself.',

    // Der Server.
    'n_wallet.zuViele':
        'The server is not accepting anything right now. Wait a few minutes or choose '
            'another server.',
    'n_wallet.unerreichbar': 'No connection to {s}. Check your internet connection.',
    'n_wallet.keineAntwort': 'The server does not answer. Try again later.',
    'n_wallet.stoerung': 'The server has a problem right now (error {c}). Try again later.',
    'n_wallet.unverstaendlich':
        'The server’s answer makes no sense. Check whether the address belongs to an Esplora server.',
    'n_wallet.server': 'Server: {s}',
    'n_wallet.serverAendern': 'Change server',
    'n_wallet.serverHinweis':
        'The new server then also sees your wallet addresses and your IP address.',
    'n_wallet.serverNehmen': 'Use this server',
    'n_wallet.versuchen': 'Try again',
    'n_wallet.nichtGespeichert':
        'The wallet could not be saved, so there is none yet. Check the free space.',
    'n_wallet.serverNichtGespeichert':
        'That could not be saved. Check that your device still has free space, then try again.',

    // Die Woerter beim Einspielen.
    'n_wallet.woerter_leer': 'Enter the 12 words of the wallet.',
    'n_wallet.woerter_unbekanntesWort':
        'Word {n} is not in the word list: “{w}”. Check how it is spelled.',
    'n_wallet.woerter_anzahl':
        'Number of words: {n}. A wallet has 12, 15, 18, 21 or 24.',
    'n_wallet.woerter_pruefsumme':
        'The words exist, but they do not belong together. Check the order, and whether one word is wrong.',

    'n_wallet.eineBestaetigung': '1 confirmation, {b} to this address',
  },
  'de': <String, String>{
    'n_wallet.bezahltAm': 'Bezahlt am {t}',
    'n_wallet.vielleichtBezahlt':
        'Vielleicht schon bezahlt am {t}. Der Server hat es nicht bestätigt.',
    'n_wallet.nochmalTitel': 'Schon bezahlt',
    'n_wallet.nochmalText':
        'Du hast diese Anfrage schon am {t} bezahlt: {b}. Zahlst du noch einmal, geht das Geld ein zweites Mal hinaus. Zurückholen kannst du es nicht.',
    'n_wallet.nochmalUnklarTitel': 'Vielleicht schon bezahlt',
    'n_wallet.nochmalUnklar':
        'Am {t} hast du dafür {b} gesendet, ohne Bestätigung. Dieselbe Zahlung noch '
            'einmal zu senden ist sicher. Eine neue kostet vielleicht doppelt.',
    'n_wallet.nochmalNein': 'Nicht noch einmal',
    'n_wallet.nochmalJa': 'Trotzdem noch einmal bezahlen',
    'n_wallet.selbeNochmal': 'Dieselbe noch einmal senden',

    'n_wallet.sendet': 'Wird gesendet …',
    'n_wallet.sendetText': 'BitDM wartet auf die Antwort des Servers.',
    'n_wallet.gesendet': 'Gesendet',
    'n_wallet.gesendetText':
        'Angenommen. Sie gilt, sobald das Netz sie bestätigt, oft nach 10 Minuten oder '
            'mehr.',
    'n_wallet.unklar': 'Unklar, ob gesendet',
    'n_wallet.unklarText':
        'Vielleicht ist die Zahlung hinausgegangen, also bezahl nicht neu. Dieselbe '
            'noch einmal zu senden ist sicher.',
    'n_wallet.nichtsGesendet': 'Es wurde nichts gesendet.',
    'n_wallet.abgelehnt':
        'Der Server hat die Zahlung nicht angenommen. Es wurde nichts gesendet.',
    'n_wallet.selbeAbgelehnt': 'Der Server nimmt sie gerade nicht an.',
    'n_wallet.laeuftSchon': 'Es geht gerade eine andere Zahlung hinaus. Warte einen Moment.',
    'n_wallet.nichtVermerkt':
        'BitDM konnte die Zahlung auf diesem Gerät nicht vermerken. Deshalb wurde nichts gesendet.',
    'n_wallet.grund_gebuehr': 'Die Gebühr ist zu niedrig. Wähle eine schnellere.',
    'n_wallet.grund_schonAusgegeben':
        'Dieses Geld ist schon ausgegeben oder unterwegs. BitDM fragt dein Guthaben neu ab.',
    'n_wallet.grund_staub': 'Der Betrag ist zu klein zum Senden.',
    'n_wallet.grund_kette':
        'Zu viele deiner Zahlungen sind noch unbestätigt. Warte, bis eine bestätigt ist.',
    'n_wallet.grund_sonst': 'Grund laut Server: {g}',

    'n_wallet.unklarZeile': 'Unklar, ob gesendet: {b} am {t}',
    'n_wallet.ansehen': 'Ansehen',
    'n_wallet.vergessen': 'Eintrag entfernen',
    'n_wallet.vergessenFrage':
        'Diesen Eintrag entfernen? BitDM warnt dich dann nicht mehr, wenn du noch '
            'einmal bezahlst. Die Zahlung selbst stoppt das nicht.',

    'n_wallet.zuViele':
        'Der Server nimmt gerade nichts an. Warte ein paar Minuten oder wähl einen '
            'anderen Server.',
    'n_wallet.unerreichbar': 'Keine Verbindung zu {s}. Prüfe deine Internetverbindung.',
    'n_wallet.keineAntwort': 'Der Server antwortet nicht. Versuch es später noch einmal.',
    'n_wallet.stoerung':
        'Der Server hat gerade eine Störung (Fehler {c}). Versuch es später noch einmal.',
    'n_wallet.unverstaendlich':
        'Die Antwort des Servers ergibt keinen Sinn. Prüfe, ob die Adresse zu einem Esplora-Server gehört.',
    'n_wallet.server': 'Server: {s}',
    'n_wallet.serverAendern': 'Server ändern',
    'n_wallet.serverHinweis':
        'Auch der neue Server sieht dann deine Wallet-Adressen und deine IP-Adresse.',
    'n_wallet.serverNehmen': 'Diesen Server nehmen',
    'n_wallet.versuchen': 'Noch einmal versuchen',
    'n_wallet.nichtGespeichert':
        'Die Wallet ließ sich nicht speichern, es gibt also noch keine. Prüf den '
            'freien Platz.',
    'n_wallet.serverNichtGespeichert':
        'Das ließ sich nicht speichern. Prüf, ob auf dem Gerät noch Platz ist, und versuch es noch einmal.',

    'n_wallet.woerter_leer': 'Gib die 12 Wörter der Wallet ein.',
    'n_wallet.woerter_unbekanntesWort':
        'Wort {n} steht nicht in der Wortliste: „{w}“. Prüfe, wie es geschrieben wird.',
    'n_wallet.woerter_anzahl':
        'Anzahl der Wörter: {n}. Eine Wallet hat 12, 15, 18, 21 oder 24.',
    'n_wallet.woerter_pruefsumme':
        'Die Wörter gibt es, aber sie passen nicht zusammen. Prüfe die Reihenfolge und ob ein Wort falsch ist.',

    'n_wallet.eineBestaetigung': '1 Bestätigung, {b} an diese Adresse',
  },
};
