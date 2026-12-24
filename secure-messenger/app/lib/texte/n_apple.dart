// Texte fuer iPhone und Mac (docs/APPLE.md), wo dort etwas anders ist als
// anderswo. Jeder Schluessel beginnt mit "n_apple." und steht in 'en' UND 'de'.
const Map<String, Map<String, String>> texteNApple = {
  'en': <String, String>{
    'n_apple.empfangIphone':
        'On the iPhone messages only arrive while BitDM is open on the screen. If you leave the app, iOS stops it after a few seconds. Then there is no notification either. Everything that was waiting comes in as soon as you open BitDM again.',
    'n_apple.screenshotIphone':
        'iOS gives no app a way to block screenshots. BitDM does cover its content in the app switcher.',
    'n_apple.screenshotMac':
        'Only tested from macOS 27.3 on. On this Mac, programs you allow to record the screen may see what BitDM shows.',
    'n_apple.schluesselbundIphone':
        'The iPhone keychain did not answer. BitDM keeps the key to your identity there and cannot open without it.\n\nIt only opens while the iPhone is unlocked. Try again. If it keeps failing, restart the iPhone.',
    'n_apple.schluesselbundMac':
        'The keychain of this Mac is locked, or BitDM was not allowed in. BitDM keeps the key to your identity there and cannot open without it.\n\nAfter an update macOS asks once whether BitDM may use the entry "BitDM": enter the password you use to sign in to this Mac and choose "Always Allow". Then try again.',
    'n_apple.offenText':
        'BitDM is already open in another window on this Mac. Two at once would lose messages, so this one stops here.\n\nUse the other window. If you cannot find it, quit BitDM in Activity Monitor and try again.',
    'n_apple.torIphone':
        'Everything to the relay and the attachment store goes through a Tor proxy (SOCKS5 on 127.0.0.1:{port}). Not tested on the iPhone yet. If no proxy answers there, BitDM does not connect at all instead of going around Tor.',
    'n_apple.glas': 'Liquid Glass',
    'n_apple.glasSub':
        'The sidebar, the chat header and the message bar let through what is behind the window. The chat itself stays on a calm background.',
    'n_apple.glasAusgesetzt':
        'Paused: "Reduce transparency" or "Increase contrast" is on in the accessibility settings of this Mac.',
  },
  'de': <String, String>{
    'n_apple.empfangIphone':
        'Auf dem iPhone kommen Nachrichten nur an, solange BitDM offen auf dem Bildschirm ist. Verlässt du die App, hält iOS sie nach ein paar Sekunden an. Dann gibt es auch keine Benachrichtigung. Was gewartet hat, kommt, sobald du BitDM wieder öffnest.',
    'n_apple.screenshotIphone':
        'iOS gibt keiner App ein Mittel gegen Bildschirmfotos. In der App-Übersicht verdeckt BitDM seinen Inhalt.',
    'n_apple.screenshotMac':
        'Geprüft erst ab macOS 27.3. Auf diesem Mac sehen Programme, denen du die Bildschirmaufnahme erlaubst, vielleicht, was BitDM zeigt.',
    'n_apple.schluesselbundIphone':
        'Der Schlüsselbund des iPhones hat nicht geantwortet. BitDM legt den Schlüssel deiner Identität dort ab und kann ohne ihn nicht öffnen.\n\nEr geht nur auf, solange das iPhone entsperrt ist. Versuch es noch einmal. Klappt es dauerhaft nicht, starte das iPhone neu.',
    'n_apple.schluesselbundMac':
        'Der Schlüsselbund dieses Macs ist gesperrt, oder BitDM durfte nicht hinein. BitDM legt den Schlüssel deiner Identität dort ab und kann ohne ihn nicht öffnen.\n\nNach einer neuen Fassung fragt macOS einmal, ob BitDM den Eintrag „BitDM“ benutzen darf: Gib das Passwort ein, mit dem du dich an diesem Mac anmeldest, und wähle „Immer erlauben“. Dann versuch es erneut.',
    'n_apple.offenText':
        'BitDM ist an diesem Mac schon in einem anderen Fenster offen. Mit zweien gleichzeitig gingen Nachrichten verloren, deshalb hält dieses hier an.\n\nNimm das andere Fenster. Findest du keines, beende BitDM in der Aktivitätsanzeige und versuch es noch einmal.',
    'n_apple.torIphone':
        'Alles zum Relay und ins Zwischenlager geht über einen Tor-Proxy (SOCKS5 auf 127.0.0.1:{port}). Auf dem iPhone ist das noch nicht geprüft. Antwortet dort keiner, verbindet sich BitDM gar nicht, statt an Tor vorbeizugehen.',
    'n_apple.glas': 'Liquid Glass',
    'n_apple.glasSub':
        'Seitenleiste, Kopfzeile und Eingabezeile lassen durch, was hinter dem Fenster liegt. Der Chat selbst bleibt auf ruhigem Grund.',
    'n_apple.glasAusgesetzt':
        'Ausgesetzt: In den Bedienungshilfen dieses Macs ist „Transparenz reduzieren“ oder „Kontrast erhöhen“ an.',
  },
};
