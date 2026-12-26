// Texte fuer das Paket "hilfe" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "hilfe." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('hilfe.…') bzw. textFuer().
//
// WORAUF DIE ANTWORTEN BERUHEN (nachgelesen, nichts erfunden):
//   * Verloren / Wiederherstellen: data.dart (restoreIntro, pwLostNote, wipeExplain,
//     trustSub), README "Recovery on a new device", "Signing out a device".
//   * Anfrage wartet: data.dart (reqSentNote, reqWaitsNote, peerNeedsUpdate).
//   * Hintergrund: key_vault.dart (empfangsTaktAbWerk = 15 Minuten, bis
//     22.12.2026 stand hier "nur beim Oeffnen"), AppState.empfangMoeglich,
//     data.dart (bgOffNote, bgConflict, bgUntilLock), README "Platforms".
//     Im Browser gilt eine andere Antwort (Paket "webtabs").
//   * Grenzen: README "What it protects" und "Known gaps", docs/FUNKTIONSVERGLEICH.md.
//     Dass der Relay Absender UND Empfaenger sieht: server/relay_server.py
//     (er muss jeden Umschlag zustellen) und website/privacy.html.
//   * Updates: README "Android" (Obtainium, eigene F-Droid-Quelle).
//   * Tastenkuerzel: oberflaeche/home/tastatur.dart und unterhaltung.dart.
//   * Jemanden finden: texte/freund_einladen.dart ("Freund einladen" auf
//     "Meine ID"), texte/qr_am_pc.dart ("QR-Bild öffnen"), einladungslink.dart
//     (der Link fuellt nur das Feld, gesendet wird erst mit "Anfrage senden"),
//     website/add.html und CHANGELOG "Einladungslinks" (am PC ist bitdm://
//     nicht angemeldet, dort oeffnet der Link nur die Seite; Android ab 12
//     ohne Freigabe ebenfalls erst die Seite, mit "In BitDM öffnen").
// Aendert sich eine dieser Stellen, muss die Antwort hier mit.
const Map<String, Map<String, String>> texteHilfe = {
  'en': <String, String>{
    'hilfe.titel': 'Help',
    'hilfe.zeile': 'Help',
    'hilfe.zeileSub': 'Short answers, hidden features and keyboard shortcuts.',
    'hilfe.fragenKopf': 'Questions',
    'hilfe.versteckKopf': 'Hidden features',
    'hilfe.pcKopf': 'On the PC',

    'hilfe.verloren.frage': 'Phone lost or broken?',
    'hilfe.verloren.antwort':
        'Your 12 words bring your identity back on a new device: on the start '
        'screen choose "I already have 12 words". Old messages and contacts do '
        'not come along. They only return from a backup (Settings › Backup), and that opens only with the same 12 words. If another device '
        'of yours is still signed in, it confirms the new one with a code; if '
        'none is left, the new device signs out all the others.\n\n'
        'Without the 12 words (or the parts your trusted contacts hold) there '
        'is no way back. There is no account and no server that could help.\n\n'
        'If the phone was stolen, a group of your trusted contacts can have it '
        'wiped, but only if you set that up beforehand, and only while BitDM '
        'is unlocked and online on that phone. Whoever knows your 12 words can '
        'take over your identity; then only a new identity helps.',

    'hilfe.finden.frage': 'How do I find someone?',
    'hilfe.finden.antwort':
        'BitDM has no phone book and no search. There is no number and no '
        'name, only the ID. Your own ID is under "My ID" (bottom bar), also '
        'as a QR code, ready to share or copy. "Invite a friend" there passes '
        'on a link with your ID, also as a QR code for any phone camera. It '
        'leads to the page bitdm.net/add, which helps with setting up. On '
        'Android, "Open invitation" there brings your ID straight into BitDM; '
        'on an iPhone, BitDM runs in the browser.\n\n'
        'To add someone: in the chat list tap + at the top, then scan their QR '
        'code or paste their ID or invite link (on the PC and in the browser: "Open QR image"), '
        'and send the request. Nothing is added before you do. The safest way to '
        'swap IDs is in person or by QR code. As soon as the other person '
        'accepts, the chat is in your chat list and you can write.',

    'hilfe.wartet.frage': 'Why is my request waiting?',
    'hilfe.wartet.antwort':
        'You can only write once the other person accepts your request. '
        'Until then it stays in your chat list as "Pending"; after that the '
        'chat is there. They only see it when their '
        'BitDM reaches the relay. That can take until they next open the app, '
        'above all with an app lock. The relay keeps messages for up to '
        '14 days. If yours was not picked up by then, it says "Not delivered", '
        'and you can send it again.\n\n'
        'Also check: Is the ID right, character by character (a QR code is '
        'safest)? Is "Nearby only" switched on? Then no request goes out; it '
        'goes by itself once you switch it off. Does the other person still '
        'have a version older than 2.0? Then they need to update. '
        'Settings › Connection › Check connection shows whether your device reaches the '
        'relay at all.',

    'hilfe.hintergrund.frage': 'Why are no messages arriving in the background?',
    'hilfe.hintergrund.antwort':
        'On Android, BitDM checks for new messages every 15 minutes, even '
        'when you are not using it. You can change that under Settings › '
        'Notifications & receiving: live, less often, by push '
        '(needs a push app such as ntfy) or off. Nothing is lost meanwhile: '
        'the relay keeps messages for up to 14 days.\n\n'
        'If nothing arrives, it is usually the app lock. While BitDM is '
        'locked it cannot fetch anything: the relay only answers a signature '
        'made with your key, and that key sits behind the lock. With "Lock '
        'again after: Instantly" nothing arrives in the background; with 1 or '
        '5 minutes only until that time is up. Around the clock it only works '
        'with "Never", or without an app lock.\n\n'
        'Some phones (Xiaomi, Samsung, Huawei, Oppo and others) stop apps in '
        'the background to save battery. "Open battery settings" under '
        'Settings › Notifications & receiving takes you there: allow BitDM without '
        'restrictions or switch off battery optimization for it. If messages '
        'do arrive but nothing pops up, notifications for BitDM are usually '
        'switched off on the phone, or the chat is muted.\n\n'
        'On the PC, messages arrive as long as BitDM is running and not '
        'locked. If you close it, they wait at the relay and arrive when you '
        'open it again.',

    'hilfe.grenzen.frage': 'What BitDM cannot do',
    'hilfe.grenzen.antwort':
        '• No voice or video calls, no stories or stickers.\n'
        '• No search by phone number or name. Contacts only come through the '
        'ID.\n'
        '• Groups have at most 20 members.\n'
        '• A new device sees no old history. It only returns from a backup.\n'
        '• Nearby mode (Bluetooth, no server) exists only on Android 12 or '
        'newer, only for contacts you already have, and only over a few '
        'metres.\n'
        '• Nobody can reset a forgotten app password. On the lock screen, '
        '"Other ways to unlock" opens BitDM with your 12 words. Without them '
        'the messages on that device are gone.\n'
        '• The relay cannot read what you write. But it does see which ID '
        'writes to which other ID, when, and how much, and without Tor also '
        'your IP address. It does not know any names.\n'
        '• No messenger protects a device that is already compromised, or one '
        'stolen while unlocked.',

    'hilfe.updates.frage': 'Updates',
    'hilfe.updates.antwort':
        'BitDM is neither in Google Play nor in the official F-Droid '
        'catalogue. There are two ways to get updates; both deliver the same '
        'file, and Android checks it against the same signing key:\n\n'
        '• Obtainium fetches every new version from the GitHub releases. The '
        'button to add BitDM to Obtainium is on bitdm.net.\n'
        '• Our own F-Droid repository. Its address and fingerprint are in the '
        'download section of bitdm.net.\n\n'
        'With neither, BitDM offers you the new version itself: choose '
        '“Download” above your chats, then Android asks whether to install it. '
        'Your identity and contacts stay.\n\n'
        'On Windows and Linux, BitDM downloads new versions by itself and '
        'then offers a restart. Where it can’t do that, get the new version '
        'from bitdm.net.',

    'hilfe.notiz.frage': 'Note to self',
    'hilfe.notiz.antwort':
        'At the bottom of the chat list, "+ Note to self" opens a chat with '
        'nobody but you, for texts you want to keep at hand.',

    'hilfe.liste.frage': 'Distribution list',
    'hilfe.liste.antwort':
        'At the bottom of the chat list, "+ New distribution list": one '
        'message, sent to each person on the list separately. Nobody sees who '
        'else got it; it arrives as an ordinary message in the one-to-one '
        'chat.',

    'hilfe.panik.frage': 'Panic word',
    'hilfe.panik.antwort':
        'Settings › Emergency › Panic word (it needs an app lock first).'
        ' If you are ever forced to unlock, type this word at the lock '
        'screen instead of your password. BitDM then silently deletes the '
        'identity, all contacts and all messages, and looks freshly '
        'installed. That cannot be undone. Your 12 words bring the identity '
        'back. The "Panic mode" button under Emergency does the same on '
        'the spot.',

    'hilfe.vertraute.frage': 'Trusted contacts',
    'hilfe.vertraute.antwort':
        'Under Settings › Identity & devices you can split your 12 words into '
        'parts for friends. Several together (for example 3 of 5) restore your '
        'identity; one part alone reveals nothing. Give each part to a '
        'different person. A part you send as a message stays with them, '
        'whatever timer the chat has. On your side it turns into dots once '
        'it has arrived.\n\n'
        'Under Settings › Emergency, "Remote wipe" lets several trusted '
        'contacts have a lost phone wiped together. It only works while BitDM '
        'is unlocked and online on that phone.',

    'hilfe.kuerzel.frage': 'Keyboard shortcuts',
    'hilfe.kuerzel.titel': 'Keyboard shortcuts on the PC',
    'hilfe.k1.taste': 'F1 or ?',
    'hilfe.k1.was':
        'Opens this overview. The ? only works while you are not typing in a '
        'field.',
    'hilfe.k2.taste': 'Enter',
    'hilfe.k2.was':
        'The main button of the screen (for example "Send request"). In a '
        'chat it sends the message. On a selected button it presses it.',
    'hilfe.k3.taste': 'Shift + Enter',
    'hilfe.k3.was': 'New line in a message.',
    'hilfe.k4.taste': 'Ctrl + Enter',
    'hilfe.k4.was':
        'Confirms in the multi-line fields (entering the 12 words, adding a '
        'contact).',
    'hilfe.k5.taste': 'Esc',
    'hilfe.k5.was':
        'Closes what is on top: a menu, a sheet, a picture or the reply line. '
        'After that, one step back. It does nothing while the 12 words are '
        'shown, so you cannot lose them by accident.',
    'hilfe.k6.taste': 'Tab',
    'hilfe.k6.was': 'Moves to the next button or field.',
  },
  'de': <String, String>{
    'hilfe.titel': 'Hilfe',
    'hilfe.zeile': 'Hilfe',
    'hilfe.zeileSub': 'Kurze Antworten, versteckte Funktionen und Tastenkürzel.',
    'hilfe.fragenKopf': 'Fragen',
    'hilfe.versteckKopf': 'Versteckte Funktionen',
    'hilfe.pcKopf': 'Am PC',

    'hilfe.verloren.frage': 'Telefon verloren oder kaputt?',
    'hilfe.verloren.antwort':
        'Mit deinen 12 Wörtern holst du deine Identität auf einem neuen Gerät '
        'zurück: auf dem Startbildschirm „Ich habe schon 12 Wörter“. Alte '
        'Nachrichten und Kontakte kommen damit nicht mit. Sie kommen nur aus '
        'einer Sicherung zurück (Einstellungen › Sicherung), und '
        'die geht auch nur mit denselben 12 Wörtern auf. Ist noch ein anderes '
        'Gerät von dir angemeldet, bestätigt es das neue mit einem Code; ist '
        'keins mehr da, meldet das neue Gerät alle anderen ab.\n\n'
        'Ohne die 12 Wörter (oder die Teile deiner Vertrauenskontakte) gibt es '
        'keinen Weg zurück. Es gibt kein Konto und keinen Server, der helfen '
        'könnte.\n\n'
        'Wurde das Telefon gestohlen, können mehrere deiner Vertrauenskontakte '
        'es gemeinsam löschen lassen, aber nur, wenn du das vorher eingerichtet '
        'hast und nur, solange BitDM dort entsperrt und online ist. Wer deine '
        '12 Wörter kennt, kann deine Identität übernehmen; dann hilft nur eine '
        'neue.',

    'hilfe.finden.frage': 'Wie finde ich jemanden?',
    'hilfe.finden.antwort':
        'BitDM hat kein Telefonbuch und keine Suche. Es gibt keine Nummer und '
        'keinen Namen, nur die ID. Deine eigene ID findest du unten unter '
        '„Meine ID“, auch als QR-Code, zum Teilen oder Kopieren. „Freund '
        'einladen“ gibt dort einen Link mit deiner ID weiter, auch als QR-Code '
        'für jede Handykamera. Er führt auf die Seite bitdm.net/add, die beim '
        'Einrichten hilft. Auf Android bringt „Einladung öffnen“ dort deine ID '
        'direkt in BitDM, auf dem iPhone läuft BitDM im Browser.\n\n'
        'Zum Hinzufügen tippst du in der Chatliste oben auf +, scannst den '
        'QR-Code der anderen Person oder fügst ihre ID oder ihren '
        'Einladungslink ein (am PC und im Browser: „QR-Bild öffnen“) und sendest die '
        'Anfrage. Vorher wird niemand hinzugefügt. Am sichersten tauscht ihr '
        'die ID persönlich oder per '
        'QR-Code aus. Sobald die andere Person annimmt, steht der Chat in '
        'deiner Chatliste und ihr könnt schreiben.',

    'hilfe.wartet.frage': 'Warum wartet meine Anfrage?',
    'hilfe.wartet.antwort':
        'Schreiben könnt ihr erst, wenn die andere Person deine Anfrage '
        'annimmt. Bis dahin steht die Anfrage als „Ausstehend“ in deiner '
        'Chatliste, danach ist dort der Chat. Die andere Person sieht die '
        'Anfrage erst, wenn ihr BitDM den Relay erreicht. Das kann dauern, bis '
        'sie die App das nächste Mal öffnet, vor allem mit App-Sperre. Der '
        'Relay hält Nachrichten bis zu 14 Tage. Hat sie bis dahin niemand '
        'abgeholt, steht „Nicht angekommen“ daran, und du kannst sie noch '
        'einmal senden.\n\n'
        'Prüf außerdem: Stimmt die ID Zeichen für Zeichen (per QR-Code ist es '
        'am sichersten)? Ist „Nur in der Nähe“ an? Dann geht keine Anfrage '
        'hinaus; sie geht von selbst, sobald du den Schalter ausschaltest. '
        'Hat die andere Person noch eine Version vor 2.0? Dann muss sie '
        'aktualisieren. Unter Einstellungen › Verbindung › Verbindung prüfen siehst du, ob '
        'dein Gerät den Relay überhaupt erreicht.',

    'hilfe.hintergrund.frage': 'Warum kommen keine Nachrichten im Hintergrund?',
    'hilfe.hintergrund.antwort':
        'Auf Android sieht BitDM alle 15 Minuten nach neuen Nachrichten, auch '
        'wenn du es gerade nicht benutzt. Ändern kannst du das unter '
        'Einstellungen › Meldungen & Empfang: ständig, '
        'seltener, per Push (braucht eine Push-App wie ntfy) oder aus. '
        'Verloren geht in der Zwischenzeit nichts: Der Relay hält Nachrichten '
        'bis zu 14 Tage.\n\n'
        'Kommt nichts an, liegt es meist an der App-Sperre. Solange BitDM '
        'gesperrt ist, kann es nichts abholen: Der Relay antwortet nur auf '
        'eine Unterschrift mit deinem Schlüssel, und der liegt hinter der '
        'Sperre. Bei „Wieder sperren nach: Sofort“ kommt im Hintergrund nichts '
        'an, bei 1 oder 5 Minuten nur, bis die Frist um ist. Rund um die Uhr '
        'geht es nur mit „Nie“ oder ohne App-Sperre.\n\n'
        'Manche Handys (Xiaomi, Samsung, Huawei, Oppo und andere) beenden '
        'Apps im Hintergrund, um Akku zu sparen. „Akku-Einstellungen öffnen“ '
        'unter Einstellungen › Meldungen & Empfang führt dorthin: BitDM ohne '
        'Einschränkungen erlauben oder die Akku-Optimierung dafür '
        'ausschalten. Kommen Nachrichten an, aber ohne Hinweis, sind meist '
        'die Benachrichtigungen für BitDM im Handy ausgeschaltet, oder der '
        'Chat ist stumm.\n\n'
        'Am PC kommen Nachrichten an, solange BitDM läuft und nicht gesperrt '
        'ist. Schließt du es, warten sie beim Relay und kommen beim nächsten '
        'Öffnen.',

    'hilfe.grenzen.frage': 'Was BitDM nicht kann',
    'hilfe.grenzen.antwort':
        '• Keine Sprach- oder Videoanrufe, keine Storys oder Sticker.\n'
        '• Keine Suche nach Telefonnummer oder Namen. Kontakte kommen nur über '
        'die ID.\n'
        '• Gruppen haben höchstens 20 Mitglieder.\n'
        '• Ein neues Gerät sieht keinen alten Verlauf. Er kommt nur aus einer '
        'Sicherung zurück.\n'
        '• Den Nahbereich (Bluetooth, ohne Server) gibt es nur ab Android 12, '
        'nur mit Kontakten, die du schon hast, und nur über wenige Meter.\n'
        '• Ein vergessenes App-Passwort kann niemand zurücksetzen. Am '
        'Sperrbildschirm öffnet „Anders entsperren“ BitDM mit deinen 12 '
        'Wörtern. Ohne sie sind die Nachrichten auf dem Gerät weg.\n'
        '• Der Relay kann nicht lesen, was du schreibst. Er sieht aber, welche '
        'ID wann an welche andere schreibt und wie viel, und ohne Tor auch '
        'deine IP-Adresse. Namen kennt er nicht.\n'
        '• Kein Messenger schützt ein Gerät, das schon befallen ist, oder '
        'eines, das entsperrt gestohlen wurde.',

    'hilfe.updates.frage': 'Updates',
    'hilfe.updates.antwort':
        'BitDM ist weder bei Google Play noch im offiziellen F-Droid-Katalog. '
        'Updates gibt es auf zwei Wegen; beide liefern dieselbe Datei, und '
        'Android prüft sie gegen denselben Signaturschlüssel:\n\n'
        '• Obtainium holt jede neue Version aus den GitHub-Veröffentlichungen. '
        'Der Knopf, um BitDM bei Obtainium hinzuzufügen, steht auf bitdm.net.\n'
        '• Unsere eigene F-Droid-Quelle. Adresse und Fingerabdruck stehen auf '
        'bitdm.net im Bereich Download.\n\n'
        'Ohne beides bietet dir BitDM die neue Version selbst an: Wähl über '
        'deinen Chats „Laden“, danach fragt Android, ob es sie installieren '
        'soll. Identität und Kontakte bleiben erhalten.\n\n'
        'Unter Windows und Linux lädt BitDM neue Versionen von selbst und '
        'bietet dann den Neustart an. Wo das nicht geht, holst du die neue '
        'Version von bitdm.net.',

    'hilfe.notiz.frage': 'Notiz an mich',
    'hilfe.notiz.antwort':
        'Unten in der Chatliste öffnet „+ Notiz an mich“ einen Chat nur mit '
        'dir selbst, für Texte, die du griffbereit haben willst.',

    'hilfe.liste.frage': 'Verteilerliste',
    'hilfe.liste.antwort':
        'Unten in der Chatliste: „+ Neue Verteilerliste“. Eine Nachricht, '
        'einzeln an jede Person der Liste verschickt. Niemand sieht, wer sie '
        'noch bekam; sie kommt als gewöhnliche Nachricht im Einzelchat an.',

    'hilfe.panik.frage': 'Panik-Wort',
    'hilfe.panik.antwort':
        'Einstellungen › Notfall › Panik-Wort (braucht erst eine App-Sperre).'
        ' Wirst du je gezwungen zu entsperren, '
        'tippst du am Sperrbildschirm dieses Wort statt deines Passworts. '
        'BitDM löscht dann still die Identität, alle Kontakte und alle '
        'Nachrichten und sieht danach aus wie frisch installiert. Das lässt '
        'sich nicht rückgängig machen. Mit den 12 Wörtern holst du die '
        'Identität zurück. Der Knopf „Panik-Modus“ unter Notfall löscht '
        'dasselbe sofort.',

    'hilfe.vertraute.frage': 'Vertrauenskontakte',
    'hilfe.vertraute.antwort':
        'Unter Einstellungen › Identität & Geräte kannst du deine 12 Wörter in '
        'Teile für Freunde aufteilen. Einige zusammen (zum Beispiel 3 von 5) '
        'stellen deine Identität wieder her; ein Teil allein verrät nichts. '
        'Gib jeden Teil einer anderen Person. Ein Teil, den du als Nachricht '
        'schickst, bleibt bei ihr stehen, egal welche Frist im Chat '
        'eingestellt ist. Bei dir wird er zu Punkten, sobald er angekommen '
        'ist.\n\n'
        'Unter Einstellungen › Notfall lässt die „Fernlöschung“ mehrere '
        'Vertrauenskontakte ein verlorenes Telefon gemeinsam löschen. Das '
        'wirkt nur, solange BitDM dort entsperrt und online ist.',

    'hilfe.kuerzel.frage': 'Tastenkürzel',
    'hilfe.kuerzel.titel': 'Tastenkürzel am PC',
    'hilfe.k1.taste': 'F1 oder ?',
    'hilfe.k1.was':
        'Öffnet diese Übersicht. Das ? gilt nur, solange du nicht in ein Feld '
        'schreibst.',
    'hilfe.k2.taste': 'Eingabe',
    'hilfe.k2.was':
        'Der Hauptknopf des Bildschirms (zum Beispiel „Anfrage senden“). Im '
        'Chat schickt sie die Nachricht ab. Auf einem ausgewählten Knopf '
        'drückt sie ihn.',
    'hilfe.k3.taste': 'Umschalt + Eingabe',
    'hilfe.k3.was': 'Neue Zeile in der Nachricht.',
    'hilfe.k4.taste': 'Strg + Eingabe',
    'hilfe.k4.was':
        'Bestätigt in den mehrzeiligen Feldern (12 Wörter eingeben, Kontakt '
        'hinzufügen).',
    'hilfe.k5.taste': 'Esc',
    'hilfe.k5.was':
        'Schließt, was obenauf liegt: Menü, Blatt, Bild oder die Antwortzeile. '
        'Danach geht es einen Schritt zurück. Beim Anzeigen der 12 Wörter tut '
        'sie nichts, damit du sie nicht aus Versehen verlierst.',
    'hilfe.k6.taste': 'Tab',
    'hilfe.k6.was': 'Springt zum nächsten Knopf oder Feld.',
  },
};

/// Die Fragen in der Reihenfolge der Hilfeseite. Je Name gibt es
/// `hilfe.<name>.frage` und `hilfe.<name>.antwort`.
const List<String> hilfeFragen = [
  'verloren',
  'finden',
  'wartet',
  'hintergrund',
  'grenzen',
  'updates',
];

/// Die versteckten Funktionen, ebenfalls mit `.frage` und `.antwort`.
const List<String> hilfeVersteckt = [
  'notiz',
  'liste',
  'panik',
  'vertraute',
];

/// Die Zeilen der Kuerzel-Uebersicht: `hilfe.k<n>.taste` und `.was`.
/// Ab 7 stehen die Texte in n_dialoge.dart.
const int hilfeKuerzelAnzahl = 10;
