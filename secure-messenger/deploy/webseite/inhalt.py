"""Texte der Themenseiten. Je Eintrag Deutsch und Englisch. EIN THEMA JE SEITE, kurze Saetze.

Bei jeder neuen Version: WERTE nachziehen. Die Angaben stammen aus der langen Startseite vom 26.12.2026.
"""
V = '3.1.0'
GH = f'https://github.com/Henner4746/BitDM/releases/download/v{V}/'
WERTE = {
    'apk': (f'bitdm-{V}.apk', '63 MB', 'da37e0e603387f759053c0c6ddb2910fca70954acf2ce35c463ab54ff83d1b3e'),
    'exe': (f'bitdm-windows-setup-{V}.exe', '16 MB', '95b95aea12920773eef73cb812fb98b917f8e2090ecfb28633b86a86b8677d99'),
    'zip': (f'bitdm-windows-{V}.zip', '20 MB', '12668af623e775e71987bae66241445ee5916ca167f3b648d49640e04fc42e98'),
    'dmg': (f'{GH}BitDM-{V}-mac.dmg', '34 MB', 'e9e81288bd7ffb1bad3a744530751b73afa7aa2722b9c814229a91cba90b2772'),
    'tar': (f'{GH}bitdm-linux-x64-{V}.tar.gz', '18 MB', '6c3b052afd67a1197e4176fd297609cdc2c202be1c4c753960d28afa00976f3b'),
}
ZERT = 'e325b01c08a1a679b6aac20ac9ae3ee255591b46b37dd92717f97085acc22063'
REPO = 'bitdm.net/fdroid/repo?fingerprint=7C35B6517F5E4E2D35729C15EE9AC0839930E44C773D57ED60A959CD8F1D6B85'

F, S, T, D, K, B, N = 'fakten', 'schritte', 'tabelle', 'details', 'knoepfe', 'befehl', 'nebenknoepfe'


def pruef(k, befehl):
    d, _, h = WERTE[k]
    d = d.rsplit('/', 1)[-1]
    return ((f'Prüfwert für {d}', f'Checksum for {d}'),
            (f'Er passt nur zur echten Datei:<br><code>{h}</code><br>Nachrechnen mit <code>{befehl} {d}</code>'.replace(f'{befehl} {d}', befehl.format(d)),
             f'It only matches the genuine file:<br><code>{h}</code><br>Check it with <code>{befehl.format(d)}</code>'))


