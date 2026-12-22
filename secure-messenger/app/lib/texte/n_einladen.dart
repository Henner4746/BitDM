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
  },
};
