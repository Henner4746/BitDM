// Texte fuer das Paket "n_pcstart" (Nachttest-Reparatur, 22.12.2026): Start,
// Fenster und Meldungen am PC.
//
// Jeder neue Schluessel beginnt mit "n_pcstart." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('n_pcstart.…') bzw. textFuer().
const Map<String, Map<String, String>> texteNPcstart = {
  'en': <String, String>{
    // Ein zweites BitDM auf derselben Datenbank (AppState.schonOffen).
    'n_pcstart.offenTitel': 'BitDM is already running',
    'n_pcstart.offenText':
        'BitDM is already open in another window. Use that one, or end BitDM in the '
            'task manager.',
    'n_pcstart.offenSicher':
        'Nothing was deleted or changed. Your chats are safe.',

    // Ein Teil der zwoelf Woerter ging nicht hinaus (wiederherstellung.dart).
    'n_pcstart.teilNicht': 'This part could not be sent. Try again.',

    // Einstellungen am Rechner, wo es die Sperre nicht gibt (Linux).
    'n_pcstart.keinScreenshotSchutz': 'Not available on this system',
  },
  'de': <String, String>{
    'n_pcstart.offenTitel': 'BitDM läuft schon',
    'n_pcstart.offenText':
        'BitDM ist schon in einem anderen Fenster offen. Nimm das andere, oder beende '
            'BitDM im Task-Manager.',
    'n_pcstart.offenSicher':
        'Es wurde nichts gelöscht und nichts geändert. Deine Chats sind sicher.',

    'n_pcstart.teilNicht':
        'Dieser Teil ließ sich nicht senden. Versuch es noch einmal.',

    'n_pcstart.keinScreenshotSchutz': 'Gibt es auf diesem System nicht',
  },
};
