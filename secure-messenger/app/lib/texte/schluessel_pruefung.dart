// Texte fuer das Paket "schluessel_pruefung" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "schluessel_pruefung." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('schluessel_pruefung.…') bzw. textFuer().
const Map<String, Map<String, String>> texteSchluesselPruefung = {
  'en': <String, String>{
    // Die Protokollzeile im Verschluesselungs-Blatt. Ersetzt den festen Text
    // "Double-Ratchet, X25519" (Stand vor 2.0.0).
    'schluessel_pruefung.protokoll': 'Signal Protocol',
    'schluessel_pruefung.protokollDetail':
        "Using Signal's own library libsignal: PQXDH (X25519 and Kyber-1024) to start, then Double Ratchet.",
    // Ersetzt 'verifyNote' ("Compare the session key ..."): einen
    // Sitzungsschluessel zeigt die App gar nicht.
    'schluessel_pruefung.hinweis':
        'If the safety number is the same on both devices, you are really writing to this person and nobody reads along on the way. It does not protect a device someone else can get into.',
    'schluessel_pruefung.soPruefen':
        'Compare these 60 digits with the other person, side by side or on a call where you hear each other. If all of them match, mark the contact as verified.',
    'schluessel_pruefung.markieren': 'Mark as verified',
    'schluessel_pruefung.zuruecknehmen': 'Clear verification',
    'schluessel_pruefung.abzeichen': '✓ Verified',
    'schluessel_pruefung.istGeprueft':
        'You confirmed that the safety number is the same on both devices. It cannot change: in BitDM the address is the key.',
    'schluessel_pruefung.qrZeigen': 'Show my code',
    'schluessel_pruefung.qrVerbergen': 'Hide code',
    'schluessel_pruefung.qrScannen': 'Scan their code',
    'schluessel_pruefung.qrHinweis':
        'The other person scans this code in their chat with you. Scanning works in the apps for Android, iPhone and Mac.',
    'schluessel_pruefung.scanTitel': 'Scan code',
    'schluessel_pruefung.scanHinweis':
        'Point the camera at the code the other person shows in their chat with you.',
    'schluessel_pruefung.qrPasst':
        'The code matches. The contact is now marked as verified.',
    'schluessel_pruefung.qrPasstNicht':
        'The code does not match. Check that you both have your chat with each other open. If it still does not match, this contact is not the person in front of you: do not write anything confidential here.',
  },
  'de': <String, String>{
    'schluessel_pruefung.protokoll': 'Signal-Protokoll',
    'schluessel_pruefung.protokollDetail':
        'Mit Signals eigener Bibliothek libsignal: PQXDH (X25519 und Kyber-1024) für den Start, danach Double Ratchet.',
    'schluessel_pruefung.hinweis':
        'Ist die Prüfnummer auf beiden Geräten gleich, schreibst du wirklich mit dieser Person, und unterwegs liest niemand mit. Ein Gerät, an das jemand anderes herankommt, schützt das nicht.',
    'schluessel_pruefung.soPruefen':
        'Vergleicht diese 60 Ziffern, nebeneinander oder in einem Anruf, in dem ihr euch hört. Stimmen alle überein, markiere den Kontakt als geprüft.',
    'schluessel_pruefung.markieren': 'Als geprüft markieren',
    'schluessel_pruefung.zuruecknehmen': 'Prüfung zurücknehmen',
    'schluessel_pruefung.abzeichen': '✓ Geprüft',
    'schluessel_pruefung.istGeprueft':
        'Du hast bestätigt, dass die Prüfnummer auf beiden Geräten gleich ist. Sie kann sich nicht ändern: Bei BitDM ist die Adresse der Schlüssel.',
    'schluessel_pruefung.qrZeigen': 'Meinen Code zeigen',
    'schluessel_pruefung.qrVerbergen': 'Code verbergen',
    'schluessel_pruefung.qrScannen': 'Code scannen',
    'schluessel_pruefung.qrHinweis':
        'Die andere Person scannt diesen Code in ihrem Chat mit dir. Scannen geht in den Apps für Android, iPhone und Mac.',
    'schluessel_pruefung.scanTitel': 'Code scannen',
    'schluessel_pruefung.scanHinweis':
        'Halte die Kamera auf den Code, den die andere Person in ihrem Chat mit dir zeigt.',
    'schluessel_pruefung.qrPasst':
        'Der Code passt. Der Kontakt ist jetzt als geprüft markiert.',
    'schluessel_pruefung.qrPasstNicht':
        'Der Code passt nicht. Prüft, ob ihr beide euren Chat miteinander offen habt. Passt er dann immer noch nicht, ist dieser Kontakt nicht die Person vor dir: Schreib hier nichts Vertrauliches.',
  },
};
