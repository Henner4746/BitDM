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
    // "Über BitDM" am Ende der Einstellungen.
    'einstieg.mehrErfahren': 'Learn more',
    'einstieg.seiteFehlt':
        'The page could not be opened. You can find it at bitdm.net.',
    'einstieg.ueberTitel': 'About BitDM',
    'einstieg.fassung': 'Version {v}',

    // Die Wortabfrage in den Einstellungen.
    'einstieg.probeTitel': 'Quick check',
    'einstieg.probeSub':
        'Choose the right word for each number, as it stands on your note.',
    'einstieg.probeWort': 'Word {n}',
    'einstieg.probePruefen': 'Check',
    'einstieg.probeFalsch':
        "Word {n} doesn't match. Compare your note with the words here, then try again.",
    'einstieg.probeListe': 'Show the words again',
    'einstieg.probeGut': 'All correct. Keep your note somewhere safe.',
    'einstieg.probeNochmal': 'Check again',
    'einstieg.weiter': 'Continue',

    // Danach, in den Einstellungen: Vertrauenspersonen.
    'einstieg.vertrauenTitel': 'Optional: trusted people',
    'einstieg.vertrauenText':
        'A few friends together can bring your words back: {weg}.',

    // Einmal, nach dem ersten Austausch mit einem Kontakt.
    'einstieg.erinnerungTitel': 'Are your twelve words safe?',
    'einstieg.erinnerungText':
        'If this device is lost, only they bring your identity back.',
    'einstieg.erinnerungJetzt': 'Save them now',
    'einstieg.erinnerungNein': 'Later',
  },
  'de': <String, String>{
    'einstieg.mehrErfahren': 'Mehr erfahren',
    'einstieg.seiteFehlt':
        'Die Seite ließ sich nicht öffnen. Du findest sie unter bitdm.net.',
    'einstieg.ueberTitel': 'Über BitDM',
    'einstieg.fassung': 'Version {v}',

    'einstieg.probeTitel': 'Kurz prüfen',
    'einstieg.probeSub':
        'Wähle zu jeder Nummer das richtige Wort, so wie es auf deiner Notiz steht.',
    'einstieg.probeWort': 'Wort {n}',
    'einstieg.probePruefen': 'Prüfen',
    'einstieg.probeFalsch':
        'Wort {n} stimmt nicht. Vergleiche deine Notiz mit den Wörtern hier und versuch es noch einmal.',
    'einstieg.probeListe': 'Wörter noch einmal zeigen',
    'einstieg.probeGut': 'Alles richtig. Bewahre deine Notiz gut auf.',
    'einstieg.probeNochmal': 'Noch einmal prüfen',
    'einstieg.weiter': 'Weiter',

    'einstieg.vertrauenTitel': 'Freiwillig: Vertrauenspersonen',
    'einstieg.vertrauenText':
        'Einige Freunde zusammen können deine Wörter zurückholen: {weg}.',

    'einstieg.erinnerungTitel': 'Sind deine zwölf Wörter sicher?',
    'einstieg.erinnerungText':
        'Geht dieses Gerät verloren, bringen nur sie deine Identität zurück.',
    'einstieg.erinnerungJetzt': 'Jetzt sichern',
    'einstieg.erinnerungNein': 'Später',
  },
};
