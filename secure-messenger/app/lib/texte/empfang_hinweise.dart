// Texte fuer das Paket "empfang_hinweise" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "empfang_hinweise." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('empfang_hinweise.…') bzw. textFuer().
const Map<String, Map<String, String>> texteEmpfangHinweise = {
  'en': <String, String>{
    // Warnung beim Wählen von "Sofort" bei der Sperrfrist.
    'empfang_hinweise.sofortTitel': 'Lock instantly?',
    'empfang_hinweise.sofortText':
        'With "Instantly" BitDM locks the moment you put the phone down. While it is locked, nothing arrives in the background: no messages and no notifications until you unlock the app again. '
            'If you want to be notified, pick 1 or 5 minutes (then it only receives until that time is up) or Never.',
    'empfang_hinweise.sofortTrotzdem': 'Lock instantly anyway',
    'empfang_hinweise.sofortAbbrechen': 'Cancel',

    // Akku-Optimierung (nur Android).
    'empfang_hinweise.akkuTitel': 'Messages missing in the background?',
    'empfang_hinweise.akkuText':
        'Some phones (Xiaomi, Samsung, Huawei, Oppo and others) stop apps in the background to save battery. Then messages only arrive when you open BitDM. '
            'If that happens, allow BitDM in the battery settings: set it to "No restrictions" or switch off battery optimization for it. The wording differs from phone to phone, and BitDM cannot change it for you.',
    'empfang_hinweise.akkuOeffnen': 'Open battery settings',

    // Kürzerer Einstieg in die Push-Einrichtung.
    'empfang_hinweise.pushKurz':
        'Push needs the free ntfy app on your phone. Four short steps, in this order.',
  },
  'de': <String, String>{
    'empfang_hinweise.sofortTitel': 'Sofort sperren?',
    'empfang_hinweise.sofortText':
        'Mit „Sofort“ sperrt sich BitDM, sobald du das Handy weglegst. Solange die App gesperrt ist, kommt im Hintergrund nichts an: keine Nachrichten und keine Hinweise, bis du sie wieder entsperrst. '
            'Wenn du Hinweise willst, nimm 1 oder 5 Minuten (dann empfängt sie nur, bis die Zeit um ist) oder „Nie“.',
    'empfang_hinweise.sofortTrotzdem': 'Trotzdem sofort sperren',
    'empfang_hinweise.sofortAbbrechen': 'Abbrechen',

    'empfang_hinweise.akkuTitel': 'Nachrichten im Hintergrund bleiben aus?',
    'empfang_hinweise.akkuText':
        'Manche Handys (Xiaomi, Samsung, Huawei, Oppo und andere) beenden Apps im Hintergrund, um Akku zu sparen. Dann kommen Nachrichten erst an, wenn du BitDM öffnest. '
            'Erlaube BitDM in dem Fall in den Akku-Einstellungen: auf „Keine Einschränkungen“ stellen oder die Akku-Optimierung dafür ausschalten. Die Wörter sind je nach Handy anders, und BitDM kann das nicht für dich umstellen.',
    'empfang_hinweise.akkuOeffnen': 'Akku-Einstellungen öffnen',

    'empfang_hinweise.pushKurz':
        'Push braucht die kostenlose ntfy-App auf deinem Handy. Vier kurze Schritte, in dieser Reihenfolge.',
  },
};
