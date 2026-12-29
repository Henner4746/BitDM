// Texte fuer die einmalige Frage "Auch für andere weiterreichen?" (home/nahbereich.dart).
//
// Jeder Schluessel beginnt mit "n_weiter." und steht in 'en' UND 'de'. KEINE REICHWEITE UND
// KEINE ZUSAGE, dass etwas ankommt: ob ein passendes Handy vorbeikommt, weiss niemand. Der
// Schalter selbst heisst nearOthers und steht in data.dart.
const Map<String, Map<String, String>> texteNWeiter = {
  'en': <String, String>{
    'n_weiter.titel': 'Pass messages on for others too?',
    'n_weiter.bringt':
        'Messages can then travel over other phones without internet. Yours carries '
            'some too.',
    'n_weiter.lesen': 'Nobody can read them on the way.',
    'n_weiter.wen':
        'It only works if someone comes by and the person you write to said Yes as well.',
    'n_weiter.kostet': 'This uses some battery and up to 5 MB of storage.',
    'n_weiter.ja': 'Yes',
    'n_weiter.nein': 'No',
  },
  'de': <String, String>{
    'n_weiter.titel': 'Auch für andere weiterreichen?',
    'n_weiter.bringt':
        'Nachrichten können dann ohne Internet über andere Handys reisen. Deines trägt '
            'fremde mit.',
    'n_weiter.lesen': 'Unterwegs kann sie niemand lesen.',
    'n_weiter.wen':
        'Das klappt nur, wenn jemand vorbeikommt und auch der Empfänger Ja gesagt hat.',
    'n_weiter.kostet': 'Das kostet etwas Akku und bis zu 5 MB Speicher.',
    'n_weiter.ja': 'Ja',
    'n_weiter.nein': 'Nein',
  },
};
