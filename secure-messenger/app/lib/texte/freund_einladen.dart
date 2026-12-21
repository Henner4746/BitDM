// Texte fuer das Paket "freund_einladen" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "freund_einladen." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('freund_einladen.…') bzw. textFuer().
//
// In 'text' stehen die Platzhalter {link}, {download} und {id}.
const Map<String, Map<String, String>> texteFreundEinladen = {
  'en': <String, String>{
    'freund_einladen.knopf': 'Invite a friend',
    'freund_einladen.mail': 'By email',
    'freund_einladen.betreff': 'Join me on BitDM',
    'freund_einladen.text':
        'I use BitDM, a messenger with end-to-end encryption that needs no phone number.\n\n'
            'Open this link to add me: {link}\n'
            'Get the app: {download}\n'
            'My ID: {id}',
    'freund_einladen.kopiert': 'Invitation copied. Paste it into any chat or email.',
    'freund_einladen.kopierFehler': 'Could not copy the invitation.',
    'freund_einladen.mailFehler': 'No email app found. Use “Invite a friend” to copy the text instead.',
  },
  'de': <String, String>{
    'freund_einladen.knopf': 'Freund einladen',
    'freund_einladen.mail': 'Per E-Mail',
    'freund_einladen.betreff': 'Schreib mir auf BitDM',
    'freund_einladen.text':
        'Ich nutze BitDM, einen Messenger mit Ende-zu-Ende-Verschlüsselung, der ohne Telefonnummer auskommt.\n\n'
            'Mit diesem Link kannst du mich hinzufügen: {link}\n'
            'Die App gibt es hier: {download}\n'
            'Meine ID: {id}',
    'freund_einladen.kopiert': 'Einladung kopiert. Füge sie in einen Chat oder eine E-Mail ein.',
    'freund_einladen.kopierFehler': 'Die Einladung ließ sich nicht kopieren.',
    'freund_einladen.mailFehler': 'Keine E-Mail-App gefunden. Kopiere den Text stattdessen mit „Freund einladen“.',
  },
};
