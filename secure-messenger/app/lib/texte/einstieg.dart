// Texte fuer das Paket "einstieg" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "einstieg." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('einstieg.…') bzw. textFuer().
//
// KEIN "Telefon"/"phone" in diesen Texten: die Ersetzungen fuer den Rechner
// (geraetErsetzungen in data.dart) kennen nur die alten Schluessel. "Geraet"
// stimmt ueberall.
const Map<String, Map<String, String>> texteEinstieg = {
  'en': <String, String>{
    // Vorabversion: einmal beim Einrichten, dauerhaft unter "Über BitDM".
    'einstieg.vorabTitel': 'Pre-release',
    'einstieg.vorabKurz':
        "BitDM hasn't had an independent audit yet. If your safety depends on the encryption, use Signal until then.",
    'einstieg.vorabLang':
        "This is a pre-release. BitDM hasn't had an independent audit yet. If your safety depends on the encryption, for example as a journalist or under surveillance, use Signal until then.",
    'einstieg.mehrErfahren': 'Learn more',
    'einstieg.seiteFehlt':
        'The page could not be opened. You can find it at bitdm.net.',
    'einstieg.ueberTitel': 'About BitDM',
    'einstieg.fassung': 'Version {v}',

    // Die Kontrolle nach "I wrote them down".
    'einstieg.probeTitel': 'Quick check',
    'einstieg.probeSub':
        'Pick the right word for each number. Check against your note, not from memory.',
    'einstieg.probeWort': 'Word {n}',
    'einstieg.probePruefen': 'Check',
    'einstieg.probeFalsch':
        "That doesn't match. Compare your note with the words here, then try again.",
    'einstieg.probeListe': 'Show the words again',
    'einstieg.probeSpaeter': 'Later',
    'einstieg.probeSpaeterSub':
        'BitDM will remind you once, the next time you open it.',
    'einstieg.probeGut': 'All correct. Keep your note somewhere safe.',
    'einstieg.probeNochmal': 'Check again',
    'einstieg.weiter': 'Continue',

    // Der freiwillige naechste Schritt: Vertrauenspersonen.
    'einstieg.vertrauenTitel': 'Optional: trusted people',
    'einstieg.vertrauenText':
        'You can also split your 12 words into parts for friends. A few parts together bring your identity back; one part alone reveals nothing. Best done once you have contacts: {weg}.',

    // Die Erinnerung beim naechsten Start, wenn "Later" gewaehlt war.
    'einstieg.erinnerungTitel': 'Check your 12 words?',
    'einstieg.erinnerungText':
        "When you set up BitDM, you skipped the check of your 12 words. Without them you can't get your identity back if this device is lost.",
    'einstieg.erinnerungNurEinmal':
        "BitDM won't ask again. You can see your words any time in Settings.",
    'einstieg.erinnerungJetzt': 'Check now',
    'einstieg.erinnerungNein': 'Not now',
  },
  'de': <String, String>{
    'einstieg.vorabTitel': 'Vorabversion',
    'einstieg.vorabKurz':
        'BitDM ist noch nicht unabhängig geprüft. Hängt deine Sicherheit an der Verschlüsselung, nimm bis dahin Signal.',
    'einstieg.vorabLang':
        'Das ist eine Vorabversion. BitDM ist noch nicht unabhängig geprüft. Hängt deine Sicherheit an der Verschlüsselung, etwa als Journalistin oder unter Überwachung, nimm bis dahin Signal.',
    'einstieg.mehrErfahren': 'Mehr erfahren',
    'einstieg.seiteFehlt':
        'Die Seite ließ sich nicht öffnen. Du findest sie unter bitdm.net.',
    'einstieg.ueberTitel': 'Über BitDM',
    'einstieg.fassung': 'Version {v}',

    'einstieg.probeTitel': 'Kurz prüfen',
    'einstieg.probeSub':
        'Wähle bei jeder Nummer das richtige Wort. Schau dafür auf deine Notiz, nicht ins Gedächtnis.',
    'einstieg.probeWort': 'Wort {n}',
    'einstieg.probePruefen': 'Prüfen',
    'einstieg.probeFalsch':
        'Das passt nicht. Vergleiche deine Notiz mit den Wörtern hier und versuch es noch einmal.',
    'einstieg.probeListe': 'Wörter noch einmal zeigen',
    'einstieg.probeSpaeter': 'Später',
    'einstieg.probeSpaeterSub':
        'BitDM erinnert dich beim nächsten Start einmal daran.',
    'einstieg.probeGut': 'Alles richtig. Bewahre deine Notiz gut auf.',
    'einstieg.probeNochmal': 'Noch einmal prüfen',
    'einstieg.weiter': 'Weiter',

    'einstieg.vertrauenTitel': 'Freiwillig: Vertrauenspersonen',
    'einstieg.vertrauenText':
        'Du kannst deine 12 Wörter zusätzlich in Teile für Freunde zerlegen. Einige Teile zusammen holen deine Identität zurück, ein Teil allein verrät nichts. Am besten, sobald du Kontakte hast: {weg}.',

    'einstieg.erinnerungTitel': 'Deine 12 Wörter prüfen?',
    'einstieg.erinnerungText':
        'Beim Einrichten hast du die Kontrolle deiner 12 Wörter übersprungen. Ohne die Wörter bekommst du deine Identität nicht zurück, wenn das Gerät verloren geht.',
    'einstieg.erinnerungNurEinmal':
        'BitDM fragt nicht noch einmal. Deine Wörter siehst du jederzeit in den Einstellungen.',
    'einstieg.erinnerungJetzt': 'Jetzt prüfen',
    'einstieg.erinnerungNein': 'Nicht jetzt',
  },
};
