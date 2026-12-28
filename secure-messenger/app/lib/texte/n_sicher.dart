// Texte zu Schluesselspeicher, alten Daten, Wallet und Tor beim ersten Start
// (Nachttest vom 22.12.2026).
//
// KEIN "Telefon"/"phone" in diesen Texten (siehe einstieg.dart): "Geraet"
// stimmt ueberall.
const Map<String, Map<String, String>> texteNSicher = {
  'en': <String, String>{
    // Startbildschirm und die Frage vor "Identität erstellen".
    'n_sicher.alteDaten':
        'Encrypted messages are still here: your twelve words open them again.',
    'n_sicher.alteDatenTitel': 'Old messages found',
    'n_sicher.alteDatenFrage':
        'There are still messages here that your twelve words can open. If you start over, '
            'they are deleted for good.',
    'n_sicher.alteDatenLoeschen': 'Delete and start fresh',
    'n_sicher.mitWoertern': 'Open with twelve words',

    // Der Bildschirm "Wiederherstellen".
    'n_sicher.alteDatenWoerter':
        'Encrypted messages are still here: if they belong to your twelve words, they open again.',
    'n_sicher.fremdeDatenTitel': 'These words do not fit',
    'n_sicher.fremdeDatenFrage':
        'These twelve words do not open the messages on this device. If you go on, they '
            'are deleted for good.',
    'n_sicher.woerterPruefen': 'Check the words',
    'n_sicher.fremdeDatenWeiter': 'Go on and delete',
    'n_sicher.fremdeDatenPruefen':
        'These words do not open the messages here. Nothing was deleted. Compare them '
            'with your note.',
    'n_sicher.ordnerFest':
        'BitDM cannot change a file. Your messages are still here. Restart the device '
            'and try again.',

    // Der Ausweg, wenn der Schlüsselspeicher dauerhaft nicht aufgeht.
    'n_sicher.speicherAusweg':
        'Your 12 words get you back in, and your messages stay. The wallet needs its '
            'own words.',
    'n_sicher.ohneWoerter': 'I do not have the words',
    'n_sicher.neuAnfangenTitel': 'Start over?',
    'n_sicher.neuAnfangenFrage':
        'Restart the device first. If you start over, identity, messages and wallet '
            'are deleted here for good.',
    'n_sicher.neuAnfangenJa': 'Delete everything',
    'n_sicher.neuAnfangenFehler':
        'That did not work either. Restart the device. On Android you can also clear '
            'the storage of BitDM.',

    // Wallet.
    'n_sicher.walletUnlesbar':
        'The wallet does not open right now. Nothing was deleted. Restart the device '
            'and try again.',
    'n_sicher.walletNichtGeloescht':
        'The wallet is still here, deleting did not work. Check the free space and try '
            'again.',
    'n_sicher.walletNahbereich': '"Nearby only" is on, so the wallet does not ask any server.',

    // Startbildschirm, wenn "Über Tor verbinden" angehakt ist.
    'n_sicher.torBeimStart':
        'Tor has to be running on this device, on Android with the Orbot app.',
  },
  'de': <String, String>{
    'n_sicher.alteDaten':
        'Hier liegen noch verschlüsselte Nachrichten, deine zwölf Wörter öffnen sie wieder.',
    'n_sicher.alteDatenTitel': 'Alte Nachrichten gefunden',
    'n_sicher.alteDatenFrage':
        'Hier liegen noch Nachrichten, die deine zwölf Wörter wieder öffnen. Fängst du '
            'neu an, sind sie endgültig gelöscht.',
    'n_sicher.alteDatenLoeschen': 'Löschen und neu anfangen',
    'n_sicher.mitWoertern': 'Mit zwölf Wörtern öffnen',

    'n_sicher.alteDatenWoerter':
        'Hier liegen noch Nachrichten: Gehören sie zu deinen zwölf Wörtern, gehen sie wieder auf.',
    'n_sicher.fremdeDatenTitel': 'Diese Wörter passen nicht',
    'n_sicher.fremdeDatenFrage':
        'Diese zwölf Wörter öffnen die Nachrichten auf diesem Gerät nicht. Machst du '
            'weiter, werden sie endgültig gelöscht.',
    'n_sicher.woerterPruefen': 'Wörter prüfen',
    'n_sicher.fremdeDatenWeiter': 'Weiter und löschen',
    'n_sicher.fremdeDatenPruefen':
        'Diese Wörter öffnen die Nachrichten hier nicht. Gelöscht wurde nichts. '
            'Vergleiche sie mit deiner Notiz.',
    'n_sicher.ordnerFest':
        'BitDM kann eine Datei nicht ändern. Deine Nachrichten sind noch da. Starte '
            'das Gerät neu und versuch es noch einmal.',

    'n_sicher.speicherAusweg':
        'Mit deinen 12 Wörtern kommst du wieder hinein, deine Nachrichten bleiben. Die '
            'Wallet braucht ihre eigenen.',
    'n_sicher.ohneWoerter': 'Ich habe die Wörter nicht',
    'n_sicher.neuAnfangenTitel': 'Neu anfangen?',
    'n_sicher.neuAnfangenFrage':
        'Starte das Gerät zuerst neu. Fängst du neu an, sind Identität, Nachrichten '
            'und Wallet hier endgültig gelöscht.',
    'n_sicher.neuAnfangenJa': 'Alles löschen',
    'n_sicher.neuAnfangenFehler':
        'Auch das ging nicht. Starte das Gerät neu. Unter Android kannst du auch den '
            'Speicher von BitDM löschen.',

    'n_sicher.walletUnlesbar':
        'Die Wallet geht gerade nicht auf. Gelöscht wurde nichts. Starte das Gerät neu '
            'und versuch es noch einmal.',
    'n_sicher.walletNichtGeloescht':
        'Die Wallet ist noch da, das Löschen ging nicht. Prüf den freien Platz und '
            'versuch es noch einmal.',
    'n_sicher.walletNahbereich': '„Nur in der Nähe“ ist an, deshalb fragt die Wallet keinen Server.',

    'n_sicher.torBeimStart':
        'Dafür muss Tor auf diesem Gerät laufen, auf Android mit der App Orbot.',
  },
};
