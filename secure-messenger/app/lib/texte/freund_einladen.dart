// Texte fuer das Paket "freund_einladen" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "freund_einladen." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('freund_einladen.…') bzw. textFuer().
//
// EIN SATZ UND EIN LINK ({link}). Bis 22.12.2026 standen darin zwei Links und
// die ID, die im Link ohnehin steckt: im Chat des Freundes ein ganzer
// Bildschirm. Download und Hilfe stehen auf der Seite hinter dem Link.
const Map<String, Map<String, String>> texteFreundEinladen = {
  'en': <String, String>{
    'freund_einladen.knopf': 'Invite a friend',
    'freund_einladen.mail': 'By email',
    'freund_einladen.betreff': 'Message me on BitDM',
    'freund_einladen.text':
        'Message me on BitDM, the messenger that needs no phone number: {link}',
    'freund_einladen.kopiert': 'Invitation copied. Paste it into any chat or email.',
    'freund_einladen.kopierFehler': 'Could not copy the invitation.',
    'freund_einladen.mailFehler': 'No email app found. Copy the invitation instead.',
  },
  'de': <String, String>{
    'freund_einladen.knopf': 'Freund einladen',
    'freund_einladen.mail': 'Per E-Mail',
    'freund_einladen.betreff': 'Schreib mir auf BitDM',
    'freund_einladen.text':
        'Schreib mir auf BitDM, dem Messenger ohne Telefonnummer: {link}',
    'freund_einladen.kopiert': 'Einladung kopiert. Füge sie in einen Chat oder eine E-Mail ein.',
    'freund_einladen.kopierFehler': 'Die Einladung ließ sich nicht kopieren.',
    'freund_einladen.mailFehler': 'Keine E-Mail-App gefunden. Kopiere stattdessen die Einladung.',
  },
};
