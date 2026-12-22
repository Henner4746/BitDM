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
        'BitDM is already open in another window on this computer. Two at once would lose messages, so this one stops here.\n\nUse the other window. If you cannot find it, end BitDM in the task manager and try again.',
    'n_pcstart.offenSicher':
        'Nothing was deleted or changed. Your chats are safe.',
  },
  'de': <String, String>{
    'n_pcstart.offenTitel': 'BitDM läuft schon',
    'n_pcstart.offenText':
        'BitDM ist an diesem Computer schon in einem anderen Fenster offen. Mit zweien gleichzeitig gingen Nachrichten verloren, deshalb hält dieses hier an.\n\nNimm das andere Fenster. Findest du keines, beende BitDM im Task-Manager und versuch es noch einmal.',
    'n_pcstart.offenSicher':
        'Es wurde nichts gelöscht und nichts geändert. Deine Chats sind sicher.',
  },
};
