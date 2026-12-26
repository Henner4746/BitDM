// Texte fuer das Paket "anhang" (Nachtlauf vom 22.12.2026): Anhaenge, Fotos
// und Sprachnachrichten.
//
// Jeder neue Schluessel beginnt mit "n_anhang." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('n_anhang.…') bzw. textFuer().
//
// KEIN "Telefon"/"phone" in diesen Texten: "Geraet" stimmt ueberall.
const Map<String, Map<String, String>> texteNAnhang = {
  'en': <String, String>{
    // Warum etwas nicht hinausging
    'n_anhang.leer': 'This file is empty (0 bytes). There is nothing to send.',
    'n_anhang.dateiFehler':
        'BitDM cannot read this file. It may have been moved or deleted.',
    'n_anhang.ohneKopie':
        'BitDM keeps no copy of large files. Yours is still where you picked it.',
    'n_anhang.ohneKopiePlatz':
        'BitDM has no copy of this, there was no space left. Yours is still where you picked it.',
    'n_anhang.keinPlatz': 'There is not enough free space on this device.',
    'n_anhang.teils': 'Not sent: {liste}. The rest went out.',
    'n_anhang.keins': 'Not sent: {liste}.',
    'n_anhang.rest': 'Not sent yet: {n} of {m} photos.',
    'n_anhang.grundLeer': 'empty',
    'n_anhang.grundZuGross': 'too large',
    'n_anhang.grundDatei': 'cannot be read',
    'n_anhang.undWeitere': 'and {n} more',

    // Abbrechen
    'n_anhang.wirdAbgebrochen': 'Stopping …',
    'n_anhang.holenAbbrechen': 'Stop fetching',

    // Was noch nicht hinaus ist (Karte ueber der Schreibzeile)
    'n_anhang.aufnahmeOffen': 'Voice message not sent yet ({dauer})',
    'n_anhang.aufnahmeHinweis':
        'It stays here until you send or discard it. If BitDM locks or closes, it is gone.',
    'n_anhang.dateiOffen': '“{name}” not sent yet',
    'n_anhang.fotosOffen': '{n} photos not sent yet',
    'n_anhang.dateiHinweis':
        'If BitDM locks or closes, you have to choose it again.',
    'n_anhang.wartet': 'Waiting for the other attachment. It goes out after that.',
    'n_anhang.offenSenden': 'Send now',
    'n_anhang.offenVerwerfen': 'Discard',

    // Speichern und teilen
    'n_anhang.speichern': 'Save',
    'n_anhang.kopieHinweis':
        'The copy is not encrypted. Other apps can see it, and BitDM will not delete it.',
    'n_anhang.speichernUnter': 'Save as …',
    'n_anhang.teilen': 'Share …',
    'n_anhang.gespeichert': 'Saved: {wo}',
    'n_anhang.speichernFehler': 'Saving failed. Choose another place.',
    'n_anhang.teilenFehler': 'No app on this device accepts this file.',

    // Von selbst holen (Einstellungen)
    'n_anhang.holenTitel': 'Get photos automatically',
    'n_anhang.holenHinweis':
        'Photos and voice messages up to 10 MB from your contacts, in the chat you have open. Never over Tor and never with “Nearby only”.',
    'n_anhang.holenNie': 'Never',
    'n_anhang.holenWlan': 'Wi-Fi only',
    'n_anhang.holenImmer': 'Always',

    // Sprachnachrichten
    'n_anhang.pause': 'Pause',
    'n_anhang.tempo': 'Speed {x}',
    'n_anhang.nimmtAuf': 'Recording',
    'n_anhang.sprachFehler': 'This voice message cannot be played here.',
    'n_anhang.andererSpieler':
        'Opens the audio player of your computer. BitDM itself only plays them on Android, iPhone and Mac.',
    'n_anhang.einmalNurAndroid':
        'You can only listen to this in the app for Android, iPhone or Mac.',

    // Einmal-Ansicht
    'n_anhang.einmalUnlesbar':
        'This device cannot show this image. It still counts as not viewed.',

    // Abgelaufen
    'n_anhang.anfordern': 'Ask for it again',
    'n_anhang.anforderText':
        'Can you send me this again? It is no longer on the server.',
    'n_anhang.eigenerWeg': 'The file is no longer on this device.',
  },
  'de': <String, String>{
    // Warum etwas nicht hinausging
    'n_anhang.leer': 'Diese Datei ist leer (0 Byte). Da gibt es nichts zu senden.',
    'n_anhang.dateiFehler':
        'BitDM kann diese Datei nicht lesen. Vielleicht wurde sie verschoben oder gelöscht.',
    'n_anhang.ohneKopie':
        'Von großen Dateien behält BitDM keine Kopie. Deine liegt noch dort, wo du sie ausgewählt hast.',
    'n_anhang.ohneKopiePlatz':
        'Hiervon hat BitDM keine Kopie, es war kein Platz mehr. Deine liegt noch dort, wo du sie ausgewählt hast.',
    'n_anhang.keinPlatz': 'Auf diesem Gerät ist nicht genug Platz frei.',
    'n_anhang.teils': 'Nicht gesendet: {liste}. Der Rest ist raus.',
    'n_anhang.keins': 'Nicht gesendet: {liste}.',
    'n_anhang.rest': 'Noch nicht gesendet: {n} von {m} Fotos.',
    'n_anhang.grundLeer': 'leer',
    'n_anhang.grundZuGross': 'zu groß',
    'n_anhang.grundDatei': 'nicht lesbar',
    'n_anhang.undWeitere': 'und {n} weitere',

    // Abbrechen
    'n_anhang.wirdAbgebrochen': 'Wird abgebrochen …',
    'n_anhang.holenAbbrechen': 'Holen abbrechen',

    // Was noch nicht hinaus ist (Karte ueber der Schreibzeile)
    'n_anhang.aufnahmeOffen': 'Sprachnachricht noch nicht gesendet ({dauer})',
    'n_anhang.aufnahmeHinweis':
        'Sie bleibt hier, bis du sie sendest oder verwirfst. Sperrt oder schließt BitDM, ist sie weg.',
    'n_anhang.dateiOffen': '„{name}“ noch nicht gesendet',
    'n_anhang.fotosOffen': '{n} Fotos noch nicht gesendet',
    'n_anhang.dateiHinweis':
        'Sperrt oder schließt BitDM, musst du neu auswählen.',
    'n_anhang.wartet': 'Wartet auf den anderen Anhang. Geht danach von selbst raus.',
    'n_anhang.offenSenden': 'Jetzt senden',
    'n_anhang.offenVerwerfen': 'Verwerfen',

    // Speichern und teilen
    'n_anhang.speichern': 'Speichern',
    'n_anhang.kopieHinweis':
        'Die Kopie ist nicht verschlüsselt. Andere Apps können sie sehen, und BitDM löscht sie nicht.',
    'n_anhang.speichernUnter': 'Speichern unter …',
    'n_anhang.teilen': 'Teilen …',
    'n_anhang.gespeichert': 'Gespeichert: {wo}',
    'n_anhang.speichernFehler': 'Speichern ging nicht. Wähl einen anderen Ort.',
    'n_anhang.teilenFehler': 'Keine App auf diesem Gerät nimmt diese Datei an.',

    // Von selbst holen (Einstellungen)
    'n_anhang.holenTitel': 'Fotos von selbst holen',
    'n_anhang.holenHinweis':
        'Fotos und Sprachnachrichten bis 10 MB von deinen Kontakten, in der Unterhaltung, die du offen hast. Nie über Tor und nie bei „Nur in der Nähe“.',
    'n_anhang.holenNie': 'Nie',
    'n_anhang.holenWlan': 'Nur WLAN',
    'n_anhang.holenImmer': 'Immer',

    // Sprachnachrichten
    'n_anhang.pause': 'Anhalten',
    'n_anhang.tempo': 'Tempo {x}',
    'n_anhang.nimmtAuf': 'Nimmt auf',
    'n_anhang.sprachFehler': 'Diese Sprachnachricht lässt sich hier nicht abspielen.',
    'n_anhang.andererSpieler':
        'Öffnet den Audio-Player deines Computers. BitDM selbst spielt sie nur auf Android, iPhone und Mac ab.',
    'n_anhang.einmalNurAndroid':
        'Anhören geht nur in der App für Android, iPhone oder Mac.',

    // Einmal-Ansicht
    'n_anhang.einmalUnlesbar':
        'Dieses Gerät kann das Bild nicht zeigen. Es gilt weiter als nicht angesehen.',

    // Abgelaufen
    'n_anhang.anfordern': 'Nochmal anfordern',
    'n_anhang.anforderText':
        'Schickst du mir das noch einmal? Auf dem Server ist es schon weg.',
    'n_anhang.eigenerWeg': 'Die Datei ist nicht mehr auf diesem Gerät.',
  },
};
