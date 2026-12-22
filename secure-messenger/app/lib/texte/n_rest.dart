// Texte fuer das Paket "rest" (Nacht vom 22.12.2026): Datenschutz-Link,
// Tor ohne Orbot, Vorschau vor dem Senden, Dateien aus anderen Apps, Kamera.
//
// Jeder neue Schluessel beginnt mit "n_rest." und steht in 'en' UND 'de'.
// Platzhalter: {n}, {grenze}, {wer}, {port}, {name}.
const Map<String, Map<String, String>> texteNRest = {
  'en': <String, String>{
    'n_rest.datenschutz': 'Privacy policy',
    'n_rest.datenschutzSub':
        'What is stored where, and for how long. Opens bitdm.net in your browser.',
    // Vor dem Senden (home/datei_vorschau.dart)
    'n_rest.dateiTitel': 'Send this file?',
    'n_rest.einmalTitel': 'Send photo, view once?',
    'n_rest.gehtAn': 'Goes to {wer}.',
    'n_rest.einmalHinweis':
        'The other side can open the photo once, then it is gone. They could still take a picture of the screen.',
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
        'BitDM removes location and camera data from photos and videos. Other files keep their name; if they may carry details about you, the app asks first.',
    'n_rest.zuGross':
        'Too large: {n}. You can share up to {grenze} per file. Attach larger files in the chat with +.',
    'n_rest.keinPlatz': 'Not enough free space on this device: {n}.',
    // Kamera
    'n_rest.kameraStreikt':
        'The camera is not responding. Another app may be using it. Try again in a moment.',
    // Tor ohne Orbot
    'n_rest.torKarte': 'Tor is on, but Orbot is not running',
    'n_rest.torKarteSub':
        'BitDM sends and receives nothing until Orbot is connected. Open Orbot and start it there, or turn Tor off in the settings.',
    'n_rest.torKartePcSub':
        'BitDM sends and receives nothing until Tor is running on port {port}. Start Tor, or turn it off in the settings.',
    'n_rest.torKartePc': 'Tor is on, but not running on this computer',
    'n_rest.torZuEinstellungen': 'Settings',
    'n_rest.hilfeAmHandy': 'Short answers and hidden features.',
    // Stand einer eigenen Nachricht, zum Vorlesen (home/haken.dart)
    'n_rest.standWartet': 'Waiting to be sent',
    'n_rest.standGesendet': 'Sent',
    'n_rest.standZugestellt': 'Delivered',
    'n_rest.standGelesen': 'Read',
    'n_rest.standNichtDa': 'Not delivered',
    // Sicherung an einem Ort, der sich nicht nachlesen laesst
    // (home/sicherung_ablauf.dart)
    'n_rest.sicherungOffen':
        'Handed over: {name}. BitDM cannot check whether the file has fully arrived there yet. Please take a look in a moment.',
  },
  'de': <String, String>{
    'n_rest.datenschutz': 'Datenschutzerklärung',
    'n_rest.datenschutzSub':
        'Was wo gespeichert wird und wie lange. Öffnet bitdm.net im Browser.',
    // Vor dem Senden (home/datei_vorschau.dart)
    'n_rest.dateiTitel': 'Diese Datei senden?',
    'n_rest.einmalTitel': 'Foto zum einmaligen Ansehen senden?',
    'n_rest.gehtAn': 'Geht an {wer}.',
    'n_rest.einmalHinweis':
        'Die andere Seite kann das Foto einmal öffnen, danach ist es weg. Den Bildschirm abfotografieren kann sie trotzdem.',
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
        'Aus Fotos und Videos entfernt BitDM Ort und Kameradaten. Andere Dateien behalten ihren Namen; können Angaben über dich darin stehen, fragt die App vorher.',
    'n_rest.zuGross':
        'Zu groß: {n}. Teilen geht bis {grenze} je Datei. Größere hängst du im Chat über das + an.',
    'n_rest.keinPlatz': 'Zu wenig freier Speicher auf dem Gerät: {n}.',
    // Kamera
    'n_rest.kameraStreikt':
        'Die Kamera antwortet nicht. Vielleicht benutzt sie gerade eine andere App. Versuch es gleich noch einmal.',
    // Tor ohne Orbot
    'n_rest.torKarte': 'Tor ist an, aber Orbot läuft nicht',
    'n_rest.torKarteSub':
        'BitDM sendet und empfängt nichts, bis Orbot verbunden ist. Öffne Orbot und starte es dort, oder schalte Tor in den Einstellungen aus.',
    'n_rest.torKartePc': 'Tor ist an, läuft auf diesem Rechner aber nicht',
    'n_rest.torKartePcSub':
        'BitDM sendet und empfängt nichts, bis Tor auf Port {port} läuft. Starte Tor, oder schalte es in den Einstellungen aus.',
    'n_rest.torZuEinstellungen': 'Einstellungen',
    'n_rest.hilfeAmHandy': 'Kurze Antworten und versteckte Funktionen.',
    // Stand einer eigenen Nachricht, zum Vorlesen (home/haken.dart)
    'n_rest.standWartet': 'Wartet aufs Senden',
    'n_rest.standGesendet': 'Gesendet',
    'n_rest.standZugestellt': 'Zugestellt',
    'n_rest.standGelesen': 'Gelesen',
    'n_rest.standNichtDa': 'Nicht angekommen',
    // Sicherung an einem Ort, der sich nicht nachlesen laesst
    // (home/sicherung_ablauf.dart)
    'n_rest.sicherungOffen':
        'Übergeben: {name}. Ob die Datei dort schon ganz angekommen ist, kann BitDM nicht prüfen. Bitte sieh gleich dort nach.',
  },
};
