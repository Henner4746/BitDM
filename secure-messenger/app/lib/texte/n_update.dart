// Texte des Updaters (home/update_karte.dart, core/update/).
//
// Jeder neue Schluessel beginnt mit "n_update." und steht in 'en' UND 'de'.
// Platzhalter: {neu}, {alt}, {p}, {grund}, {groesse}.
const Map<String, Map<String, String>> texteNUpdate = {
  'en': <String, String>{
    'n_update.titel': 'Updates',
    'n_update.nichts': 'When there is a new version, it shows up here and above your chats.',
    'n_update.verfuegbar': 'BitDM {neu} is available.',
    'n_update.laden': 'Download',
    'n_update.laedt': 'Downloading BitDM {neu}, {p}%.',
    'n_update.mangel_netz': 'The download didn’t work. Try again later.',
    'n_update.mangel_platz': 'There isn’t enough free space on this device.',
    'n_update.bereit': 'BitDM {neu} is ready. The restart takes a few seconds.',
    'n_update.neuStarten': 'Restart',
    'n_update.richtetEin': 'Updating BitDM',
    'n_update.fertig': 'BitDM is now {neu}.',
    'n_update.misslungen':
        'The update to {neu} didn’t work. You still have {alt}, and nothing is lost.',
    'n_update.verworfen':
        'BitDM couldn’t verify the new version. It was deleted, and you still have {alt}.',
    // Der Schalter
    'n_update.schalter': 'Update automatically',
    'n_update.schalterSub':
        'BitDM downloads new versions from our server, never over Tor. Nothing is installed until you choose “Restart”.',
    // Warum gerade nicht
    'n_update.besetzt': 'Not right now: {grund}. Try again in a moment.',
    'n_update.grund_aufnahme': 'a recording is running',
    'n_update.grund_bearbeitung': 'you are editing a message',
    'n_update.grund_versand': 'something is still being sent or waiting above the message field',
    'n_update.grund_holt': 'a file is being downloaded',
    'n_update.grund_sicherung': 'a backup is being saved or restored',
    'n_update.grund_wallet': 'your wallet is sending',
    'n_update.grund_geraet': 'a device is being added',
    'n_update.grund_fernloeschung': 'a remote wipe is running',
    // Android
    'n_update.androidTitel': 'Download BitDM {neu}?',
    'n_update.androidFrage':
        'BitDM downloads the new version straight from our server ({groesse}). It doesn’t come from F-Droid and isn’t checked there. BitDM verifies our signature, then Android asks whether you want to install it.',
    'n_update.androidBereit':
        'BitDM {neu} is downloaded and verified. Android will ask you once more and close BitDM. Open it again afterwards.',
    'n_update.installieren': 'Install',
    // Mac
    'n_update.macBereit': 'BitDM {neu} is downloaded and verified. “Open package” quits BitDM, the rest is up to you:',
    'n_update.macSchritte':
        '1. Drag BitDM into “Applications” and choose “Replace”.\n2. Open BitDM. If your Mac refuses: System Settings › Privacy & Security › “Open Anyway”.\n3. If it asks about the keychain: enter your Mac password and choose “Always Allow”.',
    'n_update.macOeffnen': 'Open package',
  },
  'de': <String, String>{
    'n_update.titel': 'Updates',
    'n_update.nichts': 'Gibt es eine neue Fassung, steht das hier und über deinen Chats.',
    'n_update.verfuegbar': 'BitDM {neu} ist verfügbar.',
    'n_update.laden': 'Laden',
    'n_update.laedt': 'BitDM {neu} wird geladen, {p} %.',
    'n_update.mangel_netz': 'Das Laden hat nicht geklappt. Versuch es später noch einmal.',
    'n_update.mangel_platz': 'Auf diesem Gerät ist nicht genug Platz frei.',
    'n_update.bereit': 'BitDM {neu} ist bereit. Der Neustart dauert ein paar Sekunden.',
    'n_update.neuStarten': 'Neu starten',
    'n_update.richtetEin': 'BitDM wird aktualisiert',
    'n_update.fertig': 'BitDM ist jetzt {neu}.',
    'n_update.misslungen':
        'Das Update auf {neu} hat nicht geklappt. Du hast weiter {alt}, und alles ist noch da.',
    'n_update.verworfen':
        'Die neue Fassung ließ sich nicht prüfen. BitDM hat sie gelöscht und bleibt bei {alt}.',
    // Der Schalter
    'n_update.schalter': 'Von selbst aktualisieren',
    'n_update.schalterSub':
        'BitDM lädt neue Fassungen von unserem Server, nie über Tor. Eingerichtet wird erst, wenn du „Neu starten“ wählst.',
    // Warum gerade nicht
    'n_update.besetzt': 'Gerade geht das nicht: {grund}. Versuch es gleich noch einmal.',
    'n_update.grund_aufnahme': 'eine Aufnahme läuft',
    'n_update.grund_bearbeitung': 'du bearbeitest eine Nachricht',
    'n_update.grund_versand': 'etwas wird noch gesendet oder wartet über dem Schreibfeld',
    'n_update.grund_holt': 'eine Datei wird geholt',
    'n_update.grund_sicherung': 'eine Sicherung wird erstellt oder eingespielt',
    'n_update.grund_wallet': 'deine Wallet sendet',
    'n_update.grund_geraet': 'ein Gerät kommt gerade dazu',
    'n_update.grund_fernloeschung': 'eine Fernlöschung läuft',
    // Android
    'n_update.androidTitel': 'BitDM {neu} laden?',
    'n_update.androidFrage':
        'BitDM lädt die neue Fassung direkt von unserem Server ({groesse}). Sie kommt nicht aus F-Droid und wird dort nicht geprüft. BitDM prüft unsere Unterschrift, danach fragt Android, ob du sie installieren willst.',
    'n_update.androidBereit':
        'BitDM {neu} ist geladen und geprüft. Android fragt noch einmal nach und schließt BitDM dabei. Öffne es danach wieder.',
    'n_update.installieren': 'Installieren',
    // Mac
    'n_update.macBereit': 'BitDM {neu} ist geladen und geprüft. „Paket öffnen“ beendet BitDM, den Rest machst du:',
    'n_update.macSchritte':
        '1. Zieh BitDM in „Programme“ und wähle „Ersetzen“.\n2. Öffne BitDM. Will der Mac es nicht öffnen: Systemeinstellungen › Datenschutz & Sicherheit › „Dennoch öffnen“.\n3. Fragt er nach dem Schlüsselbund: Mac-Passwort eingeben und „Immer erlauben“.',
    'n_update.macOeffnen': 'Paket öffnen',
  },
};