# datei: (gruppe, (kurzname), (ueberschrift), (leitsatz), englische Beschreibung fuer Suchmaschinen, [bloecke])
SEITEN = {
 # ------------------------------------------------------------------ Funktionen
 'messaging-without-internet-bluetooth': ('f', ('Ohne Internet', 'Without internet'), ('Schreiben ohne Internet', 'Messaging without internet'),
  ('Zwei Android-Handys in der Nähe schreiben sich direkt über Bluetooth. Kein WLAN, kein Mobilfunk, kein Server.', 'Two Android phones close together message each other directly over Bluetooth. No Wi-Fi, no mobile data, no server.'),
  'Messaging without internet: with BitDM two Android phones nearby send end-to-end encrypted messages directly over Bluetooth. How to switch it on and what it needs.', [
  (S, [(('Vorher Kontakte werden', 'Become contacts first'), ('Das geht nur mit Internet.', 'This needs the internet.')),
       (('Auf beiden Handys einschalten', 'Switch it on on both phones'), ('Einstellungen › Verbindung › „Bluetooth benutzen“.', 'Settings › Connection › “Use Bluetooth”.')),
       (('Schreiben wie immer', 'Write as usual'), ('Fehlt das Netz, nimmt BitDM von selbst Bluetooth. Die Nachricht trägt dann die Marke „Direkt“.', 'With no network, BitDM uses Bluetooth by itself. The message is then marked “Direct”.'))]),
  (F, [(('Was ihr braucht', 'What you need'), ('Android 12, Bluetooth 5 und auf beiden Handys Version 3.0 oder neuer.', 'Android 12, Bluetooth 5 and version 3.0 or newer on both phones.')),
       (('Was nicht geht', 'What it can’t do'), ('Fotos, Dateien und neue Kontakte brauchen Internet.', 'Photos, files and new contacts need the internet.')),
       (('Deine ID bleibt geheim', 'Your ID stays hidden'), ('Dein Handy sendet nur ein Rauschen, das alle 15 Minuten wechselt. Dass ein Gerät funkt, sieht man trotzdem.', 'Your phone only sends noise that changes every 15 minutes. People can still tell that a device is transmitting.')),
       (('Ganz ohne Server', 'No server at all'), ('Mit „Nur in der Nähe“ läuft keine Nachricht mehr über einen Server.', 'With “Nearby only”, no message goes through a server any more.'))]),
  (D, [(('Wie weit reicht es?', 'How far does it reach?'), ('Gemessen haben wir zwei Meter im selben Raum: 325 Byte in 1,35 Sekunden (Juli 2026). Der Funk ist seitdem neu gebaut und auf zwei echten Handys noch nicht nachgemessen.', 'We measured two metres in the same room: 325 bytes in 1.35 seconds (July 2026). The radio part has been rebuilt since and not yet measured again on two real phones.')),
       (('Sieht man, wer in der Nähe ist?', 'Can I see who is nearby?'), ('Nein, mit Absicht. Du siehst nur an der Nachricht, welchen Weg sie nahm.', 'No, on purpose. You only see on a message which way it came.'))])]),
 'large-files': ('f', ('Große Dateien', 'Large files'), ('Dateien bis 5 GB', 'Files up to 5 GB'),
  ('Schick ganze Videos, verschlüsselt und direkt aus dem Chat.', 'Send whole videos, encrypted and straight from the chat.'),
  'Send files up to 5 GB with BitDM, end-to-end encrypted. How files are split, encrypted and deleted after 14 days.', [
  (F, [(('Reißt die Verbindung ab', 'If the connection drops'), ('BitDM schickt in Stücken von 32 MiB. Es fehlt dann nur ein Stück, nicht die ganze Datei.', 'BitDM sends in 32 MiB pieces. Only one piece is missing then, not the whole file.')),
       (('Nur ihr könnt sie öffnen', 'Only you can open them'), ('Jedes Stück hat einen eigenen Schlüssel. Den kennt der Speicher nie.', 'Each piece has its own key. The storage never learns it.')),
       (('Nach 14 Tagen weg', 'Gone after 14 days'), ('Der Speicher löscht die Datei dann von selbst. Bei euch bleibt sie.', 'The storage then deletes the file by itself. You both keep yours.')),
       (('Fotos verraten keinen Ort', 'Photos don’t reveal places'), ('BitDM entfernt vor dem Senden Ort, Kamera und Uhrzeit aus gängigen Fotos und Videos.', 'BitDM removes place, camera and time from common photos and videos before sending.'))]),
  (D, [(('Welche Formate werden gesäubert?', 'Which formats are cleaned?'), ('JPEG, PNG, WebP, HEIC, AVIF, MP4, MOV und 3GP. Andere Formate gehen unverändert hinaus.', 'JPEG, PNG, WebP, HEIC, AVIF, MP4, MOV and 3GP. Other formats are sent unchanged.')),
       (('Womit genau?', 'What exactly?'), ('AES-256-GCM. Die Nummer jedes Stücks ist mit beglaubigt, vertauschte Stücke fallen also auf.', 'AES-256-GCM. Each piece’s number is authenticated too, so swapped pieces are noticed.'))])]),
 'your-id': ('f', ('Deine ID', 'Your ID'), ('Deine ID statt deiner Nummer', 'Your ID instead of your number'),
  ('56 Zeichen, auf deinem Gerät erzeugt. Kein Konto, keine Anmeldung.', '56 characters, created on your device. No account, no sign-up.'),
  'Your BitDM ID replaces your phone number: 56 characters, created on your device, and at the same time your public key.', [
  (F, [(('So findet man dich', 'How people find you'), ('Zeig deinen QR-Code oder schick deinen Link. Ein Adressbuch lädt BitDM nie hoch.', 'Show your QR code or send your link. BitDM never uploads an address book.')),
       (('Vertippt? Fällt auf', 'Typos get noticed'), ('Eine Prüfsumme steckt mit drin. Mit einem Tippfehler wird nichts gesendet.', 'A checksum is built in. With a typo, nothing is sent.')),
       (('Die ID ist dein Schlüssel', 'Your ID is your key'), ('Ein Server kann dir deshalb keinen falschen Schlüssel unterschieben.', 'So a server can’t slip you a wrong key.')),
       (('Eigene Namen', 'Your own names'), ('Gib Kontakten Namen, wie du magst. Sie bleiben auf deinem Gerät.', 'Name your contacts as you like. The names stay on your device.'))])]),
 'groups': ('f', ('Gruppen', 'Groups'), ('Gruppen bis 20 Leute', 'Groups of up to 20'),
  ('Schreiben, abstimmen, Fotos teilen. Auch der Name der Gruppe bleibt unter euch.', 'Write, vote, share photos. Even the group’s name stays between you.'),
  'Encrypted BitDM groups for up to 20 people with polls, photos and files. The server never sees the group name.', [
  (F, [(('Umfragen', 'Polls'), ('Frag die Runde, statt Antworten zu zählen.', 'Ask the group instead of counting replies.')),
       (('Verteilerlisten', 'Broadcast lists'), ('Eine Nachricht an viele, jeder bekommt sie einzeln.', 'One message to many; each gets it separately.')),
       (('Selbstlöschend', 'Disappearing'), ('Nachrichten können nach einer Stunde, einem Tag oder einer Woche verschwinden.', 'Messages can vanish after an hour, a day or a week.')),
       (('Keine Anrufe', 'No calls'), ('BitDM kann nicht telefonieren. Sprachnachrichten gehen auf Android.', 'BitDM can’t make calls. Voice messages work on Android.'))])]),
 # ------------------------------------------------------------------ Sicherheit
 'encryption': ('s', ('Verschlüsselung', 'Encryption'), ('Nur ihr könnt mitlesen', 'Only you can read it'),
  ('Jede Nachricht wird auf deinem Gerät verschlüsselt und erst beim Empfänger wieder lesbar.', 'Every message is encrypted on your device and only readable again at the other end.'),
  'How BitDM encrypts: the Signal protocol through Signal’s own open library libsignal, a new key per message, and a safety number to compare.', [
  (F, [(('Signals Technik', 'Signal’s technology'), ('BitDM benutzt libsignal, die offene Bibliothek von Signal.', 'BitDM uses libsignal, Signal’s open library.')),
       (('Jede Nachricht ein neuer Schlüssel', 'A new key per message'), ('Wer heute einen Schlüssel stiehlt, kann damit nicht lesen, was du gestern geschrieben hast.', 'Someone who steals a key today can’t use it to read what you wrote yesterday.')),
       (('Selbst nachprüfen', 'Check it yourselves'), ('Vergleicht die 60-stellige Prüfnummer. Ist sie gleich, sitzt niemand dazwischen.', 'Compare the 60-digit safety number. If it matches, nobody is in between.')),
       (('Offener Quellcode', 'Open source'), ('App und Server liegen auf <a href="https://github.com/Henner4746/BitDM">GitHub</a>. Jeder kann nachsehen.', 'App and server are on <a href="https://github.com/Henner4746/BitDM">GitHub</a>. Anyone can check.'))]),
  (T, [(('Aufbau der Sitzung', 'Session setup'), 'PQXDH: X3DH (Curve25519) + Kyber-1024'), (('Laufendes Gespräch', 'Ongoing chat'), 'Double Ratchet'), (('Nachricht', 'Message'), 'AES-256-CBC + HMAC-SHA256'),
       (('Unterschriften', 'Signatures'), 'XEdDSA'), (('Auffüllen der Länge', 'Length padding'), ('Vielfache von 256 Byte', 'Multiples of 256 bytes')), (('Datenbank auf dem Gerät', 'Database on the device'), 'ChaCha20-Poly1305')])]),
 'what-the-server-sees': ('s', ('Was der Server sieht', 'What the server sees'), ('Was der Server sieht', 'What the server sees'),
  ('Deine Texte nicht. Dass du schreibst, schon.', 'Not your texts. But it does see that you write.'),
  'What the BitDM server can see and what it can’t: no content, no names, but IDs, times, sizes and IP addresses.', [
  (T, [(('Inhalt der Nachricht', 'Message content'), ('unsichtbar', 'hidden')), (('Namen deiner Kontakte und Gruppen', 'Names of your contacts and groups'), ('unsichtbar', 'hidden')), (('Genaue Länge', 'Exact length'), ('unsichtbar', 'hidden')),
       (('Wer wem schreibt (als ID)', 'Who writes to whom (as IDs)'), ('sichtbar', 'visible')), (('Wann, und ungefähr wie viel', 'When, and roughly how much'), ('sichtbar', 'visible')), (('Deine IP-Adresse', 'Your IP address'), ('sichtbar', 'visible')), (('Wie viele Geräte du hast', 'How many devices you have'), ('sichtbar', 'visible'))]),
  (F, [(('Weniger zeigen', 'Show less'), ('Mit Tor bleibt deine IP-Adresse verborgen, über Bluetooth der ganze Weg.', 'Tor hides your IP address, Bluetooth avoids the server altogether.')),
       (('Selbst betreiben', 'Run your own'), ('Du kannst deinen <a href="docs.html">eigenen Server</a> nehmen.', 'You can use <a href="docs.html">your own server</a>.')),
       (('Im Einzelnen', 'In detail'), ('Was wie lange gespeichert wird, steht im <a href="privacy.html">Datenschutz</a>.', 'What is stored for how long is in the <a href="privacy.html">privacy policy</a>.'))])]),
 'twelve-words': ('s', ('Zwölf Wörter', 'Twelve words'), ('Zwölf Wörter bringen dich zurück', 'Twelve words bring you back'),
  ('Schreib sie auf Papier. Mit ihnen holst du deine ID auf jedes neue Gerät.', 'Write them on paper. With them you get your ID back on any new device.'),
  'BitDM has no account and no password reset. Twelve words restore your identity on a new device. How to keep them safe.', [
  (F, [(('Es gibt keinen anderen Weg', 'There is no other way'), ('Ohne die Wörter kann dir niemand helfen, auch wir nicht.', 'Without the words nobody can help you, not even we.')),
       (('Zeig sie niemandem', 'Show them to nobody'), ('Wer sie kennt, kann sich als du ausgeben und deine Geräte abmelden.', 'Whoever knows them can pose as you and sign out your devices.')),
       (('Nachrichten sind extra', 'Messages are separate'), ('Die Wörter bringen deine ID zurück. Für den Verlauf brauchst du eine Sicherung.', 'The words bring back your ID. For your history you need a backup.')),
       (('Aufteilen geht auch', 'You can split them'), ('Gib Teile an Vertraute. Zum Beispiel reichen dann zwei von drei.', 'Give parts to people you trust. Two of three can be enough, for example.'))]),
  (D, [(('Wie entsteht daraus der Schlüssel?', 'How do they become a key?'), ('Nach BIP39 (PBKDF2-HMAC-SHA512, 2048 Runden), danach leitet HKDF-SHA256 getrennte Schlüssel ab.', 'With BIP39 (PBKDF2-HMAC-SHA512, 2048 rounds); HKDF-SHA256 then derives separate keys.'))])]),
 'lost-phone': ('s', ('Handy verloren', 'Lost phone'), ('Handy weg? So geht es weiter', 'Phone gone? What to do'),
  ('Mit deinen zwölf Wörtern bist du auf einem neuen Gerät schnell wieder da.', 'With your twelve words you’re quickly back on a new device.'),
  'Lost your phone? Restore your BitDM identity with twelve words and sign out the old device.', [
  (S, [(('BitDM neu installieren', 'Install BitDM again'), ('Auf irgendeinem Gerät.', 'On any device.')), (('Zwölf Wörter eingeben', 'Enter the twelve words'), ('Deine ID ist wieder da.', 'Your ID is back.')),
       (('Altes Gerät abmelden', 'Sign out the old device'), ('Einstellungen › Identität & Geräte. Es bekommt danach nichts mehr.', 'Settings › Identity & devices. It receives nothing after that.'))]),
  (F, [(('War es entsperrt?', 'Was it unlocked?'), ('Oder lagen die Wörter dabei? Dann leg eine neue Identität an.', 'Or were the words with it? Then create a new identity.')),
       (('Aus der Ferne löschen', 'Wipe it remotely'), ('Das geht, wenn du es <a href="remote-wipe.html">vorher eingerichtet</a> hast.', 'This works if you <a href="remote-wipe.html">set it up beforehand</a>.'))])]),
 'panic-word': ('s', ('Panik-Wort', 'Panic word'), ('Ein Wort löscht deine BitDM-Daten', 'One word erases your BitDM data'),
  ('Tipp es statt des Passworts ein, und BitDM löscht still seine Daten auf diesem Gerät. Andere Apps und deine Fotos bleiben.', 'Type it instead of your password and BitDM silently erases its data on this device. Other apps and your photos stay.'),
  'The BitDM panic word: typed instead of the password, it silently erases all BitDM messages, contacts and keys on the device.', [
  (F, [(('Einrichten', 'Set it up'), ('In den Einstellungen. Nimm ein Wort, das du nie aus Versehen tippst.', 'In the settings. Pick a word you’d never type by accident.')),
       (('Niemand merkt es', 'Nobody notices'), ('Keine Rückfrage, keine Meldung. BitDM sieht danach aus wie frisch installiert.', 'No question, no message. BitDM then looks freshly installed.')),
       (('Nicht zurückzuholen', 'Can’t be undone'), ('Die Schlüssel sind weg. Lesen kann die Daten danach niemand mehr.', 'The keys are gone. Nobody can read the data after that.')),
       (('Deine ID bleibt dir', 'You keep your ID'), ('Mit den <a href="twelve-words.html">zwölf Wörtern</a> holst du sie woanders zurück.', 'With the <a href="twelve-words.html">twelve words</a> you get it back elsewhere.'))])]),
 'remote-wipe': ('s', ('Fernlöschung', 'Remote wipe'), ('Freunde können für dich löschen', 'Friends can wipe it for you'),
  ('Ist dein Handy weg, lösen Menschen, denen du vertraust, gemeinsam die Löschung aus.', 'If your phone is gone, people you trust trigger the wipe together.'),
  'BitDM remote wipe: trusted contacts can together erase your lost phone. How it works and when it doesn’t.', [
  (S, [(('Vertraute wählen', 'Choose people'), ('Du legst fest, wie viele es braucht, etwa zwei von drei.', 'You decide how many it takes, two of three for example.')),
       (('Codewort verabreden', 'Agree on a code word'), ('Sag es ihnen persönlich. Sie schicken es dir im Notfall als Nachricht.', 'Tell them in person. In an emergency they send it to you as a message.')),
       (('Zehn Minuten Frist', 'Ten minutes’ grace'), ('Danach sind die BitDM-Daten auf dem Handy weg. Abbrechen kannst nur du, indem du entsperrst.', 'Then the BitDM data on the phone is gone. Only you can stop it, by unlocking.'))]),
  (F, [(('Wichtig', 'Important'), ('Es klappt nur, solange das Handy online und BitDM darauf entsperrt ist.', 'It only works while the phone is online and BitDM on it is unlocked.'))])]),
 'app-lock': ('s', ('App-Sperre', 'App lock'), ('BitDM extra abschließen', 'Lock BitDM separately'),
  ('Auch wer dein entsperrtes Handy in der Hand hält, kommt nicht an deine Chats.', 'Even someone holding your unlocked phone can’t get to your chats.'),
  'Lock BitDM with a fingerprint, device lock, app password or a hardware security key.', [
  (F, [(('Fingerabdruck oder Gesicht', 'Fingerprint or face'), ('Am schnellsten, auf Android.', 'The quickest way, on Android.')), (('App-Passwort', 'App password'), ('Geht auf jedem Gerät, auch am PC und im Browser.', 'Works on every device, also on a PC and in the browser.')),
       (('Sicherheitsschlüssel', 'Security key'), ('Etwa ein YubiKey, per NFC oder Kabel. Nur auf Android.', 'A YubiKey for example, over NFC or cable. Android only.')),
       (('Jeder Weg öffnet allein', 'Each one opens alone'), ('Richte nur ein, was du wirklich nutzen willst.', 'Only set up what you really want to use.'))])]),
 'screenshot-protection': ('s', ('Screenshot-Schutz', 'Screenshot protection'), ('Unsichtbar in Aufnahmen', 'Hidden from recordings'),
  ('Teilst du den Bildschirm, sehen die anderen dein BitDM nicht.', 'When you share your screen, others don’t see your BitDM.'),
  'BitDM hides its window from screenshots, recordings and streams, also in Discord, OBS and Teams (Android and Windows).', [
  (F, [(('Auf Android', 'On Android'), ('Bildschirmfotos und Aufnahmen bleiben schwarz.', 'Screenshots and recordings stay black.')), (('Auf Windows', 'On Windows'), ('Das Fenster fehlt einfach, auch in Discord, OBS und Teams.', 'The window is simply missing, also in Discord, OBS and Teams.')),
       (('Im Browser', 'In the browser'), ('Eine Webseite kann das nicht.', 'A website can’t do this.')), (('Eine Grenze', 'One limit'), ('Wer den Bildschirm abfotografiert, bekommt trotzdem ein Bild.', 'Someone who photographs your screen still gets a picture.'))])]),
 # ------------------------------------------------------------------ Hilfe
 'faq': ('h', ('Häufige Fragen', 'Questions'), ('Häufige Fragen', 'Frequently asked questions'),
  ('Kurz gefragt, kurz geantwortet.', 'Short questions, short answers.'),
  'Frequently asked questions about BitDM, the free open-source messenger without a phone number.', [
  (D, [(('Was ist BitDM?', 'What is BitDM?'), ('BitDM ist ein kostenloser, quelloffener Messenger mit Ende-zu-Ende-Verschlüsselung. Du brauchst weder Telefonnummer noch E-Mail.', 'BitDM is a free, open-source messenger with end-to-end encryption. You need neither a phone number nor an e-mail address.')),
       (('Was kostet BitDM?', 'What does BitDM cost?'), ('Nichts. Keine Werbung, kein Tracking, kein Abo. <a href="free.html">Wie das geht</a>', 'Nothing. No ads, no tracking, no subscription. <a href="free.html">How that works</a>')),
       (('Ist es eine Alternative zu WhatsApp, Signal oder Threema?', 'Is it an alternative to WhatsApp, Signal or Threema?'), ('Für den Alltag ja. Die Unterschiede stehen im <a href="vs.html">Vergleich</a>.', 'For everyday use, yes. The <a href="vs.html">comparison</a> shows the differences.')),
       (('Können meine Freunde mitmachen?', 'Can my friends join?'), ('Schick ihnen deinen Link aus der App. Sie brauchen BitDM auf dem Handy, am PC oder im Browser.', 'Send them your link from the app. They need BitDM on their phone, PC or in the browser.')),
       (('Geht BitDM auf mehreren Geräten?', 'Does BitDM work on several devices?'), ('Ja, auf bis zu fünf.', 'Yes, on up to five.')),
       (('Wurde BitDM geprüft?', 'Has BitDM been audited?'), ('Nur von uns selbst. Ein unabhängiges Audit gibt es noch nicht.', 'Only by ourselves. There is no independent audit yet.')),
       (('Warum kommen Nachrichten manchmal später?', 'Why do messages sometimes arrive late?'), ('Auf Android sieht BitDM ab Werk alle 15 Minuten nach. Schneller stellst du es unter Einstellungen › Meldungen & Empfang. Im Browser muss der Tab offen sein, oder du schaltest dort „Melden, wenn BitDM geschlossen ist“ ein.', 'On Android, BitDM checks every 15 minutes by default. Make it faster under Settings › Notifications & receiving. In the browser, keep the tab open or switch on “Notify me while BitDM is closed”.')),
       (('Was bedeuten die Häkchen?', 'What do the ticks mean?'), ('Uhr: wartet noch. Ein Haken: gesendet. Zwei: angekommen. Zwei im gefüllten Feld: gelesen.', 'Clock: still waiting. One tick: sent. Two: arrived. Two in a filled box: read.')),
       (('Wie werde ich jemanden los?', 'How do I get rid of someone?'), ('Halte den Chat in der Liste gedrückt und wähle „Blockieren“.', 'Press and hold the chat in the list and choose “Block”.')),
       (('Wie lösche ich alles?', 'How do I delete everything?'), ('Einstellungen, ganz unten: „Panik-Modus“. Ein Konto, das übrig bliebe, gibt es nicht.', 'Settings, at the very bottom: “Panic mode”. There is no account left behind.')),
       (('Wer steckt dahinter?', 'Who is behind it?'), ('Ein unabhängiges Open-Source-Projekt aus Deutschland. App und Server liegen unter AGPL-3.0 auf <a href="https://github.com/Henner4746/BitDM">GitHub</a>.', 'An independent open-source project from Germany. App and server are on <a href="https://github.com/Henner4746/BitDM">GitHub</a> under AGPL-3.0.')),
       (('Hat BitDM etwas mit BiT DMS, BITE oder Bitmanagement zu tun?', 'Is BitDM related to BiT DMS, BITE or Bitmanagement?'), ('Nein. Die Namen ähneln sich nur. BitDM ist ein Messenger und hat mit diesen Firmen nichts zu tun.', 'No. Only the names are similar. BitDM is a messenger and has nothing to do with those companies.'))]), ('suche', ('Nicht dabei? Durchsuche alle Seiten.', 'Not here? Search all pages.'))]),
 'limits': ('h', ('Was BitDM nicht kann', 'What BitDM can’t do'), ('Was BitDM nicht kann', 'What BitDM can’t do'),
  ('Damit du es vorher weißt.', 'So you know beforehand.'),
  'The limits of BitDM: no calls, groups of up to 20, visible metadata, no password reset.', [
  (F, [(('Keine Anrufe', 'No calls'), ('BitDM ist zum Schreiben da.', 'BitDM is for writing.')), (('Gruppen bis 20', 'Groups of up to 20'), ('Größere gibt es nicht.', 'There are no larger ones.')),
       (('Der Server sieht, wer wann schreibt', 'The server sees who writes when'), ('Nur nicht, was. <a href="what-the-server-sees.html">Mehr dazu</a>.', 'Just not what. <a href="what-the-server-sees.html">More</a>.')),
       (('Kein Zurücksetzen', 'No reset'), ('Ohne die zwölf Wörter ist deine ID verloren.', 'Without the twelve words your ID is lost.')),
       (('Der Passwortmanager bleibt', 'Your password manager keeps it'), ('Hast du die zwölf Wörter dort gespeichert, löscht BitDM den Eintrag nie mit, auch nicht mit dem Panik-Wort.', 'If you saved the twelve words there, BitDM never deletes that entry, not even with the panic word.')),
       (('Ein Server für alle', 'One server for everyone'), ('Mit einem <a href="docs.html">eigenen Server</a> erreichst du nur Leute am selben Server.', 'With <a href="docs.html">your own server</a> you only reach people on the same server.')), (('Kein Audit', 'No audit'), ('Unabhängig geprüft ist BitDM noch nicht.', 'BitDM hasn’t been audited independently yet.')),
       (('Kein App Store, kein Google Play', 'No App Store, no Google Play'), ('BitDM gibt es hier, auf GitHub und über unser F-Droid-Verzeichnis.', 'You get BitDM here, on GitHub and through our F-Droid repository.'))])]),
 'devices': ('h', ('Was geht wo?', 'What works where'), ('Was geht auf welchem Gerät?', 'What works on which device?'),
  ('Android kann alles. Schreiben geht überall.', 'Android can do everything. Writing works everywhere.'),
  'What BitDM can do on Android, Windows, Linux, Mac and in the browser.', [
  (T, [(('Schreiben, Gruppen, Fotos und Dateien', 'Messages, groups, photos and files'), ('überall', 'everywhere')), (('App-Passwort', 'App password'), ('überall', 'everywhere')),
       (('Sprachnachrichten', 'Voice messages'), 'Android, Mac*'), (('QR-Code scannen', 'Scan a QR code'), 'Android, Mac*'), (('Ohne Internet über Bluetooth', 'Without internet over Bluetooth'), 'Android'),
       (('Fingerabdruck', 'Fingerprint'), 'Android, Mac*'), (('Sicherheitsschlüssel', 'Security key'), 'Android'), (('Screenshot-Schutz', 'Screenshot protection'), 'Android, Windows'), (('Wecken bei geschlossener App', 'Wake-up while closed'), ('Android, Browser', 'Android, browser'))]),
  (F, [(('* Am Mac', '* On the Mac'), ('Eingebaut, aber dort noch von niemandem ausprobiert.', 'Built in, but nobody has tried it there yet.'))])]),
 # ------------------------------------------------------------------ Download
 'install-android': ('d', ('Android', 'Android'), ('BitDM auf Android', 'BitDM on Android'), ('In einer Minute eingerichtet. Ab Android 9.', 'Set up in a minute. Android 9 or newer.'),
  'Install BitDM on Android in three steps: download the APK, allow the installation, write down twelve words. Also through F-Droid.', [
  (K, [('apk', 'APK herunterladen', 'Download APK'), ('fdroidrepos://' + REPO, 'In F-Droid hinzufügen', 'Add to F-Droid')]),
  (S, [(('Herunterladen', 'Download'), ('Dein Browser warnt vor jeder App, die nicht aus dem Play Store kommt. Tippe auf „Trotzdem herunterladen“.', 'Your browser warns about every app from outside the Play Store. Tap “Download anyway”.')),
       (('Öffnen und installieren', 'Open and install'), ('Fragt Android nach, erlaube „Dieser Quelle vertrauen“ und geh einen Schritt zurück.', 'If Android asks, switch on “Allow from this source” and go back one step.')),
       (('Zwölf Wörter aufschreiben', 'Write down twelve words'), ('Beim ersten Start. Damit kommst du nach einem Handywechsel zurück.', 'At the first start. They bring you back when you change phones.'))]),
  (D, [(('Play Protect meldet sich', 'Play Protect shows a warning'), ('Tippe auf „Weitere Details“ und dann auf „Trotzdem installieren“. Ob deine Datei echt ist, zeigt der Prüfwert.', 'Tap “More details”, then “Install anyway”. The checksum shows whether your file is genuine.')),
       (('Updates', 'Updates'), ('BitDM sagt dir, wenn es eine neue Version gibt, und kann sie laden. Eingerichtet wird sie nie ungefragt.', 'BitDM tells you about a new version and can download it. It never installs anything without asking.')),
       (('Der F-Droid-Knopf tut nichts', 'The F-Droid button does nothing'), ('Dann fehlt dir <a href="https://f-droid.org/">F-Droid</a> noch. Am PC: Scanne mit dem Handy diesen QR-Code.<br><img src="bilder/fdroid-repo.svg" width="164" height="164" alt="QR-Code zum F-Droid-Verzeichnis von BitDM" loading="lazy">', 'Then you don’t have <a href="https://f-droid.org/">F-Droid</a> yet. On a PC, scan this QR code with your phone.<br><img src="bilder/fdroid-repo.svg" width="164" height="164" alt="QR code for the BitDM F-Droid repository" loading="lazy">')),
       (('F-Droid oder Obtainium', 'F-Droid or Obtainium'), (f'Diese Adresse in F-Droid als Verzeichnis eintragen:<br><code>https://{REPO}</code><br>Oder <a href="obtainium://app/%7B%22id%22%3A%22com.bitdm.bitdm%22%2C%22url%22%3A%22https%3A%2F%2Fgithub.com%2FHenner4746%2FBitDM%22%2C%22author%22%3A%22Henner4746%22%2C%22name%22%3A%22BitDM%22%7D">in Obtainium hinzufügen</a>.', f'Add this address as a repository in F-Droid:<br><code>https://{REPO}</code><br>Or <a href="obtainium://app/%7B%22id%22%3A%22com.bitdm.bitdm%22%2C%22url%22%3A%22https%3A%2F%2Fgithub.com%2FHenner4746%2FBitDM%22%2C%22author%22%3A%22Henner4746%22%2C%22name%22%3A%22BitDM%22%7D">add it to Obtainium</a>.')),
       pruef('apk', 'sha256sum {}'),
       (('Schlüssel der Unterschrift', 'Signing key'), (f'Er bleibt bei allen Versionen gleich:<br><code>{ZERT}</code>', f'It stays the same for all versions:<br><code>{ZERT}</code>'))])]),
 'install-iphone': ('d', ('iPhone', 'iPhone'), ('BitDM auf dem iPhone', 'BitDM on the iPhone'), ('Im App Store gibt es BitDM nicht. Es läuft in Safari und bekommt ein eigenes Symbol auf dem Home-Bildschirm.', 'BitDM isn’t in the App Store. It runs in Safari and gets its own icon on the Home Screen.'),
  'Use BitDM on an iPhone: open it in Safari and add it to the Home Screen, in three steps.', [
  (K, [('/app/', 'In Safari öffnen', 'Open in Safari')]),
  (S, [(('In Safari öffnen', 'Open in Safari'), ('Noch nichts einrichten.', 'Don’t set anything up yet.')), (('Auf den Home-Bildschirm', 'Add to Home Screen'), ('Tippe auf „Teilen“, dann auf „Zum Home-Bildschirm“.', 'Tap “Share”, then “Add to Home Screen”.')),
       (('Dort einrichten', 'Set it up there'), ('Öffne BitDM über das neue Symbol. Leg ein App-Passwort fest und schreib die zwölf Wörter auf.', 'Open BitDM from the new icon. Set an app password and write down the twelve words.'))]),
  (F, [(('Warum erst auf den Home-Bildschirm?', 'Why the Home Screen first?'), ('In Safari selbst kann Apple deine Daten löschen, wenn du BitDM eine Woche nicht öffnest.', 'In Safari itself, Apple may delete your data if you don’t open BitDM for a week.')),
       (('Experimentelle iOS-App', 'Experimental iOS app'), ('Nur <a href="/iphone/">für Fortgeschrittene</a>. Sie kommt über SideStore, ein fremdes Programm, das Apps ohne App Store installiert. Alle 7 Tage erneuern, keine Benachrichtigungen, noch auf keinem echten iPhone ausprobiert. Zurzeit scheitert oft schon die Anmeldung.', 'For <a href="/iphone/">advanced users</a> only. It comes through SideStore, a third-party program that installs apps without the App Store. Renew it every 7 days, no notifications, not yet tried on a real iPhone. Signing in often fails at the moment.'))])]),
 'install-windows': ('d', ('Windows', 'Windows'), ('BitDM auf Windows', 'BitDM on Windows'), ('Nur für deinen Benutzer, meist ohne Adminrechte. 64 Bit.', 'Only for your user, usually without admin rights. 64-bit.'),
  'Install BitDM on Windows with one winget command, or with the installer, including what to do when SmartScreen shows a warning.', [
  (B, (('Kopier diesen Befehl. winget steckt schon in Windows und holt BitDM von GitHub.', 'Copy this command. winget is already part of Windows and gets BitDM from GitHub.'), 'winget install BitDM.BitDM')),
  (S, [(('PowerShell öffnen', 'Open PowerShell'), ('Drück die Windows-Taste, tippe „PowerShell“ und drück Enter.', 'Press the Windows key, type “PowerShell” and press Enter.')),
       (('Einfügen', 'Paste'), ('Strg + V, dann Enter. Fragt winget nach Bedingungen, stimm zu.', 'Ctrl + V, then Enter. If winget asks about terms, agree.')),
       (('BitDM öffnen', 'Open BitDM'), ('Du findest es im Startmenü. Schreib beim ersten Start die zwölf Wörter auf.', 'You’ll find it in the Start menu. Write down the twelve words at the first start.'))]),
  (N, [('exe', 'Lieber den Installer', 'Installer instead'), ('zip', 'Als Zip', 'As a zip')]),
  (D, [(('Windows warnt beim Installer', 'Windows warns about the installer'), ('BitDM ist derzeit nicht für Windows signiert. Deshalb erscheint ein Hinweis. Klicke auf „Weitere Informationen“, dann auf „Trotzdem ausführen“. Mit winget kommt er normalerweise nicht.', 'BitDM is currently not signed for Windows, so a notice appears. Click “More info”, then “Run anyway”. With winget it normally doesn’t appear.')),
       (('Es gibt keinen Knopf „Trotzdem ausführen“', 'There is no “Run anyway” button'), ('Dann ist „Smart App Control“ an. Es erlaubt keine Ausnahmen. Nimm <a href="/app/">BitDM im Browser</a>.', 'Then “Smart App Control” is on. It allows no exceptions. Use <a href="/app/">BitDM in the browser</a>.'),
        (('Umweg', 'Workaround'), ('Du kannst „Smart App Control“ ganz ausschalten:', 'You can switch “Smart App Control” off completely:'), [
         ('Öffne im Startmenü „Windows-Sicherheit“.', 'Open “Windows Security” from the Start menu.'),
         ('Geh auf „App- und Browsersteuerung“, dann auf „Einstellungen für Smart App Control“.', 'Go to “App & browser control”, then “Smart App Control settings”.'),
         ('Wähle „Aus“ und installiere BitDM.', 'Choose “Off” and install BitDM.')],
         ('Vorher wissen: Das gilt für alle Programme, nicht nur für BitDM. Windows hält unbekannte Programme dann schlechter auf. Bei älterem Windows lässt es sich nur wieder einschalten, wenn du Windows neu installierst. Schaltest du es wieder ein, kann es BitDM erneut blockieren. Ohne diesen Umweg geht BitDM im Browser.',
          'Before you do: this applies to all programs, not just BitDM. Windows is then worse at stopping unknown programs. On older Windows versions you can only switch it back on by reinstalling Windows. If you switch it back on, it may block BitDM again. BitDM in the browser works without this workaround.'))),
       (('Code signing policy', 'Code signing policy'), ('BitDM bewirbt sich um eine kostenlose Unterschrift über die SignPath Foundation. <a href="code-signing.html">Wer was freigibt</a>.', 'BitDM is applying for free code signing through the SignPath Foundation. <a href="code-signing.html">Read the policy</a>.')),
       (('Was macht winget?', 'What does winget do?'), ('winget gehört zu Windows. Es lädt denselben Installer und vergleicht den Prüfwert von selbst. Eine neue Version kommt dort manchmal etwas später an. Fehlt deinem PC die Visual-C++-Laufzeit von Microsoft, richtet winget sie mit ein. Dann kann Windows nach Adminrechten fragen. Kennt dein PC winget nicht, nimm den Installer.', 'winget is part of Windows. It downloads the same installer and compares the checksum by itself. New versions sometimes arrive there a little later. If your PC lacks Microsoft’s Visual C++ runtime, winget installs it too. Windows may then ask for admin rights. If your PC doesn’t know winget, use the installer.')),
       pruef('exe', 'certutil -hashfile {} SHA256'), pruef('zip', 'certutil -hashfile {} SHA256')])]),
 'install-mac': ('d', ('Mac', 'Mac'), ('BitDM auf dem Mac', 'BitDM on the Mac'), ('Für Apple-Chip und Intel, ab macOS 12.', 'For Apple silicon and Intel, macOS 12 or newer.'),
  'Install BitDM on a Mac in three steps, including how to open it when macOS shows a warning.', [
  (K, [('dmg', 'Paket herunterladen', 'Download package')]),
  (S, [(('In „Programme“ ziehen', 'Drag to “Applications”'), ('Öffne die Datei und zieh BitDM hinüber.', 'Open the file and drag BitDM across.')), (('Einmal öffnen', 'Open it once'), ('BitDM ist derzeit nicht von Apple notarisiert. Deshalb zeigt macOS beim ersten Öffnen eine Sicherheitswarnung. Klick auf „Fertig“, nicht auf „In den Papierkorb legen“.', 'BitDM is currently not notarized by Apple, so macOS shows a security warning the first time. Click “Done”, not “Move to Trash”.')),
       (('Erlauben', 'Allow it'), ('Systemeinstellungen › Datenschutz & Sicherheit, ganz unten „Dennoch öffnen“.', 'System Settings › Privacy & Security, at the bottom “Open Anyway”.'))]),
  (D, [(('Was ist noch nicht ausprobiert?', 'What hasn’t been tried yet?'), ('Getestet ist nur ein Mac mit Apple-Chip und macOS 27. Aufnehmen, QR-Codes scannen und Touch ID hat dort noch niemand ausprobiert. Bluetooth und Sicherheitsschlüssel gehen nicht.', 'We only tested one Mac with Apple silicon and macOS 27. Nobody has tried recording, scanning QR codes or Touch ID there yet. Bluetooth and security keys don’t work.')), pruef('dmg', 'shasum -a 256 {}')])]),
 'install-linux': ('d', ('Linux', 'Linux'), ('BitDM auf Linux', 'BitDM on Linux'), ('Entpacken und starten. 64 Bit, mit GTK 3 und libsecret.', 'Unpack and run. 64-bit, with GTK 3 and libsecret.'),
  'Run BitDM on Linux: download the tar.gz, unpack it and start it.', [
  (K, [('tar', 'Paket herunterladen', 'Download package')]),
  (S, [(('Entpacken', 'Unpack'), ('In einen eigenen Ordner.', 'Into its own folder.')), (('Starten', 'Run'), ('Dort <code>./bitdm</code> aufrufen.', 'Run <code>./bitdm</code> there.')), (('Schlüsselbund entsperren', 'Unlock the keyring'), ('Ohne ihn zeigt BitDM „Erneut versuchen“.', 'Without it BitDM shows “Try again”.'))]),
  (D, [(('Worauf ist es getestet?', 'What was it tested on?'), ('Bisher nur in einem Debian-Container, noch auf keinem echten Rechner. Auch die Benachrichtigungen sind dort noch nicht geprüft. Selbst bauen: <a href="https://github.com/Henner4746/BitDM/blob/main/secure-messenger/docs/LINUX.md">Anleitung</a>.', 'So far only in a Debian container, not on a real computer. Notifications haven’t been checked there either. Build it yourself: <a href="https://github.com/Henner4746/BitDM/blob/main/secure-messenger/docs/LINUX.md">guide</a>.')), pruef('tar', 'sha256sum {}')])]),
 'install-browser': ('d', ('Browser', 'Browser'), ('BitDM im Browser', 'BitDM in the browser'), ('Ohne Installation, zum Ausprobieren oder am fremden Rechner.', 'Nothing to install, to try it out or on someone else’s computer.'),
  'Use BitDM in the browser without installing anything. What works and what doesn’t.', [
  (K, [('/app/', 'Im Browser öffnen', 'Open in the browser')]),
  (F, [(('Setz ein App-Passwort', 'Set an app password'), ('Ohne ist deine ID nach dem Neuladen weg. Die zwölf Wörter bringen sie zurück.', 'Without one your ID is gone after a reload. The twelve words bring it back.')), (('Lass den Tab offen', 'Keep the tab open'), ('Nur dann kommen Nachrichten an. Auf Wunsch weckt dich dein Browser.', 'Messages only arrive then. Your browser can wake you if you like.')),
       (('Was fehlt', 'What’s missing'), ('Sprachnachrichten und Bluetooth.', 'Voice messages and Bluetooth.')), (('In Safari', 'In Safari'), ('Dort kann Apple deine Daten nach einer Woche ohne Besuch löschen.', 'Apple may delete your data there after a week without a visit.'))])]),
 # Verlangt die SignPath Foundation: verlinkt auf der Startseite und der Windows-Seite. Nach einer Zusage den Stand aendern.
 'code-signing': ('', ('Code signing policy', 'Code signing policy'), ('Code signing policy', 'Code signing policy'), ('Wer die Windows-Dateien von BitDM unterschreibt.', 'Who signs the Windows files of BitDM.'),
  'Code signing policy of BitDM: who builds, approves and signs the Windows files, and what the current status is.', [
  (F, [(('Stand', 'Status'), ('BitDM bewirbt sich um das kostenlose Programm der SignPath Foundation. Bis zu einer Zusage sind die Windows-Dateien nicht unterschrieben.', 'BitDM is applying for the free program of the SignPath Foundation. Until it is accepted, the Windows files are not signed.')),
       (('Nach einer Zusage', 'Once accepted'), ('Die kostenlose Unterschrift kommt von <a href="https://signpath.io/">SignPath.io</a>, das Zertifikat von der <a href="https://signpath.org/">SignPath Foundation</a>. Die Stiftung steht dann in Windows als Herausgeber.', 'Free code signing provided by <a href="https://signpath.io/">SignPath.io</a>, certificate by <a href="https://signpath.org/">SignPath Foundation</a>. Windows then shows the foundation as the publisher.')),
       (('Wer entscheidet', 'Team roles'), ('Entwicklung, Prüfung und Freigabe: <a href="https://github.com/Henner4746">Henner4746</a>. Jede Unterschrift wird einzeln von Hand freigegeben.', 'Committer, reviewer and approver: <a href="https://github.com/Henner4746">Henner4746</a>. Every signature is approved by hand.')),
       (('Was unterschrieben wird', 'What gets signed'), ('Nur Dateien, die GitHub automatisch aus dem <a href="https://github.com/Henner4746/BitDM">offenen Quellcode</a> baut.', 'Only files that GitHub builds automatically from the <a href="https://github.com/Henner4746/BitDM">public source code</a>.')),
       (('Datenschutz', 'Privacy'), ('Was BitDM überträgt, steht in der <a href="privacy.html">Datenschutzerklärung</a>.', 'What BitDM transfers is described in the <a href="privacy.html">privacy policy</a>.'))])]),
 # Wohin "Kostenlos" und "Aus Deutschland" unter den Knoepfen fuehren.
 'free': ('', ('Kostenlos', 'Free'), ('Was kostet BitDM?', 'What does BitDM cost?'), ('Nichts. Keine Werbung, kein Abo, nichts zu kaufen.', 'Nothing. No ads, no subscription, nothing to buy.'),
  'BitDM is free: no ads, no subscription, nothing to buy. Who pays for it, whether it stays that way and what the catch is.', [
  (F, [(('Bleibt das so?', 'Will it stay that way?'), ('Etwas anderes ist nicht geplant. App und Server sind offen (AGPL-3.0): Jeder darf sie weiter benutzen und weiterbauen.', 'Nothing else is planned. App and server are open (AGPL-3.0): anyone may keep using them and build on them.')),
       (('Wer bezahlt das?', 'Who pays for it?'), ('Henrik, der BitDM entwickelt, zahlt die Server selbst. Investoren gibt es nicht.', 'Henrik, who develops BitDM, pays for the servers himself. There are no investors.')),
       (('Womit verdient BitDM Geld?', 'How does BitDM make money?'), ('Mit nichts. Auch nicht mit deinen Daten: Es gibt keine Werbung und kein Tracking.', 'It doesn’t. Not with your data either: there are no ads and no tracking.')),
       (('Gibt es einen Haken?', 'Is there a catch?'), ('BitDM ist ein kleines Projekt. Hilfe gibt es per E-Mail, nicht am Telefon, und <a href="limits.html">manches fehlt noch</a>.', 'BitDM is a small project. Help comes by e-mail, not by phone, and <a href="limits.html">some things are still missing</a>.'))])]),
 'made-in-germany': ('', ('Aus Deutschland', 'Made in Germany'), ('BitDM kommt aus Deutschland', 'BitDM is made in Germany'), ('Hier wird es entwickelt, und hier steht der Server für deine Nachrichten.', 'It is developed here, and the server for your messages is here, too.'),
  'BitDM is developed in Germany and its message server is located there. What that means for your data, and which services are abroad.', [
  (F, [(('Der Server', 'The server'), ('Er steht in Deutschland. Dazwischen sitzt kein fremder Dienst, der sehen könnte, wer wem schreibt.', 'It is located in Germany. No third-party service sits in between that could see who writes to whom.')),
       (('Deine Rechte', 'Your rights'), ('Es gilt die DSGVO. Was wir speichern und wie lange, steht im <a href="privacy.html">Datenschutz</a>.', 'The GDPR applies. What we store and for how long is in the <a href="privacy.html">privacy policy</a>.')),
       (('Was nicht von hier kommt', 'What isn’t from here'), ('Die Mac- und Linux-Downloads kommen von GitHub, einer Firma aus den USA. Deine Nachrichten laufen nicht darüber.', 'The Mac and Linux downloads come from GitHub, a US company. Your messages don’t pass through it.')),
       (('Wer dahintersteckt', 'Who is behind it'), ('Henrik entwickelt BitDM. Den Kontakt findest du im <a href="privacy.html#impressum">Impressum</a>.', 'Henrik develops BitDM. You’ll find the contact in the <a href="privacy.html#impressum">imprint</a>.'))])]),
 'drafts': ('', ('Andere Entwürfe', 'Other designs'), ('So könnte bitdm.net auch aussehen', 'bitdm.net could look like this, too'), ('Sechs Entwürfe zum Durchprobieren, nur auf Deutsch.', 'Six designs to play with, in German only.'), 'Six alternative designs for bitdm.net.', [('entwuerfe', None)]),
}
GRUPPEN = [('f', ('Funktionen', 'Features'), [('screenshots', ('Bilder', 'Screenshots'))]), ('s', ('Sicherheit', 'Security'), []), ('h', ('Hilfe', 'Help'), [('vs', ('Vergleich', 'Comparison')), ('docs', ('Eigener Server', 'Your own server')), ('suche', ('Suche', 'Search'))]), ('d', ('Download', 'Download'), [])]
