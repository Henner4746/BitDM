// hilfe_worte.dart: wie Leute es nennen, die BitDM nicht kennen. Nie zu sehen, nur fuer die Suche.
//
// Henrik, 27.12.2026: "ganz viele begriffe in die suche ... von leuten die nicht so viel ahnung
// haben". Also Alltag statt Fachwort, auch schief gesagt und falsch geschrieben. FEHLT EIN WORT,
// HIER EINTRAGEN. Einzelne Tippfehler findet hilfe_suche.dart von selbst.

/// Zu den Fragen der Hilfe (`hilfe.<name>.frage`).
const Map<String, Map<String, String>> hilfeWorte = {
  'de': {
    'verloren':
        'geklaut gestohlen klauen dieb diebstahl weg verschwunden verlegt liegengelassen taxi zug defekt kaputt hin schrott '
            'display gesprungen runtergefallen heruntergefallen wasser klo wasserschaden tot startet nicht ausgeraubt '
            'smartphone telefon mobiltelefon zurückholen wiederholen retten konto account',
    'finden':
        'meine id wie heiße ich hier neue nummer eigene adresse hinzufügen hinzufuegen adden kontakt kontakte freund freunde freundin kumpel familie mama papa oma opa eltern bruder '
            'schwester kollege leute personen jemand anschreiben einladen einladung link teilen qr code scannen abfotografieren suchen '
            'name nummer telefonnummer handynummer adressbuch telefonbuch benutzername nickname neuer chat starten anfangen',
    'wartet':
        'anfrage ausstehend hängt klemmt nicht gesendet geht nicht raus uhr sanduhr annehmen bestätigen angenommen freigeben '
            'kommt nicht an antwortet nicht reagiert nicht keine antwort wartet lädt ewig',
    'hintergrund':
        'benachrichtigung benachrichtigungen nachrichten kommen nicht an zu spät verspätet später push meldung meldungen piept nicht '
            'klingelt nicht vibriert nicht ton töne sound geräusch kein ton leise stumm lautlos still akku batterie strom '
            'energiesparen erst beim öffnen zeigt nichts an sperrbildschirm samsung xiaomi huawei',
    'grenzen': 'nachteile nachteil fehlt geht nicht kann nicht einschränkungen sicher sicherheit unsicher gehackt hacker vertrauen seriös '
        'betrug abzocke virus trojaner legal erlaubt audit geprüft',
    'updates': 'aktualisieren aktualisierung version neueste neue neuste update updaten upgrade installieren herunterladen download '
        'veraltet play store playstore app store fdroid',
    'notiz': 'notiz notizen merken merkzettel speichern selbst mir selber schicken selbstgespräch erinnerung einkaufszettel einkaufsliste '
        'todo aufschreiben link merken',
    'liste': 'rundnachricht rundschreiben rundmail newsletter viele leute gleichzeitig alle auf einmal massennachricht verteiler broadcast '
        'kanal channel ankündigung verein',
    'panik': 'panikwort panikpasswort notfall notfallcode schnell alles löschen vernichten zwingen gezwungen zwang polizei kontrolle grenze '
        'zoll razzia erpressung erpresst überfall geheimcode falsches passwort eltern lehrer',
    'vertraute': 'vertraute vertrauensperson freunde familie helfen aufteilen teile stücke fernlöschung fernlöschen aus der ferne löschen '
        'orten codewort notfallkontakt',
    'woerter': 'zwölf 12 worte wörter woerter satz phrase seed wiederherstellung wiederherstellungscode passwort vergessen code vergessen '
        'pin vergessen komme nicht rein nicht mehr rein ausgesperrt ausgeloggt einloggen anmelden login zurücksetzen reset '
        'aufschreiben wohin verloren zettel weg wozu komische englische',
    'wechsel': 'wo sind meine alten nachrichten hin leer verschwunden umzug umziehen neues handy neues telefon neues smartphone gekauft geschenkt handywechsel wechseln wechsel übertragen '
        'rüberziehen mitnehmen verlauf alte nachrichten alte chats behalten kopieren sichern sicherung backup iphone android samsung',
    'funk': 'offline ohne netz kein netz kein empfang funkloch schlechtes internet kein wlan ohne wlan wifi bluetooth blauzahn nähe '
        'nebeneinander flugmodus flugzeug berg wandern festival konzert stromausfall ausland roaming datenvolumen leer aufgebraucht '
        'reichweite meter kein guthaben sim karte',
    'dateien': 'speicher voll speicherplatz lässt sich nicht verschicken foto fotos bild bilder video videos film filme musik lied mp3 pdf dokument datei anhang verschicken schicken senden groß '
        'größe grösse gb mb zu groß maximal wie viel urlaubsvideo zip lädt nicht hoch hochladen qualität',
    'server': 'mitlesen liest mit lesen ausspionieren spionieren spion überwachen überwachung abhören sieht jemand wer kann sehen staat polizei nsa '
        'chef datenschutz privat privatsphäre anonym daten metadaten verkaufen ip adresse standort ort google facebook meta',
    'aufnahme': 'screenshot screenshots screenschot screen bildschirmfoto bildschirm teilen übertragen streamen stream twitch discord obs '
        'teams zoom aufnehmen filmen aufzeichnung schwarz schwarzer bildschirm geht nicht knipsen',
    'schloss': 'sperren abschließen abschliessen verschließen zuschließen schloss passwort kennwort pin code muster fingerabdruck finger '
        'gesicht faceid face id touch id entsperren freundin guckt kinder geschwister neugierig in mein handy geheim halten yubikey stick',
    'mehrere': 'auf iphone geht das auch am ipad macbook zweites gerät zwei handys zweithandy pc computer rechner laptop notebook tablet ipad windows mac linux browser internet '
        'web gleichzeitig verbinden koppeln synchronisieren whatsapp web abmelden ausloggen',
    'anrufe': 'anruf anrufen telefonieren telefonat videoanruf videocall facetime sprechen klingeln gruppe gruppen gruppenchat klasse '
        'verein familie mitglieder leute wie viele maximal personen teilnehmer',
    'weg': 'verschwinden verschwindende selbstlöschend selbst löschen automatisch löschen von alleine timer ablaufen spuren keine spuren '
        'snapchat einmal ansehen frist stunde tag woche alte nachrichten',
    'kosten': 'gemacht entwickler programmiert erfunden entwickelt kostenlos umsonst gratis preis geld bezahlen zahlen abo premium werbung haken an der sache abofalle verdienen wer steckt '
        'dahinter hersteller firma deutsch deutschland quelloffen',
    'alles': 'deinstallieren löschen entfernen konto löschen account löschen profil löschen abmelden austragen alles weg neu anfangen von vorne '
        'zurücksetzen handy verkaufen verschenken weitergeben',
    'haken': 'sieht der andere dass ich gelesen habe lesebestätigung häkchen haken zwei haken doppelte haken blaue haken ein haken uhr ausrufezeichen zeichen symbol angekommen zugestellt '
        'gelesen gesehen hat er gelesen hat sie gelesen ignoriert',
    'nerven': 'komische sachen schreibt mir seltsam eklig drohung droht mobbing blockieren blocken sperren nervt nerven belästigt belästigung stalker spam fremder unbekannt ex melden loswerden '
        'nicht mehr schreiben ruhe vor kontakt löschen entfernen',
    'zurueck': 'falsch geschickt falscher chat aus versehen verschrieben tippfehler peinlich rückgängig zurückholen zurückrufen '
        'zurücknehmen ändern bearbeiten korrigieren nachricht löschen für alle',
  },
  'en': {
    'verloren':
        'stolen steal thief theft gone missing misplaced left taxi train broken broke dead cracked screen dropped water toilet wont '
            'turn on smartphone cell mobile get back recover rescue account',
    'finden':
        'my id what is my name here add adding contact contacts friend friends buddy family mom mum dad grandma parents brother sister colleague people person '
            'someone invite invitation link share qr code scan search name number phone number address book username nickname new chat start',
    'wartet': 'request pending stuck hangs not sent not going out clock hourglass accept approve not delivered no answer not responding waiting loading forever',
    'hintergrund':
        'notification notifications messages not arriving late delayed push alert alerts no sound ring ringing buzz vibrate vibration '
            'silent quiet mute battery power saving only when opened lock screen samsung xiaomi huawei',
    'grenzen': 'limits downside missing cant cannot secure security safe unsafe hacked hacker trust legit scam virus malware legal audit',
    'updates': 'update updates updating upgrade version latest newest new install download outdated play store app store fdroid',
    'notiz': 'note notes memo save myself self send to me reminder shopping list todo write down',
    'liste': 'broadcast newsletter many people at once everyone mass message channel announcement club',
    'panik': 'panic password emergency code quickly delete everything destroy forced force police border customs raid blackmail robbery secret code',
    'vertraute': 'trusted friends family help split parts pieces remote wipe erase from afar locate code word emergency contact',
    'woerter': 'twelve 12 words phrase sentence seed recovery code password forgotten forgot pin locked out cant get in log in login sign in '
        'reset write down lost paper weird what for',
    'wechsel': 'where are my old messages gone empty new phone bought switch switching transfer move moving migrate change history old messages old chats keep copy backup back up iphone android samsung',
    'funk': 'offline without internet no internet no signal no reception bad connection no wifi bluetooth nearby airplane mode plane '
        'mountain hiking festival concert power cut outage abroad roaming out of data range meters sim card',
    'dateien': 'storage full space photo photos picture pictures video videos movie music song mp3 pdf document file attachment send sending big large size gb mb '
        'too large maximum upload quality zip',
    'server': 'read reading spy spying watch surveillance tap who can see government police nsa boss privacy private anonymous data metadata '
        'sell ip address location google facebook meta',
    'aufnahme': 'screenshot screenshots screen shot share screen sharing cast stream streaming twitch discord obs teams zoom record recording black screen',
    'schloss': 'lock locking password passcode pin code pattern fingerprint finger face faceid face id touch id unlock kids siblings nosy hide secret yubikey stick',
    'mehrere': 'on iphone too macbook second device two phones pc computer laptop notebook tablet ipad windows mac linux browser web same time connect link pair sync whatsapp web log out sign out',
    'anrufe': 'call calls calling phone video call facetime talk speak ring group groups group chat class club members people how many maximum',
    'weg': 'disappear disappearing vanish self destruct auto delete automatically timer expire no trace snapchat view once hour day week old messages',
    'kosten': 'developer programmed invented free price money pay cost subscription premium ads advertising catch who made company behind germany open source',
    'alles': 'uninstall delete remove account profile sign off leave start over fresh reset sell phone give away',
    'haken': 'does he know i read it read receipt tick ticks check mark checkmark double two blue one clock exclamation symbol delivered arrived read seen ignored',
    'nerven': 'weird creepy threat threatening bullying writes me block blocking annoying harass harassment stalker spam stranger unknown ex report get rid of remove delete contact',
    'zurueck': 'wrong chat by mistake accident accidentally typo embarrassing undo unsend take back recall edit change correct delete message for everyone',
  },
};

