// Texte fuer den Notfall: Passwort aendern, Panik-Wort, Fernloeschung,
// Teile der zwoelf Woerter, alles loeschen (Dezember 2026).
//
// Jeder Schluessel beginnt mit "n_notfall." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('n_notfall.…') bzw. textFuer().
// Kein "Telefon"/"phone": diese Texte erscheinen auch am PC und im Browser.
const Map<String, Map<String, String>> texteNNotfall = {
  'en': <String, String>{
    // Passwort aendern, Methode entfernen.
    'n_notfall.aendern': 'Change',
    'n_notfall.bestaetigen': 'Confirm',
    'n_notfall.loescht': 'Deleting…',
    'n_notfall.pwFrage': 'Do you want to change the password or remove it?',
    'n_notfall.pwAendern': 'Change password',
    'n_notfall.pwNeuTitel': 'New app password',
    'n_notfall.pwGeaendert': 'Password changed',
    'n_notfall.pwIstPanik':
        'This is your panic word. It deletes everything. Choose a different password.',
    'n_notfall.letzteTitel': 'Remove the last lock?',
    'n_notfall.letzteText':
        'Without this lock, BitDM opens without asking. Anyone holding this device can then read everything.',
    'n_notfall.panikGehtMit': 'Your panic word is removed too. It only works together with a lock.',

    // Fernloeschung.
    'n_notfall.fernGrenze':
        'Important: this only works while BitDM on this device is unlocked and online. If BitDM is locked, it cannot read the request. Then the lock protects your messages.',
    'n_notfall.fernZuWenige':
        'You now have too few trusted contacts. Remote wipe will not work until you choose new ones.',
    'n_notfall.fernBleibtAus':
        'Saved. Remote wipe stays off until you turn on “Allow remote wipe”.',
    'n_notfall.fernStoppen': 'Stop the wipe',
    'n_notfall.fernWeiter': 'Let it run',
    // Der Balken, wenn die Tastatur offen ist: dann ist nur eine Zeile Platz.
    'n_notfall.fernKurz': 'Remote wipe in {m} min',
    'n_notfall.fernKurzSek': 'Remote wipe in {s} s',

    // "Alles loeschen".
    'n_notfall.restBlieb':
        'One file could not be deleted. Another program is probably using it. BitDM will try again the next time it starts.',
    // Linux: es fehlt nur noch der Schluesselbund.
    'n_notfall.bundZu':
        'Your messages and files are deleted. Only the BitDM entry in your keyring is still there, because the keyring is locked or not responding. BitDM removes it as soon as the keyring is open.',
    'n_notfall.walletGehtMit':
        'Your Bitcoin wallet is deleted too. It has its own 12 words. If you did not write them down, the money is lost.',

    // Die zwoelf Woerter in Teilen.
    'n_notfall.teilFrage': 'Send part {i} to {name}?',
    'n_notfall.teilFrageText':
        '{name} cannot do anything with a single part. Choose only people you trust and know in person.',
    'n_notfall.teilSchon':
        '{name} already has part {j}. Better give each part to a different person. Whoever has {k} parts has your identity.',
    'n_notfall.teilSenden': 'Send',
    'n_notfall.teilBei': 'Sent to {name}',
    // Ohne Verbindung.
    'n_notfall.teilWartet': 'Goes to {name} as soon as there is a connection',
    'n_notfall.teilWartetSatz': 'Saved. The part goes out as soon as there is a connection.',
    'n_notfall.teilKopiert': 'Copied',
    'n_notfall.teileStand': '{n} of {von} parts handed out. You need at least {k}.',
    'n_notfall.teileKontakte':
        'You have too few contacts in BitDM for this ({c}). You can copy or write down the other parts and pass them on another way.',
    'n_notfall.teileZuWenigTitel': 'Too few parts handed out',
    'n_notfall.teileZuWenigText':
        'You have handed out {n} of at least {k} parts. With so few, nobody can help you get your words back.\n\nBitDM does not remember the parts. Next time you get new ones, and they do not fit the old ones.',
    'n_notfall.teileWeiter': 'Continue',
    'n_notfall.teileSchliessen': 'Close anyway',
    'n_notfall.teileZaehler': '{n} / {k} parts',
    'n_notfall.teileFehlen': 'Recognized: part {liste}. Still needed: {m}.',
    'n_notfall.teilKaputt': 'One part is incomplete or has a typo. Please paste it again in full.',
    'n_notfall.teileFremd':
        'These parts do not belong together. Only parts that were created together fit.',
  },
  'de': <String, String>{
    'n_notfall.aendern': 'Ändern',
    'n_notfall.bestaetigen': 'Bestätigen',
    'n_notfall.loescht': 'Wird gelöscht…',
    'n_notfall.pwFrage': 'Möchtest du das Passwort ändern oder entfernen?',
    'n_notfall.pwAendern': 'Passwort ändern',
    'n_notfall.pwNeuTitel': 'Neues App-Passwort',
    'n_notfall.pwGeaendert': 'Passwort geändert',
    'n_notfall.pwIstPanik':
        'Das ist dein Panik-Wort. Es löscht alles. Nimm ein anderes Passwort.',
    'n_notfall.letzteTitel': 'Letzte Sperre entfernen?',
    'n_notfall.letzteText':
        'Ohne diese Sperre öffnet sich BitDM, ohne zu fragen. Wer dieses Gerät in der Hand hat, kann dann alles lesen.',
    'n_notfall.panikGehtMit': 'Auch dein Panik-Wort geht weg. Es wirkt nur zusammen mit einer Sperre.',

    'n_notfall.fernGrenze':
        'Wichtig: Das wirkt nur, solange BitDM auf diesem Gerät entsperrt und online ist. Ist BitDM gesperrt, kann es die Bitte nicht lesen. Dann schützt die Sperre deine Nachrichten.',
    'n_notfall.fernZuWenige':
        'Du hast jetzt zu wenige Vertrauenskontakte. Die Fernlöschung wirkt erst wieder, wenn du neue auswählst.',
    'n_notfall.fernBleibtAus':
        'Gespeichert. Die Fernlöschung bleibt aus, bis du „Fernlöschung erlauben“ einschaltest.',
    'n_notfall.fernStoppen': 'Löschung stoppen',
    'n_notfall.fernWeiter': 'Weiterlaufen lassen',
    'n_notfall.fernKurz': 'Fernlöschung in {m} Min.',
    'n_notfall.fernKurzSek': 'Fernlöschung in {s} s',

    'n_notfall.restBlieb':
        'Eine Datei ließ sich nicht löschen. Wahrscheinlich benutzt sie gerade ein anderes Programm. BitDM versucht es beim nächsten Start noch einmal.',
    'n_notfall.bundZu':
        'Deine Nachrichten und Dateien sind gelöscht. Nur der Eintrag von BitDM im Schlüsselbund steht noch, weil der Schlüsselbund gesperrt ist oder nicht antwortet. BitDM entfernt ihn, sobald er offen ist.',
    'n_notfall.walletGehtMit':
        'Auch deine Bitcoin-Wallet wird gelöscht. Sie hat eigene 12 Wörter. Hast du sie nicht aufgeschrieben, ist das Geld verloren.',

    'n_notfall.teilFrage': 'Teil {i} an {name} senden?',
    'n_notfall.teilFrageText':
        '{name} kann mit einem einzelnen Teil nichts anfangen. Nimm nur Menschen, denen du vertraust und die du persönlich kennst.',
    'n_notfall.teilSchon':
        '{name} hat schon Teil {j}. Gib jeden Teil lieber einer anderen Person. Wer {k} Teile hat, hat deine Identität.',
    'n_notfall.teilSenden': 'Senden',
    'n_notfall.teilBei': 'Gesendet an {name}',
    'n_notfall.teilWartet': 'Geht an {name}, sobald eine Verbindung da ist',
    'n_notfall.teilWartetSatz':
        'Gespeichert. Der Teil geht hinaus, sobald eine Verbindung da ist.',
    'n_notfall.teilKopiert': 'Kopiert',
    'n_notfall.teileStand': '{n} von {von} Teilen verteilt. Mindestens {k} müssen es sein.',
    'n_notfall.teileKontakte':
        'Du hast in BitDM zu wenige Kontakte dafür ({c}). Die übrigen Teile kannst du kopieren oder aufschreiben und anders weitergeben.',
    'n_notfall.teileZuWenigTitel': 'Zu wenige Teile verteilt',
    'n_notfall.teileZuWenigText':
        'Du hast {n} von mindestens {k} Teilen verteilt. So kann dir niemand helfen, deine Wörter zurückzuholen.\n\nBitDM merkt sich die Teile nicht. Beim nächsten Mal bekommst du neue, und die passen nicht zu den alten.',
    'n_notfall.teileWeiter': 'Weiter verteilen',
    'n_notfall.teileSchliessen': 'Trotzdem schließen',
    'n_notfall.teileZaehler': '{n} / {k} Teile',
    'n_notfall.teileFehlen': 'Erkannt: Teil {liste}. Noch nötig: {m}.',
    'n_notfall.teilKaputt':
        'Ein Teil ist unvollständig oder hat einen Tippfehler. Füge ihn bitte noch einmal ganz ein.',
    'n_notfall.teileFremd':
        'Diese Teile gehören nicht zusammen. Es passen nur Teile, die zusammen erzeugt wurden.',
  },
};
