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
        'They will get no new messages from "{gruppe}". What they already got stays on their device. As long as you are contacts, you can add them back later.',
    // Ausgetretene wieder aufnehmen
    'gruppen_verwaltung.ausgetreten': 'Left the group',
    'gruppen_verwaltung.wiederAufnehmen': 'Add back',
    'gruppen_verwaltung.wiederFrage': 'Add {wer} back?',
    'gruppen_verwaltung.wiederText':
        'This person left on their own, so best ask first. Once back, they get the new messages of this group, but not the ones sent while they were gone.',
    'gruppen_verwaltung.keinKontakt': 'Not in your contacts',
    // Anheften, Stumm, Frist im Gruppenblatt
    'gruppen_verwaltung.einstellungen': 'Settings',
    'gruppen_verwaltung.anheftenSub': 'Stays at the top of your chat list.',
    'gruppen_verwaltung.stummSub':
        'No notifications, unless someone mentions you. Messages still arrive.',
    'gruppen_verwaltung.fristSub': 'For messages you write here from now on.',
    // Zustellung je Mitglied
    'gruppen_verwaltung.hakenAnsage': 'Who has it',
    // Verteilerliste fuer mehr als 20
    'gruppen_verwaltung.verteilerKurz':
        'More than 20 people? For announcements, use a distribution list (up to 50).',
    'gruppen_verwaltung.verteilerHinweis':
        'This group is full: at most 20 members. For announcements to more people, use a distribution list. Up to 50 people, each gets the message on its own, and replies come only to you.',
    'gruppen_verwaltung.verteilerGrenze':
        'Up to 50 people. Good for announcements to more people than fit in a group.',
    'gruppen_verwaltung.verteilerZuViele': 'A list can have at most 50 people.',
  },
  'de': <String, String>{
    // Entfernen mit Rueckfrage
    'gruppen_verwaltung.entfernen': 'Entfernen',
    'gruppen_verwaltung.entfernenFrage': '{wer} entfernen?',
    'gruppen_verwaltung.entfernenText':
        'Die Person bekommt keine neuen Nachrichten aus „{gruppe}“ mehr. Was sie schon bekommen hat, bleibt auf ihrem Gerät. Solange ihr Kontakte seid, kannst du sie später wieder aufnehmen.',
    // Ausgetretene wieder aufnehmen
    'gruppen_verwaltung.ausgetreten': 'Ausgetreten',
    'gruppen_verwaltung.wiederAufnehmen': 'Wieder aufnehmen',
    'gruppen_verwaltung.wiederFrage': '{wer} wieder aufnehmen?',
    'gruppen_verwaltung.wiederText':
        'Die Person ist selbst gegangen, frag sie am besten vorher. Danach bekommt sie die neuen Nachrichten der Gruppe, aber nicht die aus der Zwischenzeit.',
    'gruppen_verwaltung.keinKontakt': 'Nicht in deinen Kontakten',
    // Anheften, Stumm, Frist im Gruppenblatt
    'gruppen_verwaltung.einstellungen': 'Einstellungen',
    'gruppen_verwaltung.anheftenSub': 'Steht oben in deiner Chatliste.',
    'gruppen_verwaltung.stummSub':
        'Keine Benachrichtigungen, außer jemand erwähnt dich. Nachrichten kommen trotzdem an.',
    'gruppen_verwaltung.fristSub': 'Für Nachrichten, die du ab jetzt hier schreibst.',
    // Zustellung je Mitglied
    'gruppen_verwaltung.hakenAnsage': 'Wer sie schon hat',
    // Verteilerliste fuer mehr als 20
    'gruppen_verwaltung.verteilerKurz':
        'Mehr als 20 Leute? Für Ankündigungen gibt es die Verteilerliste (bis 50).',
    'gruppen_verwaltung.verteilerHinweis':
        'Diese Gruppe ist voll: höchstens 20 Mitglieder. Für Ankündigungen an mehr Leute nimm eine Verteilerliste. Bis zu 50 Personen, jede bekommt die Nachricht einzeln, und Antworten kommen nur bei dir an.',
    'gruppen_verwaltung.verteilerGrenze':
        'Bis zu 50 Personen. Gut für Ankündigungen an mehr Leute, als in eine Gruppe passen.',
    'gruppen_verwaltung.verteilerZuViele': 'Eine Liste hat höchstens 50 Personen.',
  },
};
