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
    'n_einladen.scanKeinZugriff':
        'BitDM may not use the camera. You can allow it in the system settings, under the permissions of BitDM.',
    'n_einladen.scanStattdessen':
        'It works without a camera too: ask for the invite link or the ID, copy it and tap “Paste” in BitDM.',
    'n_einladen.scanFremderCode':
        'This QR code holds no BitDM ID. Ask your contact for the code under “My ID” or “Invite a friend”.',
    // Dasselbe beim Vergleichen der Pruefnummer.
    'n_einladen.pruefStattdessen':
        'It works without a camera too: read the safety number to each other and compare the digits.',

    // Das Blatt "Freund einladen" (home/einladen_blatt.dart).
    'n_einladen.blattText':
        'Let your friend scan this code with the phone camera, or send the link. It opens a page that helps with setting up.',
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
    // Startbildschirm (home/einladungslink.dart): liest die Zwischenablage.
    'n_einladen.habeEinladung': 'I have an invitation',
    'n_einladen.einladungGenommen': 'Got your invitation. Now set up BitDM.',
    'n_einladen.keineEinladungInAblage':
        'There is no invitation on the clipboard. Copy the link you received and try again.',
  },
  'de': <String, String>{
    'n_einladen.scanKeinZugriff':
        'BitDM darf die Kamera nicht benutzen. Du kannst es in den Einstellungen des Systems erlauben, bei den Berechtigungen von BitDM.',
    'n_einladen.scanStattdessen':
        'Es geht auch ohne Kamera: Lass dir den Einladungslink oder die ID schicken, kopier sie und tippe in BitDM auf „Einfügen“.',
    'n_einladen.scanFremderCode':
        'In diesem QR-Code steckt keine BitDM-ID. Den richtigen findet dein Kontakt unter „Meine ID“ oder „Freund einladen“.',
    'n_einladen.pruefStattdessen':
        'Es geht auch ohne Kamera: Lest euch die Prüfnummer vor und vergleicht die Ziffern.',

    'n_einladen.blattText':
        'Lass deinen Freund den Code mit der Handykamera scannen, oder schick ihm den Link. Dahinter ist eine Seite, die beim Einrichten hilft.',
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
    'n_einladen.habeEinladung': 'Ich habe eine Einladung',
    'n_einladen.einladungGenommen': 'Einladung übernommen. Richte jetzt BitDM ein.',
    'n_einladen.keineEinladungInAblage':
        'In der Zwischenablage ist keine Einladung. Kopier den Link, den du bekommen hast, und versuch es noch einmal.',
  },
};
