// Texte fuer das Paket "empfang_hinweise" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "empfang_hinweise." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('empfang_hinweise.…') bzw. textFuer().
const Map<String, Map<String, String>> texteEmpfangHinweise = {
  'en': <String, String>{
    // Warnung beim Wählen von "Sofort" bei der Sperrfrist.
    'empfang_hinweise.sofortTitel': 'Lock instantly?',
    'empfang_hinweise.sofortText':
        'As soon as you put the phone away, nothing arrives any more: no messages and '
            'no alerts until you unlock.',
    'empfang_hinweise.sofortTrotzdem': 'Lock instantly anyway',
    'empfang_hinweise.sofortAbbrechen': 'Cancel',

    // Akku-Optimierung (nur Android).
    'empfang_hinweise.akkuTitel': 'Messages missing in the background?',
    'empfang_hinweise.akkuText':
        'Some phones stop apps to save battery. Set BitDM to "No restrictions" there.',
    'empfang_hinweise.akkuOeffnen': 'Open battery settings',

    // Kürzerer Einstieg in die Push-Einrichtung.
    'empfang_hinweise.pushKurz': 'Push needs the free ntfy app. Keep to this order.',
  },
  'de': <String, String>{
    'empfang_hinweise.sofortTitel': 'Sofort sperren?',
    'empfang_hinweise.sofortText':
        'Sobald du das Handy weglegst, kommt dann nichts mehr an: keine Nachrichten '
            'und keine Hinweise, bis du entsperrst.',
    'empfang_hinweise.sofortTrotzdem': 'Trotzdem sofort sperren',
    'empfang_hinweise.sofortAbbrechen': 'Abbrechen',

    'empfang_hinweise.akkuTitel': 'Nachrichten im Hintergrund bleiben aus?',
    'empfang_hinweise.akkuText':
        'Manche Handys beenden Apps, um Akku zu sparen. Stell BitDM auf „Keine '
            'Einschränkungen“.',
    'empfang_hinweise.akkuOeffnen': 'Akku-Einstellungen öffnen',

    'empfang_hinweise.pushKurz': 'Push braucht die kostenlose App ntfy. Halte die Reihenfolge ein.',
  },
};
