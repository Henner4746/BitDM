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
        'Deletes everything on this device. Only works while BitDM is unlocked and '
            'online here.',
    'n_notfall.fernZuWenige':
        'Too few trusted contacts: remote wipe does not work right now. Choose new '
            'ones.',
    'n_notfall.fernBleibtAus':
        'Saved. Remote wipe stays off until you turn on “Allow remote wipe”.',
    'n_notfall.fernStoppen': 'Stop the wipe',
    'n_notfall.fernWeiter': 'Let it run',
    // Der Balken, wenn die Tastatur offen ist: dann ist nur eine Zeile Platz.
    'n_notfall.fernKurz': 'Remote wipe in {m} min',
    'n_notfall.fernKurzSek': 'Remote wipe in {s} s',

    // "Alles loeschen".
    'n_notfall.restBlieb': 'One file could not be deleted. BitDM tries again at the next start.',
    // Linux: es fehlt nur noch der Schluesselbund.
    'n_notfall.bundZu':
        'Your messages and files are deleted. The entry in the keychain follows once '
            'that is open again.',
    'n_notfall.walletGehtMit':
        'Your Bitcoin wallet is deleted too. Without its own 12 words the money is '
            'lost.',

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
        'You have too few contacts for this ({c}). You can write the remaining parts '
            'down.',
    'n_notfall.teileZuWenigTitel': 'Too few parts handed out',
    'n_notfall.teileZuWenigText':
        'You handed out {n} of at least {k} parts. Nobody can help you like this. Next '
            'time you get new ones that do not match.',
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
        'Löscht alles auf diesem Gerät. Wirkt nur, solange BitDM hier entsperrt und '
            'online ist.',
    'n_notfall.fernZuWenige':
        'Zu wenige Vertrauenskontakte: Die Fernlöschung wirkt gerade nicht. Wähl neue '
            'aus.',
    'n_notfall.fernBleibtAus':
        'Gespeichert. Die Fernlöschung bleibt aus, bis du „Fernlöschung erlauben“ einschaltest.',
    'n_notfall.fernStoppen': 'Löschung stoppen',
    'n_notfall.fernWeiter': 'Weiterlaufen lassen',
    'n_notfall.fernKurz': 'Fernlöschung in {m} Min.',
    'n_notfall.fernKurzSek': 'Fernlöschung in {s} s',

    'n_notfall.restBlieb':
        'Eine Datei ließ sich nicht löschen. BitDM versucht es beim nächsten Start '
            'noch einmal.',
    'n_notfall.bundZu':
        'Deine Nachrichten und Dateien sind gelöscht. Der Eintrag im Schlüsselbund '
            'folgt, sobald der wieder offen ist.',
    'n_notfall.walletGehtMit':
        'Auch deine Bitcoin-Wallet wird gelöscht. Ohne ihre eigenen 12 Wörter ist das '
            'Geld verloren.',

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
        'Dafür hast du zu wenige Kontakte ({c}). Die übrigen Teile kannst du '
            'aufschreiben.',
    'n_notfall.teileZuWenigTitel': 'Zu wenige Teile verteilt',
    'n_notfall.teileZuWenigText':
        'Du hast {n} von mindestens {k} Teilen verteilt. So kann dir niemand helfen. '
            'Beim nächsten Mal bekommst du neue, die nicht dazu passen.',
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
