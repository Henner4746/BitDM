// Texte fuer das Paket "zeit" (Nacht vom 22.12.2026): verschwindende und
// geplante Nachrichten, Befehle, Umfragen, Verteiler, Entwuerfe.
//
// Jeder neue Schluessel beginnt mit "n_zeit." und steht in 'en' UND 'de'.
// KEIN "Telefon"/"phone": diese Texte stehen auch am Rechner und im Browser.
const Map<String, Map<String, String>> texteNZeit = {
  'en': <String, String>{
    // Die kleine Uhr an einer Nachricht. {n} ist eine Zahl, {t} einer dieser
    // Zeitraeume.
    'n_zeit.tage': '{n} days',
    'n_zeit.stunden': '{n} h',
    'n_zeit.minuten': '{n} min',
    'n_zeit.gleich': '<1 min',
    'n_zeit.gleichAnsage': 'less than a minute',
    'n_zeit.restAnsage': 'Disappears in {t}',
    'n_zeit.wartetAnsage': 'Disappears {t} after sending',
    // Unterzeile der Notizen.
    'n_zeit.notizKopf': 'Only for you',
    // Befehle.
    'n_zeit.befehlNichtPlanbar': 'You can only schedule messages, not commands.',
    'n_zeit.wipeNurKontakt': 'This only works in a chat with one person.',
    // Fenster zum Ausfuellen.
    'n_zeit.verwerfenFrage': 'Discard what you entered?',
    'n_zeit.verwerfenNein': 'Keep editing',
    'n_zeit.verwerfenJa': 'Discard',
    'n_zeit.umfrageNichtGesendet': 'Not sent. Please try again.',
    'n_zeit.umfrageEnde': 'End poll',
    'n_zeit.umfrageEndeFrage': 'End this poll?',
    'n_zeit.umfrageEndeText':
        'After that, no new votes count. You cannot open it again.',
    'n_zeit.umfrageEndeJa': 'End',
    'n_zeit.umfrageBeendet': 'Poll ended',
    // Geplante Nachrichten. {zeit} ist Uhrzeit oder Tag und Uhrzeit.
    'n_zeit.geplantFuer': 'Scheduled for {zeit}.',
    'n_zeit.geplantEhrlich': 'It goes out as soon as BitDM is connected after that.',
    'n_zeit.geplantTitel': 'Scheduled messages',
    'n_zeit.geplantEine': '1 scheduled message',
    'n_zeit.geplantViele': '{n} scheduled messages',
    'n_zeit.geplantKeine': 'Nothing scheduled here.',
    'n_zeit.geplantZuSpaet': 'Too late. This message has already been sent.',
    'n_zeit.jetztSenden': 'Send now',
    'n_zeit.zeitAendern': 'Change time',
    'n_zeit.textAendern': 'Edit text',
    // Loeschen mit Rueckweg, und "Chat leeren".
    'n_zeit.geloescht': 'Message deleted',
    'n_zeit.rueckgaengig': 'Undo',
    'n_zeit.leeren': 'Clear chat',
    'n_zeit.leerenFrage': 'Clear this chat?',
    'n_zeit.leerenText':
        'All messages and files in this chat are deleted from this device, including messages that have not been sent yet. The other side keeps theirs. You cannot undo this.',
    'n_zeit.leerenNotizen':
        'All notes and files are deleted from this device. You cannot undo this.',
    'n_zeit.leerenJa': 'Clear',
    // Zeile in der Chatliste.
    'n_zeit.entwurf': 'Draft: {text}',
    // Verteilerlisten. {wer} sind Namen, mit Komma getrennt.
    'n_zeit.listeAendern': 'Edit list',
    'n_zeit.listeWegFrage': 'Delete “{name}”?',
    'n_zeit.listeWegText': 'Only the list is deleted. Your chats and contacts stay.',
    'n_zeit.listeGescheitert': 'Not sent to: {wer}. Tap Send to try them again.',
    'n_zeit.listeOhne': 'No longer a contact: {wer}.',
  },
  'de': <String, String>{
    'n_zeit.tage': '{n} Tage',
    'n_zeit.stunden': '{n} Std.',
    'n_zeit.minuten': '{n} Min.',
    'n_zeit.gleich': '<1 Min.',
    'n_zeit.gleichAnsage': 'weniger als einer Minute',
    'n_zeit.restAnsage': 'Verschwindet in {t}',
    'n_zeit.wartetAnsage': 'Verschwindet {t} nach dem Senden',
    'n_zeit.notizKopf': 'Nur für dich',
    'n_zeit.befehlNichtPlanbar': 'Planen kannst du nur Nachrichten, keine Befehle.',
    'n_zeit.wipeNurKontakt': 'Das geht nur im Chat mit einer Person.',
    'n_zeit.verwerfenFrage': 'Eingaben verwerfen?',
    'n_zeit.verwerfenNein': 'Weiter schreiben',
    'n_zeit.verwerfenJa': 'Verwerfen',
    'n_zeit.umfrageNichtGesendet': 'Nicht gesendet. Bitte versuch es noch einmal.',
    'n_zeit.umfrageEnde': 'Umfrage beenden',
    'n_zeit.umfrageEndeFrage': 'Diese Umfrage beenden?',
    'n_zeit.umfrageEndeText':
        'Danach zählt keine neue Stimme mehr. Wieder öffnen kannst du sie nicht.',
    'n_zeit.umfrageEndeJa': 'Beenden',
    'n_zeit.umfrageBeendet': 'Umfrage beendet',
    'n_zeit.geplantFuer': 'Geplant für {zeit}.',
    'n_zeit.geplantEhrlich': 'Geht hinaus, sobald BitDM danach Verbindung hat.',
    'n_zeit.geplantTitel': 'Geplante Nachrichten',
    'n_zeit.geplantEine': '1 geplante Nachricht',
    'n_zeit.geplantViele': '{n} geplante Nachrichten',
    'n_zeit.geplantKeine': 'Hier ist nichts geplant.',
    'n_zeit.geplantZuSpaet': 'Zu spät. Diese Nachricht ist schon gesendet.',
    'n_zeit.jetztSenden': 'Jetzt senden',
    'n_zeit.zeitAendern': 'Zeit ändern',
    'n_zeit.textAendern': 'Text ändern',
    'n_zeit.geloescht': 'Nachricht gelöscht',
    'n_zeit.rueckgaengig': 'Rückgängig',
    'n_zeit.leeren': 'Chat leeren',
    'n_zeit.leerenFrage': 'Diesen Chat leeren?',
    'n_zeit.leerenText':
        'Alle Nachrichten und Dateien in diesem Chat werden auf diesem Gerät gelöscht, auch noch nicht gesendete. Die Gegenseite behält ihre. Das lässt sich nicht rückgängig machen.',
    'n_zeit.leerenNotizen':
        'Alle Notizen und Dateien werden auf diesem Gerät gelöscht. Das lässt sich nicht rückgängig machen.',
    'n_zeit.leerenJa': 'Leeren',
    'n_zeit.entwurf': 'Entwurf: {text}',
    'n_zeit.listeAendern': 'Liste ändern',
    'n_zeit.listeWegFrage': '„{name}“ löschen?',
    'n_zeit.listeWegText': 'Nur die Liste wird gelöscht. Deine Chats und Kontakte bleiben.',
    'n_zeit.listeGescheitert': 'Nicht gesendet an: {wer}. Tipp auf Senden, um es bei ihnen noch einmal zu versuchen.',
    'n_zeit.listeOhne': 'Kein Kontakt mehr: {wer}.',
  },
};
