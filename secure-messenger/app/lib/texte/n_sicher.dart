// Texte zu Schluesselspeicher, alten Daten, Wallet und Tor beim ersten Start
// (Nachttest vom 22.12.2026).
//
// KEIN "Telefon"/"phone" in diesen Texten (siehe einstieg.dart): "Geraet"
// stimmt ueberall.
const Map<String, Map<String, String>> texteNSicher = {
  'en': <String, String>{
    // Startbildschirm und die Frage vor "Identität erstellen".
    'n_sicher.alteDaten':
        'There are still encrypted messages on this device. Your 12 words open them again.',
    'n_sicher.alteDatenTitel': 'Old messages found',
    'n_sicher.alteDatenFrage':
        'There are still encrypted messages on this device. With your 12 words you get them back.\n\nIf you start fresh, they are deleted. This cannot be undone.',
    'n_sicher.alteDatenLoeschen': 'Delete and start fresh',
    'n_sicher.mitWoertern': 'Open with 12 words',

    // Der Bildschirm "Wiederherstellen".
    'n_sicher.alteDatenWoerter':
        'There are still encrypted messages on this device. If they belong to your 12 words, they will be back afterwards.',
    'n_sicher.fremdeDatenTitel': 'These words do not fit',
    'n_sicher.fremdeDatenFrage':
        'These 12 words do not open the messages on this device. Check them once more.\n\nDo they belong to another identity? Then you can go on. The old messages on this device are deleted.',
    'n_sicher.woerterPruefen': 'Check the words',
    'n_sicher.fremdeDatenWeiter': 'Go on and delete',
    'n_sicher.fremdeDatenPruefen':
        'These words do not open the messages on this device. Compare them with your note. Nothing was deleted.',
    'n_sicher.ordnerFest':
        'BitDM cannot change a file in its own folder. Your words are correct, and your messages are still here. Try again. If it does not help, restart the device.',

    // Der Ausweg, wenn der Schlüsselspeicher dauerhaft nicht aufgeht.
    'n_sicher.speicherAusweg':
        'Still not working after a restart? Your 12 words let you back in, and your messages on this device stay. If you use the wallet, you then need its own 12 words too.',
    'n_sicher.ohneWoerter': 'I do not have the words',
    'n_sicher.neuAnfangenTitel': 'Start over?',
    'n_sicher.neuAnfangenFrage':
        'Restart the device first. Often it works again after that.\n\nIf you start over, your identity, your messages and the wallet on this device are deleted for good.',
    'n_sicher.neuAnfangenJa': 'Delete everything',
    'n_sicher.neuAnfangenFehler':
        'That did not work either. Restart the device and try again. On Android you can also open the settings, choose BitDM under Apps and clear its storage.',

    // Wallet.
    'n_sicher.walletUnlesbar':
        'The wallet on this device cannot be opened right now. Nothing was deleted. Try again, or restart the device.\n\nIf it stays like this, you can delete it and set it up again with its own 12 words.',
    'n_sicher.walletNichtGeloescht':
        'The wallet could not be deleted and is still here. Check that your device still has free space, then try again. If that does not help, restart the device.',
    'n_sicher.walletNahbereich':
        '“Nearby only” is on, so the wallet asks no server. Turn it off in the settings to see your balance and to send.',

    // Startbildschirm, wenn "Über Tor verbinden" angehakt ist.
    'n_sicher.torBeimStart':
        'BitDM then uses Tor from the very first connection. Tor has to be running on this device, on Android with the Orbot app.',
  },
  'de': <String, String>{
    'n_sicher.alteDaten':
        'Auf diesem Gerät liegen noch verschlüsselte Nachrichten. Mit deinen 12 Wörtern gehen sie wieder auf.',
    'n_sicher.alteDatenTitel': 'Alte Nachrichten gefunden',
    'n_sicher.alteDatenFrage':
        'Auf diesem Gerät liegen noch verschlüsselte Nachrichten. Mit deinen 12 Wörtern bekommst du sie zurück.\n\nFängst du neu an, werden sie gelöscht. Das lässt sich nicht rückgängig machen.',
    'n_sicher.alteDatenLoeschen': 'Löschen und neu anfangen',
    'n_sicher.mitWoertern': 'Mit 12 Wörtern öffnen',

    'n_sicher.alteDatenWoerter':
        'Auf diesem Gerät liegen noch verschlüsselte Nachrichten. Gehören sie zu deinen 12 Wörtern, sind sie danach wieder da.',
    'n_sicher.fremdeDatenTitel': 'Diese Wörter passen nicht',
    'n_sicher.fremdeDatenFrage':
        'Mit diesen 12 Wörtern gehen die Nachrichten auf diesem Gerät nicht auf. Prüf sie noch einmal.\n\nGehören sie zu einer anderen Identität? Dann kannst du weitermachen. Die alten Nachrichten auf diesem Gerät werden gelöscht.',
    'n_sicher.woerterPruefen': 'Wörter prüfen',
    'n_sicher.fremdeDatenWeiter': 'Weiter und löschen',
    'n_sicher.fremdeDatenPruefen':
        'Mit diesen Wörtern gehen die Nachrichten auf diesem Gerät nicht auf. Vergleiche sie mit deiner Notiz. Gelöscht wurde nichts.',
    'n_sicher.ordnerFest':
        'BitDM kann eine Datei in seinem eigenen Ordner nicht ändern. Deine Wörter stimmen, und deine Nachrichten sind noch da. Versuch es noch einmal. Hilft das nicht, starte das Gerät neu.',

    'n_sicher.speicherAusweg':
        'Klappt es auch nach einem Neustart nicht? Mit deinen 12 Wörtern kommst du wieder hinein, und deine Nachrichten auf diesem Gerät bleiben. Nutzt du die Wallet, brauchst du danach auch ihre eigenen 12 Wörter.',
    'n_sicher.ohneWoerter': 'Ich habe die Wörter nicht',
    'n_sicher.neuAnfangenTitel': 'Neu anfangen?',
    'n_sicher.neuAnfangenFrage':
        'Starte das Gerät zuerst neu. Oft geht es danach wieder.\n\nFängst du neu an, sind deine Identität, deine Nachrichten und die Wallet auf diesem Gerät endgültig gelöscht.',
    'n_sicher.neuAnfangenJa': 'Alles löschen',
    'n_sicher.neuAnfangenFehler':
        'Auch das ging nicht. Starte das Gerät neu und versuch es noch einmal. Unter Android kannst du auch die Einstellungen öffnen, unter Apps BitDM wählen und den Speicher löschen.',

    'n_sicher.walletUnlesbar':
        'Die Wallet auf diesem Gerät geht gerade nicht auf. Gelöscht wurde nichts. Versuch es noch einmal oder starte das Gerät neu.\n\nBleibt es dabei, kannst du sie löschen und mit ihren eigenen 12 Wörtern neu einrichten.',
    'n_sicher.walletNichtGeloescht':
        'Die Wallet ließ sich nicht löschen und ist noch da. Prüf, ob auf dem Gerät noch Platz ist, und versuch es noch einmal. Hilft das nicht, starte es neu.',
    'n_sicher.walletNahbereich':
        '„Nur in der Nähe“ ist an, deshalb fragt die Wallet keinen Server. Schalte es in den Einstellungen aus, um dein Guthaben zu sehen und zu senden.',

    'n_sicher.torBeimStart':
        'BitDM nutzt Tor dann schon bei der ersten Verbindung. Dafür muss Tor auf diesem Gerät laufen, auf Android mit der App Orbot.',
  },
};
