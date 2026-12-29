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
    'spitznamen.titel': 'Name for you',
    'spitznamen.hinweis': 'Only you see it, on your other devices too. A chat export includes it.',
    'spitznamen.keiner': 'No name yet',
    'spitznamen.geben': 'Add name',
    'spitznamen.aendern': 'Change name',
    'spitznamen.feld': 'e.g. Grandma',
    'spitznamen.loeschen': 'Remove name',
  },
  'de': <String, String>{
    'spitznamen.titel': 'Name für dich',
    'spitznamen.hinweis':
        'Nur du siehst ihn, auch auf deinen anderen Geräten. Ein Chat-Export nimmt ihn '
            'mit.',
    'spitznamen.keiner': 'Noch kein Name',
    'spitznamen.geben': 'Name geben',
    'spitznamen.aendern': 'Name ändern',
    'spitznamen.feld': 'z. B. Oma',
    'spitznamen.loeschen': 'Name löschen',
  },
};