/// Zu den Einstellungen, zusaetzlich zu `n_einst.w_<id>` in n_einst.dart.
const Map<String, Map<String, String>> einstMehrWorte = {
  'de': {
    'id': 'meine nummer kontakt geben visitenkarte',
    'woerter': 'worte aufschreiben passwort vergessen nochmal ansehen anzeigen',
    'geraete': 'pc notebook ipad ausloggen angemeldet verbinden whatsapp web',
    'methoden': 'kennwort pin code muster finger gesicht faceid touchid abschließen sichern sperre',
    'frist': 'geht immer zu ständig passwort eingeben nervt dauernd entsperren',
    'selbst': 'nachrichten verschwinden spuren snapchat alte nachrichten löschen',
    'lesen': 'blaue haken zwei haken gelesen anzeige hat gelesen ausschalten',
    'tippen': 'schreibt drei punkte',
    'screenshot': 'schwarzer bildschirm screenschot discord teilen stream obs',
    'blockiert': 'blocken nervt stalker entblocken entsperren gesperrte leute',
    'sichern': 'sicherungskopie retten übertragen handywechsel verlauf behalten',
    'panik': 'account löschen abmelden ausloggen deinstallieren neu anfangen',
    'fern': 'geklaut diebstahl aus der ferne',
    'hinweise': 'piept nicht kein ton meldung anzeige',
    'empfang': 'kommen nicht an zu spät akku batterie piept klingelt nicht',
    'ruhe': 'lautlos schlafen schule arbeit nachts',
    'bilder': 'datenvolumen sparen galerie speicherplatz voll',
    'test': 'geht nicht funktioniert nicht kaputt lädt nicht kein netz verbindet nicht',
    'tor': 'darknet verstecken ip verbergen',
    'naehe': 'offline kein netz funkloch wlan',
    'thema': 'schwarz weiß bunt aussehen hintergrund hintergrundbild schöner ändern augen nacht',
    'schrift': 'zu klein lesen brille buchstaben vergrößern oma',
    'sprache': 'auf deutsch umstellen ausländisch',
    'update': 'neueste neuste veraltet',
  },
  'en': {
    'id': 'my number contact card',
    'woerter': 'forgot password show again write down',
    'geraete': 'pc notebook ipad log out signed in connect whatsapp web',
    'methoden': 'passcode pin code pattern finger face faceid touchid lock',
    'frist': 'keeps locking always asks password annoying unlock',
    'selbst': 'vanish snapchat traces old messages',
    'lesen': 'blue ticks double check turn off',
    'tippen': 'three dots',
    'screenshot': 'black screen discord share stream obs',
    'blockiert': 'annoying stalker blocked people',
    'sichern': 'copy keep history transfer switch phone',
    'panik': 'delete account log out uninstall start over',
    'fern': 'theft from afar',
    'hinweise': 'no sound alert ring',
    'empfang': 'not arriving late battery ring',
    'ruhe': 'sleep school work night',
    'bilder': 'save data gallery storage full',
    'test': 'not working broken wont load cant connect',
    'tor': 'darknet hide ip',
    'naehe': 'offline no signal wifi',
    'thema': 'black white colour background wallpaper appearance night eyes',
    'schrift': 'too small glasses letters read',
    'sprache': 'change to english foreign',
    'update': 'latest outdated',
  },
};
