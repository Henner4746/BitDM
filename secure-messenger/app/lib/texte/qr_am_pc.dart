// Texte fuer das Paket "qr_am_pc" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "qr_am_pc." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('qr_am_pc.…') bzw. textFuer().
const Map<String, Map<String, String>> texteQrAmPc = {
  'en': <String, String>{
    'qr_am_pc.bildOeffnen': 'Open QR image',
    'qr_am_pc.keineIdInAblage':
        'The clipboard holds no BitDM ID and no invite link. Copy the whole ID or the link and try again.',
    'qr_am_pc.keinQrImBild':
        'No QR code found in this image. Try a sharper picture or a screenshot.',
    'qr_am_pc.qrOhneId': 'This QR code holds no BitDM ID.',
    'qr_am_pc.bildUnlesbar':
        'This image cannot be read here. Use a PNG or JPG.',
    'qr_am_pc.bildZuGross': 'This image is too large. Pick one under 20 MB.',
    // Ein ganzer Text oder Link stand im Feld: die ID ist herausgenommen, aber
    // noch nicht gesendet (kontakt_neu.dart, _idAusFeld).
    'qr_am_pc.idAusText':
        'The ID from the text is now in the field. Check it, then tap “Send request” again.',
  },
  'de': <String, String>{
    'qr_am_pc.bildOeffnen': 'QR-Bild öffnen',
    'qr_am_pc.keineIdInAblage':
        'In der Zwischenablage ist keine BitDM-ID und kein Einladungslink. Kopier die ganze ID oder den Link und versuch es noch mal.',
    'qr_am_pc.keinQrImBild':
        'In diesem Bild ist kein QR-Code zu finden. Versuch ein schärferes Bild oder ein Bildschirmfoto.',
    'qr_am_pc.qrOhneId': 'Dieser QR-Code enthält keine BitDM-ID.',
    'qr_am_pc.bildUnlesbar':
        'Dieses Bild lässt sich hier nicht lesen. Nimm ein PNG oder JPG.',
    'qr_am_pc.bildZuGross': 'Das Bild ist zu groß. Nimm eins unter 20 MB.',
    'qr_am_pc.idAusText':
        'Die ID aus dem Text steht jetzt im Feld. Prüf sie und tippe dann noch einmal auf „Anfrage senden“.',
  },
};
