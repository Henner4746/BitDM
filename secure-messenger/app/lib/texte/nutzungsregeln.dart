// Texte fuer das Paket "nutzungsregeln" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "nutzungsregeln." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('nutzungsregeln.…') bzw. textFuer().
const Map<String, Map<String, String>> texteNutzungsregeln = {
  'en': <String, String>{
    'nutzungsregeln.ueber': 'About BitDM',
    'nutzungsregeln.zeile': 'Rules of use',
    'nutzungsregeln.zeileSub':
        'What is not allowed, what BitDM cannot do, how to report. Opens bitdm.net in your browser.',
  },
  'de': <String, String>{
    'nutzungsregeln.ueber': 'Über BitDM',
    'nutzungsregeln.zeile': 'Nutzungsregeln',
    'nutzungsregeln.zeileSub':
        'Was nicht erlaubt ist, was BitDM nicht kann und wie du etwas meldest. Öffnet bitdm.net im Browser.',
  },
};
