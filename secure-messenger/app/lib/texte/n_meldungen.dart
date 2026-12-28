// Texte fuer das Paket "meldungen" (Dezember 2026): Empfang bei geschlossener
// App, Meldungen und die Erlaubnis dafuer.
//
// Jeder neue Schluessel beginnt mit "n_meldungen." und steht in 'en' UND 'de'.
//
// KEIN "Telefon"/"phone": die Ersetzungen fuer den Rechner (geraetErsetzungen
// in data.dart) kennen nur die alten Schluessel, und vieles hier erscheint
// auch am PC und im Browser.
//
// WAS IN EINER MELDUNG STEHT, liest auch, wer daneben sitzt. Deshalb nie ein
// Name, nie eine ID, nie ein Inhalt.
const Map<String, Map<String, String>> texteMeldungen = {
  'en': <String, String>{
    // Die dauerhafte Meldung des Dienstes.
    'n_meldungen.alle15': 'Checks every 15 minutes',
    'n_meldungen.alle60': 'Checks once an hour',
    'n_meldungen.alle240': 'Checks every 4 hours',
    'n_meldungen.bisSperre': 'Receiving until BitDM locks',

    // Meldungen.
    'n_meldungen.vielleicht': 'A message may be waiting. Unlock to fetch it.',
    'n_meldungen.schwaecher':
        'Android stopped live receiving. BitDM now checks every 15 minutes.',
    'n_meldungen.anstossWeg':
        'Push through the push app no longer works. BitDM now checks every 15 minutes.',
    'n_meldungen.anfrage': 'New contact request',
    'n_meldungen.zusage': 'Your contact request was accepted',

    // Einstellungen, Abschnitt Empfang.
    'n_meldungen.hindernis':
        'Android stopped live receiving. For now BitDM checks every 15 minutes.',
    'n_meldungen.pushGestoert':
        'Push is not working. For now BitDM checks every 15 minutes. Open ntfy once.',
    'n_meldungen.anstossGesperrt':
        'With push, BitDM at least tells you that a message may be waiting.',

    // Die Frage nach dem Einrichten der ersten Sperre.
    'n_meldungen.sperreTitel': 'When should BitDM lock?',
    'n_meldungen.sperreText': 'While BitDM is locked, nothing arrives.',
    'n_meldungen.sperre5': 'After 5 minutes (recommended)',
    'n_meldungen.sperre5Sub': 'Short breaks without unlocking. Receives until then.',
    'n_meldungen.sperreNie': 'Not by itself',
    'n_meldungen.sperreNieSub':
        'Receives all the time. BitDM only asks after a restart.',
    'n_meldungen.sperreSofort': 'Right away',
    'n_meldungen.sperreSofortSub':
        'The safest. Messages only arrive once you unlock.',

    // Die Erlaubnis fuer Hinweise.
    'n_meldungen.erlaubnisTitel': 'Should BitDM let you know?',
    'n_meldungen.erlaubnisAnfrage':
        'Then you notice when your request is accepted and when a message arrives.',
    'n_meldungen.erlaubnisEinladung':
        'Then you notice when the person you invite gets in touch.',
    'n_meldungen.erlaubnisUmzug':
        'Your contacts are back. BitDM can tell you when one of them writes.',
    'n_meldungen.erlaubnisAnnahme':
        'Then you notice when a message arrives.',
    'n_meldungen.erlaubnisNeutral':
        'The notification never says who it is from or what it says.',
    'n_meldungen.erlaubnisJa': 'Yes, let me know',
    'n_meldungen.erlaubnisNein': 'Not now',

    // Wenn Hinweise aus sind.
    'n_meldungen.ausTitel': 'Notifications are off',
    'n_meldungen.ausText': 'You only see new messages when you open BitDM.',
    'n_meldungen.ausTextWeb':
        'The browser does not let BitDM show notifications. You can allow it in the site settings, next to the address.',
    'n_meldungen.ausKnopf': 'Turn on',
    'n_meldungen.ausWeg': 'Leave it off',
    'n_meldungen.ausGehtNicht':
        'The page did not open. Look for BitDM in the settings of your device, under notifications.',

    // Die Uhr der Ruhezeit.
    'n_meldungen.uhrFertig': 'Set',
    'n_meldungen.uhrStunde': 'Hour',
    'n_meldungen.uhrMinute': 'Minute',
    'n_meldungen.uhrFehler': 'This time does not exist',

    // Die Push-App nutzt einen fremden Server.
    'n_meldungen.pushFremd':
        'The push app uses a different server. Change it as in the guide and choose '
            'push again.',
    'n_meldungen.pushWahl': 'Which push app should BitDM use?',

    // Der Meldungskanal in den Einstellungen von Android.
    'n_meldungen.kanal': 'Messages',
    'n_meldungen.kanalText':
        'Tells you that a new message is there. Never what it says.',
  },
  'de': <String, String>{
    'n_meldungen.alle15': 'Sieht alle 15 Minuten nach',
    'n_meldungen.alle60': 'Sieht jede Stunde nach',
    'n_meldungen.alle240': 'Sieht alle 4 Stunden nach',
    'n_meldungen.bisSperre': 'Empfängt, bis BitDM sperrt',

    'n_meldungen.vielleicht':
        'Vielleicht wartet eine Nachricht. Zum Abholen entsperren.',
    'n_meldungen.schwaecher':
        'Android hat den ständigen Empfang beendet. BitDM sieht jetzt alle 15 Minuten nach.',
    'n_meldungen.anstossWeg':
        'Push geht nicht mehr. BitDM sieht jetzt alle 15 Minuten nach.',
    'n_meldungen.anfrage': 'Neue Kontaktanfrage',
    'n_meldungen.zusage': 'Deine Kontaktanfrage wurde angenommen',

    'n_meldungen.hindernis':
        'Android hat den ständigen Empfang beendet. BitDM sieht solange alle 15 '
            'Minuten nach.',
    'n_meldungen.pushGestoert':
        'Push geht gerade nicht. BitDM sieht solange alle 15 Minuten nach. Öffne ntfy '
            'einmal.',
    'n_meldungen.anstossGesperrt':
        'Bei Push sagt BitDM dir aber Bescheid, dass vielleicht eine Nachricht wartet.',

    'n_meldungen.sperreTitel': 'Wann soll BitDM sperren?',
    'n_meldungen.sperreText': 'Solange BitDM gesperrt ist, kommt nichts an.',
    'n_meldungen.sperre5': 'Nach 5 Minuten (empfohlen)',
    'n_meldungen.sperre5Sub': 'Kurze Pausen ohne Entsperren. Bis dahin empfängt BitDM.',
    'n_meldungen.sperreNie': 'Nicht von selbst',
    'n_meldungen.sperreNieSub':
        'Empfängt die ganze Zeit. BitDM fragt nur nach einem Neustart.',
    'n_meldungen.sperreSofort': 'Sofort',
    'n_meldungen.sperreSofortSub':
        'Am sichersten. Nachrichten kommen erst an, wenn du entsperrst.',

    'n_meldungen.erlaubnisTitel': 'Soll BitDM Bescheid sagen?',
    'n_meldungen.erlaubnisAnfrage':
        'Dann merkst du, wenn deine Anfrage angenommen wird und wenn eine Nachricht kommt.',
    'n_meldungen.erlaubnisEinladung':
        'Dann merkst du, wenn sich die eingeladene Person meldet.',
    'n_meldungen.erlaubnisUmzug':
        'Deine Kontakte sind wieder da. BitDM kann dir sagen, wenn jemand von ihnen schreibt.',
    'n_meldungen.erlaubnisAnnahme': 'Dann merkst du, wenn eine Nachricht kommt.',
    'n_meldungen.erlaubnisNeutral':
        'In der Meldung steht nie, von wem etwas ist oder was drinsteht.',
    'n_meldungen.erlaubnisJa': 'Ja, Bescheid sagen',
    'n_meldungen.erlaubnisNein': 'Jetzt nicht',

    'n_meldungen.ausTitel': 'Hinweise sind aus',
    'n_meldungen.ausText': 'Du siehst Neues erst, wenn du BitDM öffnest.',
    'n_meldungen.ausTextWeb':
        'Der Browser lässt BitDM keine Hinweise zeigen. Erlauben kannst du es in den Einstellungen der Seite, neben der Adresse.',
    'n_meldungen.ausKnopf': 'Einschalten',
    'n_meldungen.ausWeg': 'Aus lassen',
    'n_meldungen.ausGehtNicht':
        'Die Seite ging nicht auf. Such in den Einstellungen deines Geräts bei den Benachrichtigungen nach BitDM.',

    'n_meldungen.uhrFertig': 'Übernehmen',
    'n_meldungen.uhrStunde': 'Stunde',
    'n_meldungen.uhrMinute': 'Minute',
    'n_meldungen.uhrFehler': 'Diese Uhrzeit gibt es nicht',

    'n_meldungen.pushFremd':
        'Die Push-App nutzt einen anderen Server. Stell ihn wie in der Anleitung um '
            'und wähle Push neu.',
    'n_meldungen.pushWahl': 'Welche Push-App soll BitDM nutzen?',

    'n_meldungen.kanal': 'Nachrichten',
    'n_meldungen.kanalText':
        'Sagt, dass eine neue Nachricht da ist. Nie, was drinsteht.',
  },
};
