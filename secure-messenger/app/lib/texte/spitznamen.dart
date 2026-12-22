// Texte fuer das Paket "spitznamen" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "spitznamen." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('spitznamen.…') bzw. textFuer().
//
// EHRLICH BLEIBEN: der Name steht auf den eigenen Geraeten (zwischen ihnen
// Ende-zu-Ende verschluesselt, core/eigene_geraete.dart), in einer Sicherung,
// die der Mensch selbst anlegt, und in einem Chat-Export, den er selbst macht
// (dort im Klartext, auch im Dateinamen) — sonst nirgends.
const Map<String, Map<String, String>> texteSpitznamen = {
  'en': <String, String>{
    // Ersetzt 'noNames' unter der Chatliste.
    'spitznamen.liste':
        'Contacts appear as an ID and a pattern. You can give each one a name '
            'that only you see: open the chat and tap the contact at the top.',
    'spitznamen.titel': 'Name for you',
    'spitznamen.hinweis':
        'Only you see it, on this device and on your other devices. The '
            'other person never learns it. A backup or a chat export you make '
            'yourself includes it.',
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
        'Nur du siehst ihn, auf diesem und auf deinen anderen Geräten. Die '
            'andere Person erfährt ihn nie. Eine Sicherung oder ein '
            'Chat-Export, den du selbst machst, nimmt ihn mit.',
    'spitznamen.keiner': 'Noch kein Name',
    'spitznamen.geben': 'Name geben',
    'spitznamen.aendern': 'Name ändern',
    'spitznamen.feld': 'z. B. Oma',
    'spitznamen.loeschen': 'Name löschen',
  },
};
