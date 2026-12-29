// Texte fuer das Paket "passwort_staerke" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "passwort_staerke." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('passwort_staerke.…') bzw. textFuer().
const Map<String, Map<String, String>> textePasswortStaerke = {
  'en': <String, String>{
    'passwort_staerke.titel': 'Strength',
    'passwort_staerke.schwach': 'Weak',
    'passwort_staerke.okay': 'Okay',
    'passwort_staerke.stark': 'Strong',
    'passwort_staerke.tipp_schwach':
        'Too weak. Use four random words, for example "Tree Lamp River Cloud".',
    'passwort_staerke.tipp_okay':
        'Good enough. A few more characters or one more word makes it stronger.',
    'passwort_staerke.tipp_stark':
        'Strong, as long as it is no well-known phrase and you use it only here.',
    'passwort_staerke.zuSchwach':
        'This password is too weak. Take four random words, for example "tree lamp river cloud", or make it longer.',
    'passwort_staerke.beispiel':
        'That is the example from the app, and everyone knows it. Take four words of your own.',
  },
  'de': <String, String>{
    'passwort_staerke.titel': 'Stärke',
    'passwort_staerke.schwach': 'Schwach',
    'passwort_staerke.okay': 'Okay',
    'passwort_staerke.stark': 'Stark',
    'passwort_staerke.tipp_schwach':
        'Zu schwach. Nimm vier zufällige Wörter, zum Beispiel „Baum Lampe Fluss Wolke“.',
    'passwort_staerke.tipp_okay':
        'Reicht aus. Ein paar Zeichen mehr oder ein Wort mehr machen es stärker.',
    'passwort_staerke.tipp_stark':
        'Stark, solange es kein bekannter Spruch ist und du es nur hier benutzt.',
    'passwort_staerke.zuSchwach':
        'Dieses Passwort ist zu schwach. Nimm vier zufällige Wörter, zum Beispiel „Baum Lampe Fluss Wolke“, oder mach es länger.',
    'passwort_staerke.beispiel':
        'Das ist das Beispiel aus der App, das kennt jeder. Nimm vier eigene Wörter.',
  },
};
