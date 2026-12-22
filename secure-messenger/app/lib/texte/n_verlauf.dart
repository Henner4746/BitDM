// Texte fuer das Paket "verlauf" (Nacht vom 22.12.2026): der Chat selbst.
//
// Jeder neue Schluessel beginnt mit "n_verlauf." und steht in 'en' UND 'de'.
// KEIN "Telefon"/"phone": diese Texte stehen auch am Rechner und im Browser.
const Map<String, Map<String, String>> texteNVerlauf = {
  'en': <String, String>{
    // Was nicht hinausging, steht noch im Feld — und das sagen wir auch.
    'n_verlauf.nichtGesendet':
        'Not sent. Your text is still in the field. Please try again.',
    'n_verlauf.zuLang':
        'That message is too long. Shorten it by about {n} characters.',
  },
  'de': <String, String>{
    'n_verlauf.nichtGesendet':
        'Nicht gesendet. Dein Text steht noch im Feld. Versuch es bitte noch einmal.',
    'n_verlauf.zuLang':
        'Diese Nachricht ist zu lang. Kürze sie um etwa {n} Zeichen.',
  },
};
