// Texte fuer das Paket "fotos" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "fotos." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('fotos.…') bzw. textFuer().
//
// Platzhalter: {n}, {m}, {max}, {groesse}, {grenze} — ersetzt in
// lib/oberflaeche/home/fotos.dart.
const Map<String, Map<String, String>> texteFotos = {
  'en': <String, String>{
    // Plus-Menue
    'fotos.kamera': 'Take a photo',
    'fotos.auswaehlen': 'Choose photos',
    'fotos.grenze':
        'Up to {grenze} per file. BitDM removes location, camera and capture time from photos.',
    // Vorschau vor dem Senden
    'fotos.titelEins': 'Send photo',
    'fotos.titelMehrere': 'Send {n} photos',
    'fotos.groesseEins': '{groesse}. Up to {grenze} per file.',
    'fotos.groesseMehrere': '{groesse} in total. Up to {grenze} per file.',
    'fotos.zuGross': 'Larger than {grenze}, left out: {n}.',
    'fotos.zuGrossMarke': 'too large',
    'fotos.ohneOrt':
        'BitDM removes location, camera and capture time before sending. If that fails for a photo, BitDM asks you first.',
    'fotos.unterschrift': 'Caption (optional)',
    'fotos.unterschriftEins': 'Sent as its own message right after the photo.',
    'fotos.unterschriftMehrere': 'Sent as its own message right after the photos.',
    'fotos.entfernen': 'Leave out',
    'fotos.ausgelassen':
        'Could not be opened and are left out: {n}. If a photo is only in the cloud, download it first.',
    'fotos.zuViele': 'At most {max} photos at once. Left out: {n}.',
    // Waehrend des Sendens (Karte "Wird geschickt")
    'fotos.stapel': 'Photo {n} of {m}',
    // Kamera
    'fotos.kameraHinweis': 'The photo stays on this device until you send it.',
    'fotos.kameraWechseln': 'Switch camera',
    'fotos.keineKamera':
        'No camera available, or BitDM may not use it. You can choose photos instead.',
  },
  'de': <String, String>{
    // Plus-Menue
    'fotos.kamera': 'Foto aufnehmen',
    'fotos.auswaehlen': 'Fotos auswählen',
    'fotos.grenze':
        'Bis {grenze} je Datei. Aus Fotos nimmt BitDM Ort, Kamera und Aufnahmezeit heraus.',
    // Vorschau vor dem Senden
    'fotos.titelEins': 'Foto senden',
    'fotos.titelMehrere': '{n} Fotos senden',
    'fotos.groesseEins': '{groesse}. Bis {grenze} je Datei.',
    'fotos.groesseMehrere': 'Zusammen {groesse}. Bis {grenze} je Datei.',
    'fotos.zuGross': 'Größer als {grenze} und bleibt weg: {n}.',
    'fotos.zuGrossMarke': 'zu groß',
    'fotos.ohneOrt':
        'Ort, Kamera und Aufnahmezeit nimmt BitDM vor dem Senden heraus. Klappt das bei einem Foto nicht, fragt BitDM dich vorher.',
    'fotos.unterschrift': 'Bildunterschrift (freiwillig)',
    'fotos.unterschriftEins': 'Geht als eigene Nachricht direkt nach dem Foto.',
    'fotos.unterschriftMehrere': 'Geht als eigene Nachricht direkt nach den Fotos.',
    'fotos.entfernen': 'Weglassen',
    'fotos.ausgelassen':
        'Ließen sich nicht öffnen und bleiben weg: {n}. Liegt ein Foto nur in der Cloud, lad es erst herunter.',
    'fotos.zuViele': 'Höchstens {max} Fotos auf einmal. Weggelassen: {n}.',
    // Waehrend des Sendens (Karte "Wird geschickt")
    'fotos.stapel': 'Foto {n} von {m}',
    // Kamera
    'fotos.kameraHinweis': 'Das Foto bleibt auf dem Gerät, bis du es sendest.',
    'fotos.kameraWechseln': 'Kamera wechseln',
    'fotos.keineKamera':
        'Keine Kamera verfügbar, oder BitDM darf sie nicht benutzen. Du kannst Fotos stattdessen auswählen.',
  },
};
