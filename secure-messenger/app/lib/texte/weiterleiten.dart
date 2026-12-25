// Texte fuer das Paket "weiterleiten" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "weiterleiten." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('weiterleiten.…') bzw. textFuer().
const Map<String, Map<String, String>> texteWeiterleiten = {
  'en': <String, String>{
    'weiterleiten.aktion': 'Forward',
    'weiterleiten.titel': 'Forward to …',
    'weiterleiten.keineZiele':
        'There is no chat to forward to yet. Add a contact first.',
    'weiterleiten.gruppe': 'Group',
    'weiterleiten.frage': 'Forward to {name}?',
    'weiterleiten.erklaerung':
        'It goes out as a new message from you, marked “Forwarded”. '
            'Who wrote it originally is not sent along.',
    'weiterleiten.erklaerungDatei':
        'The file is encrypted and uploaded again for this.',
    'weiterleiten.laeuft': 'Forwarding …',
    'weiterleiten.erledigt': 'Forwarded.',
    'weiterleiten.vermerk': 'Forwarded',
    'weiterleiten.erstHolen':
        'Download the file first. Then you can forward it.',
    'weiterleiten.wartet':
        'Not forwarded to {name} yet. The file is waiting in that chat, you '
            'can send it from there.',
    'weiterleiten.fehlgeschlagen': 'Forwarding didn’t work. Please try again.',
  },
  'de': <String, String>{
    'weiterleiten.aktion': 'Weiterleiten',
    'weiterleiten.titel': 'Weiterleiten an …',
    'weiterleiten.keineZiele':
        'Es gibt noch keinen Chat, an den du weiterleiten kannst. '
            'Füge zuerst einen Kontakt hinzu.',
    'weiterleiten.gruppe': 'Gruppe',
    'weiterleiten.frage': 'An {name} weiterleiten?',
    'weiterleiten.erklaerung':
        'Sie geht als neue Nachricht von dir raus, mit dem Vermerk '
            '„Weitergeleitet“. Wer sie ursprünglich geschrieben hat, wird '
            'nicht mitgeschickt.',
    'weiterleiten.erklaerungDatei':
        'Die Datei wird dafür noch einmal verschlüsselt hochgeladen.',
    'weiterleiten.laeuft': 'Wird weitergeleitet …',
    'weiterleiten.erledigt': 'Weitergeleitet.',
    'weiterleiten.vermerk': 'Weitergeleitet',
    'weiterleiten.erstHolen':
        'Lade die Datei zuerst herunter. Dann kannst du sie weiterleiten.',
    'weiterleiten.wartet':
        'Noch nicht an {name} weitergeleitet. Die Datei wartet dort im Chat, '
            'von da aus kannst du sie senden.',
    'weiterleiten.fehlgeschlagen':
        'Weiterleiten hat nicht geklappt. Versuch es noch einmal.',
  },
};
