// Texte fuer das Paket "gruppen_verwaltung" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "gruppen_verwaltung." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('gruppen_verwaltung.…') bzw. textFuer().
const Map<String, Map<String, String>> texteGruppenVerwaltung = {
  'en': <String, String>{
    // Entfernen mit Rueckfrage
    'gruppen_verwaltung.entfernen': 'Remove',
    'gruppen_verwaltung.entfernenFrage': 'Remove {wer}?',
    'gruppen_verwaltung.entfernenText':
        'The person gets nothing new from "{gruppe}". What they already have stays '
            'with them.',
    // Ausgetretene wieder aufnehmen
    'gruppen_verwaltung.ausgetreten': 'Left the group',
    'gruppen_verwaltung.wiederAufnehmen': 'Add back',
    'gruppen_verwaltung.wiederFrage': 'Add {wer} back?',
    'gruppen_verwaltung.wiederText':
        'The person left on their own, so ask them first. They get new messages again, '
            'not the missed ones.',
    'gruppen_verwaltung.keinKontakt': 'Not in your contacts',
    // Anheften, Stumm, Frist im Gruppenblatt
    'gruppen_verwaltung.einstellungen': 'Settings',
    'gruppen_verwaltung.anheftenSub': 'Stays at the top of your chat list.',
    'gruppen_verwaltung.stummSub': 'Only alerts you when someone mentions you',
    'gruppen_verwaltung.fristSub': 'For messages you write here from now on.',
    // Zustellung je Mitglied
    'gruppen_verwaltung.hakenAnsage': 'Who has it',
    // Verteilerliste fuer mehr als 20
    'gruppen_verwaltung.verteilerKurz':
        'More than 20 people? For announcements, use a distribution list (up to 50).',
    'gruppen_verwaltung.verteilerHinweis':
        'The group is full. For announcements to more people, use a distribution list.',
    'gruppen_verwaltung.verteilerGrenze': 'Up to 50 people.',
    'gruppen_verwaltung.verteilerZuViele': 'A list can have at most 50 people.',
  },
  'de': <String, String>{
    // Entfernen mit Rueckfrage
    'gruppen_verwaltung.entfernen': 'Entfernen',
    'gruppen_verwaltung.entfernenFrage': '{wer} entfernen?',
    'gruppen_verwaltung.entfernenText':
        'Die Person bekommt nichts Neues aus „{gruppe}“ mehr. Was sie schon hat, '
            'bleibt bei ihr.',
    // Ausgetretene wieder aufnehmen
    'gruppen_verwaltung.ausgetreten': 'Ausgetreten',
    'gruppen_verwaltung.wiederAufnehmen': 'Wieder aufnehmen',
    'gruppen_verwaltung.wiederFrage': '{wer} wieder aufnehmen?',
    'gruppen_verwaltung.wiederText':
        'Die Person ist selbst gegangen, frag sie vorher. Neues bekommt sie dann '
            'wieder, Verpasstes nicht.',
    'gruppen_verwaltung.keinKontakt': 'Nicht in deinen Kontakten',
    // Anheften, Stumm, Frist im Gruppenblatt
    'gruppen_verwaltung.einstellungen': 'Einstellungen',
    'gruppen_verwaltung.anheftenSub': 'Steht oben in deiner Chatliste.',
    'gruppen_verwaltung.stummSub': 'Meldet sich nur, wenn dich jemand erwähnt',
    'gruppen_verwaltung.fristSub': 'Für Nachrichten, die du ab jetzt hier schreibst.',
    // Zustellung je Mitglied
    'gruppen_verwaltung.hakenAnsage': 'Wer sie schon hat',
    // Verteilerliste fuer mehr als 20
    'gruppen_verwaltung.verteilerKurz':
        'Mehr als 20 Leute? Für Ankündigungen gibt es die Verteilerliste (bis 50).',
    'gruppen_verwaltung.verteilerHinweis':
        'Die Gruppe ist voll. Für Ankündigungen an mehr Leute nimm eine Verteilerliste.',
    'gruppen_verwaltung.verteilerGrenze': 'Bis zu 50 Personen.',
    'gruppen_verwaltung.verteilerZuViele': 'Eine Liste hat höchstens 50 Personen.',
  },
};
