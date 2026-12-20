// Texte fuer das Paket "barrierefreiheit_semantik" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "barrierefreiheit_semantik." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('barrierefreiheit_semantik.…') bzw. textFuer().
//
// Das sind Namen, die nur die Vorlesefunktion spricht: fuer Knoepfe, die auf
// dem Bildschirm nur ein Zeichen zeigen (‹, +, i), und fuer die Zeilen der
// Chatliste. Kurz halten — sie werden bei jedem Antippen vorgelesen.
const Map<String, Map<String, String>> texteBarrierefreiheitSemantik = {
  'en': <String, String>{
    'barrierefreiheit_semantik.zurueck': 'Back',
    'barrierefreiheit_semantik.chatInfo': 'Chat info',
    'barrierefreiheit_semantik.gruppenInfo': 'Group info',
    'barrierefreiheit_semantik.mehrAnhaengen': 'File, poll and more',
    'barrierefreiheit_semantik.bildOeffnen': 'Open image',
    'barrierefreiheit_semantik.ungelesenEins': '1 unread message',
    'barrierefreiheit_semantik.ungelesenViele': '{n} unread messages',
  },
  'de': <String, String>{
    'barrierefreiheit_semantik.zurueck': 'Zurück',
    'barrierefreiheit_semantik.chatInfo': 'Infos zum Chat',
    'barrierefreiheit_semantik.gruppenInfo': 'Infos zur Gruppe',
    'barrierefreiheit_semantik.mehrAnhaengen': 'Datei, Umfrage und mehr',
    'barrierefreiheit_semantik.bildOeffnen': 'Bild öffnen',
    'barrierefreiheit_semantik.ungelesenEins': '1 ungelesene Nachricht',
    'barrierefreiheit_semantik.ungelesenViele': '{n} ungelesene Nachrichten',
  },
};
