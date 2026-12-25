// Texte fuer das Thema "Glas": dasselbe wie "Liquid Glass" auf Mac und iPhone (n_apple.dart),
// auf Android, Windows, Linux und im Browser. Der Name dort gehoert Apple und steht hier nicht.
//
// Jeder Schluessel beginnt mit "n_glas." und steht in 'en' UND 'de'. Die Frage dazu auf der
// Hilfeseite heisst wie die anderen dort (home/hilfe.dart).
const Map<String, Map<String, String>> texteNGlas = {
  'en': <String, String>{
    'n_glas.sub': 'Clear glass that bends what lies beneath. Follows your device’s light and dark mode.',
    'n_glas.folgt': 'Follows light and dark on your device',
    'hilfe.glas.frage': 'What is the “Glass” theme?',
    'hilfe.glas.antwort':
        'You find it in Settings under Appearance. The top bar, the message field and menus are clear glass, '
        'and your messages pass underneath. It switches between light and dark together with your device.\n\n'
        'If scrolling stutters, BitDM tries a simpler version of the glass by itself and keeps it only if that '
        'helps. Tap the theme again to start over with the full version.\n\n'
        'With high contrast turned on in your device’s settings, all surfaces are solid. In a browser, '
        '“Reduce transparency” does the same.',
  },
  'de': <String, String>{
    'n_glas.sub': 'Klares Glas, das bricht, was darunter liegt. Folgt Hell und Dunkel deines Geräts.',
    'n_glas.folgt': 'Folgt Hell und Dunkel deines Geräts',
    'hilfe.glas.frage': 'Was ist das Thema „Glas“?',
    'hilfe.glas.antwort':
        'Du findest es in den Einstellungen unter Erscheinungsbild. Kopfzeile, Schreibfeld und Menüs sind '
        'dann aus klarem Glas, und die Nachrichten laufen darunter durch. Hell und Dunkel wechseln mit '
        'deinem Gerät.\n\n'
        'Ruckelt das Rollen, probiert BitDM von selbst eine einfachere Fassung und behält sie nur, wenn es '
        'damit besser läuft. Tippst du das Thema noch einmal an, beginnt es wieder mit der vollen.\n\n'
        'Ist in deinem Gerät hoher Kontrast eingestellt, sind alle Flächen deckend. Im Browser gilt das auch '
        'für „Transparenz reduzieren“.',
  },
};
