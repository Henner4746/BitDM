// Texte fuer das Paket "schluessel_pruefung" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "schluessel_pruefung." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('schluessel_pruefung.…') bzw. textFuer().
const Map<String, Map<String, String>> texteSchluesselPruefung = {
  'en': <String, String>{
    // Die Protokollzeile im Verschluesselungs-Blatt. Ersetzt den festen Text
    // "Double-Ratchet, X25519" (Stand vor 2.0.0).
    'schluessel_pruefung.protokoll': 'Signal Protocol',
    // Ersetzt 'verifyNote' ("Compare the session key ..."): einen
    // Sitzungsschluessel zeigt die App gar nicht.
    'schluessel_pruefung.hinweis':
        'If the safety number is the same on both devices, nobody reads along on the '
            'way.',
    'schluessel_pruefung.soPruefen': 'Compare these 60 digits, side by side or in a call.',
    'schluessel_pruefung.markieren': 'Mark as verified',
    'schluessel_pruefung.zuruecknehmen': 'Clear verification',
    'schluessel_pruefung.abzeichen': 'Verified',
    'schluessel_pruefung.istGeprueft': 'You have compared the number. It cannot change.',
    'schluessel_pruefung.qrZeigen': 'Show my code',
    'schluessel_pruefung.qrVerbergen': 'Hide code',
    'schluessel_pruefung.qrScannen': 'Scan their code',
    'schluessel_pruefung.qrHinweis': 'The other person scans this code in their chat with you.',
    'schluessel_pruefung.scanTitel': 'Scan code',
    'schluessel_pruefung.scanHinweis':
        'Point the camera at the code the other person shows in their chat with you.',
    'schluessel_pruefung.qrPasst':
        'The code matches. The contact is now marked as verified.',
    'schluessel_pruefung.qrPasstNicht':
        'No match. If you both have this chat open, it is not the person in front of '
            'you. Write nothing confidential here.',
  },
  'de': <String, String>{
    'schluessel_pruefung.protokoll': 'Signal-Protokoll',
    'schluessel_pruefung.hinweis':
        'Ist die Prüfnummer auf beiden Geräten gleich, liest unterwegs niemand mit.',
    'schluessel_pruefung.soPruefen':
        'Vergleicht diese 60 Ziffern, nebeneinander oder in einem Anruf.',
    'schluessel_pruefung.markieren': 'Als geprüft markieren',
    'schluessel_pruefung.zuruecknehmen': 'Prüfung zurücknehmen',
    'schluessel_pruefung.abzeichen': 'Geprüft',
    'schluessel_pruefung.istGeprueft': 'Du hast die Nummer verglichen. Sie kann sich nicht ändern.',
    'schluessel_pruefung.qrZeigen': 'Meinen Code zeigen',
    'schluessel_pruefung.qrVerbergen': 'Code verbergen',
    'schluessel_pruefung.qrScannen': 'Code scannen',
    'schluessel_pruefung.qrHinweis': 'Die andere Person scannt diesen Code in ihrem Chat mit dir.',
    'schluessel_pruefung.scanTitel': 'Code scannen',
    'schluessel_pruefung.scanHinweis':
        'Halte die Kamera auf den Code, den die andere Person in ihrem Chat mit dir zeigt.',
    'schluessel_pruefung.qrPasst':
        'Der Code passt. Der Kontakt ist jetzt als geprüft markiert.',
    'schluessel_pruefung.qrPasstNicht':
        'Passt nicht. Habt ihr beide diesen Chat offen, ist es nicht die Person vor '
            'dir. Schreib hier nichts Vertrauliches.',
  },
};
