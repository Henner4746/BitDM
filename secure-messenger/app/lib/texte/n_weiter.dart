// Texte fuer die einmalige Frage "Auch für andere weiterreichen?" (home/nahbereich.dart).
//
// Jeder Schluessel beginnt mit "n_weiter." und steht in 'en' UND 'de'. KEINE REICHWEITE UND
// KEINE ZUSAGE, dass etwas ankommt: ob ein passendes Handy vorbeikommt, weiss niemand. Der
// Schalter selbst heisst nearOthers und steht in data.dart.
const Map<String, Map<String, String>> texteNWeiter = {
  'en': <String, String>{
    'n_weiter.titel': 'Pass messages on for others too?',
    'n_weiter.bringt':
        'Without internet, a message can travel by way of other people’s phones. If you say yes, your '
        'phone carries messages for others over Bluetooth, and others carry yours. Whether one gets '
        'there depends on who comes by.',
    'n_weiter.lesen':
        'Nobody can read them on the way. You cannot see what you carry either, or who it is from or for.',
    'n_weiter.wen':
        'Meant for times without a connection, such as a power cut or a trip into the mountains. '
        'The person you write to has to say yes as well.',
    'n_weiter.kostet':
        'It costs some battery and up to 5 MB of storage. You can change it any time under “Nearby”.',
    'n_weiter.ja': 'Yes',
    'n_weiter.nein': 'No',
  },
  'de': <String, String>{
    'n_weiter.titel': 'Auch für andere weiterreichen?',
    'n_weiter.bringt':
        'Ohne Internet kann eine Nachricht über die Handys anderer Leute reisen. Sagst du Ja, trägt dein '
        'Handy über Bluetooth Nachrichten für andere mit, und andere tragen deine. Ob eine ankommt, '
        'hängt davon ab, wer vorbeikommt.',
    'n_weiter.lesen':
        'Unterwegs kann sie niemand lesen. Auch du siehst nicht, was du trägst, von wem und für wen.',
    'n_weiter.wen':
        'Gedacht für Zeiten ohne Verbindung, etwa bei Stromausfall oder in den Bergen. Wem du schreibst, '
        'der muss auch Ja gesagt haben.',
    'n_weiter.kostet':
        'Es kostet etwas Akku und bis zu 5 MB Speicher. Ändern kannst du es jederzeit unter „In der Nähe“.',
    'n_weiter.ja': 'Ja',
    'n_weiter.nein': 'Nein',
  },
};
