// Texte fuer das Paket "einladungslink_app" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "einladungslink_app." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('einladungslink_app.…') bzw. textFuer().
//
// Die Knopfnamen in den Saetzen ("Kontakt hinzufügen", "Anfrage senden") sind
// dieselben wie 'addTitle' und 'sendReq' in data.dart. Wer dort umbenennt,
// benennt hier mit um.
const Map<String, Map<String, String>> texteEinladungslinkApp = {
  'en': <String, String>{
    // Unter dem Feld, wenn die ID aus einem Link kam (kontakt_neu.dart).
    'einladungslink_app.vorausgefuellt':
        'This ID comes from an invite link. Nothing has happened yet: only “Send request” asks this ID to connect.',
    // Dasselbe, wenn die ID im Link die Pruefsumme nicht besteht.
    'einladungslink_app.linkKaputt':
        'This invite link is incomplete or wrong. Ask your contact to send it again.',
    // Sperrbildschirm (sperre.dart). Ohne die ID: die gehoert nicht vor die Sperre.
    'einladungslink_app.wartetSperre':
        'An invite link is waiting. After you unlock, “Add contact” opens with the ID filled in.',
    // Startbildschirm, solange es noch keine Identitaet gibt (identitaet.dart).
    // Aus einem Link ODER aus der Zwischenablage ("Ich habe eine Einladung").
    'einladungslink_app.wartetEinrichtung':
        'Your invitation is here. Set up BitDM first, then “Add contact” opens with the ID filled in.',
  },
  'de': <String, String>{
    'einladungslink_app.vorausgefuellt':
        'Die ID kommt aus einem Einladungslink. Noch ist nichts passiert: Erst mit „Anfrage senden“ fragst du diese ID an.',
    'einladungslink_app.linkKaputt':
        'Dieser Einladungslink ist unvollständig oder falsch. Bitte deinen Kontakt, ihn noch einmal zu schicken.',
    'einladungslink_app.wartetSperre':
        'Ein Einladungslink wartet. Nach dem Entsperren öffnet sich „Kontakt hinzufügen“ mit der ID.',
    'einladungslink_app.wartetEinrichtung':
        'Deine Einladung ist da. Richte zuerst BitDM ein, danach öffnet sich „Kontakt hinzufügen“ mit der ID.',
  },
};
