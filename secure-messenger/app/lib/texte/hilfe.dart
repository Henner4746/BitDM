// Texte fuer das Paket "hilfe" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "hilfe." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('hilfe.…') bzw. textFuer().
//
// WORAUF DIE ANTWORTEN BERUHEN (nachgelesen, nichts erfunden):
//   * Verloren / Wiederherstellen: data.dart (pwLostNote), README "Recovery on a new device", "Signing out a device".
//   * Anfrage wartet: data.dart (reqSentNote, reqWaitsNote, peerNeedsUpdate).
//   * Hintergrund: key_vault.dart (empfangsTaktAbWerk = 15 Minuten, bis
//     22.12.2026 stand hier "nur beim Oeffnen"), AppState.empfangMoeglich,
//     README "Platforms".
//     Im Browser gilt eine andere Antwort (Paket "webtabs").
//   * Grenzen: README "What it protects" und "Known gaps", docs/FUNKTIONSVERGLEICH.md.
//     Dass der Relay Absender UND Empfaenger sieht: server/relay_server.py
//     (er muss jeden Umschlag zustellen) und website/privacy.html.
//   * Updates: README "Android" (Obtainium, eigene F-Droid-Quelle).
//   * Tastenkuerzel: oberflaeche/home/tastatur.dart und unterhaltung.dart.
//   * Welches Geraet behalten: docs/GERAETEABMELDUNG.md §13, geraete_seite.dart
//     (NachVerlustKarte).
//   * Jemanden finden: texte/freund_einladen.dart ("Freund einladen" auf
//     "Meine ID"), texte/qr_am_pc.dart ("QR-Bild öffnen"), einladungslink.dart
//     (der Link fuellt nur das Feld, gesendet wird erst mit "Anfrage senden"),
//     website/add.html und CHANGELOG "Einladungslinks" (am PC ist bitdm://
//     nicht angemeldet, dort oeffnet der Link nur die Seite; Android ab 12
//     ohne Freigabe ebenfalls erst die Seite, mit "In BitDM öffnen").
//   * Eigener Server: docs/EIGENER-SERVER.md, core/serverwechsel.dart.
//   * Seit 3.1 steht hier auch, was vorher auf den Seiten selbst stand (Henrik,
//     28.12.2026: "Das sollte es eigentlich alles nur in der Hilfe stehen"):
//     Fernloeschung (models.dart Fernloeschung, fern_codewort.dart), Sicherung
//     (store/sicherung.dart), Weiterreichen (nah/rucksack.dart), Panik-Wort
//     (AppState.setzePanikPasswort), Blockieren (RealMessengerCore.blockiere).
// Aendert sich eine dieser Stellen, muss die Antwort hier mit.
const Map<String, Map<String, String>> texteHilfe = {
  'en': <String, String>{
    'hilfe.titel': 'Help',
    'hilfe.zeile': 'Help',
    'hilfe.zeileSub': 'Short answers',
    'hilfe.mehr': 'Learn more',
    'hilfe.fragenKopf': 'Questions',
    'hilfe.versteckKopf': 'Hidden features',
    'hilfe.pcKopf': 'On the PC',

    // DIE SUCHE (hilfe_suche.dart; andere Woerter dafuer in hilfe_worte.dart)
    'hilfe.suche': 'Search help',
    'hilfe.sucheZu': 'Close search',
    'hilfe.nichts': 'Nothing found. Try a single word, such as “backup” or “password”.',
    'hilfe.woerter.frage': 'What are the 12 words for?',
    'hilfe.woerter.antwort':
        'They are your identity. With them you get back in on any new device, and '
            'there is no other way: no account, no reset, no server that could '
            'help.\n\nWrite them on paper, in this order. Anyone who has them is '
            'you: never photograph them and never type them into a website, except '
            'BitDM at bitdm.net/app.\n\nThey do not bring back chats and contacts, '
            'only a backup does.\n\nYou find them under Settings › Identity & '
            'devices › Show your 12 words. You can check your note there too.\n\n'
            'Worried about losing the note? Then also split them into parts for '
            'friends, see "Trusted contacts".',
    'hilfe.wechsel.frage': 'How do I move to a new phone?',
    'hilfe.wechsel.antwort':
        'First make a backup on the old phone: Settings › Backup. Then install BitDM '
            'on the new one, choose "{restoreLink}" and open the backup there. '
            'The words bring back your ID, the backup brings back your chats.\n\nWithout a '
            'backup no old messages come along. They are only on the old device, the '
            'server has no copy either. New messages arrive on both from now on.\n\nIf you '
            'still have the old device, get a code there (Settings › Identity & devices › '
            'Devices). Contacts and groups then come along by themselves.',
    'hilfe.funk.frage': 'Does BitDM work without internet?',
    'hilfe.funk.antwort':
        'Yes, between two Android phones in the same room.\n\n1. Become contacts '
            'first. The request needs the internet.\n2. Both switch on "Use Bluetooth": '
            'Settings › Connection.\n3. Allow BitDM "Nearby devices". It never asks for '
            'your location.\n\nBoth phones need Android 12, Bluetooth 5 and a BitDM '
            'version after 2.3.1. It hardly reaches through walls. Photos and files need '
            'the internet.\n\nStricter still is "Nearby only", see the question about Tor '
            'and cover traffic.\n\nWith "Pass on for others" your phone carries sealed '
            'messages of other people, and others carry yours, for example in a power cut '
            'or in the mountains. Nobody sees what they carry, from whom and for whom. '
            'Whether one arrives depends on who comes by. The person you write to must '
            'have it switched on as well.',
    'hilfe.dateien.frage': 'How large can files be?',
    'hilfe.dateien.antwort':
        'Up to 5 GB in the apps, up to 100 MB in the browser. Files that nobody '
            'fetches are deleted from the server after 14 days.\n\nBitDM can load photos '
            'and voice messages up to 10 MB by itself: Settings › Chats & photos. This '
            'applies to contacts, in the chat you have open, but never over Tor and never '
            'with "Nearby only".\n\nBitDM removes place, camera and time from photos and '
            'videos before sending. Other files keep their name and sometimes details such '
            'as the author; BitDM then asks you first.',
    'hilfe.server.frage': 'What does the server see?',
    'hilfe.server.antwort': 'Never what you write, and no names. It does see which ID writes to which, when, roughly how much, and your IP address. Tor hides the IP address: Settings › Connection.',
    'hilfe.eigenserver.frage': 'Can I use my own server?',
    'hilfe.eigenserver.antwort':
        'Yes: Settings › Connection › Server. You can then only write with people on the same server. No server can read your messages, but with your own nobody else sees who writes to whom and when.\n\n'
        'Your ID, contacts, groups and chats stay. Whoever is not there yet gets your messages as soon as they are, in groups for up to 14 days. What arrives at the old server is kept there for 14 days: you get it if you switch back. Files you have not downloaded yet are there too.\n\n'
        'Several devices: switch each one, first one you already use. Add new ones after that.\n\n'
        'New versions still come from bitdm.net. Your own server may not tell you about them, so have a look there now and then.\n\n'
        'To run one, you need a computer on the internet with its own name. The guide is at bitdm.net/docs.html.',
    'hilfe.aufnahme.frage': 'Can others see BitDM when I share my screen?',
    'hilfe.aufnahme.antwort': 'Not while "Screenshot protection" is on, on Android and Windows. The window is then missing from screenshots, recordings and streams. In the browser this is not possible. You find it under Settings › Privacy.',
    'hilfe.schloss.frage': 'How do I lock BitDM?',
    'hilfe.schloss.antwort':
        'Under Settings › App lock. An app password works everywhere. Android also '
            'offers fingerprint or face, the device lock and a security key; Mac and '
            'iPhone offer Touch ID or Face ID.\n\nEach method you set up opens BitDM on '
            'its own. Without one, BitDM opens without asking, and your keys lie in the '
            'keychain of the device: anyone who can use it, or copies its files together '
            'with the keychain, can read every message and use your identity. In the '
            'browser your identity then only lasts until you reload the page.\n\n'
            'Best set up two: if a new finger is added on the device or you lose '
            'the key, otherwise only your 12 words still help.\n\nA security key has to '
            'support "hmac-secret". BitDM checks for you during setup whether yours '
            'does.\n\nUse four or more random words as your password. Someone who copies '
            'the files from your device can guess for as long as they like, and a short '
            'password does not survive that. Nobody can reset it.\n\nWhile BitDM is '
            'locked, nothing arrives. You choose when it locks under "Lock again after".',
    'hilfe.mehrere.frage': 'Can I use BitDM on several devices?',
    'hilfe.mehrere.antwort':
        'Yes, on up to five. You need your 12 words on the new device and a code from '
            'one you already use: Settings › Identity & devices › Devices. Contacts and '
            'groups come along by themselves, older messages only with a backup.\n\nThat '
            'is also where you sign a device out. It then gets nothing more. Its chats and '
            'its wallet stay there, encrypted; only your 12 words open them again.\n\nIf '
            'someone knows your 12 words, signing out does not help: they can sign out all '
            'your devices and take over your identity. Then create a new identity and give '
            'your contacts the new ID.',
    'hilfe.anrufe.frage': 'Can I make calls or create large groups?',
    'hilfe.anrufe.antwort': 'BitDM can’t make calls. Groups hold up to 20 people. For announcements to more people there is the distribution list.',
    'hilfe.weg.frage': 'Can messages disappear by themselves?',
    'hilfe.weg.antwort': 'Yes, after an hour, a day or a week. Tap the name at the top of the chat, or set it for all chats under Settings › Privacy.',
    'hilfe.passwortmanager.frage': 'Can I save the 12 words in a password manager?',
    'hilfe.passwortmanager.antwort': 'Yes, on Android 14 and later and in the browser: Settings › Identity & devices › Show your 12 words. In the apps for iPhone, Mac, Windows and Linux you can only copy them. Apple asks for a paid developer account, and Windows and Linux have no common way.\n\nAnyone who gets into your password manager has your whole identity. Many sync through their maker’s servers. If you delete everything in BitDM, the entry stays there. Delete it yourself if nobody should find it. Paper is still the safest place.\n\nTo get them back, choose "{restoreLink}" when you set up BitDM. The entry is called "BitDM" with the first and last characters of your ID.',
    'hilfe.haken.frage': 'What do the ticks mean?',
    'hilfe.haken.antwort': 'Clock: still waiting to go out. One tick: sent. Two ticks: arrived. Two ticks in a filled box: read. Exclamation mark: did not arrive. In the Glass theme it is written out in words. Read only shows if both of you have read receipts on: Settings › Privacy.',
    'hilfe.nerven.frage': 'How do I get rid of someone?',
    'hilfe.nerven.antwort':
        'Press and hold the chat in the list, or right-click it on a PC, and choose '
            '"Block". You will not get anything from that person any more, on any of your '
            'devices. You can undo it under Settings › Privacy.\n\nBitDM does not tell '
            'them. But they may notice that their messages never show as delivered.\n\nIn '
            'groups you share, you no longer see their new messages. The others still do, '
            'and what you write there still reaches them.\n\nThe chat is deleted on this '
            'device and does not come back when you unblock.',
    'hilfe.zurueck.frage': 'I sent something by mistake. What now?',
    'hilfe.zurueck.antwort': 'Press and hold the message, or right-click it on a PC. "Edit" corrects it, "Delete for everyone" removes it on the other side as well. If they have already read or copied it, that cannot be undone.',
    'hilfe.alles.frage': 'How do I delete BitDM completely?',
    'hilfe.alles.antwort': 'Settings, at the very bottom: "Panic mode". Your identity, all contacts and all messages on this device are then gone. After that you can remove the app. There is no account left behind. Your 12 words bring you back later, but without a backup your chats are gone.',
    'hilfe.kosten.frage': 'What does BitDM cost?',
    'hilfe.kosten.antwort': 'Nothing. There are no ads and no subscription. BitDM is an independent open-source project from Germany.',
    'hilfe.geraeteliste.frage': 'Why does BitDM ask which device I want to keep?',
    'hilfe.geraeteliste.antwort': 'The server lost data and no longer knows which devices are yours. If you have another device with BitDM, open it first: sometimes that alone fixes it.\n\nOtherwise tap "Sign out all other devices" on the device you want to keep. Its contacts and messages stay, and your contacts reach you there again. The others are signed out. You can add them again later: Settings › Identity & devices › Devices.\n\nIf it fails on your own server, update the server first.',

    // Wohin "Mehr dazu" fuehrt (home/mehr_dazu.dart): was frueher auf den Seiten selbst stand.
    'hilfe.push.frage': 'What does push do?',
    'hilfe.push.antwort':
        'Another app on your phone, such as ntfy, keeps a connection and wakes BitDM '
        'when something is waiting. It is mostly worth it if you use such an app '
        'anyway. Google is not involved: the wake-up goes through '
        'push.bitdm.net.\n\nThe order matters: change the server in ntfy first, and '
        'only then choose push in BitDM. Otherwise BitDM gets an address on another '
        'server and rejects it.\n\nBitDM creates the subscription in ntfy that starts '
        'with "up" itself. Leave it alone.\n\nIn the browser, the push service of your '
        'browser wakes the device. The wake-up is empty: no sender, no text. But the '
        'service sees that this device uses BitDM and when it is woken.',
    'hilfe.verbindung.frage': 'What do Tor, cover traffic and "Nearby only" do?',
    'hilfe.verbindung.antwort':
        'The switches are under Settings › Connection.\n\n• Connect via Tor: hides '
            'your IP address, from our server too. On Android the Orbot app has to be '
            'running, on a computer a Tor service. If nothing answers there, BitDM does '
            'not connect at all instead of going around Tor. Bluetooth does not go through '
            'Tor, and on the iPhone Tor is not tested yet.\n• Cover traffic: sends empty '
            'packets at random times. Someone watching your line then cannot tell when you '
            'really write. The server still can. It uses some data.\n• Use Bluetooth '
            '(Android): reaches contacts close by when the server cannot be reached.\n• '
            'Nearby only (Android): BitDM no longer contacts any server, not for the '
            'wallet either. Messages only go to contacts in Bluetooth range. Everything '
            'else waits and goes out by itself once you switch it off. It is not flight '
            'mode: other apps keep using the internet, and someone watching your network '
            'sees that BitDM has gone quiet.\n\nBluetooth step by step: "Does BitDM work '
            'without internet?"',
    'hilfe.privat.frage': 'What do the switches under "Privacy" do?',
    'hilfe.privat.antwort':
        '• Disappearing messages: applies to everything you send from then on. You can '
        'choose something else in each chat.\n• Read receipts: your contacts see that '
        'you have read their message.\n• Typing indicator: shows that you are writing. '
        'Both of you must have it on.\n• Screenshot protection: BitDM is then missing '
        'from screenshots and recordings, on Android and Windows. Linux and the iPhone '
        'do not have it, on the Mac it is only tested from macOS 27.3.\n• Blocked: '
        'everyone you have blocked is listed here, and this is where you undo it.',
    'hilfe.sicherung.frage': 'What is in a backup?',
    'hilfe.sicherung.antwort':
        'Contacts with the names you give them, groups and messages, as one encrypted '
        'file. Only your 12 words open it.\n\nNot included:\n• disappearing messages '
        'and view-once items\n• photos and files, unless you choose "With files". Then '
        'up to 100 MB fit in, the smallest first. Without them you can only load them '
        'again while the server still has them (14 days).\n\nTo restore: enter your 12 '
        'words on the new device first, then Settings › Backup › Restore. The file is '
        'named like "bitdm-sicherung-….bitdm".\n\nBitDM reminds you once if there has '
        'been no backup for a week. You can switch that off on the same page.',
    'hilfe.export.frage': 'What is in a chat export?',
    'hilfe.export.antwort':
        'Date, time, names and texts, as a file that anyone can read. The names only '
        'you see are in it too. The file is not encrypted: keep it safe and delete it '
        'when you no longer need it.\n\nNot included are photos and files (only their '
        'name), view-once items, disappearing messages and parts of your 12 '
        'words.\n\nIf you only want to keep or move your chats, use a backup instead. '
        'It is encrypted.',
    'hilfe.notfall.frage': 'What do I do in an emergency?',
    'hilfe.notfall.antwort':
        '• Delete everything fast: "Panic mode", at the very bottom of the settings. '
        'Identity, contacts, messages and a wallet are then gone from this device.\n• '
        'Someone forces you to unlock: type your panic word instead of the password. '
        'BitDM silently deletes everything and looks freshly installed.\n• Your phone '
        'is gone: your trusted contacts can wipe it together while BitDM is unlocked '
        'and online there.\n\nYou have to set up the panic word and remote wipe '
        'beforehand: Settings › Emergency.\n\nYour 12 words bring back the identity, '
        'only a backup brings back the chats.',
    'hilfe.fern.frage': 'How does remote wipe work?',
    'hilfe.fern.antwort':
        'Several trusted contacts can have this device wiped together, one alone '
        'cannot.\n\n1. Tick them under Settings › Emergency › Remote wipe and choose '
        'how many must ask (2 to 4).\n2. If it comes to it, they ask for it in their '
        'chat with you: with the command /wipe or with your code word. Enough of them '
        'must do so within 24 hours.\n3. Then a countdown of 10 minutes runs. You can '
        'stop it in BitDM, only by unlocking.\n4. After that everything on this device '
        'is gone: identity, contacts, messages, files and a wallet.\n\nIt only works '
        'while BitDM is unlocked and online there. Locked, it cannot read the request; '
        'the lock then protects your messages.\n\nThe code word has at least 6 '
        'characters, upper and lower case do not matter. Tell your trusted contacts in '
        'person, not through BitDM. It does not show up in the chat. From anyone else '
        'it is an ordinary message.',
    'hilfe.wallet.frage': 'How does the wallet work?',
    'hilfe.wallet.antwort':
        'It is a small Bitcoin wallet inside BitDM, still experimental. Start on a '
        'test network. With real money you can lose it.\n\n• It has its own 12 words, '
        'not those of your identity. Whoever has them has the money. Without them it '
        'is gone if this device is gone.\n• Panic mode, the panic word and remote wipe '
        'delete the wallet too.\n• It asks a server of your choice for balance and '
        'fees (it has to speak Esplora). That server sees your wallet addresses and '
        'your IP address. This does not work over Tor yet.\n• A payment that was sent '
        'cannot be taken back. If it is unclear whether it arrived, send the same one '
        'again and not a new one: it only counts once.\n\nIf the wallet no longer '
        'opens, you can delete it and set it up again with its 12 words.',
    'hilfe.pruefnummer.frage': 'What is the safety number?',
    'hilfe.pruefnummer.antwort':
        'With it you check that nobody sits between you. Tap the name at the top of '
        'the chat and compare the 60 digits, side by side or in a call where you hear '
        'each other. Or one of you scans the other’s code. If they match, you are '
        'really writing with that person.\n\nThe number of a contact never changes: in '
        'BitDM the ID is the key.\n\nThe key picture is only a quick comparison. And '
        'neither protects a device that someone else can get into.\n\nFor the curious: '
        'BitDM uses libsignal, Signal’s own library, with PQXDH (X25519 and '
        'Kyber-1024) to start and Double Ratchet after that.',
    'hilfe.melden.frage': 'What happens when I report someone?',
    'hilfe.melden.antwort':
        'Press and hold the chat, or right-click it on a PC, and choose "Report". The '
        'report holds the ID, the reason and the messages you tick. We see no others: '
        'BitDM cannot read your chats.\n\nIt goes from your mail app to '
        'kontakt@bitdm.net as an email. We then see your email address, and an email '
        'is not as well protected as a BitDM chat.\n\nWe can block the ID on our '
        'server. We report illegal content to the authorities when it is reported to '
        'us.',
    'hilfe.gruppe.frage': 'How do groups work?',
    'hilfe.gruppe.antwort':
        'A group holds up to 20 people.\n\n• Only the admin can add and remove people. '
        'If the admin leaves, another member takes over.\n• Whoever is removed or '
        'leaves gets nothing new, but keeps what they already have. If they come back, '
        'they miss the time in between.\n• "Not confirmed yet" means: the group and '
        'your messages have probably not arrived there. Maybe the device is off, or '
        'you are not in the contacts there. Once you have each other as contacts, the '
        'group follows by itself.\n\nFor announcements to more people there is the '
        'distribution list.',
    'hilfe.namen.frage': 'How do I give someone a name?',
    'hilfe.namen.antwort':
        'Open the chat and tap the contact at the top. Only you see the name, on your '
        'other devices too; the other person never learns it. Without a name BitDM '
        'shows the ID and a pattern.\n\nIt is included in a backup and in a chat '
        'export. Names for people you only know from a group stay on this device and '
        'are missing from the backup too.',

    'hilfe.verloren.frage': 'Phone lost or broken?',
    'hilfe.verloren.antwort':
        'Your 12 words bring your identity back on a new device: on the start screen '
            'choose "{restoreLink}". Messages only return from a backup '
            '(Settings › Backup), and that opens only with the same 12 words.\n\nIf '
            'another device of yours is still signed in, it confirms the new one with a '
            'code. Contacts and groups then come along too. If none is left, the new '
            'device signs out all the others.\n\nWithout the 12 words (or the parts your '
            'trusted contacts hold) there is no way back. There is no account and no '
            'server that could help.\n\nIf the phone was stolen, several of your trusted '
            'contacts can have it wiped together, if you set that up beforehand and while '
            'BitDM is unlocked and online there. If it had no app lock, or someone knows '
            'your 12 words, a new identity is safer.',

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
        'You can only write once the other person accepts your request. Until then it '
            'stays in your chat list as "Pending". That way nobody can write to you '
            'unasked.\n\nThey only see it when their BitDM reaches the server. That can '
            'take until they next open the app, above all with an app lock. The server '
            'keeps messages for up to 14 days. If yours was not picked up by then, it says '
            '"Not delivered", and you can send it again.\n\nAlso check:\n• Is the ID '
            'right, character by character? A QR code is safest.\n• Is "Nearby only" '
            'switched on? Then the request goes out once you switch it off.\n• Does the '
            'other person still have a version older than 2.0? Then they need to '
            'update.\n• Does your device reach the server? Settings › Connection › Check '
            'connection shows it.',

    'hilfe.hintergrund.frage': 'Why are no messages arriving in the background?',
    'hilfe.hintergrund.antwort':
        'On Android, BitDM checks for new messages every 15 minutes, even when you are '
            'not using it. You can change that under Settings › Notifications & receiving: '
            'live, less often, by push or off. Nothing is lost: the server keeps messages '
            'for up to 14 days.\n\nIf nothing arrives, it is usually the app lock. While '
            'BitDM is locked it cannot fetch anything, because that takes your key, and '
            'the key sits behind the lock. With "Lock again after: Instantly" nothing '
            'arrives in the background; with 1 or 5 minutes only until that time is up. '
            'Around the clock it only works with "Never", or without an app lock.\n\nSome '
            'phones (Xiaomi, Samsung, Huawei, Oppo and others) stop apps in the background '
            'to save battery. "Open battery settings" under Settings › Notifications & '
            'receiving takes you there: allow BitDM without restrictions or switch off '
            'battery optimization for it.\n\nIf messages do arrive but nothing pops up, '
            'notifications for BitDM are usually switched off on the phone, or the chat is '
            'muted.\n\nOn the iPhone, messages only arrive while BitDM is open on the '
            'screen. It cannot alert you there yet.\n\nOn the PC, messages arrive as long '
            'as BitDM is running and not locked. If you close it, they wait at the server '
            'and arrive when you open it again. On the Mac it can keep running in the menu '
            'bar with its window closed; to quit it completely, press Command-Q.',

    'hilfe.grenzen.frage': 'What BitDM cannot do',
    'hilfe.grenzen.antwort':
        '• No voice or video calls, no stories or stickers.\n• No search by phone '
            'number or name. Contacts only come through the ID.\n• Groups have at most 20 '
            'members.\n• A new device sees no old history. It only returns from a '
            'backup.\n• Nearby mode (Bluetooth, no server) exists only on Android 12 or '
            'newer, only for contacts you already have, and only over a few metres.\n• '
            'Nobody can reset a forgotten app password. On the lock screen, "Other ways to '
            'unlock" opens BitDM with your 12 words. Without them the messages on that '
            'device are gone.\n• The server cannot read what you write. But it does see '
            'which ID writes to which other ID, when, and how much, and without Tor also '
            'your IP address. It does not know any names.\n• No messenger protects a '
            'device that is already compromised, or one stolen while unlocked.',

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
        'At the bottom of the chat list, "+ New distribution list": one message, sent '
            'to each person on the list separately, up to 50. Nobody sees who else got it; '
            'it arrives as an ordinary message in the one-to-one chat, and only you get '
            'the replies.',

    'hilfe.panik.frage': 'Panic word',
    'hilfe.panik.antwort':
        'If you are ever forced to unlock, type this word at the lock screen instead '
            'of your password. BitDM then silently deletes the identity, all contacts, all '
            'messages and a wallet, and looks freshly installed. That cannot be '
            'undone.\n\nSet it up under Settings › Emergency › Panic word (it needs an app '
            'lock first). It has at least 4 characters, may be a sentence and must not be '
            'your real password. Upper and lower case matter. If you normally unlock '
            'without an app password, tap "App password" at the lock screen; the button is '
            'there all the same.\n\nYour 12 words bring the identity back. If you saved '
            'them to your password manager, the entry stays there. Delete it yourself if '
            'nobody should find it.\n\nThe "Panic mode" button under Emergency does the '
            'same on the spot.',

    'hilfe.vertraute.frage': 'Trusted contacts',
    'hilfe.vertraute.antwort':
        'Under Settings › Identity & devices you can split your 12 words into parts '
            'for friends. Several together (for example 3 of 5) restore your identity; one '
            'part alone reveals nothing.\n\n• Give each part to a different person.\n• A '
            'part you send as a message stays with them, whatever timer the chat has. On '
            'your side it turns into dots once it has arrived.\n• BitDM does not remember '
            'the parts. If you create new ones, they do not match the old ones.\n• To get '
            'your identity back, paste the parts instead of the 12 words.\n\n"Remote '
            'wipe" under Settings › Emergency is something else: with it, several trusted '
            'contacts wipe a lost phone together, while BitDM is unlocked and online there.',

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
    'hilfe.zeileSub': 'Kurze Antworten',
    'hilfe.mehr': 'Mehr dazu',
    'hilfe.fragenKopf': 'Fragen',
    'hilfe.versteckKopf': 'Versteckte Funktionen',
    'hilfe.pcKopf': 'Am PC',

    // DIE SUCHE (hilfe_suche.dart; andere Woerter dafuer in hilfe_worte.dart)
    'hilfe.suche': 'Hilfe durchsuchen',
    'hilfe.sucheZu': 'Suche schließen',
    'hilfe.nichts': 'Nichts gefunden. Versuch ein einzelnes Wort, etwa „Sicherung“ oder „Passwort“.',
    'hilfe.woerter.frage': 'Wofür sind die 12 Wörter?',
    'hilfe.woerter.antwort':
        'Sie sind deine Identität. Mit ihnen kommst du auf jedem neuen Gerät wieder '
            'hinein, und einen anderen Weg gibt es nicht: kein Konto, kein '
            'Zurücksetzen, kein Server, der helfen könnte.\n\nSchreib sie in dieser '
            'Reihenfolge auf Papier. Wer sie hat, ist du: Fotografiere sie nie und gib '
            'sie auf keiner Webseite ein, außer in BitDM unter bitdm.net/app.\n\n'
            'Chats und Kontakte bringen sie nicht zurück, das kann nur eine '
            'Sicherung.\n\nDu findest sie unter Einstellungen › Identität & Geräte › '
            'Deine 12 Wörter zeigen. Dort kannst du auch deine Notiz prüfen.\n\nHast '
            'du Sorge, den Zettel zu verlieren? Dann teile sie zusätzlich in Stücke für '
            'Freunde auf, siehe „Vertrauenskontakte“.',
    'hilfe.wechsel.frage': 'Wie ziehe ich auf ein neues Handy um?',
    'hilfe.wechsel.antwort':
        'Mach zuerst auf dem alten Handy eine Sicherung: Einstellungen › Sicherung. '
            'Installiere BitDM dann auf dem neuen, wähle „{restoreLink}“ und '
            'öffne dort die Sicherung. Die Wörter bringen deine ID zurück, die Sicherung '
            'deine Chats.\n\nOhne Sicherung kommen keine alten Nachrichten mit. Sie liegen '
            'nur auf dem alten Gerät, auch der Server hat keine Kopie. Neue Nachrichten '
            'kommen ab jetzt auf beiden an.\n\nHast du das alte Gerät noch, hol dir dort '
            'einen Code (Einstellungen › Identität & Geräte › Geräte). Dann kommen '
            'Kontakte und Gruppen von selbst mit.',
    'hilfe.funk.frage': 'Geht BitDM ohne Internet?',
    'hilfe.funk.antwort':
        'Ja, zwischen zwei Android-Handys im selben Raum.\n\n1. Werdet vorher '
            'Kontakte. Die Anfrage braucht Internet.\n2. Schaltet beide „Bluetooth '
            'benutzen“ ein: Einstellungen › Verbindung.\n3. Erlaubt BitDM „Geräte in der '
            'Nähe“. Nach deinem Standort fragt es nie.\n\nBeide Handys brauchen Android '
            '12, Bluetooth 5 und eine BitDM-Fassung nach 2.3.1. Durch Wände reicht es '
            'kaum. Fotos und Dateien brauchen Internet.\n\nNoch strenger ist „Nur in der '
            'Nähe“, siehe die Frage zu Tor und Tarnverkehr.\n\nMit „Für andere '
            'weiterreichen“ trägt dein Handy versiegelte Nachrichten anderer mit, und '
            'andere tragen deine, etwa bei Stromausfall oder in den Bergen. Niemand sieht, '
            'was er trägt, von wem und für wen. Ob eine ankommt, hängt davon ab, wer '
            'vorbeikommt. Wem du schreibst, der muss es auch eingeschaltet haben.',
    'hilfe.dateien.frage': 'Wie groß dürfen Dateien sein?',
    'hilfe.dateien.antwort':
        'In den Apps bis 5 GB, im Browser bis 100 MB. Was niemand abholt, löscht der '
            'Server nach 14 Tagen.\n\nFotos und Sprachnachrichten bis 10 MB kann BitDM '
            'selbst laden: Einstellungen › Chats & Fotos. Das gilt für Kontakte, in dem '
            'Chat, den du offen hast, aber nie über Tor und nie bei „Nur in der '
            'Nähe“.\n\nAus Fotos und Videos entfernt BitDM vor dem Senden Ort, Kamera und '
            'Aufnahmezeit. Andere Dateien behalten ihren Namen und manchmal Angaben wie '
            'den Autor; dann fragt BitDM dich vorher.',
    'hilfe.server.frage': 'Was sieht der Server?',
    'hilfe.server.antwort': 'Nie, was du schreibst, und keine Namen. Er sieht aber, welche ID wann welcher schreibt, ungefähr wie viel, und deine IP-Adresse. Tor verbirgt die IP-Adresse: Einstellungen › Verbindung.',
    'hilfe.eigenserver.frage': 'Kann ich einen eigenen Server benutzen?',
    'hilfe.eigenserver.antwort':
        'Ja: Einstellungen › Verbindung › Server. Schreiben kannst du dann nur mit Leuten am selben Server. Lesen kann deine Nachrichten kein Server, aber bei einem eigenen sieht niemand sonst, wer wann mit wem schreibt.\n\n'
        'Deine ID, Kontakte, Gruppen und Chats bleiben. Wer noch nicht dort ist, bekommt deine Nachrichten, sobald er es ist, in Gruppen höchstens 14 Tage lang. Was am alten Server ankommt, hebt er 14 Tage auf: Du bekommst es, wenn du zurückschaltest. Auch Dateien, die du noch nicht geladen hast, liegen dort.\n\n'
        'Mehrere Geräte: Schalte jedes einzeln um, zuerst eines, das du schon benutzt. Neue fügst du danach hinzu.\n\n'
        'Neue Versionen kommen weiter von bitdm.net. Ein eigener Server sagt sie dir vielleicht nicht an, sieh dort also ab und zu nach.\n\n'
        'Zum Betreiben brauchst du einen Rechner im Internet mit eigenem Namen. Die Anleitung steht auf bitdm.net/docs.html.',
    'hilfe.aufnahme.frage': 'Sehen andere BitDM, wenn ich den Bildschirm teile?',
    'hilfe.aufnahme.antwort': 'Nicht, solange der „Screenshot-Schutz“ an ist, auf Android und Windows. Das Fenster fehlt dann in Bildschirmfotos, Aufnahmen und Streams. Im Browser geht das nicht. Du findest ihn unter Einstellungen › Privatsphäre.',
    'hilfe.schloss.frage': 'Wie sperre ich BitDM?',
    'hilfe.schloss.antwort':
        'Unter Einstellungen › App-Sperre. Ein App-Passwort geht überall. Auf Android '
            'gibt es außerdem Fingerabdruck oder Gesicht, die Gerätesperre und einen '
            'Sicherheitsschlüssel, auf Mac und iPhone Touch ID oder Face ID.\n\nJeder '
            'eingerichtete Weg öffnet BitDM allein. Ohne einen öffnet BitDM ohne Rückfrage, '
            'und deine Schlüssel liegen im Schlüsselbund des Geräts: Wer es benutzen '
            'kann oder seine Dateien samt Schlüsselbund kopiert, liest jede Nachricht '
            'und kann deine Identität benutzen. Im Browser gibt es deine Identität dann '
            'nur bis zum nächsten Neuladen.\n\nRichte am besten zwei ein: Kommt am '
            'Gerät ein neuer Finger dazu oder geht der Schlüssel verloren, helfen sonst '
            'nur noch deine 12 Wörter.\n\nEin Sicherheitsschlüssel muss „hmac-secret“ '
            'können. Ob deiner das kann, prüft BitDM beim Einrichten für dich.\n\nNimm als '
            'Passwort vier oder mehr zufällige Wörter. Wer die Dateien von deinem Gerät '
            'kopiert, kann beliebig lange raten, und ein kurzes Passwort hält das nicht '
            'aus. Zurücksetzen kann es niemand.\n\nSolange BitDM gesperrt ist, kommt '
            'nichts an. Wann es sich sperrt, stellst du unter „Wieder sperren nach“ ein.',
    'hilfe.mehrere.frage': 'Kann ich BitDM auf mehreren Geräten benutzen?',
    'hilfe.mehrere.antwort':
        'Ja, auf bis zu fünf. Auf dem neuen Gerät brauchst du deine 12 Wörter und '
            'einen Code von einem, das du schon benutzt: Einstellungen › Identität & '
            'Geräte › Geräte. Kontakte und Gruppen kommen von selbst mit, ältere '
            'Nachrichten nur mit einer Sicherung.\n\nDort meldest du ein Gerät auch ab. Es '
            'bekommt dann nichts mehr. Seine Chats und seine Wallet bleiben dort '
            'verschlüsselt liegen; nur deine 12 Wörter öffnen sie wieder.\n\nKennt jemand '
            'deine 12 Wörter, hilft Abmelden nicht: Er kann alle deine Geräte abmelden und '
            'deine Identität übernehmen. Dann leg eine neue Identität an und gib deinen '
            'Kontakten die neue ID.',
    'hilfe.anrufe.frage': 'Kann ich telefonieren oder große Gruppen anlegen?',
    'hilfe.anrufe.antwort': 'Telefonieren kann BitDM nicht. In eine Gruppe passen bis zu 20 Leute. Für Ankündigungen an mehr Leute gibt es die Verteilerliste.',
    'hilfe.weg.frage': 'Können Nachrichten von selbst verschwinden?',
    'hilfe.weg.antwort': 'Ja, nach einer Stunde, einem Tag oder einer Woche. Tippe oben im Chat auf den Namen, oder stell es für alle Chats ein: Einstellungen › Privatsphäre.',
    'hilfe.passwortmanager.frage': 'Kann ich die 12 Wörter im Passwortmanager speichern?',
    'hilfe.passwortmanager.antwort': 'Ja, auf Android ab 14 und im Browser: Einstellungen › Identität & Geräte › Deine 12 Wörter zeigen. In den Apps für iPhone, Mac, Windows und Linux kannst du sie nur kopieren. Apple verlangt dafür ein bezahltes Entwicklerkonto, Windows und Linux haben keinen gemeinsamen Weg.\n\nWer in deinen Passwortmanager kommt, hat deine ganze Identität. Viele gleichen über die Server ihres Herstellers ab. Löschst du in BitDM alles, bleibt der Eintrag dort stehen. Lösch ihn selbst, wenn ihn niemand finden soll. Am sichersten bleibt Papier.\n\nZurück holst du sie beim Einrichten über „{restoreLink}“. Der Eintrag heißt „BitDM“ mit Anfang und Ende deiner ID.',
    'hilfe.haken.frage': 'Was bedeuten die Häkchen?',
    'hilfe.haken.antwort': 'Uhr: wartet noch. Ein Haken: gesendet. Zwei Haken: angekommen. Zwei Haken in einem gefüllten Feld: gelesen. Ausrufezeichen: nicht angekommen. Im Thema „Glas“ steht es als Wort da. „Gelesen“ siehst du nur, wenn ihr beide Lesebestätigungen an habt: Einstellungen › Privatsphäre.',
    'hilfe.nerven.frage': 'Wie werde ich jemanden los?',
    'hilfe.nerven.antwort':
        'Halte den Chat in der Liste gedrückt, am PC mit der rechten Maustaste, und '
            'wähle „Blockieren“. Von dieser Person kommt dann nichts mehr an, auf keinem '
            'deiner Geräte. Rückgängig machst du es unter Einstellungen › '
            'Privatsphäre.\n\nBitDM sagt es ihr nicht. Sie kann aber merken, dass ihre '
            'Nachrichten nie als zugestellt erscheinen.\n\nIn gemeinsamen Gruppen siehst '
            'du ihre neuen Nachrichten nicht mehr. Die anderen sehen sie weiter, und was '
            'du dort schreibst, bekommt auch sie.\n\nDer Chat wird auf diesem Gerät '
            'gelöscht und kommt beim Aufheben nicht zurück.',
    'hilfe.zurueck.frage': 'Falsch geschickt, was nun?',
    'hilfe.zurueck.antwort': 'Halte die Nachricht gedrückt, am PC mit der rechten Maustaste. „Bearbeiten“ verbessert sie, „Für alle löschen“ nimmt sie auch beim anderen weg. Hat er sie schon gelesen oder kopiert, lässt sich das nicht zurücknehmen.',
    'hilfe.alles.frage': 'Wie lösche ich BitDM ganz?',
    'hilfe.alles.antwort': 'Einstellungen, ganz unten: „Panik-Modus“. Damit sind deine Identität, alle Kontakte und alle Nachrichten auf diesem Gerät weg. Danach kannst du die App entfernen. Ein Konto, das übrig bliebe, gibt es nicht. Mit deinen 12 Wörtern kannst du später wiederkommen, ohne Sicherung aber ohne deine Chats.',
    'hilfe.kosten.frage': 'Was kostet BitDM?',
    'hilfe.kosten.antwort': 'Nichts. Es gibt keine Werbung und kein Abo. BitDM ist ein unabhängiges, quelloffenes Projekt aus Deutschland.',
    'hilfe.geraeteliste.frage': 'Warum fragt BitDM, welches Gerät ich behalten will?',
    'hilfe.geraeteliste.antwort': 'Der Server hat Daten verloren und weiß nicht mehr, welche Geräte dir gehören. Hast du noch ein Gerät mit BitDM, öffne es zuerst: Manchmal löst es sich damit schon.\n\nSonst tippe auf dem Gerät, das du behalten willst, auf „Alle anderen Geräte abmelden“. Kontakte und Nachrichten darauf bleiben, und deine Kontakte erreichen dich dort wieder. Die anderen werden abgemeldet. Du kannst sie später wieder hinzufügen: Einstellungen › Identität & Geräte › Geräte.\n\nKlappt es bei deinem eigenen Server nicht, aktualisiere zuerst den Server.',

    // Wohin "Mehr dazu" fuehrt (home/mehr_dazu.dart): was frueher auf den Seiten selbst stand.
    'hilfe.push.frage': 'Was bringt Push?',
    'hilfe.push.antwort':
        'Eine andere App auf deinem Handy, etwa ntfy, hält eine Verbindung und weckt '
        'BitDM, wenn etwas wartet. Das lohnt sich vor allem, wenn du so eine App '
        'ohnehin benutzt. Google ist nicht beteiligt: Der Anstoß läuft über '
        'push.bitdm.net.\n\nDie Reihenfolge zählt: Stell in ntfy zuerst den Server um '
        'und wähle erst danach Push in BitDM. Sonst bekommt BitDM eine Adresse auf '
        'einem fremden Server und lehnt sie ab.\n\nDas Abo in ntfy, das mit „up“ '
        'anfängt, legt BitDM selbst an. Lass es stehen.\n\nIm Browser weckt der '
        'Push-Dienst deines Browsers das Gerät. Der Anstoß ist leer: kein Absender, '
        'kein Text. Der Dienst sieht aber, dass dieses Gerät BitDM benutzt und wann es '
        'geweckt wird.',
    'hilfe.verbindung.frage': 'Was machen Tor, Tarnverkehr und „Nur in der Nähe“?',
    'hilfe.verbindung.antwort':
        'Die Schalter stehen unter Einstellungen › Verbindung.\n\n• Über Tor '
            'verbinden: verbirgt deine IP-Adresse, auch vor unserem Server. Auf Android '
            'muss dafür die App Orbot laufen, am Rechner ein Tor-Dienst. Antwortet dort '
            'nichts, verbindet sich BitDM gar nicht, statt an Tor vorbeizugehen. Bluetooth '
            'geht nicht über Tor, und auf dem iPhone ist Tor noch nicht geprüft.\n• '
            'Tarnverkehr: schickt zu zufälligen Zeiten leere Pakete mit. Wer deine Leitung '
            'beobachtet, sieht dann nicht, wann du wirklich schreibst. Der Server sieht es '
            'weiter. Es kostet etwas Daten.\n• Bluetooth benutzen (Android): erreicht '
            'Kontakte in der Nähe, wenn der Server nicht zu erreichen ist.\n• Nur in der '
            'Nähe (Android): BitDM spricht gar keinen Server mehr an, auch nicht für die '
            'Wallet. Nachrichten gehen nur noch an Kontakte in Bluetooth-Reichweite. Alles '
            'andere wartet und geht von selbst hinaus, sobald du den Schalter '
            'ausschaltest. Es ist kein Flugmodus: Andere Apps benutzen das Internet '
            'weiter, und wer dein Netz beobachtet, sieht, dass BitDM still geworden '
            'ist.\n\nSchritt für Schritt zu Bluetooth: „Geht BitDM ohne Internet?“',
    'hilfe.privat.frage': 'Was machen die Schalter unter „Privatsphäre“?',
    'hilfe.privat.antwort':
        '• Selbstlöschende Nachrichten: gilt für alles, was du ab dann schickst. In '
        'jedem Chat kannst du etwas anderes wählen.\n• Lesebestätigungen: Deine '
        'Kontakte sehen, dass du ihre Nachricht gelesen hast.\n• Tipp-Anzeige: zeigt, '
        'dass du gerade schreibst. Beide müssen sie anhaben.\n• Screenshot-Schutz: '
        'BitDM fehlt dann in Bildschirmfotos und Aufnahmen, auf Android und Windows. '
        'Unter Linux und auf dem iPhone gibt es das nicht, am Mac ist es erst ab macOS '
        '27.3 geprüft.\n• Blockiert: Hier stehen alle, die du blockiert hast, und hier '
        'hebst du es auf.',
    'hilfe.sicherung.frage': 'Was steht in einer Sicherung?',
    'hilfe.sicherung.antwort':
        'Kontakte mit den Namen, die du ihnen gibst, Gruppen und Nachrichten, als eine '
        'verschlüsselte Datei. Nur deine 12 Wörter öffnen sie.\n\nNicht darin:\n• '
        'selbstlöschende Nachrichten und Einmal-Ansichten\n• Fotos und Dateien, außer '
        'du wählst „Mit Dateien“. Dann passen bis 100 MB hinein, die kleinsten zuerst. '
        'Ohne kannst du sie nur neu laden, solange der Server sie noch hat (14 '
        'Tage).\n\nEinspielen: Gib auf dem neuen Gerät erst deine 12 Wörter ein, dann '
        'Einstellungen › Sicherung › Einspielen. Die Datei heißt wie '
        '„bitdm-sicherung-….bitdm“.\n\nBitDM erinnert dich einmal, wenn es eine Woche '
        'lang keine Sicherung gab. Abschalten kannst du das auf derselben Seite.',
    'hilfe.export.frage': 'Was steht in einem Chat-Export?',
    'hilfe.export.antwort':
        'Datum, Uhrzeit, Namen und Texte, als Datei, die jeder lesen kann. Auch die '
        'Namen, die nur du siehst, stehen darin. Die Datei ist nicht verschlüsselt: '
        'Bewahre sie sicher auf und lösche sie, wenn du sie nicht mehr '
        'brauchst.\n\nNicht darin sind Fotos und Dateien (nur ihr Name), '
        'Einmal-Ansichten, selbstlöschende Nachrichten und Teile deiner 12 '
        'Wörter.\n\nWillst du deine Chats nur aufheben oder umziehen, nimm lieber eine '
        'Sicherung. Die ist verschlüsselt.',
    'hilfe.notfall.frage': 'Was mache ich im Notfall?',
    'hilfe.notfall.antwort':
        '• Schnell alles löschen: „Panik-Modus“, ganz unten in den Einstellungen. '
        'Identität, Kontakte, Nachrichten und eine Wallet sind dann auf diesem Gerät '
        'weg.\n• Jemand zwingt dich zu entsperren: Tippe dein Panik-Wort statt des '
        'Passworts. BitDM löscht still alles und sieht aus wie frisch installiert.\n• '
        'Dein Telefon ist weg: Deine Vertrauenskontakte können es gemeinsam löschen, '
        'solange BitDM dort entsperrt und online ist.\n\nPanik-Wort und Fernlöschung '
        'musst du vorher einrichten: Einstellungen › Notfall.\n\nDie Identität holen '
        'deine 12 Wörter zurück, die Chats nur eine Sicherung.',
    'hilfe.fern.frage': 'Wie funktioniert die Fernlöschung?',
    'hilfe.fern.antwort':
        'Mehrere Vertrauenskontakte können dieses Gerät gemeinsam löschen lassen, '
        'einer allein nicht.\n\n1. Kreuz sie unter Einstellungen › Notfall › '
        'Fernlöschung an und wähle, wie viele bitten müssen (2 bis 4).\n2. Im '
        'Ernstfall bitten sie im Chat mit dir darum: mit dem Befehl /wipe oder mit '
        'deinem Codewort. Das müssen genug von ihnen innerhalb von 24 Stunden tun.\n3. '
        'Dann läuft ein Countdown von 10 Minuten. Abbrechen kannst du ihn in BitDM, '
        'nur mit deiner Entsperrung.\n4. Danach ist auf diesem Gerät alles weg: '
        'Identität, Kontakte, Nachrichten, Dateien und eine Wallet.\n\nDas wirkt nur, '
        'solange BitDM dort entsperrt und online ist. Gesperrt kann es die Bitte nicht '
        'lesen; dann schützt die Sperre deine Nachrichten.\n\nDas Codewort hat '
        'mindestens 6 Zeichen, Groß- und Kleinschreibung ist egal. Sag es deinen '
        'Vertrauenskontakten persönlich, nicht über BitDM. Im Chat erscheint es nicht. '
        'Von allen anderen ist es eine gewöhnliche Nachricht.',
    'hilfe.wallet.frage': 'Wie funktioniert die Wallet?',
    'hilfe.wallet.antwort':
        'Es ist eine kleine Bitcoin-Wallet in BitDM, noch experimentell. Fang in einem '
        'Testnetz an. Mit echtem Geld kannst du es verlieren.\n\n• Sie hat eigene 12 '
        'Wörter, nicht die deiner Identität. Wer sie hat, hat das Geld. Ohne sie ist '
        'es weg, wenn dieses Gerät weg ist.\n• Panik-Modus, Panik-Wort und '
        'Fernlöschung löschen auch die Wallet.\n• Guthaben und Gebühren fragt sie bei '
        'einem Server ab, den du wählen kannst (er muss Esplora sprechen). Er sieht '
        'deine Wallet-Adressen und deine IP-Adresse. Über Tor geht das noch nicht.\n• '
        'Eine gesendete Zahlung lässt sich nicht zurückholen. Ist unklar, ob sie '
        'ankam, sende dieselbe noch einmal und keine neue: Sie gilt nur '
        'einmal.\n\nGeht die Wallet nicht mehr auf, kannst du sie löschen und mit '
        'ihren 12 Wörtern neu einrichten.',
    'hilfe.pruefnummer.frage': 'Was ist die Prüfnummer?',
    'hilfe.pruefnummer.antwort':
        'Mit ihr prüft ihr, dass niemand zwischen euch sitzt. Tippe im Chat oben auf '
        'den Namen und vergleicht die 60 Ziffern, nebeneinander oder in einem Anruf, '
        'in dem ihr euch hört. Oder einer scannt den Code des anderen. Sind sie '
        'gleich, schreibst du wirklich mit dieser Person.\n\nDie Nummer eines Kontakts '
        'ändert sich nie: Bei BitDM ist die ID der Schlüssel.\n\nDas Schlüsselbild ist '
        'nur ein schneller Vergleich. Und ein Gerät, an das jemand anderes herankommt, '
        'schützt beides nicht.\n\nFür Neugierige: BitDM benutzt libsignal, die '
        'Bibliothek von Signal, mit PQXDH (X25519 und Kyber-1024) für den Start und '
        'danach Double Ratchet.',
    'hilfe.melden.frage': 'Was passiert, wenn ich jemanden melde?',
    'hilfe.melden.antwort':
        'Halte den Chat gedrückt, am PC mit der rechten Maustaste, und wähle „Melden“. '
        'In der Meldung stehen die ID, der Grund und die Nachrichten, die du ankreuzt. '
        'Andere sehen wir nicht: BitDM kann deine Chats nicht lesen.\n\nSie geht als '
        'E-Mail aus deinem Mailprogramm an kontakt@bitdm.net. Wir sehen dann deine '
        'Mailadresse, und eine E-Mail ist nicht so gut geschützt wie ein '
        'BitDM-Chat.\n\nWir können die ID an unserem Server sperren. Strafbare Inhalte '
        'melden wir den Behörden, wenn sie uns gemeldet werden.',
    'hilfe.gruppe.frage': 'Wie funktionieren Gruppen?',
    'hilfe.gruppe.antwort':
        'In eine Gruppe passen bis zu 20 Leute.\n\n• Hinzufügen und entfernen kann nur '
        'der Admin. Geht er, übernimmt ein anderes Mitglied.\n• Wer entfernt wird oder '
        'geht, bekommt nichts Neues mehr, behält aber, was er schon hat. Kommt er '
        'zurück, fehlt ihm die Zeit dazwischen.\n• „Noch nicht bestätigt“ heißt: Dort '
        'sind die Gruppe und deine Nachrichten wahrscheinlich noch nicht angekommen. '
        'Vielleicht ist das Gerät aus, oder du stehst dort nicht in den Kontakten. '
        'Sobald ihr euch gegenseitig als Kontakt habt, kommt die Gruppe von selbst '
        'nach.\n\nFür Ankündigungen an mehr Leute gibt es die Verteilerliste.',
    'hilfe.namen.frage': 'Wie gebe ich jemandem einen Namen?',
    'hilfe.namen.antwort':
        'Öffne den Chat und tippe oben auf den Kontakt. Den Namen siehst nur du, auch '
        'auf deinen anderen Geräten; die andere Person erfährt ihn nie. Ohne Namen '
        'zeigt BitDM die ID und ein Muster.\n\nIn einer Sicherung und in einem '
        'Chat-Export steht er mit. Namen für Leute, die du nur aus einer Gruppe '
        'kennst, bleiben auf diesem Gerät und fehlen auch in der Sicherung.',

    'hilfe.verloren.frage': 'Telefon verloren oder kaputt?',
    'hilfe.verloren.antwort':
        'Mit deinen 12 Wörtern holst du deine Identität auf einem neuen Gerät zurück: '
            'auf dem Startbildschirm „{restoreLink}“. Nachrichten kommen nur '
            'aus einer Sicherung zurück (Einstellungen › Sicherung), und die geht auch nur '
            'mit denselben 12 Wörtern auf.\n\nIst noch ein anderes Gerät von dir '
            'angemeldet, bestätigt es das neue mit einem Code. Dann kommen auch Kontakte '
            'und Gruppen mit. Ist keins mehr da, meldet das neue Gerät alle anderen '
            'ab.\n\nOhne die 12 Wörter (oder die Teile deiner Vertrauenskontakte) gibt es '
            'keinen Weg zurück. Es gibt kein Konto und keinen Server, der helfen '
            'könnte.\n\nWurde das Telefon gestohlen, können mehrere deiner '
            'Vertrauenskontakte es gemeinsam löschen lassen, wenn du das vorher '
            'eingerichtet hast und solange BitDM dort entsperrt und online ist. Hatte es '
            'keine App-Sperre oder kennt jemand deine 12 Wörter, ist eine neue Identität '
            'sicherer.',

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
        'Schreiben könnt ihr erst, wenn die andere Person deine Anfrage annimmt. Bis '
            'dahin steht sie als „Ausstehend“ in deiner Chatliste. So kann niemand '
            'ungefragt schreiben.\n\nDie andere Person sieht die Anfrage erst, wenn ihr '
            'BitDM den Server erreicht. Das kann dauern, bis sie die App das nächste Mal '
            'öffnet, vor allem mit App-Sperre. Der Server hebt Nachrichten bis zu 14 Tage '
            'auf. Hat sie bis dahin niemand abgeholt, steht „Nicht angekommen“ daran, und '
            'du kannst sie noch einmal senden.\n\nPrüf außerdem:\n• Stimmt die ID Zeichen '
            'für Zeichen? Per QR-Code ist es am sichersten.\n• Ist „Nur in der Nähe“ an? '
            'Dann geht die Anfrage hinaus, sobald du den Schalter ausschaltest.\n• Hat die '
            'andere Person noch eine Version vor 2.0? Dann muss sie aktualisieren.\n• '
            'Erreicht dein Gerät den Server? Das zeigt Einstellungen › Verbindung › '
            'Verbindung prüfen.',

    'hilfe.hintergrund.frage': 'Warum kommen keine Nachrichten im Hintergrund?',
    'hilfe.hintergrund.antwort':
        'Auf Android sieht BitDM alle 15 Minuten nach neuen Nachrichten, auch wenn du '
            'es gerade nicht benutzt. Ändern kannst du das unter Einstellungen › Meldungen '
            '& Empfang: ständig, seltener, per Push oder aus. Verloren geht nichts: Der '
            'Server hebt Nachrichten bis zu 14 Tage auf.\n\nKommt nichts an, liegt es '
            'meist an der App-Sperre. Solange BitDM gesperrt ist, kann es nichts abholen, '
            'denn dafür braucht es deinen Schlüssel, und der liegt hinter der Sperre. Bei '
            '„Wieder sperren nach: Sofort“ kommt im Hintergrund nichts an, bei 1 oder 5 '
            'Minuten nur, bis die Frist um ist. Rund um die Uhr geht es nur mit „Nie“ oder '
            'ohne App-Sperre.\n\nManche Handys (Xiaomi, Samsung, Huawei, Oppo und andere) '
            'beenden Apps im Hintergrund, um Akku zu sparen. „Akku-Einstellungen öffnen“ '
            'unter Einstellungen › Meldungen & Empfang führt dorthin: BitDM ohne '
            'Einschränkungen erlauben oder die Akku-Optimierung dafür '
            'ausschalten.\n\nKommen Nachrichten an, aber ohne Hinweis, sind meist die '
            'Benachrichtigungen für BitDM im Handy ausgeschaltet, oder der Chat ist '
            'stumm.\n\nAuf dem iPhone kommt nur etwas an, solange BitDM offen auf dem '
            'Bildschirm ist. Melden kann es dort noch nichts.\n\nAm PC kommen Nachrichten '
            'an, solange BitDM läuft und nicht gesperrt ist. Schließt du es, warten sie '
            'beim Server und kommen beim nächsten Öffnen. Am Mac kann es bei geschlossenem '
            'Fenster oben in der Menüleiste weiterlaufen; ganz beenden: Befehl-Q.',

    'hilfe.grenzen.frage': 'Was BitDM nicht kann',
    'hilfe.grenzen.antwort':
        '• Keine Sprach- oder Videoanrufe, keine Storys oder Sticker.\n• Keine Suche '
            'nach Telefonnummer oder Namen. Kontakte kommen nur über die ID.\n• Gruppen '
            'haben höchstens 20 Mitglieder.\n• Ein neues Gerät sieht keinen alten Verlauf. '
            'Er kommt nur aus einer Sicherung zurück.\n• Den Nahbereich (Bluetooth, ohne '
            'Server) gibt es nur ab Android 12, nur mit Kontakten, die du schon hast, und '
            'nur über wenige Meter.\n• Ein vergessenes App-Passwort kann niemand '
            'zurücksetzen. Am Sperrbildschirm öffnet „Anders entsperren“ BitDM mit deinen '
            '12 Wörtern. Ohne sie sind die Nachrichten auf dem Gerät weg.\n• Der Server '
            'kann nicht lesen, was du schreibst. Er sieht aber, welche ID wann an welche '
            'andere schreibt und wie viel, und ohne Tor auch deine IP-Adresse. Namen kennt '
            'er nicht.\n• Kein Messenger schützt ein Gerät, das schon befallen ist, oder '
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
        'Unten in der Chatliste: „+ Neue Verteilerliste“. Eine Nachricht, einzeln an '
            'jede Person der Liste verschickt, bis zu 50. Niemand sieht, wer sie noch '
            'bekam; sie kommt als gewöhnliche Nachricht im Einzelchat an, und Antworten '
            'bekommst nur du.',

    'hilfe.panik.frage': 'Panik-Wort',
    'hilfe.panik.antwort':
        'Wirst du je gezwungen zu entsperren, tippst du am Sperrbildschirm dieses Wort '
            'statt deines Passworts. BitDM löscht dann still die Identität, alle Kontakte, '
            'alle Nachrichten und eine Wallet und sieht danach aus wie frisch installiert. '
            'Das lässt sich nicht rückgängig machen.\n\nEinrichten: Einstellungen › '
            'Notfall › Panik-Wort (braucht erst eine App-Sperre). Es hat mindestens 4 '
            'Zeichen, darf ein Satz sein und nicht dein echtes Passwort. Groß- und '
            'Kleinschreibung zählt. Entsperrst du sonst ohne App-Passwort, tippe am '
            'Sperrbildschirm auf „App-Passwort“; der Knopf steht trotzdem da.\n\nMit den '
            '12 Wörtern holst du die Identität zurück. Hast du sie im Passwortmanager '
            'gespeichert, bleibt der Eintrag dort stehen. Lösch ihn selbst, wenn ihn '
            'niemand finden soll.\n\nDer Knopf „Panik-Modus“ unter Notfall löscht dasselbe '
            'sofort.',

    'hilfe.vertraute.frage': 'Vertrauenskontakte',
    'hilfe.vertraute.antwort':
        'Unter Einstellungen › Identität & Geräte kannst du deine 12 Wörter in Teile '
            'für Freunde aufteilen. Einige zusammen (zum Beispiel 3 von 5) stellen deine '
            'Identität wieder her; ein Teil allein verrät nichts.\n\n• Gib jeden Teil '
            'einer anderen Person.\n• Ein Teil, den du als Nachricht schickst, bleibt bei '
            'ihr stehen, egal welche Frist im Chat eingestellt ist. Bei dir wird er zu '
            'Punkten, sobald er angekommen ist.\n• BitDM merkt sich die Teile nicht. '
            'Erzeugst du neue, passen sie nicht zu den alten.\n• Zum Zurückholen fügst du '
            'die Teile statt der 12 Wörter ein.\n\nEtwas anderes ist die '
            '„Fernlöschung“ unter Einstellungen › Notfall: Damit löschen mehrere '
            'Vertrauenskontakte ein verlorenes Telefon gemeinsam, solange BitDM dort '
            'entsperrt und online ist.',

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

/// NUR UEBER DIE SUCHE zu finden, damit die Liste kurz bleibt und niemanden anschreit.
const List<String> hilfeNurSuche = [
  'woerter', 'wechsel', 'funk', 'dateien', 'server', 'aufnahme',
  'passwortmanager', 'schloss', 'mehrere', 'anrufe', 'weg', 'haken', 'nerven', 'zurueck', 'alles', 'kosten',
  'geraeteliste',
  'eigenserver',
  'push', 'verbindung', 'privat', 'sicherung', 'export', 'notfall', 'fern', 'wallet',
  'pruefnummer', 'melden', 'gruppe', 'namen',
];

/// Die Zeilen der Kuerzel-Uebersicht: `hilfe.k<n>.taste` und `.was`.
/// Ab 7 stehen die Texte in n_dialoge.dart.
const int hilfeKuerzelAnzahl = 10;
