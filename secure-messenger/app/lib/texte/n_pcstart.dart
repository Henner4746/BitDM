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

    // Die Nachricht liess sich nicht speichern (AppState.senden).
    'n_pcstart.nichtGesendet':
        'This message could not be saved, so it was not sent. Your text is still in the field. If this keeps happening, close BitDM and open it again.',
    'n_pcstart.teilNicht': 'This part could not be sent. Try again.',

    // Einstellungen am Rechner, wo es die Sperre nicht gibt (Linux).
    'n_pcstart.keinScreenshotSchutz':
        'Not available on this system. Other programs on this computer can capture the screen.',

    // Verbindungstest, Zeile "In der Nähe, über Bluetooth".
    'n_pcstart.funkAus': 'Switched off.',
  },
  'de': <String, String>{
    'n_pcstart.offenTitel': 'BitDM läuft schon',
    'n_pcstart.offenText':
        'BitDM ist an diesem Computer schon in einem anderen Fenster offen. Mit zweien gleichzeitig gingen Nachrichten verloren, deshalb hält dieses hier an.\n\nNimm das andere Fenster. Findest du keines, beende BitDM im Task-Manager und versuch es noch einmal.',
    'n_pcstart.offenSicher':
        'Es wurde nichts gelöscht und nichts geändert. Deine Chats sind sicher.',

    'n_pcstart.nichtGesendet':
        'Diese Nachricht ließ sich nicht speichern und wurde nicht gesendet. Dein Text steht noch im Feld. Passiert das öfter, schließ BitDM und öffne es neu.',
    'n_pcstart.teilNicht':
        'Dieser Teil ließ sich nicht senden. Versuch es noch einmal.',

    'n_pcstart.keinScreenshotSchutz':
        'Gibt es auf diesem System nicht. Andere Programme auf diesem Computer können den Bildschirm aufnehmen.',

    'n_pcstart.funkAus': 'Ausgeschaltet.',
  },
};
