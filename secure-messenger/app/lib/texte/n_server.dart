// Texte zum eigenen Server (server_seite.dart, home/server.dart).
//
// Jeder Schluessel beginnt mit "n_server." und steht in 'en' UND 'de'.
// Platzhalter: {n}, {server}, {grund}.
//
// KURZ: hier steht nur, was los ist und was man tun kann. Wozu ein eigener
// Server gut ist und was mit Kontakten, Gruppen und Wartendem geschieht, steht
// in der Hilfe (hilfe.eigenserver).
const Map<String, Map<String, String>> texteNServer = {
  'en': <String, String>{
    'n_server.titel': 'Server',
    'n_server.verbunden': 'Connected',
    'n_server.verbindet': 'Connecting …',
    'n_server.getrennt': 'No connection right now.',
    'n_server.torNoetig': 'Only works over Tor, and “Connect via Tor” is off.',
    'n_server.imBrowser':
        'You can only choose the server in the apps, not in the browser.',

    'n_server.feld': 'Address of the server',
    'n_server.beispiel': 'relay.example.org',
    'n_server.scannen': 'Scan QR code',
    'n_server.scanHinweis': 'Hold the QR code in the frame.',
    'n_server.scanFremd': 'This QR code is not a server address.',
    'n_server.pruefen': 'Check',
    'n_server.prueft': 'Checking …',

    'n_server.leer': 'Enter an address.',
    'n_server.unlesbar':
        'This is not a server address. Example: relay.example.org',
    'n_server.nurHttps': 'The address has to start with https://.',
    'n_server.schonDa': 'You are already using this server.',

    'n_server.b_torNoetig':
        'This address only works over Tor. Turn on “Connect via Tor”.',
    'n_server.b_torStumm': 'Tor does not answer. Start Tor and check again.',
    'n_server.b_nichtErreichbar': 'Nobody answers here. Is the address right?',
    'n_server.b_zertifikat':
        'The certificate of this server is not valid. Whoever runs it has to renew it.',
    'n_server.b_keinBitdm':
        'This is not a BitDM server. Often it is relay.example.org instead of example.org.',
    'n_server.b_serverZuAlt':
        'This server is too old. Whoever runs it has to update it.',
    'n_server.b_appZuAlt':
        'Your BitDM is too old for this server. Update it first.',
    'n_server.b_ausgelastet': 'The server is busy. Check again in a moment.',
    'n_server.b_gut': 'This server works.',
    'n_server.anhaengeWeg': 'Photos and files do not work there.',

    'n_server.umschalten': 'Switch',
    'n_server.nehmen': 'Use this server',
    'n_server.frageTitel': 'Switch to {server}?',
    'n_server.frage':
        'Only people on the same server can then reach you. You can switch back here at any time.',
    'n_server.frageNeu':
        'Only people on the same server can then reach you. You can change it in the settings.',
    'n_server.frageDateien': 'Files not downloaded yet: {n}. Do that first.',
    'n_server.gehtNicht': 'Not right now: {grund}.',
    'n_server.fehler': 'That did not work. The server is still the same.',
    'n_server.fertig': 'BitDM now uses {server}.',

    'n_server.zurueck': 'Back to {server}',
    'n_server.teilen': 'Share invitation with server',
    'n_server.teilenZeile':
        'First set this in BitDM under Settings, Connection, Server: {server}',

    'n_server.knopf': 'Own server',
    'n_server.knopfMit': 'Server: {server}',

    'n_server.nochNicht': 'Not on your server yet. Your messages wait.',
    'n_server.nochNichtStandard':
        'Not on the server right now. Your messages wait.',
    'n_server.anfrageWartet':
        'Not on your server yet. Do you both use the same one?',
    'n_server.dateiAnderswo':
        'This file is on your previous server. Switch back there to download it.',
    'n_server.pushFremd':
        'Your server does not offer push. BitDM checks every 15 minutes itself.',
  },
  'de': <String, String>{
    'n_server.titel': 'Server',
    'n_server.verbunden': 'Verbunden',
    'n_server.verbindet': 'Verbindet sich …',
    'n_server.getrennt': 'Gerade keine Verbindung.',
    'n_server.torNoetig': 'Geht nur über Tor, und „Über Tor verbinden“ ist aus.',
    'n_server.imBrowser':
        'Den Server kannst du nur in den Apps wählen, nicht im Browser.',

    'n_server.feld': 'Adresse des Servers',
    'n_server.beispiel': 'relay.beispiel.de',
    'n_server.scannen': 'QR-Code scannen',
    'n_server.scanHinweis': 'Halte den QR-Code in den Rahmen.',
    'n_server.scanFremd': 'Dieser QR-Code ist keine Server-Adresse.',
    'n_server.pruefen': 'Prüfen',
    'n_server.prueft': 'Prüft …',

    'n_server.leer': 'Gib eine Adresse ein.',
    'n_server.unlesbar':
        'Das ist keine Server-Adresse. Beispiel: relay.beispiel.de',
    'n_server.nurHttps': 'Die Adresse muss mit https:// anfangen.',
    'n_server.schonDa': 'Diesen Server benutzt du schon.',

    'n_server.b_torNoetig':
        'Diese Adresse geht nur über Tor. Schalte „Über Tor verbinden“ ein.',
    'n_server.b_torStumm': 'Tor antwortet nicht. Starte Tor und prüfe noch einmal.',
    'n_server.b_nichtErreichbar': 'Hier antwortet niemand. Stimmt die Adresse?',
    'n_server.b_zertifikat':
        'Das Zertifikat dieses Servers gilt nicht. Wer ihn betreibt, muss es erneuern.',
    'n_server.b_keinBitdm':
        'Das ist kein BitDM-Server. Oft ist es relay.beispiel.de statt beispiel.de.',
    'n_server.b_serverZuAlt':
        'Dieser Server ist zu alt. Wer ihn betreibt, muss ihn aktualisieren.',
    'n_server.b_appZuAlt':
        'Dein BitDM ist zu alt für diesen Server. Aktualisiere es zuerst.',
    'n_server.b_ausgelastet':
        'Der Server ist gerade ausgelastet. Prüfe es gleich noch einmal.',
    'n_server.b_gut': 'Dieser Server passt.',
    'n_server.anhaengeWeg': 'Fotos und Dateien gehen dort nicht.',

    'n_server.umschalten': 'Umschalten',
    'n_server.nehmen': 'Diesen Server nehmen',
    'n_server.frageTitel': 'Auf {server} umschalten?',
    'n_server.frage':
        'Dich erreicht dann nur noch, wer denselben Server benutzt. Zurück geht es hier jederzeit.',
    'n_server.frageNeu':
        'Dich erreicht dann nur, wer denselben Server benutzt. Ändern geht in den Einstellungen.',
    'n_server.frageDateien': 'Noch nicht geladene Dateien: {n}. Hol sie vorher.',
    'n_server.gehtNicht': 'Gerade geht es nicht: {grund}.',
    'n_server.fehler': 'Das hat nicht geklappt. Der Server ist noch derselbe.',
    'n_server.fertig': 'BitDM benutzt jetzt {server}.',

    'n_server.zurueck': 'Zurück zu {server}',
    'n_server.teilen': 'Einladung mit Server teilen',
    'n_server.teilenZeile':
        'Stell in BitDM zuerst unter Einstellungen, Verbindung, Server das hier ein: {server}',

    'n_server.knopf': 'Eigener Server',
    'n_server.knopfMit': 'Server: {server}',

    'n_server.nochNicht': 'Noch nicht an deinem Server. Deine Nachrichten warten.',
    'n_server.nochNichtStandard':
        'Gerade nicht am Server. Deine Nachrichten warten.',
    'n_server.anfrageWartet':
        'Noch nicht an deinem Server. Benutzt ihr beide denselben?',
    'n_server.dateiAnderswo':
        'Diese Datei liegt auf deinem vorigen Server. Schalte dorthin zurück, um sie zu laden.',
    'n_server.pushFremd':
        'Dein Server bietet kein Push an. BitDM sieht selbst alle 15 Minuten nach.',
  },
};
