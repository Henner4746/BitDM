// Texte fuer das Paket "gruppen" (Dezember 2026): Mitglieder, die kein Kontakt
// sind, Gruppen, die noch nicht angekommen sind, Loeschen, Admin-Wechsel, wer
// wie abgestimmt und reagiert hat.
//
// Jeder Schluessel beginnt mit "n_gruppen." und steht in 'en' UND 'de'.
const Map<String, Map<String, String>> texteNGruppen = {
  'en': <String, String>{
    // Zeilen im Verlauf
    'n_gruppen.duHinzugefuegtVon': '{wer} added you to the group',
    'n_gruppen.angelegt': '{wer} created the group and added you',
    'n_gruppen.duAngelegt': 'You created the group',
    'n_gruppen.uebernommen': '{wer} is now the admin of the group',
    'n_gruppen.duUebernommen': 'You are now the admin of this group',

    // Meldungen: ohne Namen
    'n_gruppen.meldungNeu': 'You were added to a group',
    'n_gruppen.meldungAdmin': 'You are now the admin of a group',

    // Mitglied ansehen
    'n_gruppen.mitgliedOeffnen': 'View {wer}',
    'n_gruppen.keinKontakt': 'Not in your contacts. You only know each other from the group.',
    'n_gruppen.istKontakt': 'In your contacts.',
    'n_gruppen.angefragt': 'Contact request sent. It is still open.',
    'n_gruppen.angefragtNurNah': 'Contact request still open. With “Nearby only” on, none goes out.',
    'n_gruppen.fragtAn': 'Wants to be your contact. The request is in your chat list.',
    'n_gruppen.blockiert': 'Blocked. You do not see their new messages.',
    'n_gruppen.nameHinweis': 'Only on this device, not in the backup either.',
    'n_gruppen.ganzeId': 'Full ID',
    'n_gruppen.idKopieren': 'Copy ID',
    'n_gruppen.idKopiert': 'ID copied',
    'n_gruppen.alsKontakt': 'Add as contact',
    'n_gruppen.zumChat': 'Open chat',
    'n_gruppen.anfrageGesendet': 'Request sent.',
    'n_gruppen.anfrageWartet': 'Saved. The request goes out as soon as there is a connection.',
    'n_gruppen.anfrageNurNah':
        'Not sent yet: "Nearby only" is on. Switch it off and the request goes out.',
    'n_gruppen.jetztKontakt': 'Now in your contacts.',
    'n_gruppen.blockTitel': 'Block this person?',

    // Noch nicht bestaetigt
    'n_gruppen.wartet': 'Not confirmed yet',
    'n_gruppen.wartetErklaerung':
        'The group has probably not arrived there yet. Once you are contacts, it comes '
            'by itself.',
    'n_gruppen.wartetChatEins':
        '1 person has not confirmed the group yet.',
    'n_gruppen.wartetChatViele':
        '{n} people have not confirmed the group yet.',
    'n_gruppen.wartetMehr': 'Tap to see who.',
    'n_gruppen.ausblenden': 'Hide',

    // Zugestellt an
    'n_gruppen.niemand': 'Nobody else was in the group when you sent this.',

    // Hinzufuegen, Umbenennen, Anlegen
    'n_gruppen.hinzufuegen': 'Add',
    'n_gruppen.nameFehlt': 'The group needs a name.',
    'n_gruppen.wahlStand': '{n} of up to {max} selected',
    'n_gruppen.zuViele': 'Too many selected. A group has at most 20 members, including you.',
    'n_gruppen.verwerfenFrage': 'Discard the new group?',
    'n_gruppen.verwerfenText': 'The name and your selection are not saved.',

    // Verlassen
    'n_gruppen.verlassenText':
        'You get nothing more from this group. The history stays here. Only {wer} can '
            'add you again.',
    'n_gruppen.verlassenAdmin':
        '{wer} becomes admin after you. You get nothing more from this group. The '
            'history stays here. Only {wer} can add you again.',
    'n_gruppen.verlassenAllein':
        'Nobody else is in this group. The history stays on this device. Nobody can add you again.',

    // Loeschen
    'n_gruppen.loeschen': 'Delete group',
    'n_gruppen.loeschenFrage': 'Delete this group?',
    'n_gruppen.loeschenText':
        '"{gruppe}" and its whole history are deleted from this device. This cannot be undone. Nothing changes for the others.',
    'n_gruppen.duEntfernt': 'You are no longer in this group',

    // Wer was gesagt, gewaehlt, reagiert hat
    'n_gruppen.duSagst': 'You: {text}',
    'n_gruppen.werSagt': '{wer}: {text}',
    'n_gruppen.du': 'You',
    'n_gruppen.werStimmte': 'Who voted for what',
    'n_gruppen.stimmen': 'Votes',
    'n_gruppen.keineStimme': 'No votes yet',
    'n_gruppen.reaktionen': 'Reactions',
    'n_gruppen.reaktionWeg': 'Take back',
    'n_gruppen.reaktionAnsage': '{zeichen}, {n}. Shows who reacted.',
  },
  'de': <String, String>{
    'n_gruppen.duHinzugefuegtVon': '{wer} hat dich zur Gruppe hinzugefügt',
    'n_gruppen.angelegt': '{wer} hat die Gruppe angelegt und dich hinzugefügt',
    'n_gruppen.duAngelegt': 'Du hast die Gruppe angelegt',
    'n_gruppen.uebernommen': '{wer} ist jetzt Admin der Gruppe',
    'n_gruppen.duUebernommen': 'Du bist jetzt Admin dieser Gruppe',

    'n_gruppen.meldungNeu': 'Du wurdest zu einer Gruppe hinzugefügt',
    'n_gruppen.meldungAdmin': 'Du bist jetzt Admin einer Gruppe',

    'n_gruppen.mitgliedOeffnen': '{wer} ansehen',
    'n_gruppen.keinKontakt': 'Nicht in deinen Kontakten. Ihr kennt euch nur aus der Gruppe.',
    'n_gruppen.istKontakt': 'Steht in deinen Kontakten.',
    'n_gruppen.angefragt': 'Kontaktanfrage gesendet. Sie ist noch offen.',
    'n_gruppen.angefragtNurNah': 'Kontaktanfrage noch offen. Mit „Nur in der Nähe“ geht keine hinaus.',
    'n_gruppen.fragtAn': 'Möchte dein Kontakt werden. Die Anfrage steht in deiner Chatliste.',
    'n_gruppen.blockiert': 'Blockiert. Neue Nachrichten dieser Person siehst du nicht.',
    'n_gruppen.nameHinweis': 'Nur auf diesem Gerät, auch nicht in der Sicherung.',
    'n_gruppen.ganzeId': 'Ganze ID',
    'n_gruppen.idKopieren': 'ID kopieren',
    'n_gruppen.idKopiert': 'ID kopiert',
    'n_gruppen.alsKontakt': 'Als Kontakt hinzufügen',
    'n_gruppen.zumChat': 'Chat öffnen',
    'n_gruppen.anfrageGesendet': 'Anfrage gesendet.',
    'n_gruppen.anfrageWartet': 'Gespeichert. Die Anfrage geht hinaus, sobald eine Verbindung da ist.',
    'n_gruppen.anfrageNurNah':
        'Noch nicht gesendet: „Nur in der Nähe“ ist an. Schalte es aus, dann geht sie '
            'hinaus.',
    'n_gruppen.jetztKontakt': 'Steht jetzt in deinen Kontakten.',
    'n_gruppen.blockTitel': 'Diese Person blockieren?',

    'n_gruppen.wartet': 'Noch nicht bestätigt',
    'n_gruppen.wartetErklaerung':
        'Dort ist die Gruppe wohl noch nicht angekommen. Seid ihr Kontakte, kommt sie '
            'von selbst.',
    'n_gruppen.wartetChatEins':
        '1 Person hat die Gruppe noch nicht bestätigt.',
    'n_gruppen.wartetChatViele':
        '{n} Personen haben die Gruppe noch nicht bestätigt.',
    'n_gruppen.wartetMehr': 'Antippen zeigt, wer.',
    'n_gruppen.ausblenden': 'Ausblenden',

    'n_gruppen.niemand': 'Als du das gesendet hast, war sonst niemand in der Gruppe.',

    'n_gruppen.hinzufuegen': 'Hinzufügen',
    'n_gruppen.nameFehlt': 'Die Gruppe braucht einen Namen.',
    'n_gruppen.wahlStand': '{n} von höchstens {max} ausgewählt',
    'n_gruppen.zuViele': 'Zu viele ausgewählt. Eine Gruppe hat höchstens 20 Mitglieder, dich eingerechnet.',
    'n_gruppen.verwerfenFrage': 'Neue Gruppe verwerfen?',
    'n_gruppen.verwerfenText': 'Der Name und deine Auswahl werden nicht gespeichert.',

    'n_gruppen.verlassenText':
        'Du bekommst nichts mehr aus dieser Gruppe. Der Verlauf bleibt hier. Nur {wer} '
            'kann dich wieder hinzufügen.',
    'n_gruppen.verlassenAdmin':
        'Danach ist {wer} Admin. Du bekommst nichts mehr aus dieser Gruppe. Der '
            'Verlauf bleibt hier. Nur {wer} kann dich wieder hinzufügen.',
    'n_gruppen.verlassenAllein':
        'Außer dir ist niemand in dieser Gruppe. Der Verlauf bleibt auf diesem Gerät. Wieder hinzufügen kann dich dann niemand.',

    'n_gruppen.loeschen': 'Gruppe löschen',
    'n_gruppen.loeschenFrage': 'Gruppe löschen?',
    'n_gruppen.loeschenText':
        '„{gruppe}“ und der ganze Verlauf werden von diesem Gerät gelöscht. Das lässt sich nicht rückgängig machen. Für die anderen ändert sich nichts.',
    'n_gruppen.duEntfernt': 'Du bist nicht mehr in dieser Gruppe',

    'n_gruppen.duSagst': 'Du: {text}',
    'n_gruppen.werSagt': '{wer}: {text}',
    'n_gruppen.du': 'Du',
    'n_gruppen.werStimmte': 'Wer hat wie abgestimmt',
    'n_gruppen.stimmen': 'Stimmen',
    'n_gruppen.keineStimme': 'Noch keine Stimme',
    'n_gruppen.reaktionen': 'Reaktionen',
    'n_gruppen.reaktionWeg': 'Zurücknehmen',
    'n_gruppen.reaktionAnsage': '{zeichen}, {n}. Zeigt, wer reagiert hat.',
  },
};
