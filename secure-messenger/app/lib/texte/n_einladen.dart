// Texte fuer das Paket "einladen" (Nacht vom 22.12.2026): vom Einladungslink
// bis zum ersten Chat.
//
// Jeder neue Schluessel beginnt mit "n_einladen." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('n_einladen.…') bzw. textFuer().
//
// Die Knopfnamen in den Saetzen ("Einfügen") sind dieselben wie 'paste' in
// data.dart. Wer dort umbenennt, benennt hier mit um.
const Map<String, Map<String, String>> texteNEinladen = {
  'en': <String, String>{
    // Der QR-Scanner auf "Kontakt hinzufügen", wenn er nicht scannen kann.
    'n_einladen.scanKeinZugriff': 'BitDM may not use the camera. Allow it in the system settings.',
    'n_einladen.scanStattdessen':
        'Without a camera: copy the invite link or the ID and tap "Paste".',
    'n_einladen.scanFremderCode':
        'This is not a BitDM code. Your contact finds the right one under "My ID".',
    // Dasselbe beim Vergleichen der Pruefnummer.
    'n_einladen.pruefStattdessen':
        'Without a camera: read the safety number to each other and compare the digits.',

    // Das Blatt "Freund einladen" (home/einladen_blatt.dart).
    'n_einladen.blattText': 'Let your friend scan the code or send them the link.',
    'n_einladen.qrAnsage': 'QR code with your invite link',
    'n_einladen.linkTeilen': 'Share link',
    // Ohne Teilen-Dialog kommt der ganze Satz mit dem Link in die Ablage.
    // "Link kopieren" hiess, ihn in die Adresszeile zu setzen — dort wuerde
    // aus Satz und ID eine Suchanfrage.
    'n_einladen.einladungKopieren': 'Copy invitation',
    'n_einladen.alsBild': 'Save as image',
    'n_einladen.bildZeile':
        'Scan with your phone camera and message me on BitDM.',
    'n_einladen.bildName': 'bitdm-invite.png',
    'n_einladen.bildGespeichert': 'Image saved.',
    'n_einladen.blattFehler': 'That did not work. Please try again.',
    'n_einladen.blattFuss':
        'Anyone with this code can send you a request. You decide whether to accept it.',
    // Unter "Meine ID" am QR-Code mit der nackten ID.
    'n_einladen.nurFuerNutzer':
        'This code is for people who already have BitDM.',
    // Auf "Kontakt hinzufügen".
    'n_einladen.nochNicht': 'Not on BitDM yet? Invite',
  },
  'de': <String, String>{
    'n_einladen.scanKeinZugriff':
        'BitDM darf die Kamera nicht benutzen. Erlaube es in den Einstellungen des '
            'Systems.',
    'n_einladen.scanStattdessen':
        'Ohne Kamera: Kopier den Einladungslink oder die ID und tippe auf „Einfügen“.',
    'n_einladen.scanFremderCode':
        'Das ist kein Code von BitDM. Den richtigen zeigt dein Kontakt unter „Meine '
            'ID“.',
    'n_einladen.pruefStattdessen':
        'Ohne Kamera: Lest euch die Prüfnummer vor und vergleicht die Ziffern.',

    'n_einladen.blattText': 'Lass deinen Freund den Code scannen oder schick ihm den Link.',
    'n_einladen.qrAnsage': 'QR-Code mit deinem Einladungslink',
    'n_einladen.linkTeilen': 'Link teilen',
    'n_einladen.einladungKopieren': 'Einladung kopieren',
    'n_einladen.alsBild': 'Als Bild speichern',
    'n_einladen.bildZeile':
        'Mit der Handykamera scannen und mir auf BitDM schreiben.',
    'n_einladen.bildName': 'bitdm-einladung.png',
    'n_einladen.bildGespeichert': 'Bild gespeichert.',
    'n_einladen.blattFehler': 'Das hat nicht geklappt. Versuch es noch einmal.',
    'n_einladen.blattFuss':
        'Wer den Code hat, kann dir eine Anfrage schicken. Du entscheidest, ob du sie annimmst.',
    'n_einladen.nurFuerNutzer':
        'Dieser Code ist für Leute, die BitDM schon haben.',
    'n_einladen.nochNicht': 'Noch nicht bei BitDM? Einladen',
  },
};
