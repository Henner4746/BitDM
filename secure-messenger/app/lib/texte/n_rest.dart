// Texte fuer das Paket "rest" (Nacht vom 22.12.2026): Datenschutz-Link,
// Tor ohne Orbot, Vorschau vor dem Senden, Dateien aus anderen Apps, Kamera.
//
// Jeder neue Schluessel beginnt mit "n_rest." und steht in 'en' UND 'de'.
// Platzhalter: {n}, {grenze}, {wer}, {port}, {name}.
const Map<String, Map<String, String>> texteNRest = {
  'en': <String, String>{
    'n_rest.datenschutz': 'Privacy policy',
    'n_rest.datenschutzSub': 'Opens bitdm.net in the browser',
    // Vor dem Senden (home/datei_vorschau.dart)
    'n_rest.dateiTitel': 'Send this file?',
    'n_rest.einmalTitel': 'Send photo, view once?',
    'n_rest.gehtAn': 'Goes to {wer}.',
    'n_rest.einmalHinweis':
        'Once opened, the photo is gone. It can still be photographed off the screen.',
    'n_rest.dateiZuGross': 'Too large. Up to {grenze} per file.',
    // Aus anderen Apps (home/teilen.dart)
    'n_rest.kommtNoch': 'The file is being copied. That can take a moment.',
    'n_rest.eineDatei': '1 file',
    'n_rest.dateien': '{n} files',
    'n_rest.dateiBereit': '1 file ready',
    'n_rest.dateienBereit': '{n} files ready',
    'n_rest.dateiSenden': 'Send file',
    'n_rest.dateienSenden': 'Send {n} files',
    'n_rest.metaDateien':
        'BitDM removes the place from photos and videos. For other files it asks if '
            'needed.',
    'n_rest.zuGross':
        'Too large: {n}. You can share up to {grenze} per file. Attach larger files in the chat with +.',
    'n_rest.keinPlatz': 'Not enough free space on this device: {n}.',
    // Kamera
    'n_rest.kameraStreikt':
        'The camera is not responding. Another app may be using it. Try again in a moment.',
    // Tor ohne Orbot
    'n_rest.torKarte': 'Tor is on, but Orbot is not running',
    'n_rest.torKarteSub':
        'Nothing goes out until Orbot is connected. Start Orbot or switch Tor off.',
    'n_rest.torKartePcSub':
        'Nothing goes out until Tor runs on port {port}. Start it or switch Tor off.',
    'n_rest.torKartePc': 'Tor is on, but not running on this computer',
    'n_rest.torZuEinstellungen': 'Settings',
    // Stand einer eigenen Nachricht, zum Vorlesen (home/haken.dart)
    'n_rest.standWartet': 'Waiting to be sent',
    'n_rest.standGesendet': 'Sent',
    'n_rest.standZugestellt': 'Delivered',
    'n_rest.standGelesen': 'Read',
    'n_rest.standNichtDa': 'Not delivered',
    // Sicherung an einem Ort, der sich nicht nachlesen laesst
    // (home/sicherung_ablauf.dart)
    'n_rest.sicherungOffen':
        'Handed over: {name}. Please check that the file arrived there completely.',
  },
  'de': <String, String>{
    'n_rest.datenschutz': 'Datenschutzerklärung',
    'n_rest.datenschutzSub': 'Öffnet bitdm.net im Browser',
    // Vor dem Senden (home/datei_vorschau.dart)
    'n_rest.dateiTitel': 'Diese Datei senden?',
    'n_rest.einmalTitel': 'Foto zum einmaligen Ansehen senden?',
    'n_rest.gehtAn': 'Geht an {wer}.',
    'n_rest.einmalHinweis':
        'Einmal geöffnet, ist das Foto weg. Abfotografieren lässt es sich trotzdem.',
    'n_rest.dateiZuGross': 'Zu groß. Bis {grenze} je Datei.',
    // Aus anderen Apps (home/teilen.dart)
    'n_rest.kommtNoch': 'Die Datei wird übernommen. Das kann einen Moment dauern.',
    'n_rest.eineDatei': '1 Datei',
    'n_rest.dateien': '{n} Dateien',
    'n_rest.dateiBereit': '1 Datei bereit',
    'n_rest.dateienBereit': '{n} Dateien bereit',
    'n_rest.dateiSenden': 'Datei senden',
    'n_rest.dateienSenden': '{n} Dateien senden',
    'n_rest.metaDateien':
        'Aus Fotos und Videos nimmt BitDM den Ort heraus. Bei anderen fragt es, wenn '
            'nötig.',
    'n_rest.zuGross':
        'Zu groß: {n}. Teilen geht bis {grenze} je Datei. Größere hängst du im Chat über das + an.',
    'n_rest.keinPlatz': 'Zu wenig freier Speicher auf dem Gerät: {n}.',
    // Kamera
    'n_rest.kameraStreikt':
        'Die Kamera antwortet nicht. Vielleicht benutzt sie gerade eine andere App. Versuch es gleich noch einmal.',
    // Tor ohne Orbot
    'n_rest.torKarte': 'Tor ist an, aber Orbot läuft nicht',
    'n_rest.torKarteSub':
        'Bis Orbot verbunden ist, geht nichts hinaus. Starte Orbot oder schalte Tor '
            'aus.',
    'n_rest.torKartePc': 'Tor ist an, läuft auf diesem Rechner aber nicht',
    'n_rest.torKartePcSub':
        'Bis Tor auf Port {port} läuft, geht nichts hinaus. Starte es oder schalte Tor '
            'aus.',
    'n_rest.torZuEinstellungen': 'Einstellungen',
    // Stand einer eigenen Nachricht, zum Vorlesen (home/haken.dart)
    'n_rest.standWartet': 'Wartet aufs Senden',
    'n_rest.standGesendet': 'Gesendet',
    'n_rest.standZugestellt': 'Zugestellt',
    'n_rest.standGelesen': 'Gelesen',
    'n_rest.standNichtDa': 'Nicht angekommen',
    // Sicherung an einem Ort, der sich nicht nachlesen laesst
    // (home/sicherung_ablauf.dart)
    'n_rest.sicherungOffen':
        'Übergeben: {name}. Bitte sieh nach, ob die Datei dort ganz angekommen ist.',
  },
};
