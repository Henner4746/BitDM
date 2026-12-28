# Changelog

Alle Fassungen der App BitDM. Details und Belege je Funktion:
[`secure-messenger/docs/FUNKTIONSVERGLEICH.md`](secure-messenger/docs/FUNKTIONSVERGLEICH.md).
Downloads: [GitHub-Releases](https://github.com/Henner4746/BitDM/releases) und <https://bitdm.net>.

## 3.1.0 (29.12.2026)

**Auf Android sieht BitDM jetzt aus wie eine Android-App.** Das Aussehen heißt „Material“. Voreingestellt ist es nur bei neuen Installationen.

- Hast du BitDM schon, bleibt dein Thema. In den Einstellungen steht einmal ein Angebot zum Ausprobieren, das du wegtippen kannst.
- Hell und Dunkel folgen deinem Gerät. Ab Android 12 nimmt BitDM auch dessen Farben.
- Auf anderen Geräten kannst du es wählen: Einstellungen › Aussehen & Sprache.

**Neues Thema „Retro“:** BitDM wie ein Programm auf einem alten PC der Neunziger, mit grauen Fenstern und Titelleisten. Du kannst es auf jedem Gerät und im Browser wählen, von selbst ist es nicht an.

**In drei Schritten eingerichtet:** deine Identität, deine zwölf Wörter, dein erster Kontakt.

- Bei den zwölf Wörtern gibt es „Später“. Solange sie nicht gesichert sind, erinnert dich eine Karte über den Chats.
- App-Passwort, Wörter prüfen und Wörter aufteilen kommen danach, wenn du sie brauchst. Du findest sie in den Einstellungen.
- Benutzt du BitDM schon auf einem anderen Gerät, tippe am Anfang auf „Ich habe BitDM schon“.

**Viel weniger Text in der App.** Jede Seite sagt nur noch, was du dort tun kannst. Alles Weitere steht in der Hilfe, und das Fragezeichen oder „Mehr dazu“ öffnet gleich die passende Antwort. Warnungen bleiben dort, wo du sie brauchst.

**Dein eigener Server, einstellbar in der App.** Einstellungen › Verbindung › Server, oder schon im ersten Schritt beim Einrichten. Selbst bauen musst du BitDM dafür nicht mehr.

- Adresse eintippen oder QR-Code scannen. BitDM prüft vorher, ob dort ein passender BitDM-Server steht und ob Fotos und Dateien gehen.
- Schreiben kannst du danach nur mit Leuten am selben Server. Nachrichten an alle anderen warten und gehen von selbst hinaus, sobald sie dort sind.
- Zurück zu bitdm.net geht jederzeit an derselben Stelle. Weitere Geräte stellst du einzeln um.
- Kein Link, kein QR-Code und keine Nachricht kann deinen Server ändern.
- Im Browser lässt sich der Server nicht wählen.
- Kennt der Server ein Gruppenmitglied gerade nicht, bekommt es die Nachricht bis zu 14 Tage nachgereicht. Bisher fehlte sie ihm.

**Deine zwölf Wörter im Passwortmanager.** Auf Android ab 14 und im Browser kannst du sie dort speichern und beim Einrichten wieder holen.

- BitDM warnt dich vorher: Wer in deinen Passwortmanager kommt, hat deine ganze Identität. Der Eintrag bleibt dort, auch wenn du BitDM löschst.
- In den Apps für iPhone, Mac, Windows und Linux kannst du die Wörter weiter nur kopieren.

**Die Hilfe hat eine Suche.** Sie versteht auch Alltagswörter, etwa „Handy geklaut“ oder „Bitwarden“, und was du eintippst, bleibt auf deinem Gerät.

**Hat der Server Daten verloren, bringen deine Geräte ihn wieder auf den Stand.**

- Deine Geräteliste kommt von selbst zurück, sobald sich ein Gerät meldet, das der Server noch kennt.
- Kennt der Server nur ein anderes Gerät, fragt BitDM oben in der Chatliste, welches du weiter benutzen willst. Kontakte und Nachrichten auf diesem Gerät bleiben, und deine Kontakte erreichen dich danach sofort wieder.
- Für eigene Server: erst den Server aktualisieren, dann die App.

**Die Themen „Glas“ und „Liquid Glass“ fühlen sich lebendiger an.** Die anderen Themen bleiben, wie sie sind.

- Die Auswahl in der unteren Leiste kannst du greifen und hinüberziehen. Sie wird dabei zur Linse und rastet beim Loslassen ein. Das geht auch bei Feldern nebeneinander und bei Schaltern.
- Dein Handy tippt zurück, zum Beispiel beim Wechseln, Senden, Antworten und Entsperren. Schaltest du das im Gerät ab, ist es auch in BitDM aus.
- Menüs wachsen auf dem Handy aus ihrem Knopf, und Listen geben am Ende nach.

**Behoben:**

- Meldungen am unteren Rand lassen Tipps durch. Bisher lag manchmal eine auf dem Knopf, den du gerade brauchtest.
- Eine Nachricht gilt als gesendet, auch wenn der Server eines der Geräte gerade nicht kennt. Dieses bekommt sie nachgereicht.
- Links über mehrere Zeilen reagieren auch zwischen den Zeilen.
- „Meinen Code zeigen“ bei der Prüfnummer rollt den ganzen QR-Code ins Bild.
- Mit der größten Schrift bleiben Reaktionen ganz in ihrem Kreis.
- iPhone: Vom linken Rand zurückwischen geht in jedem Thema, nicht nur in „Liquid Glass“. Wählst du in BitDM eine andere Sprache, gilt sie ab dem nächsten Start auch für die Menüs von iOS.
- Mac: Die Tastenübersicht nennt die Tasten des Macs. VoiceOver sagt, was ausgewählt ist, und öffnet das Menü einer Nachricht.

## 3.0.0 (26.12.2026)

**Nachrichten über Bluetooth (Android): Aktualisiert beide Handys.** Alte und neue Versionen sehen sich über Bluetooth nicht. Nachrichten gehen dann über den Server oder warten.

- Über Bluetooth ist jetzt auch alles verschlüsselt, was neben dem Text mitgeht.
- Auf Wunsch reicht dein Handy Nachrichten für andere weiter und andere deine. Ab Werk ist das aus, BitDM fragt einmal.

**Das Thema „Glas“ für Android, Windows, Linux und den Browser.** Es ist Apples „Liquid Glass“ nachempfunden. Du wählst es unter Einstellungen › Aussehen & Sprache, von selbst ist es nicht an.

- Kopfzeile, Schreibfeld, Leisten und Menüs sind aus klarem Glas. Deine Nachrichten laufen darunter durch und werden am Rand sichtbar gebrochen.
- Auf dem Handy bekommt BitDM damit große Überschriften, eine schwebende Leiste unten und Zurückwischen vom Rand. Am PC steht die Chatliste in einer Seitenleiste.
- Hell und Dunkel folgen deinem Gerät, auch während BitDM offen ist. Bei hohem Kontrast sind alle Flächen deckend.
- Ruckelt das Rollen, probiert BitDM von selbst eine einfachere Fassung und behält sie nur, wenn es damit besser läuft.
- Der Browser lädt die Schriften dafür erst, wenn du in den Einstellungen „Aussehen & Sprache“ öffnest, denn dort steht die Themenauswahl.

**BitDM kann sich selbst aktualisieren.** Zum ersten Mal zu sehen ist das mit der Fassung nach dieser.

- Windows und Linux: BitDM lädt die neue Fassung im Hintergrund und sagt dir über den Chats, wenn sie bereit ist. Ein Klick auf „Neu starten“, und nach ein paar Sekunden ist BitDM wieder da. Unter Windows geht das, wenn du BitDM mit dem Setup nur für dich eingerichtet hast, unter Linux, wenn es in einem eigenen Ordner liegt. Liegt in dem Ordner etwas von dir, oder kam BitDM als ZIP oder über Scoop, zeigt BitDM nur, dass es eine neue Fassung gibt.
- Android: Hast du BitDM als APK von uns, lädst du die neue Fassung mit einem Tipp in BitDM. Android fragt danach selbst noch einmal und braucht beim ersten Mal deine Erlaubnis „Unbekannte Apps installieren“. Kam BitDM aus F-Droid, bekommst du Updates weiter nur von dort.
- Eingerichtet wird nie ungefragt. Unter Windows und Linux kannst du auch das Laden abschalten: Einstellungen › Über BitDM.
- BitDM nimmt nur, was mit unserem Schlüssel unterschrieben ist, und nie eine ältere Fassung. Klappt etwas nicht, läuft die alte weiter, und deine Daten bleiben da.
- Hast du „Über Tor verbinden“ an, lädt BitDM nur auf deinen Tipp und nur durch Tor, bei „Nur in der Nähe“ gar nicht. Schaltest du eines davon ein, während geladen wird, hört BitDM sofort damit auf.

**Die Einstellungen sind in Gruppen aufgeteilt.** Bisher standen sie alle untereinander, acht Bildschirme lang.

- Die erste Seite zeigt zehn Gruppen, zum Beispiel App-Sperre, Privatsphäre oder Aussehen & Sprache. Darunter steht, was gerade gilt.
- Das Suchfeld oben findet Einstellungen auch unter anderen Wörtern, etwa „Akku“, „Backup“ oder „dunkel“, und dazu die Antworten der Hilfe.
- Einige Punkte heißen klarer. „12 Wörter aufteilen“ hieß bisher „Vertrauenskontakte“, fast wie die Fernlöschung daneben.
- Das Panik-Wort steht auch ohne App-Sperre da und sagt, was dafür noch fehlt.
- Am Rechner kommst du mit der Tastatur in jede Gruppe und wieder zurück auf ihre Zeile.

**Menüs und Übergänge:**

- Vor den Punkten in den Menüs steht jetzt in jedem Thema ein Zeichen.
- „Später senden“ ist grau, solange kein Text dasteht, und sagt warum.
- Chat, Hilfe und Einstellungen gleiten herein, statt zu springen. Sind Animationen im System abgeschaltet, bewegt sich nichts.
- Die Tastatur zuckt nicht mehr auf, wenn du bei offener Tastatur eine Nachricht löschst oder weiterleitest.

**Fotos und Dateien im Browser.** Die Web-App kann jetzt, was bisher nur die App konnte:

- Fotos und Dateien senden (bis 100 MB), holen (bis 200 MB) und speichern. Bei Fotos nimmt BitDM Ort, Kamera und Aufnahmezeit vorher heraus, wie in der App.
- Im Speicher des Browsers liegen sie nur verschlüsselt. Geöffnet wird dort nichts, nur heruntergeladen.
- Die Sicherung kann die Dateien mitnehmen.
- Eine Meldung im Browser holt beim Antippen das Fenster mit BitDM nach vorn. Sie kommt auch, wenn das Fenster offen, aber verdeckt ist.
- Auf Wunsch meldet sich der Browser auch, wenn BitDM geschlossen ist. Ab Werk ist das aus. Schaltest du es ein, reichen Apple, Google oder Mozilla einen leeren Anstoß weiter ([was sie dabei sehen](secure-messenger/docs/WEB-PUSH.md)). In Edge gibt es das nicht.

**Außerdem im Browser:**

- Ist der Speicher des Browsers voll, geht nichts mehr verloren. BitDM sagt es, sendet solange nichts und macht von selbst weiter, sobald wieder Platz ist.
- „Alles löschen“ sagt es, wenn der Browser noch etwas behält. Beim nächsten Laden räumt BitDM den Rest weg.
- Nach rechts wischen zum Antworten geht jetzt auch hier, und am PC kannst du mehrere Zeilen schreiben.
- Mit Vorlesehilfe kommt das Getippte auch in Safari an, und auch dann, wenn du aus einem anderen Tab zurückkommst.
- Der Browser bietet in den Textfeldern von BitDM kein Ausfüllen mehr an.
- In Firefox führt der Zurück-Knopf jetzt eine Seite zurück. Bisher verließ er BitDM.

**Später senden.**

- Auf Deutsch gelten immer 24 Stunden, auch wenn dein Gerät eine 12-Stunden-Uhr zeigt. Eine getippte 19 wurde sonst abgelehnt.
- Ist die Zeit schon um, die Nachricht aber sicher noch auf deinem Gerät, kannst du sie weiter löschen oder verschieben. Sonst sagt BitDM, dass sie vielleicht schon unterwegs ist.
- Löschst du eine geplante Nachricht, die gerade hinausgegangen ist, bleibt sie stehen, und BitDM sagt es.

**Nachrichten und Chats.**

- Quer mit offener Tastatur bleibt das Schreibfeld ganz zu sehen, auch beim Antworten und mit sehr großer Schrift.
- War der Speicher deines Geräts voll, gehen wartende Nachrichten und Kontaktanfragen von selbst hinaus, sobald wieder Platz ist. Bisher blieben sie liegen, bis sich BitDM neu verband.
- Könnt ihr eure Nachrichten nicht mehr lesen, weil auf einem Gerät ein älterer Stand liegt, steht das im Chat. „Verschlüsselung erneuern“ behebt es, und was fehlt, kommt noch einmal.
- Hat jemand aus einer Gruppe BitDM gelöscht, geht deine Nachricht an die anderen trotzdem auf „gesendet“.
- Ein Chat mit vielen neuen Nachrichten öffnet bei der ersten neuen.
- Eine abgelehnte Anfrage oder ein entfernter Kontakt hinterlässt keine Zahl ungelesener Nachrichten mehr.
- Eine Kontaktanfrage, die noch wartet, zeigt „Noch nicht gesendet“, auch nach einem Neustart.
- Ein Fehlerhinweis bleibt in dem Chat, zu dem er gehört.
- „Kopieren“ gibt Bescheid. Leere Filter, eine leere Bearbeitung und eine zu kurze Sprachaufnahme sagen, warum nichts passiert.
- Beim Anlegen einer Gruppe steht, wie viele du schon ausgewählt hast. Melden sich zwei Personen als Admin, steht das im Verlauf.

**Fotos, Dateien und Sicherung.**

- Eine Sicherung mit Dateien braucht viel weniger Arbeitsspeicher, beim Erstellen und beim Einspielen. Im Browser entsteht sie weiter im Arbeitsspeicher.
- Passt nicht alles hinein oder ist eine Datei beschädigt, nennt BitDM die Dateien, die fehlen. Beim Einspielen steht da, dass es läuft.
- Ist eine geholte Datei auf deinem Gerät beschädigt, kannst du sie noch einmal holen.
- War beim Holen kein Platz, geht es wieder, sobald welcher da ist. Bisher half erst ein Neustart von BitDM.
- Teilst du einen sehr langen Text mit BitDM, sagt es, dass er gekürzt wurde (Android).
- Reste abgebrochener Downloads räumt BitDM beim nächsten Start weg.
- Sehr große Bilder zeigt BitDM nicht mehr im Chat an. Speichern kannst du sie weiter.

**Mehrere Geräte.**

- Zeigt das alte Gerät den Code nicht mehr, sagt das neue es gleich und bittet um einen neuen.
- Brichst du das Verbinden ab, wartet das neue Gerät nicht bei jedem Start wieder auf das andere.
- „Dieses Gerät abmelden“ fragt vorher nach deiner Sperre, falls du eine eingerichtet hast, und sagt, wenn es nicht geklappt hat.
- Passt die Geräteliste auf dem Server nicht zu deiner, steht da, warum nichts ankommt und wie du zurückkommst.

**Sperren, Löschen und Fernlöschung.**

- „Alles löschen“, Panik-Wort und Fernlöschung löschen Nachrichten und Dateien sofort und warten weder auf das Netz noch auf den Schlüsselspeicher des Systems. Wird BitDM dabei beendet, bringt der nächste Start es zu Ende.
- Ließ sich bei „Alles löschen“ eine Datei nicht löschen, sagt BitDM es und versucht es beim nächsten Start noch einmal.
- Unter Linux fragt das System bei Panik-Wort und Fernlöschung nicht nach dem Schlüsselbund. Ist er gesperrt, entfernt BitDM seinen Eintrag, sobald er offen ist. Danach bleibt auch kein leerer Eintrag zurück.
- Startest oder entsperrst du BitDM, während eine Fernlöschung läuft, hast du immer 60 Sekunden, um sie zu stoppen. Das gilt auch kurz vor dem Ablauf.
- Nach dem Ändern des App-Passworts gilt das neue sofort, wenn BitDM dich um eine Bestätigung bittet.
- BitDM bittet die Tastatur jetzt überall, sich dein App-Passwort und die 12 Wörter nicht zu merken.
- Gibst du einen Teil deiner 12 Wörter an mehrere Leute, bleiben alle in der Liste stehen.

**Empfang und Meldungen (Android).**

- Hast du zwei Push-Apps, fragt BitDM, welche es nehmen soll.
- „Push“ hieß bisher „Anstoß“. Klappt es nicht, steht der Grund gleich bei der Einstellung. Solange sieht BitDM selbst alle 15 Minuten nach.
- Entfernst du die Push-App, merkt BitDM es sofort und sagt es.

**Wallet.**

- Ist dein Gerät voll, sagt BitDM es, wenn sich eine Wallet nicht anlegen oder löschen ließ (Android). Bisher sah es aus, als hätte es geklappt.
- Bevor du echtes Geld sendest oder die Wallet löschst, fragt BitDM nach deiner Sperre, falls du eine eingerichtet hast.
- Bevor du eine Adresse aus deiner Wallet in eine Zahlungsanfrage übernimmst, sieht BitDM nach, ob sie schon benutzt ist.
- Eine Rechnung läuft auch im offenen Chat sichtbar ab.

**Lesbar und vorlesbar.**

- Stellst du die Schrift deines Geräts größer, zieht BitDM sofort mit, ohne Neustart.
- Große Schrift und hoher Kontrast aus BitDM gelten auch am Sperrbildschirm nach einem Neustart.
- Vorlesehilfen sagen Fehler am Sperrbildschirm, Knöpfe in Hinweisen und das × beim Hochladen und Holen an.
- Filter, Reiter, die Knöpfe im Chat und die Themenauswahl erreichst du auch mit der Tabulatortaste. Sie geht Spalte für Spalte.
- Dateigrößen und Beträge stehen auf Deutsch mit Komma.

**Windows und Linux.**

- Windows: Identität und Wallet gehen nicht verloren, wenn ein anderes Programm ihre Datei gerade festhält. Auch Speichern geht dann.
- Windows: Beim Deinstallieren bleibt jetzt liegen, was du selbst in den Programmordner gelegt hast. Bisher wurde der ganze Ordner gelöscht.
- Linux: Emoji sind durchgehend bunt.
- Linux: Geht kein Browser oder kein Programm für eine Datei auf, sagt BitDM es.
- Linux: Mit einem Vorleseprogramm bleibt BitDM nicht mehr sekundenlang stehen.

**Relay und Dateilager** laufen robuster. Wer beides selbst betreibt: erst das Lager, dann den Relay, dann die Apps erneuern. Für Dateien im Browser braucht nginx neue Zeilen, sie stehen in [`deploy/webapp/README.md`](secure-messenger/deploy/webapp/README.md).

**BitDM für den Mac.** Zum ersten Mal gibt es ein eigenes Programm, ab macOS 12.

- Nachrichten kommen auch bei geschlossenem Fenster an. BitDM sitzt dann oben in der Menüleiste.
- VoiceOver sagt neue Nachrichten und Fehlermeldungen von selbst an.
- Sprachnachrichten aufnehmen, QR-Codes mit der Kamera lesen und mit Touch ID entsperren ist eingebaut, aber noch von niemandem an einem Mac ausprobiert. Klappt etwas nicht, sag uns bitte Bescheid. Bluetooth und Sicherheitsschlüssel gehen am Mac nicht.
- Ab macOS 26 gibt es das Thema „Liquid Glass“: Seitenleiste, Kopfzeile und Schreibzeile schweben als echtes Glas, und die Nachrichten laufen darunter durch. Von selbst ist es nicht gewählt.
- Schrift, Zeichen und Farben kommen dabei vom Mac. Stellst du ihn auf Dunkel oder änderst die Akzentfarbe, zieht BitDM sofort mit. Mit „Transparenz reduzieren“ oder „Kontrast erhöhen“ bleibt alles deckend.
- Neue Fassungen lädt und prüft BitDM, wenn du auf „Laden“ klickst, und öffnet dann das Paket. In „Programme“ ziehst du es selbst.
- Ein verdecktes Passwort bekommen auch die Bedienungshilfen nur als Punkte.
- Öffnest du eine Datei aus einem Chat, trägt BitDM ihren Namen nicht unter „Benutzte Objekte“ im Apple-Menü ein. Das Programm, das sie öffnet, tut es vielleicht selbst.

**BitDM für das iPhone, als Testfassung.** Zum ersten Mal gibt es eine eigene App. Sie kommt über SideStore und nicht über den App Store, die Anleitung steht auf <https://bitdm.net/iphone/>.

- Geprüft ist sie bisher nur im Simulator, noch auf keinem echten iPhone. Bei SideStore scheitert zurzeit oft schon die Anmeldung.
- Mit einem kostenlosen Apple-Konto läuft sie nach 7 Tagen ab, wenn du sie nicht erneuerst.
- Nachrichten kommen nur an, solange BitDM offen auf dem Bildschirm ist. Bluetooth und Sicherheitsschlüssel gehen dort nicht.
- Einfacher ist BitDM im Browser: <https://bitdm.net/app> in Safari öffnen und auf den Home-Bildschirm legen.

## 2.3.1 (23.12.2026)

**Kleine Nachbesserungen zu 2.3.0.** Sie wurden bei der großen Prüfung vom 22.12.2026 gefunden, waren aber zu spät für 2.3.0.

- „Neu verbinden“ wirkt sofort. War die Leitung tot, stand bisher noch sekundenlang „Verbunden“ da, und ein zweiter Druck konnte die neue Verbindung wieder als getrennt anzeigen.
- Auf langsamen Leitungen bricht der Abgleich zwischen deinen eigenen Geräten nicht mehr mittendrin ab. Große Stücke bekommen jetzt mehr Zeit.
- „Verbindung prüfen“ rät nicht mehr zu einem anderen Netz, wenn der Server nur noch nicht geantwortet hat. Es sagt dann, dass du es gleich noch einmal versuchen sollst.
- Kopierst du das Ergebnis von „Verbindung prüfen“, werden nur noch BitDM-IDs durch `[ID]` ersetzt, nicht mehr aus Versehen ganze Sätze.
- App-Passwort, PIN des Sicherheitsschlüssels und die 12 Wörter siehst du beim Tippen auch quer mit offener Tastatur.
- Der Schutz vor Doppeltipps verschluckt keinen gewollten Tipp auf einen Knopf daneben mehr.
- „Chat leeren“ nimmt auch die Meldung zu einer nicht gesendeten Datei mit.
- Fenster zum Ausfüllen nennen Vorlesehilfen wie TalkBack ihren Titel.
- Im Browser mit Vorlesehilfe gehen beliebig viele Nachrichten hintereinander hinaus. Bisher nahm das Schreibfeld nach der ersten oft keinen Buchstaben mehr an.
- Kennt der Server eine ID nicht, fragt BitDM auch dann später noch einmal nach, wenn die Absage im Hintergrund kam. Nach dem Entsperren blitzt „Keine Verbindung“ nicht mehr auf.

## 2.3.0 (22.12.2026)

**Große Prüfung vom 22.12.2026.** Die App wurde Menü für Menü auf virtuellen Android-Geräten (Android 11 bis 17), im Browser und unter Linux durchprobiert. Diese Fassung behebt, was dabei auffiel.

**Nachrichten gehen nicht mehr verloren.**
- Ist jemand lange offline, hebt der Relay viel mehr auf. Bisher verschwanden ab 101 wartenden Nachrichten die ältesten still. Was nicht mehr passt, lehnt der Relay ab, und die App schickt es später von selbst.
- Dein zweites Gerät bekommt auch Kopien, die bei einem Verbindungsabbruch gefehlt hätten.
- Am PC läuft BitDM nur noch einmal, im Browser nur in einem Tab. Zwei offene Fenster konnten sich Nachrichten wegnehmen. Im Browser holst du BitDM mit „Hier benutzen“ in den Tab, den du gerade siehst.
- Kommt eine Nachricht nach 14 Tagen nicht an, steht „Nicht angekommen“ daran, mit „Noch einmal senden“.
- BitDM merkt, wenn die Verbindung still abgerissen ist, und baut sie von selbst neu auf. Bisher konnten Nachrichten minutenlang hängen, obwohl „Verbunden“ dastand. Im Chat steht jetzt, wenn gerade keine Verbindung da ist.
- Ein Tipp auf den Verbindungsstand über der Chatliste zeigt, was los ist, und verbindet neu. „Verbindung prüfen“ gibt zu jedem Fehler einen Rat.
- Wer genau beim Wiederverbinden etwas schrieb, konnte damit die Verbindung kappen, und die Nachricht ging erst beim nächsten Versuch hinaus. Das ist behoben.
- Zwei Haken stehen nur noch an Nachrichten, die wirklich angekommen sind. Fehlt die Bestätigung nach einem Tag, steht das darunter.
- Scheitert das Senden oder Speichern, bleibt dein Text im Feld, und BitDM sagt, warum.
- Nachrichten mit Selbstlöschen verschwinden nicht mehr, bevor sie gesendet sind: Die Frist beginnt erst, wenn sie hinausgehen.
- Neues Handy ohne Sicherung: Was Freunde in den letzten 14 Tagen geschrieben haben, kommt an, sobald ihr euch wieder hinzugefügt habt.
- Im Browser bleibt eine Nachricht erhalten, auch wenn du die Seite genau beim Eintreffen neu lädst oder schließt.
- In Gruppen stehen Nachrichten in der Reihenfolge, in der sie geschrieben wurden, auch wenn du offline warst.
- „Ablehnen“ fragt nach, wenn du mit der Person schon geschrieben hast. Bisher war der Chat sofort weg.

**Empfang und Meldungen (Android).**
- BitDM empfängt weiter, wenn du die App mit „Zurück“ schließt oder wegwischst, auch nach einem Neustart des Handys. Der ständige Empfang endet nicht mehr nach sechs Stunden. Nach dem Update BitDM einmal öffnen, damit er startet.
- Das gilt auch, wenn du BitDM direkt aus der App-Übersicht wegwischst.
- Meldung bei neuer Kontaktanfrage und wenn deine angenommen wurde, auch am PC und im Browser. Antippen öffnet den richtigen Chat.
- Meldungen stehen auf dem Sperrbildschirm, ohne Namen und Inhalt.
- BitDM fragt rechtzeitig, ob es Bescheid sagen darf, und zeigt, wenn Hinweise ausgeschaltet sind.
- Nach einem Neustart sagt BitDM mit App-Passwort einmal, dass du es öffnen musst, damit Nachrichten ankommen.
- „Anstoß“ ohne ntfy schaltet den Empfang nicht mehr ab.

**Sperre und Schlüssel.**
- Passwort vergessen oder Fingerabdruck geändert: Am Sperrbildschirm öffnen die 12 Wörter BitDM wieder, die Nachrichten bleiben. Als letzter Ausweg lässt sich BitDM dort zurücksetzen, nach zwei Rückfragen.
- Ein Fehler im Schlüsselspeicher von Android löscht nicht mehr still Identität, Nachrichten und Wallet.
- Leicht zu erratende Passwörter wie „Passwort1234“ werden nicht mehr angenommen. Bestehende gelten weiter.
- Das Beispiel-Passwort aus der App wird nicht mehr angenommen.
- Am PC und im Browser sperrt BitDM neu eingerichtet erst nach 5 Minuten im Hintergrund. Bestehende Einstellungen bleiben.
- Wer die Fernlöschung ausschaltet, hält auch einen laufenden Countdown an.
- „Alles löschen“ entfernt dein Gerät auch vom Server, wenn du verbunden bist.
- „Nur in der Nähe“ gilt auch für die Wallet. Tor lässt sich vor der ersten Verbindung einschalten. Unverschlüsselte Verbindungen gehen nur noch im eigenen Netz.
- „Nie sperren“ und jede andere Wahl gelten auch nach einem Neustart weiter.
- Das Passwort lässt sich direkt ändern. Das Panik-Wort bleibt dabei erhalten.
- Nach dem Panik-Wort sieht BitDM immer aus wie frisch installiert, egal was offen war.
- Eine laufende Fernlöschung ist in den Chats und auf allen Reitern zu sehen. Beim Einrichten steht, was sie nicht kann. Läuft sie ab, während BitDM weggelegt ist, geht auch die Meldung „Empfangsbereit“ weg.
- Beim Aufteilen der 12 Wörter fragt BitDM vor dem Senden nach und zeigt, wer welchen Teil hat.
- „Alles löschen“ sagt genau, was zurückkommt und was nicht, und nennt deine Wallet.
- Ist BitDM gesperrt, zeigt die App-Übersicht keinen Chat mehr. Der Sperrbildschirm erscheint gleich in deiner Sprache und deinem Thema.

**Einstieg.**
- Die 12 Wörter sind bei jeder Schriftgröße vollständig zu sehen. Wer beim Aufschreiben schließt, wird beim nächsten Start an die Kontrolle erinnert, und die Kontrolle sagt, welches Wort nicht stimmt.
- „Wörter neu eingeben“ löscht nichts, solange die Wörter dieselben oder ungültig sind. Liegen noch alte Nachrichten auf dem Gerät, fragt BitDM vorher.
- Neu auf dem ersten Bildschirm: „Ich habe eine Einladung“.

**Einladen und Kontakte.**
- „Freund einladen“ zeigt einen QR-Code, den jede Handykamera lesen kann. Der Scanner in BitDM liest auch Einladungslinks.
- Der Einladungslink von jemandem, der schon dein Kontakt ist, öffnet gleich den Chat.
- Eine Anfrage kommt wieder an, wenn ihr euch vorher blockiert, abgelehnt oder entfernt hattet.
- Deine offene Anfrage kannst du antippen: Name geben, Einladung noch einmal schicken oder zurückziehen.
- Offene Anfragen stehen unter den Chats. Kennt der Server eine ID nicht, steht das dabei.
- Du kannst einem Kontakt schon beim Hinzufügen einen Namen geben. Den siehst nur du.
- Wer dir schreibt, bevor du ihn angenommen hast, bekommt noch keine Zustellbestätigung.

**Mehrere Geräte.**
- Ein neues Gerät bekommt Kontakte, Gruppen, Blockierungen und Namen von selbst und verpasst die ersten Nachrichten nicht mehr. Der alte Verlauf bleibt auf dem alten Gerät.
- Anfragen, Gelesenes, Blockieren, Anheften und Archiv gelten auf allen deinen Geräten.
- Was jemand schrieb, während du ihn blockiert hattest, taucht auch auf einem später hinzugefügten Gerät nicht auf.
- Gibt jemand anderswo deine 12 Wörter ein, fragen deine Geräte: „Warst du das?“
- Beim Verbinden steht die Restzeit des Codes da, und ein falscher Code wird gemeldet. Geräte lassen sich benennen.
- **Wird ein Gerät abgemeldet, bleibt seine Bitcoin-Wallet dort verschlüsselt liegen** und geht mit den 12 Wörtern wieder auf. Bisher wurde sie dabei ohne ein Wort gelöscht.

**Gruppen.**
- Eine neue Gruppe kommt nach, sobald ihr euch als Kontakte habt. Du siehst, wer sie noch nicht bestätigt hat.
- Nachrichten gehen nicht mehr verloren, wenn du ein Mitglied aus deinen Kontakten entfernt hast.
- Mitglieder lassen sich antippen: ganze ID, Name nur für dich, hinzufügen, blockieren.
- BitDM sagt, wer dich hinzugefügt hat und wann du Admin wirst. Eine verlassene Gruppe lässt sich löschen.
- „Zugestellt an“ nennt die, die beim Senden dabei waren. Der Absender steht auch in der Chatliste und im Zitat.

**Chatliste und Chat.**
- Die Liste ordnet nach der neuesten Nachricht und zeigt Uhrzeit, „Gestern“, Wochentag oder Datum. Die Suche findet auch Kontakte, Gruppen und Listen.
- Beim Hochscrollen kommst du bis zur ersten Nachricht; bisher war nach 50 Schluss. Ein Chat öffnet bei der neuesten, und wer weiter oben liest, bleibt dort.
- Tageszeilen, eine Linie „Neue Nachrichten“ und ein Knopf nach unten.
- Links sind antippbar. BitDM zeigt vorher die ganze Adresse und warnt bei verdächtigen.
- Am Handy macht die Eingabetaste eine neue Zeile, am PC sendet sie wie bisher.
- Geplante Nachrichten lassen sich vor dem Senden ändern.
- Geplantes geht unter Android auch hinaus, wenn BitDM zu ist. Eine Liste über dem Schreibfeld zeigt, was wartet.
- Selbstlöschende Nachrichten zeigen ihre Restzeit. „Notiz an mich“ löscht nichts mehr von selbst.
- Angefangener Text bleibt auch nach einem Neustart stehen. In der Liste steht „Entwurf“.
- „Für mich löschen“ lässt sich sechs Sekunden lang zurücknehmen. Neu: „Chat leeren“.
- Umfragen lassen sich beenden, Verteilerlisten ändern. Ein Tipp daneben wirft Eingaben nicht mehr weg.
- Fenster zum Ausfüllen bleiben auch quer mit offener Tastatur sichtbar. Der zweite Tipp eines Doppeltipps trifft nichts mehr, was gerade erst auf- oder zuging. Im Browser konnte er die ganze App schwarz machen.
- „Bearbeiten“ ohne Änderung setzt kein „bearbeitet“ mehr. „Zurück“ hebt einen Filter der Chatliste auf, statt BitDM zu schließen.
- Gelesene Nachrichten erkennst du an einem gefüllten Feld um die Haken, nicht nur an der Farbe.

**Fotos, Dateien, Sprachnachrichten.**
- Scheitert das Senden, warten sie im Chat, bis du sie sendest oder verwirfst. Abbrechen stoppt sofort. Holen geht nach einem Funkloch bis zu einer Minute dort weiter, wo es aufhörte.
- Eine große Datei geht weiter hinaus, wenn du BitDM weglegst. Bisher brach das Senden dabei ab.
- „Einmal ansehen“ geht wirklich nur noch einmal.
- Empfangene Fotos erscheinen als Bild im Chat. Von deinen Kontakten holt BitDM sie im WLAN von selbst (einstellbar).
- Fotos und Dateien lassen sich speichern, unter Android auch teilen.
- Sprachnachrichten zeigen ihre Dauer und lassen sich anhalten und schneller hören (Android).
- PDFs, Videos und andere Dateien lassen sich aus anderen Apps an BitDM teilen, bis 1 GB je Datei. Vor dem Senden steht da, was an wen geht.

**Sicherung.**
- Sie gilt erst als gespeichert, wenn die Datei wirklich ganz ist. Bei vollem Speicher kommt eine Fehlermeldung.
- Auch Blockierungen, Verteilerlisten, markierte Nachrichten und Einstellungen ziehen mit um. Alte Nachrichten stehen danach vor den neuen und zählen nicht als ungelesen.
- Vor dem Erstellen steht, dass selbstlöschende Nachrichten nicht hineinkommen.

**Wallet.**
- Eine bezahlte Zahlungsanfrage zeigt „Bezahlt am …“. Noch einmal bezahlen geht nur nach einer Rückfrage.
- Beim Senden bleibt das Fenster offen und sagt, was daraus wurde: gesendet, abgelehnt oder unklar. Bleibt die Antwort des Servers aus, lässt sich dieselbe Zahlung gefahrlos noch einmal senden.
- Adressen, Beträge und Wallet-Wörter, die du gerade tippst, gehen nicht mehr verloren, wenn eine Nachricht kommt. Beim Einspielen nennt BitDM das falsche Wort.
- Sie aktualisiert sich beim Öffnen und fragt den Server sparsamer. Der Server lässt sich nachträglich ändern.

**PC und Browser.**
- Escape schließt immer, was obenauf liegt. Neue Tasten: Strg+F, Strg+N (im Browser Alt+N), Alt+Pfeil. F1 zeigt alle.
- Windows und Linux: Das Fenster merkt sich Größe und Ort, ein Klick auf eine Meldung holt BitDM nach vorn.
- Die Eingabetaste bestätigt auch in Gruppe, Verteilerliste, Fotofenster und bei der BitDM-ID.
- Linux: Ein Fenster ohne Fokus zählt nicht mehr als gelesen. Fehlt der Schlüsselbund, reicht nach dem Entsperren die Eingabetaste.
- Windows: Beim Deinstallieren fragt BitDM, ob auch deine Nachrichten weg sollen. Ohne Antwort bleiben sie.
- Linux: Menüeintrag mit Symbol und Einladungslinks (`./menu-entry.sh`). Das Archiv entpackt sich in einen Ordner `bitdm`.
- Browser: Emoji sind bunt statt Kästchen, und Hebräisch, Arabisch, Chinesisch, Japanisch und Koreanisch sind lesbar. Die Schriften kommen von BitDM selbst, erst wenn sie gebraucht werden.
- Browser: Ohne App-Passwort fragt er nach, bevor du die Seite verlässt. Die Zahl ungelesener Nachrichten steht im Tab.
- Browser: Mit Vorlesehilfe geht nicht mehr nur die erste Nachricht hinaus, und der Code für ein neues Gerät und ganze IDs werden vorgelesen.
- Eine offene Suche zeigt auch Nachrichten, die erst währenddessen ankommen.
- Browser: Nach den 12 Wörtern legst du gleich ein App-Passwort fest. So bleibt deine Identität auch nach dem Schließen da. Gab es dort schon eine, holt BitDM sie mit deinen Wörtern zurück.
- Browser: Der Ladebildschirm zeigt, wie weit er ist, und lädt nach einem Abriss weiter.
- iPhone: Der Einladungslink lässt sich in BitDM vom Home-Bildschirm einfügen.
- Ist Tor an und Orbot läuft nicht, steht das in der Chatliste.

**Lesbar und vorlesbar.**
- Mit TalkBack und anderen Vorlesehilfen ist jede Chatzeile und jede Nachricht ein eigener Halt, mit Absender und Uhrzeit. Was ein offenes Blatt verdeckt, wird nicht mehr mitgelesen.
- 12 Wörter, BitDM-ID und Prüfnummer stehen in klarer Schrift.
- Mit großer Schrift stehen Knöpfe untereinander, statt Wörter abzuschneiden. Karten über der Chatliste rollen mit.
- Das Schreibfeld ist am Handy breiter: Aufnahme und Senden teilen sich einen Knopf.

**Relay: zwei gleiche Anfragen im selben Augenblick** konnten sich eine Datenbankabfrage teilen. Heraus kam selten ein Fehler, „nicht gefunden“ oder die Antwort für eine andere Adresse (die App prüft die Unterschrift und verwarf sie). Betroffen ist der Relay auf Python 3.12, also seit 2.2.0. Wer einen eigenen betreibt, sollte ihn aktualisieren.

**Relay ohne httpx.** Snyk meldet dort eine schwere Lücke ohne reparierte Fassung (SNYK-PYTHON-HTTPX-23352778, gepackte Antworten füllen den Speicher). Der Relay fragt nur den eigenen Push-Server und nutzt dafür jetzt httpcore, das nichts auspackt. Was nur die Tests brauchen, steht in `requirements-test.txt`.

**Eigener Relay.** Höhere Grenzen, eine Obergrenze für Verbindungen, und jede Absage nennt ihren Grund. `install-relay.sh` stellt nginx passend ein. Erst den Relay erneuern, dann die App; beide Reihenfolgen laufen aber.

**Die ersten Schritte haken nicht mehr.** Drei Fehler aus dem Zweiertest der Web-Fassung vom 21.12.2026; alle drei gab es schon in 2.1.0.
- **„Kontakt hinzufügen“ merkt, wenn die Anfrage angenommen ist.** Bisher stand dort weiter „Ausstehend“, auch wenn schon Nachrichten ankamen. Jetzt wechselt die Karte auf „Angenommen“ und bietet „Chat öffnen“ an; auch bei einem Kontakt, den es schon gab. Von selbst öffnet sich der Chat nicht, damit niemand mitten im Tippen herausgerissen wird. Die Texte, auch in der Hilfe und den ersten Schritten, versprechen das nicht mehr. Lehnt die Gegenseite ab, verschwindet die Karte, so wie die Zeile in der Chatliste. Auf kleinen Telefonen lässt sich der Bildschirm bei offener Tastatur jetzt scrollen.
- **Ein Doppelklick auf „Identität erstellen“ hängt nicht mehr.** Der zweite Klick zählt nicht. Dasselbe gilt für „Wiederherstellen“ und „Alles löschen“. Schlägt einer der drei Schritte fehl, bleibt die App nicht mehr bei „Identität wird angelegt“ stehen, sondern sagt es und lässt es noch einmal versuchen. Dazu räumt die App eine halb angelegte Identität jetzt weg; bisher scheiterte jeder weitere Versuch an „es gibt bereits eine Identität“. Liegt es beim Wiederherstellen am Gerät, gibt die App nicht mehr den zwölf Wörtern die Schuld.
- **Breite Ansicht:** Rechts steht „Wähle links einen Chat“, sobald es Chats gibt, statt immer „Noch keine Chats“.

**Kein „Vorabversion“ mehr.** Der Hinweis auf dem ersten Bildschirm, unter „Über BitDM“ und in der Hilfe ist weg, ebenso der Rat, solange einen anderen Messenger zu nehmen. „Über BitDM“ zeigt die Version und führt mit „Mehr erfahren“ zu bitdm.net. Dass ein unabhängiges Audit noch fehlt, steht auf der Webseite unter „Was BitDM nicht kann“, in den Fragen und in der Fußnote. Die Wallet heißt weiter „experimentell“, und vor echtem Geld kommt weiter der Haken „ich kann echtes Geld verlieren“.

## 2.2.0 (21.12.2026)

**Die Wörter der Bitcoin-Wallet liegen jetzt hinter der App-Sperre.** Bis 2.1.0 lagen sie als Klartext im Schlüsselspeicher des Systems: Wer das entsperrte Gerät hatte und diesen Speicher auslesen konnte, kam an sie heran. Jetzt liegt dort nur noch ein mit AES-256-GCM verschlossener Umschlag (`lib/core/wallet/wallet_tresor.dart`). Seinen Schlüssel gibt es nur, solange die App entsperrt ist: Er stammt aus dem Ablageschlüssel der Anhänge (HKDF, Label `bitdm wallet at rest v1`). Damit steht die Wallet hinter derselben Sperre wie die Nachrichten. Ohne App-Sperre schützt sie wie bisher nur der Systemspeicher.
- **Umstellung von selbst:** Eine Ablage von 2.1.0 liest die App beim ersten Öffnen der Wallet einmal und schreibt sie sofort verschlossen zurück.
- Gesperrt öffnet die App die Wallet nicht, und sie schreibt sie nie im Klartext.
- Der Einführungstext der Wallet sagt das jetzt so. Der Rest bleibt: experimentell, nicht auditiert, Standard Signet.

**Relay: fastapi 0.163.2 auf Python 3.12.** Snyk meldete in fastapi 0.138.0 eine schwere Lücke (SNYK-PYTHON-FASTAPI-23787148, zu aufwendige Verarbeitung bestimmter Anfragen, also Lahmlegen möglich). Der Fix in 0.163.2 braucht Python ab 3.11, der Server hatte 3.10. Darum läuft der Relay jetzt auf einem eigenen Python 3.12 (`/opt/bitdm-relay/python`, von uv). `install-relay.sh` macht das bei neuen Servern von selbst. Die Prüfsummen in `requirements.txt` sind neu erzeugt; alle 260 Relay-Tests laufen. httpx 0.28.1 bleibt gemeldet (SNYK-PYTHON-HTTPX-23352778), dafür gibt es noch keinen Fix; der Relay braucht httpx für ausgehende Push-Anfragen.

**Einstieg.** Beim Einrichten und unter Einstellungen › Über BitDM (mit Version) steht jetzt „Vorabversion, nicht unabhängig geprüft“. „Mehr erfahren“ öffnet bitdm.net/#grenzen im Browser, nur auf Tippen. „Ich habe schon 12 Wörter“ ist ein gleich großer zweiter Knopf. Nach „Habe ich notiert“ fragt die App drei der zwölf Wörter ab, zum Antippen statt Tippen (je vier zur Wahl, die falschen aus der eigenen Phrase). Das findet Schreibfehler, ist aber kein Schutz: Raten trifft in 1 von 64 Fällen. „Später“ geht, dann fragt die App beim nächsten Start einmal nach. Danach kommt der freiwillige Hinweis auf Vertrauenskontakte, ohne Knopf zum direkten Anlegen.
- **Passwort-Stärke:** Beim App-Passwort zeigt ein Balken Schwach, Okay oder Stark mit kurzem Tipp. Die Meldung bei zu schwachem Passwort nennt keine Bit-Zahl mehr. Die Mindestanforderung ist unverändert (geschätzt 60 Bit ohne Gerätebindung; Schwach heißt genau: abgelehnt). Die Schätzung nimmt zufällige Zeichen an und hält bekannte Sprüche wie „Passwort123“ für stärker, als sie sind.

**Den ersten Kontakt finden.** Die leere Chatliste erklärt in drei Schritten, wie es geht (ID teilen, Anfrage senden, auf die Annahme warten), mit Knöpfen zu „Meine ID“ und „Kontakt hinzufügen“ und einem Erklärblatt. Vor der Annahme geht keine Nachricht hinaus.
- **Freund einladen** auf „Meine ID“: Android teilt einen fertigen Text mit Link, https://bitdm.net und der eigenen ID. Windows, Linux und Browser kopieren ihn in die Zwischenablage, dort gibt es zusätzlich „Per E-Mail“ (Entwurf ohne Empfänger). Gesendet wird nie von selbst.
- **Einladungslinks** (`https://bitdm.net/add#<ID>`, `bitdm://add/<ID>`) öffnen „Kontakt hinzufügen“ mit der ID im Feld. Hinzugefügt wird erst mit „Anfrage senden“. Ist die App gesperrt oder noch nicht eingerichtet, wartet der Link nur im Arbeitsspeicher bis danach. Android öffnet `bitdm://` direkt, https-Links ab Android 12 erst nach Freigabe in den App-Einstellungen (bewusst ohne autoVerify, sonst fragte Android bei der Installation bei bitdm.net nach). Android nimmt die Links über eine eigene unsichtbare Activity an, die sie an die laufende App weiterreicht; so entsteht keine zweite App neben der offenen, auch wenn eine Mail- oder SMS-App den Link ohne eigene Aufgabe öffnet. Am PC meldet sich BitDM für `bitdm://` noch nicht an, weder unter Windows noch unter Linux: Ein Link startete bei offener App eine zweite BitDM auf derselben Datenbank, und dagegen gibt es dort noch keinen Schutz. Dort öffnet der Link bitdm.net/add mit „ID kopieren“. Web-Fassung: `/app/#add=<ID>`.
- **Neue Seite bitdm.net/add** für diese Links. Sie liest die ID nur aus dem Teil nach `#`, der nie an den Server geht, und bietet „In BitDM öffnen“, „ID kopieren“ und die Downloads. Nicht in der Sitemap, `noindex`.
- **Am PC und im Browser** liest „QR-Bild öffnen“ einen QR-Code aus einem Bild (PNG oder JPG bis 20 MB), etwa einem Bildschirmfoto vom Telefon des anderen. Das Bild bleibt auf dem Gerät. „Einfügen“ erkennt rohe IDs, Einladungslinks und ganze Einladungstexte; ohne gültige ID bleibt das Feld leer und eine Meldung sagt, warum. Steht ein Link oder ein ganzer Text direkt im Feld (Strg+V), holt „Anfrage senden“ zuerst nur die ID heraus; gesendet wird erst beim nächsten Druck. Ein Bild aus der Zwischenablage geht noch nicht.

**Kontakte: Namen und Schlüssel-Prüfung.** Kontakte können einen Namen bekommen, den nur du siehst (Kontakt-Blatt, „Name für dich“). Er bleibt auf diesem Gerät und wird nie gesendet, auch nicht an deine anderen Geräte; mit kommt er nur in deiner eigenen verschlüsselten Sicherung und in einem Chat-Export, den du selbst machst (dort im Klartext, auch im Dateinamen). Die Kurz-ID bleibt daneben sichtbar, Erwähnungen und Benachrichtigungen bleiben ohne Namen. Die Schlüssel-Prüfung ist jetzt vollständig: Prüfnummer vergleichen und „Als geprüft markieren“ (zurücknehmen geht) oder per QR abgleichen, dann steht „Geprüft“ im Chatkopf. Den eigenen Code zeigen geht überall, scannen nur in der Android-App. Die Markierung gilt nur auf diesem Gerät, die Gegenseite erfährt nichts. Eine Warnung „Sicherheitsnummer hat sich geändert“ gibt es nicht und braucht es nicht: Bei BitDM ist die Adresse der Schlüssel, ein anderer Schlüssel ist ein anderer, ungeprüfter Kontakt. Die Protokollzeile im Verschlüsselungs-Blatt zeigte noch den Stand vor 2.0.0 („Double-Ratchet, X25519“) und nennt jetzt libsignal, PQXDH (X25519 und Kyber-1024) und Double Ratchet. Die Bitte, einen „Sitzungsschlüssel“ zu vergleichen, den die App nirgends zeigt, ist weg.

**Blockieren, Melden und die Sperrliste am Relay** (winget-Richtlinie 2.12).
- **Blockieren:** „Ablehnen und blockieren“ auf der Anfrage-Karte, „Blockieren“ im Blatt und im Langdruck-Menü eines Chats, die Liste unter Einstellungen › Sicherheit › „Blockiert“ mit „Aufheben“. Das Gerät verwirft Nachrichten, Anfragen und Quittungen der Adresse still, schon vor dem Entschlüsseln. Es wirkt nur auf diesem Gerät: Relay, Gegenseite und deine anderen Geräte erfahren nichts. Die Gegenseite merkt höchstens, dass nichts mehr als zugestellt erscheint. Blockieren löscht Kontakt, Verlauf und Anhänge auf diesem Gerät; einen Modus „blockieren, Chat behalten“ gibt es nicht. In gemeinsamen Gruppen bleibt die Person Mitglied, ihre neuen Nachrichten erscheinen hier nicht mehr, ältere bleiben stehen. Wer die Adresse selbst wieder hinzufügt, hebt die Blockierung auf; vorher fragt die App nach, auch wenn die ID aus einem Einladungslink kommt. Die Liste steht nicht in der Sicherung, und eine eingespielte Sicherung bringt blockierte Kontakte samt Verlauf nicht zurück.
- **Melden:** „Melden“ im Chat-Blatt, im Chatlisten-Menü und auf der Anfrage-Karte, auf Wunsch zusammen mit Blockieren. Man wählt den Grund und, wenn man will, Nachrichten (ab Werk keine). Die Meldung geht als E-Mail aus dem eigenen Mailprogramm an kontakt@bitdm.net; die App schickt selbst nichts. Wir sehen dabei die Mailadresse, und angekreuzte Nachrichten gehen im Klartext per Mail. Gruppen und einzelne Gruppenmitglieder lassen sich nicht melden.
- **Sperrliste am Relay:** Der Betreiber kann gemeldete Adressen in einer Datei sperren (`BITDM_SPERRLISTE`, siehe `secure-messenger/deploy/README.md`), ohne Neustart. Gesperrte Adressen können sich an diesem Relay nicht mehr anmelden und bekommen nichts mehr zugestellt. Wer ihnen schreibt, bekommt dieselbe Antwort wie bei einem Empfänger, der gerade nicht verbunden ist; die Sperre erfährt also nur, wer den Schlüssel der Adresse hat. Was während der Sperre an sie geht, ist verloren. Das gilt nur für diesen Relay und nur für diese Adresse: Eine neue Adresse kostet nichts, und Inhalte sieht der Relay nie. Ins Journal kommt nur die Anzahl, nie eine Adresse. Die App zeigt einer gesperrten Adresse noch keinen eigenen Text.
- **Nutzungsregeln:** neue Seite bitdm.net/terms, in der App unter Einstellungen › Über BitDM.

**Chat.** Jeder Chat hat seinen eigenen Entwurf: Text und Antwort-Bezug bleiben beim Wechsel beim richtigen Chat, nur im Arbeitsspeicher, nie auf der Platte. Neu sind die Uhr im Chatkopf für selbstlöschende Nachrichten, nach rechts wischen zum Antworten (Finger und Stift, nicht Maus), ein „+“ mit 18 weiteren Reaktionen (24 feste, keine freie Emoji-Auswahl), der Hinweis „Halten zum Planen“ am Senden-Knopf, am PC ein Menüknopf beim Überfahren einer Nachricht und „Befehle“ im Plus-Menü.
- **Weiterleiten** (Langdruck oder Rechtsklick): Die Nachricht geht als neue Nachricht von dir hinaus, mit dem Vermerk „Weitergeleitet“. Wer sie ursprünglich geschrieben hat, reist nicht mit; der Text aber unverändert, samt Erwähnungen „@…“. Gesperrt für Einmal-Ansichten, Nachrichten mit Löschfrist, Teile der zwölf Wörter, Umfragen, Zahlungsanfragen und Belege. Anhänge werden neu verschlüsselt und neu hochgeladen, im Browser gehen sie nicht. Ältere Apps zeigen die Nachricht ohne Vermerk, und ein veränderter Client kann ihn weglassen. Immer nur an ein Ziel auf einmal. Datenbank-Stufe 18.
- **Fotos:** „Foto aufnehmen“ (nur Android) und „Fotos auswählen“ (bis 30 auf einmal, am PC vorerst eins pro Durchgang), davor eine Vorschau mit Größe, Grenze und Bildunterschrift. Die Unterschrift kommt als eigene Nachricht direkt nach den Fotos an. „Bis 5 GB je Datei“ steht schon vor dem Senden im Plus-Menü. Ort, Kamera und Aufnahmezeit werden aus jedem Foto entfernt; klappt das bei einem nicht, fragt BitDM vorher.
- **Teilen an BitDM (Android):** Text und Bilder aus anderen Apps. Erst wählt man den Chat, gesendet wird auf Knopfdruck, Metadaten werden wie bei jedem Anhang entfernt. Höchstens 10 Bilder je 64 MB, keine Videos oder anderen Dateien. Eine gesperrte App fragt erst nach dem Entsperren. Das eigene „Adresse teilen“ bietet BitDM nicht mehr sich selbst an.
- **Chat exportieren** (Menü einer Unterhaltung in der Chatliste) als Text- oder Webseite-Datei. Vorher sagt die App, dass die Datei nicht verschlüsselt ist. Anhänge stehen nur als Dateiname darin; Einmal-Ansichten, Nachrichten mit Löschfrist, Teile der zwölf Wörter, Reaktionen und Zitate fehlen (dieselbe Regel wie beim Weiterleiten und bei der Sicherung). Das ist die einzige Stelle, an der Chatinhalte unverschlüsselt in eine Datei kommen, und nur dorthin, wo du speicherst.

**Gruppen.** Graue Hinweiszeilen zeigen, wer hinzugefügt wurde, wer gegangen ist, wer entfernt wurde und wann die Gruppe umbenannt wurde. Neue Mitglieder lesen alle weiteren Nachrichten mit, jetzt sieht man das direkt im Verlauf. Die Zeilen stehen nur auf deinem Gerät, über das Netz geht dafür nichts Neues. Kennt das Gerät den Grund nicht (etwa nach einem Wiederaufnehmen), steht dort „ist nicht mehr in der Gruppe“.
- **Gruppenblatt:** Ein Mitglied entfernen geht nur noch über „Entfernen“ mit Rückfrage. Der Admin sieht, wer selbst ausgetreten ist, und kann diese Leute mit Rückfrage wieder aufnehmen; die Liste liegt nur auf seinem Gerät und beginnt mit dieser Fassung. Anheften, Stummschalten und die Löschfrist gibt es jetzt auch dort. Ein Tipp auf die Haken einer eigenen Gruppennachricht zeigt, wer sie schon hat.
- Für mehr als 20 Leute weist die App auf die Verteilerliste hin (bis 50 Empfänger, jede Person bekommt die Nachricht einzeln). Die Verteilerliste schneidet bei mehr als 50 Angekreuzten nicht mehr still ab, sondern sagt es.

**Sicherung.** Gruppen kommen jetzt mit, auch verlassene. Das Format bleibt `v` = 1, neu ist `stand` = 2, damit ältere Apps weiter lesen, was sie kennen. Nach dem Wiederherstellen mit den 12 Wörtern bietet die App das Einspielen gleich an. Nach 7 Tagen ohne Sicherung erinnert sie einmal, nur auf dem Gerät und nur, wenn es Kontakte oder Gruppen gibt; abschaltbar mit dem Schalter „An die Sicherung erinnern“ bei der Sicherung in den Einstellungen. Nicht in der Sicherung sind die Blockierliste, die Verteilerlisten, die Gruppen-Hinweiszeilen und die Liste der Ausgetretenen. Eine ältere Sicherung bringt ältere Gruppenstände zurück.

**Benachrichtigungen und Empfang.** Benachrichtigungen kommen jetzt auch unter Windows und Linux, ohne Inhalt wie auf dem Telefon. Sie erscheinen, sobald das BitDM-Fenster den Fokus verliert; eine Nachricht im offenen Chat gilt erst als gelesen, wenn das Fenster den Fokus wieder hat. Ein Klick holt das Fenster nicht nach vorn, unter Windows fehlt noch das App-Symbol, und ob die Meldung auf dem Sperrbildschirm erscheint, entscheidet das System. Auf einem echten Windows- und Linux-Rechner ist das noch nicht geprüft. Wer „Wieder sperren nach: Sofort“ wählt, wird jetzt gewarnt, dass im Hintergrund dann nichts ankommt. Unter Android steht bei aktivem Empfang ein Hinweis, dass Xiaomi, Samsung und andere Apps im Hintergrund beenden, mit einem Knopf zu den Akku-Einstellungen.

**Barrierefreiheit.** Die Vorlesefunktion (TalkBack, Bildschirmleser am PC) sagt eigene Knöpfe jetzt als Knopf an, mit Namen und ob sie gerade gehen. Der Zurück-Pfeil heißt „Zurück“, „i“, „+“ und Vorschaubilder haben Namen. Die Chatliste nennt je Zeile den Spitznamen bzw. die Kurz-ID und die Zahl der ungelesenen Nachrichten. Filter, Themen und die eigene Reaktion lassen sich auch über die Vorlesefunktion antippen. Neu in den Einstellungen sind „Schriftgröße“ (Normal, Groß, Sehr groß, zusätzlich zur Systemschrift) und „Hoher Kontrast“. Gedämpfte Schrift hat in allen Themen mindestens 4,5:1 Kontrast, die kleinste Schrift ist 10 pt. Mit TalkBack oder einem Bildschirmleser auf einem echten Gerät hat das noch niemand nachgeprüft, und die Reiter unten sind noch ohne Knopf-Ansage.

**Hilfe.** Einstellungen › Hilfe beantwortet die häufigsten Fragen (Telefon verloren, Jemanden finden, Anfrage wartet, Hintergrund, Was BitDM nicht kann, Updates) und zeigt versteckte Funktionen (Notiz an mich, Verteilerliste, Panik-Wort, Vertrauenskontakte). Am PC öffnen F1 oder `?` eine Übersicht der Tastenkürzel.

**Webseite und Web-App.** bitdm.net folgt jetzt der Browsersprache; eine gemerkte Wahl geht vor, die Erkennung selbst wird nicht gespeichert. Neu sind der Kasten „In 3 Schritten starten“, eine Installationshilfe für Android und Windows, Etiketten je Plattform und eine Linux-Karte mit Dateiname und dem Hinweis auf fehlende Benachrichtigungen. Die Web-App heißt BitDM, hat einen eigenen Ladebildschirm ohne Skript und zeigt in Safari auf dem iPhone einmal den Hinweis „Zum Home-Bildschirm hinzufügen“.

**Texte.** Die deutschen Texte schreiben durchgehend echte Umlaute und ß; ein Test (`test/oberflaeche/umlaute_test.dart`) hält das fest. „Faktor“ heißt für Nutzer jetzt „Entsperr-Methode“, im Englischen „unlock method“, und die Passwortmeldung nennt keine Bits mehr. Auf dem Startbildschirm heißt es jetzt „Kein Konto. Zurück nur mit deinen 12 Wörtern.“ (vorher „keine Wiederherstellung“, im Widerspruch zum Knopf darunter), und die Wörter-Seite sagt, dass Chats und Kontakte mit den Wörtern allein nicht zurückkommen; dafür gibt es die Sicherung.

## 2.1.0 (30.11.2026)

**Zahlungsanfragen im Chat.** Unter `+` › *Zahlung anfordern* schickt man eine Anfrage für Bitcoin, Lightning oder Monero: Adresse oder Rechnung, wahlweise Betrag und Notiz. Beim Empfänger erscheint sie als Karte mit QR-Code (auf dem Gerät erzeugt, ohne Netz), der Adresse in Vierergruppen, *Kopieren* und *Bezahlen*. *Bezahlen* zeigt zuerst die volle Adresse des Absenders und das volle Ziel und übergibt dann einen `bitcoin:`-, `lightning:`- oder `monero:`-Link an die Wallet-App, die man schon hat. BitDM hält dafür kein Geld und keine Schlüssel und fragt keinen Server.
- Adressen und Rechnungen werden streng geprüft (Prüfsummen, Netz, unsichtbare und verwechselbare Zeichen). Testnetz-Adressen lehnt die Anfrage ab, außer sie ist ausdrücklich als Testnetz markiert.
- **Wiederherstellungswörter werden abgewiesen:** Sechs oder mehr Wörter der BIP39-Liste im Adress- oder Notizfeld lässt die App nicht durch (eine verbreitete Betrugsmasche).
- *Bezahlen* gibt es nur bei angenommenen Kontakten, und eine abgelaufene Lightning-Rechnung lässt sich nicht mehr bezahlen.
- **Verträglich mit 2.0.1:** Die Anfrage reist als gewöhnliche Textnachricht mit einem Zusatzfeld. Ältere Apps zeigen einen lesbaren Text samt Link.

**Eigene Bitcoin-Wallet: experimentell, nicht auditiert.** Unter Einstellungen › Bitcoin-Wallet lässt sich eine Wallet in der App anlegen (BIP84, native SegWit). Damit lässt sich eine Bitcoin-Zahlungsanfrage direkt aus dem Chat bezahlen; danach geht ein Beleg in den Chat, den der Empfänger mit seiner eigenen Wallet nachprüfen kann.
- **Standard ist Signet (Testgeld).** Echtes Bitcoin (Mainnet) geht erst nach dem Haken „nicht auditiert, ich kann echtes Geld verlieren“. Diese Wallet hat noch niemand unabhängig geprüft. Lege dort nur Beträge ab, deren Verlust du verschmerzen kannst.
- **Die Wallet hat eigene zwölf Wörter**, nie die der Identität. Sie liegen im Schlüsselspeicher des Systems, **nicht hinter der App-Sperre**. Wer das entsperrte Gerät hat, kommt an sie heran.
- Kontostand und Versand laufen über einen Esplora-Server (Standard mempool.space, änderbar). Er sieht die Adressen der Wallet und die IP-Adresse. **Mit Tor fragt die Wallet keinen Server**, sie lädt dann nichts.
- Lightning und Monero gibt es nicht als eigene Wallet, nur als Anfrage an eine fremde.
- „Alles löschen“, Fernlöschung und Panik-Passwort löschen die Wallet mit.

**Behebungen aus der externen Sicherheitsprüfung vom 16.–23.11.2026**
- **Ohne App-Sperre weiter nur mit ausdrücklicher Bestätigung (SEC-H1).** Ohne Faktor liegen die Schlüssel im Schlüsselbund des Geräts, und BitDM öffnet ohne Frage. Wer den Schutz überspringt, bekommt das jetzt gesagt und muss es bestätigen. Die Texte behaupten nicht mehr, ein Faktor sei Pflicht.
- **Warnung bei vertippten Wörtern (SEC-H2).** Etwa jedes sechzehnte vertauschte Wort besteht die Prüfsumme und ergibt eine fremde, leere Identität. Kennt der Relay nach der Wiederherstellung kein Gerät für die Wörter, sagt die App das und bietet an, sie neu einzugeben.
- **Linux: geöffnete Anhänge landen nicht mehr im Klartext auf der Platte (SEC-M2)**, sondern in `XDG_RUNTIME_DIR` (Arbeitsspeicher, weg beim Abmelden).
- **Nachfrage bei Dateien, deren Metadaten BitDM nicht entfernen kann (SEC-M3):** PDF, Office, GIF, TIFF, MP3, MKV/WebM und andere. Bisher gingen sie ohne Hinweis samt Metadaten hinaus.
- **Die Sperre leert auch die Felder** für Kontaktadresse, Codewort der Fernlöschung und Wiederherstellungswörter (SEC-M5).
- **Kontaktanfragen zeigen die volle Adresse und ihr Identicon (SEC-M7)** statt nur acht Zeichen.
- **Das Codewort der Fernlöschung wird beim Vertrauenskontakt geschwärzt (SEC-M8)**, sobald die eigene App es angenommen hat.

**Behebungen aus dem Linux-QA-Bericht vom 16.–18.11.2026**
- **Gruppen:** Wer ausgetreten ist, kann vom Admin wieder aufgenommen werden. Viele schnelle Nachrichten in großen Gruppen gehen ohne Neuverbindung hinaus.
- **Geräte:** Kontakte erreichen ein neu verbundenes oder übernommenes Gerät sofort statt erst nach bis zu sechs Stunden. Ein anderes Gerät abmelden verlangt eine frische Anmeldung.
- **Tarnverkehr:** keine WebSocket-Kompression mehr, damit Tarnnachrichten nicht an ihrer Größe erkennbar sind.
- **Anhänge:** Die Sendekarte zeigt den Fortschritt und lässt sich abbrechen; zu große Dateien werden vorher abgelehnt.
- **Sicherung unter Linux** klappt auch ohne `xdg-user-dir` und meldet Fehler.
- Zeilenumbrüche mit Umschalt+Enter, Hinweis bei voller Gruppe, Fehlertexte der Sperre, Tor-Text am PC.

**Windows:** Installer und ZIP bringen die VC++-Laufzeit mit. Bis 2.0.1 startete `bitdm.exe` auf frischem Windows nicht (`STATUS_DLL_NOT_FOUND`).

**Relay:** Gelöschte Warteschlangen-Einträge bleiben nicht mehr in der WAL-Datei der Datenbank lesbar. uvicorn läuft ohne WebSocket-Kompression (`--ws-per-message-deflate false`, für bestehende Relays per Drop-in, siehe `secure-messenger/deploy/README.md`).

**Noch nicht in dieser Fassung:** Ein *fehlender* Gerätenachweis (siehe 2.0.1) wird weiter angenommen, damit Geräte mit 2.0.0 erreichbar bleiben. Ein falscher wird wie bisher abgewiesen.

**Ruhigerer Themenwechsel.** Wer unter Einstellungen › Erscheinungsbild ein Thema wählt, sieht jetzt eine kurze Überblendung (0,35 s) statt eines 2,8 s langen Chiffreschleiers über dem ganzen Bildschirm. Beim Start und nach dem Entsperren steht das gespeicherte Thema sofort da; bisher glitt die App bei jedem Neustart 3,2 s lang hinein, samt Schleier. Das Wandern der Themen gleitet weiter langsam, aber ohne Schleier.

**Neues App-Symbol.** Ein Anzeigefenster mit Punktmatrix, DM leuchtet im Akzent. Es ersetzt die schwarz-weiße Sprechblase.

**Die zwölf Wörter lassen sich kopieren**, etwa in einen Passwortmanager: unter den Wörtern nach dem Anlegen und unter Einstellungen › Wiederherstellungswörter zeigen. Die App leert die Zwischenablage nach 60 s wieder, wenn dort noch die Wörter stehen, und sofort, wenn die Identität gelöscht wird. Was man inzwischen selbst kopiert hat, bleibt.
- **Android** markiert sie als sensibel: Die Vorschau unten links (ab Android 13) zeigt Punkte statt der Wörter, und Tastaturen bieten sie nicht zum Einfügen an. Geleert wird auch, wenn die App gerade im Hintergrund ist. Lesen darf sie die Ablage dort nicht, also leert sie ohne Vergleich: Wer in dieser Minute in einer anderen App etwas kopiert hat, verliert es.
- **Windows** nimmt sie aus dem Verlauf (Win+V) und aus der Cloud-Zwischenablage heraus.
- **Linux** setzt den Hinweis, mit dem Klipper und andere Verläufe Passwörter auslassen.
- **Im Browser** lässt sich die Zwischenablage nicht verlässlich leeren. Die App sagt das dort dazu.

Die Teilgeheimnisse (Vertrauenskontakte) kopiert die App jetzt auf demselben Weg, weiter mit 30 s.

## 2.0.1 (24.10.2026)

**Erst den Relay aktualisieren, dann die App.** Der Relay dieser Fassung speichert eine zusätzliche Signatur je Gerät und prüft sie bei der Anmeldung (siehe Geräteliste unten). Das ist additiv: Ältere Apps schicken das Feld nicht und laufen weiter, ein älterer Relay ignoriert es. Neue Endpunkte gibt es nicht, an der nginx-Liste ändert sich nichts. Beim Relay selbst zuerst das Zwischenlager aktualisieren: Es zählt jetzt die Gesamtmenge der Anhänge (siehe unten).

**App-Sperre: zwei Lücken aus der Sicherheitsprüfung vom 18.10.2026.**
- **Einen Faktor hinzufügen verlangt jetzt eine frische Anmeldung**, genau wie das Entfernen. Bis 2.0.0 konnte jemand mit dem kurz entsperrten Telefon ein eigenes App-Passwort anlegen und sich damit ausweisen: für die zwölf Wörter, die Sperrfrist, die Fernlöschung und die Teilgeheimnisse. Dasselbe gilt für das Panik-Wort. Ein neu angelegter Faktor zählt erst nach dem nächsten Entsperren als Ausweis.
- **Die Sperre greift jetzt auch im Hintergrund.** Bis 2.0.0 ging die App erst beim Zurückkommen zu. Bei „Sofort“ blieben die Schlüssel offen, solange sie im Hintergrund lag. Jetzt sperrt sie bei „Sofort“ beim Weglegen und sonst, sobald die Frist um ist. **Der Hintergrundempfang verlängert die Frist nicht:** Bei 1 oder 5 Minuten empfängt die App nur in dieser Zeit. Dauerhaft geht es nur mit „Nie“. Die Einstellungen sagen das jetzt dazu.

**Geräteliste: ein Relay, der eine Abmeldung verschweigt** (Befund aus derselben Prüfung). Bis 2.0.0 bekamen Kontakte die signierte Geräteliste nur über den Relay. Nahm er eine neue Fassung an und lieferte weiter die alte aus, verschlüsselten die Kontakte weiter an das abgemeldete Gerät, und es konnte weiter als Besitzer schreiben. Protokoll und Grenzen: [`secure-messenger/docs/GERAETEABMELDUNG.md`](secure-messenger/docs/GERAETEABMELDUNG.md) §12.
- **Die Liste geht jetzt auch Ende-zu-Ende.** Jede Nachricht trägt einen Stempel der eigenen Liste, und nach jeder Änderung geht die Liste selbst an die Kontakte. Wer einen neueren Stempel sieht, als seine Liste hergibt, schickt nur noch an Geräte, die diesen Stempel tragen, und nimmt nur von ihnen an.
- **„Geräte verwalten“ warnt**, wenn der Relay die eigene letzte Änderung nicht ausliefert. Gibt es von einem Kontakt zwei widersprüchliche Listen, sagt der Chat das dazu.
- **Sitzungen hängen am Geräteschlüssel.** Der signierte Prekey ist zusätzlich mit dem Geräteschlüssel signiert, und jede Erstnachricht trägt einen Nachweis. Eine falsche Signatur wird nie angenommen. Eine fehlende wird erst ab 2.0.2 abgewiesen, damit Geräte mit älterer App bis dahin erreichbar bleiben. Erst dann kann ein abgemeldetes Gerät auch mit Hilfe des Relays keine Sitzung unter der Kennung eines anderen Geräts mehr aufbauen.
- **„Zielgerät unbekannt“ vom Relay löscht die Sitzung nicht mehr**, wenn das Gerät in der signierten Liste steht.
- **Was bleibt:** Hat ein Kontakt seit der Abmeldung nichts vom Besitzer bekommen, weiß er nicht, dass ihm etwas fehlt. Verwirft der Relay alles vom Besitzer an einen Kontakt, sieht man das nur daran, dass die eigenen Nachrichten dort keinen zweiten Haken bekommen.

**Relay: weitere Befunde aus dem Audit vom 16.10.2026**
- **Anmeldung mit dem Namen des Relays (KR-2).** Nennt der Relay seinen Namen, signiert die App die Anmeldung zusammen mit ihm. Eine Anmeldung für einen Relay lässt sich so nicht bei einem anderen verwenden. Ältere Apps melden sich weiter wie bisher an.
- **Neue Adressen sind je Herkunft und Tag begrenzt (SV-3).** Gescheiterte Versuche zählen nicht. Adressen, die nie verbunden waren, verschwinden nach 48 Stunden. Wer schon registriert ist, merkt davon nichts.
- **Anhänge: Grenzen ohne Bremse für alle (SV-1, SV-2).** Die Tagesmenge je Adresse rechnet ohne Summe über den ganzen Relay, und die Gesamtmenge zählt das Zwischenlager nach den wirklich hochgeladenen Bytes. Ist es voll, sagt die App „Der Speicher ist gerade voll“.
- **Push nur an saubere Adressen (SV-7, SV-8).** Ein Push-Endpunkt mit eigenem Port oder Benutzerangabe wird abgelehnt; je Gerät geht höchstens ein Anstoß gleichzeitig hinaus.
- **Herkunft nur noch über nginx (SV-5, SV-10).** Eine selbst gesetzte `X-Forwarded-For` zählt nicht mehr. Bei Nonces und neuen Adressen zählt IPv6 je /48.
- **Ehrlicher Hinweis** in `install.sh` und auf der Seite „Server selbst betreiben“ (SV-11).

**Relay**
- certifi auf 2026.10.23. Die bisher gesperrte Fassung 2026.7.22 hat eine kritische Lücke. Alle anderen Abhängigkeiten bleiben, wie sie waren.

**App**
- Kamera-Paket auf 0.12.1 (QR-Scanner), ohne sichtbare Änderung.

## 2.0.0 (18.10.2026)

**Signals offizielle libsignal statt der Dart-Nachbildung.** Bis 1.9.x lief die Verschlüsselung über `libsignal_protocol_dart`, eine nie geprüfte Nachbildung in reinem Dart. Das Sicherheitsaudit vom 16.10.2026 fand darin zwei schwere Fehler in der Zustandsverwaltung. Ab 2.0.0 rechnet Signals eigene Bibliothek (Rust, libsignal 0.105, über das Paket `libsignal` 8.0.0). Plan und Nachweise: [`secure-messenger/docs/LIBSIGNAL-UMSTIEG.md`](secure-messenger/docs/LIBSIGNAL-UMSTIEG.md).

- **Post-Quanten-Sitzungsaufbau (PQXDH, Kyber-1024).** Jede neue Sitzung nutzt ihn; ohne Kyber gibt es keine Sitzung.
- **Adressen, Chats und Kontakte bleiben.** Dieselben zwölf Wörter ergeben dieselbe Adresse (nachgemessen). Beim ersten Start wird mit jedem Kontakt die Sitzung neu aufgebaut.
- **Nicht mit 1.9.x verträglich.** Eine App vor 2.0.0 kann keine Sitzung mit 2.0.0 aufbauen und umgekehrt. Beide Seiten müssen aktualisieren.
- **Der Chat sagt, wenn die Gegenseite aktualisieren muss.** Hat ein Kontakt nur eine App vor 2.0.0, warten deine Nachrichten an ihn. Sie gehen von selbst hinaus, sobald er aktualisiert hat. Bisher standen sie ohne Erklärung auf „wird gesendet“.
- **Signierte Prekeys werden jetzt wöchentlich erneuert** (vorher nie, Audit LS-4).
- **Über Bluetooth werden keine Einmalschlüssel mehr verschenkt.** Vorher konnte derselbe Schlüssel auch beim Relay ausgegeben werden, und eine Erstnachricht ging still verloren (Audit PR-4).
- **Keine Nachricht geht mehr doppelt hinaus.** Kam während des Sendens jemand in Bluetooth-Reichweite oder stand die Verbindung wieder, schickte der Nachversand dieselbe Nachricht ein zweites Mal.
- **Erst festschreiben, dann senden.** Der Sitzungsstand wird gespeichert, bevor eine Nachricht hinausgeht. Ein Absturz genau dazwischen konnte vorher dazu führen, dass ein Nachrichtenschlüssel zweimal benutzt wurde.

**Anhänge am PC.** Bis 1.9.x stand „Datei anhängen“ unter Windows und Linux im Menü und tat auf Druck nichts: Die Dateiauswahl gab es nur unter Android. Ebenso „Sicherung einspielen“; „Öffnen“ bei einem empfangenen Anhang meldete fälschlich, keine App könne die Datei öffnen.
- Unter Windows und Linux öffnet sich jetzt der Dateidialog des Systems. Geschickt wird die Originaldatei, ohne Kopie.
- Empfangene Anhänge lassen sich am PC öffnen. Unter Windows laufen sie vorher durch die Anhangprüfung des Systems (Markierung „aus dem Internet“, Virenscanner); dann fragt Windows bei Programmen und Skripten nach, und Office öffnet in der geschützten Ansicht. HTML, SVG und Skripte gehen wie unter Android als Text auf.
- Im Browser ist der Menüpunkt ausgegraut und nennt den Grund, statt nichts zu tun.

**Geräte abmelden.** Bis 1.9.x blieb ein verlorenes Telefon Teil der Identität und bekam weiter jede Nachricht, auch nachdem man sie mit den zwölf Wörtern auf einem neuen wiederhergestellt hatte. Ab 2.0.0 führt jede Identität eine signierte Geräteliste. Bedrohungsmodell und Protokoll: [`secure-messenger/docs/GERAETEABMELDUNG.md`](secure-messenger/docs/GERAETEABMELDUNG.md).
- **Abmelden** unter Einstellungen › Meine ID › Geräte verwalten. Das abgemeldete Gerät bekommt sofort nichts mehr, kommt beim Relay nicht wieder hinein und vergisst die zwölf Wörter; seine Unterhaltungen bleiben verschlüsselt darauf.
- **Ein weiteres Gerät** braucht jetzt zusätzlich zu den Wörtern einen Code vom vorhandenen Gerät. Wer kein Gerät mehr hat, meldet auf dem neuen alle anderen ab.
- **Kontakte prüfen die Liste selbst** und verschlüsseln nur an Geräte darin, auch wenn ein Relay etwas anderes behauptet.
- **Die Grenze bleibt benannt:** Wer die zwölf Wörter kennt, kann alle Geräte abmelden und übernehmen. Dann hilft nur eine neue Identität.
- **Beim Update** legt das erste aktualisierte Gerät die Liste an; jedes weitere tritt einmal per Code bei. Der Relay muss vorher aktualisiert sein.

**Weitere Behebungen aus dem Audit vom 16.10.2026**
- Eine „Absage“ oder „Zusage“ eines Kontakts wird nur noch als Antwort auf eine eigene Anfrage angenommen. Vorher konnte jeder Kontakt damit die ganze Unterhaltung löschen bzw. sich ein Fremder selbst zum Kontakt machen (PR-1, PR-2).
- Unbeantwortete Anfragen von Fremden bekommen keine Bluetooth-Leuchtfeuer mehr (PR-3).
- Die Anmeldung beim Relay signiert nur noch eine Challenge von genau 32 Byte (KR-2, App-Teil).
- Linux- und F-Droid-Workflow setzen Werte aus dem Bau-Schritt nicht mehr ungeprüft in Skripte ein (PL-1).

**Linux und Rechner** (aus dem ersten echten Linux-Lauf am 17.10.2026)
- Ohne erreichbaren oder entsperrten Schlüsselbund (GNOME Keyring, KWallet) blieb das Fenster unter Linux leer. Jetzt steht dort eine Meldung mit „Erneut versuchen“. Gelöscht oder neu angelegt wird dabei nichts.
- Am Rechner und im Browser ist in Sperrbildschirm, 12-Wörter-Seite, Startseite, Wiederherstellen und Fernlöschung von „diesem Gerät“ die Rede statt vom Telefon. In der Android-App bleibt es beim Telefon.

**Kontaktaufbau**
- Fügten sich zwei Leute gegenseitig hinzu (beide scannen den Code des anderen), standen beide für immer auf „Anfrage gesendet“, auch mit Internet. Jetzt gilt das auf beiden Seiten als Zusage. Wer eine Anfrage schon hat und den anderen selbst hinzufügt, nimmt damit an, und der Chat geht auf.
- Eine Zusage oder Absage ohne Verbindung (oder mit „Nur in der Nähe“, während die Gegenseite nicht in Reichweite war) ging verloren, und die Gegenseite wartete für immer. Sie wartet jetzt und geht beim nächsten Verbinden hinaus, mit „Nur in der Nähe“ auch über Bluetooth, sobald die Gegenseite da ist. Wer schon so festhängt, kommt los, sobald beide Seiten diese Fassung haben und die wartende Seite verbindet.
- Der Hinzufügen-Bildschirm sagte auch mit „Nur in der Nähe“ „Anfrage gesendet“, obwohl dort keine Anfrage hinausgeht, und ebenso bei jemandem, der schon Kontakt war.
- Ein Telefon ohne Bluetooth 5 bekam in den Einstellungen keinen Hinweis, dass der Nahbereich darauf nicht geht. Bei ausgeschaltetem Bluetooth konnte dort „kein Bluetooth LE“ stehen statt „Bluetooth ist ausgeschaltet“.

**Oberfläche**
- Die Eingabezeile fluchtet. Plus, Textfeld, Sprachknöpfe und Senden sind gleich hoch (48). Vorher waren die Knöpfe 36 hoch und das Feld etwa 20; am Rechner und im Browser sah das Feld aus wie ein dünner Strich zwischen zwei Kästen.
- Senden wird in der Akzentfarbe ausgefüllt, sobald etwas im Feld steht. Bei leerem Feld bleibt der Knopf zurückhaltend.
- In der ganzen App stehen in angezeigten Texten keine Gedankenstriche mehr, auf Deutsch wie auf Englisch. An ihrer Stelle stehen Komma, Punkt, Doppelpunkt, Semikolon oder Klammer.
- Die Web-Fassung fragte im offenen Chat alle zwei Sekunden eine fehlende Schriftdatei an (404), weil keine ihrer Schriften die Haken ✓ und die Uhr ◷ am Zustellstatus hatte. Die eigenen Sonderzeichen (✓ ◷ ★ ● ○ ◌ ◍ ◎ ⇉ ≡ ∿ → ≈) bringt die App jetzt in zwei Noto-Untermengen von zusammen gut 6 KB selbst mit, auf allen Plattformen gleich. Für empfangene Symbole liegt im Web zusätzlich ein Teil von Noto Sans Symbols 2. Ein neuer Test meldet jedes künftige Sonderzeichen ohne Glyphe.

## 1.9.1 — veröffentlicht am 15.10.2026

Behebungen aus der Prüfung vom 14.10.2026 (Quellstand `e5aefdf`), Einzelheiten
in [`secure-messenger/docs/BEFUNDE-2026-10-14.md`](secure-messenger/docs/BEFUNDE-2026-10-14.md).

**Behoben (App)**
- Die APK enthielt einen unvollständigen Ordner für x86_64 (Plugin-Bibliotheken ohne Flutter). Ein x86_64-Gerät wie ein Chromebook wählte genau diesen Ordner, und die App stürzte beim Start ab. Verpackt wird jetzt nur, wofür Flutter gebaut hat.
- Ein Download, der mittendrin abbrach (App weggewischt oder gesperrt), stand für immer auf „lädt“, und der Anhang ließ sich nicht mehr holen. Beim nächsten Öffnen wird er jetzt zurückgesetzt.
- Mit einem Sicherheitsschlüssel (FIDO-Stick) hing die Oberfläche während jeder USB-Übertragung bis zu fünf Sekunden. Die Übertragung läuft jetzt auf einem eigenen Faden.
- Die Einstellungen der Passwort-Ableitung (Argon2id) aus der Fachdatei werden vor dem Entsperren geprüft. Eine manipulierte Datei konnte die App vorher abstürzen oder minutenlang hängen lassen.
- Der Wiederherstellen-Bildschirm sagt jetzt, dass ein anderes Gerät mit denselben 12 Wörtern angemeldet bleibt und weiter Nachrichten bekommt.
- Die Anleitung „Nur in der Nähe“ behauptete, die Zustellung über Funk sei noch nicht gebaut, und verlangte den Standortzugriff, den BitDM gar nicht anfordert. Sie beschreibt jetzt, was der Nahbereich tatsächlich kann: Bluetooth 5 und Android 12 auf beiden Seiten, rund zwei Meter gemessen, und die Kontaktanfrage geht erst über den Relay hinaus.

**Behoben (Relay)**
- Ein Fremder konnte die Anmeldung eines Geräts stören, indem er dessen Einmal-Nonce verdrängte. Die Plätze gehören jetzt der Herkunft der Anfrage; über Tor dem Circuit, sobald der Onion-Dienst die Circuit-Kennung weitergibt.
- Jede Zwischenlager-Marke zählt mindestens 1 MiB gegen die Tagesmenge. Vorher ließen sich mit winzigen Marken beliebig viele Einträge und Dateien anlegen.
- Der Onion-Dienst bremst je Circuit statt nur für alle zusammen (Vorlage in `deploy/onion/`).
- Die Relay-Vorlage setzt HSTS.
- `install.sh` richtet ein festes Release ein (Tag und Commit), nicht mehr den jeweils neuesten Stand von `main`.

**Dokumentation**
- Das README beschrieb das Mehrgeräte-Verhalten falsch („eine Identität je Gerät“). Richtig ist: bis zu fünf Geräte je Adresse, und ein Gerät abmelden geht nicht.

**Tests**
- Die Testhilfen laufen auch unter Linux und macOS (`python3`, `BITDM_PYTHON`), und die Anhang-Tests hängen nicht mehr je nach Startreihenfolge.

**Bau**
- Die Android-APK entsteht ab dieser Fassung im F-Droid-Image (Workflow „Android (F-Droid-Bau)“) und wird lokal signiert. So kann F-Droid sie bitgleich nachbauen und die Entwickler-Signatur übernehmen. Flutter liegt dafür als Submodul in `secure-messenger/app/.flutter`. Einzelheiten in [`secure-messenger/fdroid/README.md`](secure-messenger/fdroid/README.md).

## 1.9.0 — 26.09.2026

**Neu**
- **Codewort für die Fernlöschung.** Du legst selbst ein Wort oder einen Satz fest und sagst es deinen Vertrauenskontakten persönlich. Schreibt ein Vertrauenskontakt dir genau dieses Wort (Groß/klein und Leerzeichen egal), zählt es wie `/wipe` — es erscheint nicht im Chat und löst keine Benachrichtigung aus. Von allen anderen ist es eine normale Nachricht. Gespeichert ist nur ein gesalzener Prüfwert, nicht das Wort. Setzen, ändern und entfernen verlangt eine frische Entsperrung.
- **Panik-Wort oder -Satz.** Mindestens 4 Zeichen, auch mit Leerzeichen, keine Stärkeprobe mehr. Am Sperrbildschirm statt des Passworts eingetippt, löscht es still alles. Wer nur mit Fingerabdruck oder Geräte-PIN entsperrt, bekommt am Sperrbildschirm jetzt immer das Feld „App-Passwort“, um es einzutippen (vorher fehlte es nach dem erneuten Sperren).
- **Update-Hinweis.** Der Relay nennt bei der Anmeldung die neueste Fassung; ist sie neuer, zeigt die Chatliste „BitDM X ist verfügbar. Du kannst aktualisieren, musst aber nicht.“ „Später“ blendet ihn für diese Fassung aus. Auf Android einmal pro Fassung eine leise Benachrichtigung. Keine zusätzlichen Anfragen.

**Behoben (Nahbereich)**
- Nach dem ersten Anhalten (Sperren, „Nahbereich aus“) hörte BitDM nicht mehr auf Bluetooth-Ereignisse, bis die App neu startete: Nachrichten über den Nahbereich blieben hängen. Geprüft auf einem Galaxy S25 Ultra mit dem PC als Gegenstelle, auch nach Sperren und Entsperren.

**Geprüft**
- Neuer Testlauf auf echtem Windows (`integration_test/windows_plattform_test.dart`): Screenshot-Sperre, Windows-Schlüsselspeicher, zwei und drei echte Kerne gegen einen lokalen Relay (Nachricht, Quittung, Anhang verschlüsselt auf der Platte, Gruppe, Codewort, Update-Hinweis), Passwort-Sperre und Panik-Satz über die Oberfläche.

## 1.8.3 — 26.09.2026

**Behoben (Nahbereich)**
- Android meldet BitDMs Bluetooth-Postfach jede Verbindung des Telefons — auf dem S25 sofort ein Fitbit und ein weiteres gekoppeltes Gerät. BitDM zählte sie als Gegenstellen, sie belegten Plätze, und BitDM versuchte sie zu trennen (bei mehr als vier Geräten, ab 1.8.1 schon nach 10 Sekunden Stille). Blieb eine solche Verbindung bestehen, verwarf BitDM danach alles, was über sie kam. Jetzt wird eine Verbindung erst mit dem ersten Schreiben ins Postfach zur Gegenstelle; andere Geräte fasst BitDM nicht an.
- Geprüft auf einem Galaxy S25 Ultra (Android 16) mit dem PC als Gegenstelle: Schreiben sofort und nach 19 Sekunden Stille kommt an; mit 1.8.2 ging der zweite Fall verloren.

## 1.8.2 — 26.09.2026

**Behoben**
- Bei Sperrfrist „sofort" sperrte die eigene Dateiauswahl die App: Android legt den Dateiwähler vor die App, und das zählte als Verlassen. Das Ergebnis kam trotzdem an, und der Anhang lief in die geschlossene Datenbank — nach dem Entsperren stand nur ein Fehler da. Jetzt zählen die eigene Dateiauswahl und „Speichern unter" nicht als Verlassen (höchstens 2 Minuten, danach greift die Sperre doch); wurde dennoch gesperrt, geht die Datei nach dem Entsperren hinaus. Wer die App wirklich verlässt, wird weiter sofort gesperrt.
- Die Windows- und Linux-Fassung horchen nicht mehr auf den Bluetooth-Kanal, den es nur auf Android gibt.

## 1.8.1 — 25.09.2026

Sicherheitsfassung. Eine eigene Prüfung in fünf Bereichen (Server, Kryptografie und Speicher, Protokoll, Oberfläche, Plattform) fand rund 80 Befunde; alle sind behoben oder unter „Bekannte Lücken" im README benannt. Ein externes Audit ist das nicht — der Weg dahin steht in `secure-messenger/docs/AUDIT.md`.

**Schwerwiegend, behoben**
- Relay: ohne Anmeldung ließ sich der Speicher erschöpfen (Nonces und Bremsen wurden nie aufgeräumt); ein Fremder konnte durch Fluten die wartenden Nachrichten eines anderen verdrängen.
- Foto-Metadaten: nach dem ersten Bild einer JPEG blieb alles erhalten — zweite eingebettete Bilder mit GPS, Samsung-Anhänge, Bewegtfoto-Videos.
- Gesendete Sprachaufnahmen blieben unverschlüsselt auf dem Gerät, auch nach „Alles löschen" und Fernlöschung.
- Die Sperre legte sich nicht über offene Dialoge — Teile der zwölf Wörter blieben nach dem Sperren sichtbar.
- Eine Nachricht, die einmal Bluetooth versucht hatte, ging nie mehr über den Relay; der Nachversand eines Anhangs schickte den Dateinamen statt der Anleitung; Gruppenpost ging bei vorübergehenden Fehlern verloren.
- Der erste Empfänger eines Anhangs löschte ihn für alle anderen (Zweitgeräte, Gruppen).

**Weiter behoben (Auswahl)**
- Anhänge liegen auf dem Gerät verschlüsselt; entschlüsselt wird nur zum Ansehen.
- Tor: TLS bis in den Onion-Dienst, geprüft gegen das Zertifikat von relay.bitdm.net — ein falscher Proxy auf 127.0.0.1 liest nichts mehr mit. Im Browser ist Tor ausgeblendet.
- Fernlöschung nur von aktuellen Vertrauenskontakten, 24-Stunden-Fenster ab Absendezeit, Abbrechen nur mit frischer Anmeldung.
- Teile der zwölf Wörter mit Fingerabdruck (`BITDM-TEIL-2`), nach der Zustellung aus dem eigenen Verlauf geschwärzt.
- App-Passwort mit nicht-lateinischen Zeichen war schwächer als es aussah; ein Panik-Passwort war an der Zahl der Fächer erkennbar.
- Frische Anmeldung vor heiklen Aktionen (Teile erzeugen, Wörter anzeigen, Faktor entfernen, Sperrfrist ändern).
- Mikrofon geht aus, sobald die App nicht mehr sichtbar ist; empfangene HTML/SVG öffnen als Text.
- Bluetooth-Postfach: Sperre bei Überfüllung, stumme Verbindungen fliegen nach 10 s.
- Windows: Screenshot-Sperre wirkt jetzt wirklich (vorher nur angezeigt).
- Zwischenlager: 33 MiB je Stück, Marken nur einmal verwendbar, Platz unter Sperre reserviert.

**Unter der Haube**
- CodeQL, OpenSSF Scorecard und Dependabot auf GitHub; alle Aktionen per Commit-SHA gepinnt; Linux-Paket mit Herkunftsnachweis (`gh attestation verify`).
- Server-Abhängigkeiten mit Prüfsummen gesperrt.
- Datenbankschema 14; `SECURITY.md` mit privatem Meldeweg.

## 1.8.0 — 25.09.2026

**Neu**
- Echte Ungelesen-Zahl je Unterhaltung; Nachrichten in die offene Unterhaltung gelten sofort als gelesen.
- Ruhezeiten (auch über Mitternacht); angeheftete Chats und Erwähnungen kommen durch.
- Wiederherstellung über Vertrauenskontakte: die zwölf Wörter als Shamir-Teile (2/3, 3/5, 4/7).
- Fernlöschung durch Vertrauenskontakte: k von n, 24 Stunden, 10 Minuten Countdown mit Abbrechen.
- Einmal-Ansicht für Fotos und Sprachnachrichten; geholte Bilder erscheinen in der Blase.
- Verteilerlisten; Erwähnungen in Gruppen (`@XLLW…S7JD`); Zustellhaken je Gruppenmitglied.
- Sicherung wahlweise mit den Anhangdateien selbst (bis 100 MB).
- Metadaten auch aus HEIC, AVIF, MP4, MOV und 3GP entfernt.
- Verbindung über Tor (Orbot/SOCKS5), der Relay als Onion-Dienst; wahlweise Tarnverkehr.
- Notizen: Bearbeiten, Löschen, Reaktionen und Anheften reisen auf die eigenen Geräte.
- Windows-Installer (Inno Setup).

**Behoben**
- Eigene Anhänge ließen sich nach dem Versand nicht öffnen (der Pfad zeigte auf die Quelle).
- Der Punkt „ungelesen" blieb stehen, bis man selbst antwortete.
- Leere Notizen hießen in der Liste „Neuer Kontakt".

**Unter der Haube**
- SQLite3 Multiple Ciphers wird aus Quelltext übersetzt statt vorgebaut geladen (F-Droid).
- Keine Google-verschlüsselten Abhängigkeitsdaten und keine Versionsverwaltungs-Angaben in der APK.
- Datenbankschema 13; ältere Datenbanken werden beim Start umgestellt.
- Prüfung bei jedem Push auf GitHub (flutter analyze, flutter test, pytest).

## 1.7.0 — 25.09.2026

- Neun Themen, darunter Material mit der Akzentfarbe des Systems; langsamer Wechsel mit Chiffre-Schleier; wandernde Themen.
- Neue Nachrichten entschlüsseln sich sichtbar (abschaltbar).
- Foto-Metadaten (GPS, Kamera, Zeit) aus JPEG, PNG und WebP entfernt, neutrale Bildnamen.
- Markierte Nachrichten (★) und Filter der Chatliste.
- Befehle in der Schreibzeile: `/timer`, `/verify`, `/poll`, `/theme`, `/shrug`.
- Schlüsselbild (Randomart) statt eines erfundenen „Fingerabdrucks".
- Quittungen zufällig verzögert gegen Zuordnung über die Zeit.
- Sprache und Aussehen werden gespeichert.

## 1.6.1 — 25.09.2026

- Eine Lesebestätigung konnte ältere, noch nicht verschickte Nachrichten auf „gelesen" setzen — sie wären nie mehr gesendet worden.
- Nach einem Neustart fehlten Gruppen in der Chatliste.
- Spoiler standen in Vorschau, Zitat und Suche im Klartext.
- Dialoge und Auswahlfenster im Stil der App.

## 1.6.0 — 25.09.2026

- Gruppen bis 20, Umfragen, Sprachnachrichten, Reaktionen, Antworten, Bearbeiten, Löschen für alle, Anheften, Archiv, Stumm, Suche, Formatierung mit Spoilern, geplante Nachrichten, Notiz an mich, Sicherung, Panik-Passwort, Inkognito-Tastatur, Mehrgeräte.
