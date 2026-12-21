// Texte fuer das Paket "spitznamen" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "spitznamen." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('spitznamen.…') bzw. textFuer().
//
// EHRLICH BLEIBEN: der Name steht auf diesem Geraet, in einer Sicherung, die
// der Mensch selbst anlegt, und in einem Chat-Export, den er selbst macht
// (dort im Klartext, auch im Dateinamen) — sonst nirgends. "Nie gesendet"
// stimmt, weil es keine Nutzlast gibt, die ihn traegt (core/spitzname.dart).
const Map<String, Map<String, String>> texteSpitznamen = {
  'en': <String, String>{
    // Ersetzt 'noNames' unter der Chatliste.
    'spitznamen.liste':
        'Contacts appear as an ID and a pattern. You can give each one a name '
            'that only you see: open the chat and tap the contact at the top.',
    'spitznamen.titel': 'Name for you',
    'spitznamen.hinweis':
        'Only on this device. It is never sent, not even to your other '
            'devices. Only a backup or a chat export you make yourself '
            'includes it.',
    'spitznamen.keiner': 'No name yet',
    'spitznamen.geben': 'Add name',
    'spitznamen.aendern': 'Change name',
    'spitznamen.feld': 'e.g. Grandma',
    'spitznamen.loeschen': 'Remove name',
  },
  'de': <String, String>{
    'spitznamen.liste':
        'Kontakte erscheinen als ID und Muster. Du kannst jedem einen Namen '
            'geben, den nur du siehst: Öffne den Chat und tippe oben auf den '
            'Kontakt.',
    'spitznamen.titel': 'Name für dich',
    'spitznamen.hinweis':
        'Nur auf diesem Gerät. Er wird nie gesendet, auch nicht an deine '
            'anderen Geräte. Nur eine Sicherung oder ein Chat-Export, den du '
            'selbst machst, nimmt ihn mit.',
    'spitznamen.keiner': 'Noch kein Name',
    'spitznamen.geben': 'Name geben',
    'spitznamen.aendern': 'Name ändern',
    'spitznamen.feld': 'z. B. Oma',
    'spitznamen.loeschen': 'Name löschen',
  },
};
