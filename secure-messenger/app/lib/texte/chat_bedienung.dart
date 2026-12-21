// Texte fuer das Paket "chat_bedienung" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "chat_bedienung." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('chat_bedienung.…') bzw. textFuer().
const Map<String, Map<String, String>> texteChatBedienung = {
  'en': <String, String>{
    // Hinweis am Senden-Knopf: am Telefon beim Tippen auf den leeren Knopf,
    // am Rechner beim Ueberfahren.
    'chat_bedienung.planen_halten': 'Hold to schedule',
    'chat_bedienung.planen_pc': 'Hold or right-click to schedule',
    // Das "+" neben den sechs festen Reaktionen (fuer die Vorleseschrift).
    'chat_bedienung.mehr_reaktionen': 'More reactions',
    // Der Knopf, der am Rechner beim Ueberfahren neben einer Nachricht steht.
    'chat_bedienung.nachricht_menue': 'Message menu',
    // Die Auswahl hinter der Uhr im Chatkopf.
    'chat_bedienung.frist_erklaerung':
        'Applies to everything you send in this chat from now on. "Default" follows your settings.',
    'chat_bedienung.frist_fehler': 'Could not change self-destructing messages here.',
    // Eintrag im Plus-Menue, der "/" ins Feld schreibt.
    'chat_bedienung.befehle': 'Commands (/timer, /poll …)',
  },
  'de': <String, String>{
    'chat_bedienung.planen_halten': 'Halten zum Planen',
    'chat_bedienung.planen_pc': 'Halten oder Rechtsklick zum Planen',
    'chat_bedienung.mehr_reaktionen': 'Weitere Reaktionen',
    'chat_bedienung.nachricht_menue': 'Menü zur Nachricht',
    'chat_bedienung.frist_erklaerung':
        'Gilt für alles, was du ab jetzt in diesem Chat schickst. „Standard“ folgt deinen Einstellungen.',
    'chat_bedienung.frist_fehler': 'Das Selbstlöschen ließ sich hier nicht umstellen.',
    'chat_bedienung.befehle': 'Befehle (/timer, /poll …)',
  },
};
