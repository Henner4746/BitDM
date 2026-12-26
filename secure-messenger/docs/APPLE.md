# BitDM auf Mac und iPhone

Stand: 25.12.2026. Gebaut mit Flutter 3.44.8, Xcode 27.3 und CocoaPods 1.16.2
auf macOS 27.3.1 (Apple M2 Pro). Ohne Apple-Entwicklerkonto.

**Was wirklich gelaufen ist** (`tools/apple_lauf.sh`, gegen einen Relay auf
demselben Mac, nie den echten):

| Lauf | Fassung | Ergebnis |
|---|---|---|
| Mac ↔ Mac | Debug und Release | Identität, Anfrage, Nachrichten in beide Richtungen, Zustellhaken, Neustart, App-Passwort, „Alles löschen“ |
| iPhone 17 (Simulator, iOS 27.3) ↔ Mac | Debug (anderes kann der Simulator nicht) | dasselbe |

Dazu „von Hand“ (`BITDM_PHASEN=hand`), am Mac in der Fassung, die ausgeliefert
wird, mit echten Tastendrücken und durch Apples Dialoge:

| | Mac | iPhone (Simulator) |
|---|---|---|
| Tippen mit Umlauten und Akzent, Eingabetaste, neue Zeile, Einfügen | ja | – |
| Foto (JPG und HEIC) und Datei wählen und senden | ja | ja, nur die Auswahl selbst war vorgegeben |
| Empfangen, öffnen, speichern | ja | empfangen und öffnen ja, speichern nein |
| Sprachnachricht abspielen, Pause, Tempo | ja | ja |
| Sicherung speichern | ja | – |
| Ausgeblendet und ohne Fenster weiter empfangen | ja | gibt es nicht |

**Was niemand geprüft hat:** ein echtes iPhone, ein Intel-Mac, macOS 12 bis 26,
der echte Relay von diesen beiden Fassungen aus und „Dennoch öffnen“ beim ersten
Start (auf dem Testrechner ist Gatekeeper abgeschaltet). Außerdem alles, wofür am
Mac ein Mensch „Erlauben“ drücken oder den Finger auflegen muss: eine sichtbare
Meldung und der Klick darauf, Sprachaufnahme, QR-Code mit der Webcam, Touch ID. Face ID
lief nur im Simulator, mit dessen nachgestelltem Gesicht (siehe „Touch ID und Face ID“).
Verkleinern ins Dock ließ sich dort nicht prüfen, weil Stage Manager an ist.

## Stand der Funktionen

| Funktion | Stand am 24.12.2026 |
|---|---|
| Mac: Menüleiste | fertig, am Mac geprüft |
| Mac und iPhone: Sprachnachrichten | Abspielen fertig und geprüft. Aufnehmen gebaut, noch nie wirklich aufgenommen |
| Mac: QR mit der Webcam | gebaut. Der Leser erkennt QR-Bilder, das Kamerafenster hat noch niemand gesehen |
| Mac: Touch ID | gebaut. Chip, Verschlüsselung und kaputte Dateien geprüft, mit einem echten Finger noch nicht |
| iPhone: Anhänge | fertig, im Simulator geprüft |
| Mac und iPhone: Thema „Liquid Glass“ | fertig, am Mac und im Simulator geprüft. Ab macOS 26 und iOS 26, ab Werk nicht gewählt |
| iPhone: Face ID | gebaut. Einrichten, sperren, falsches Gesicht, öffnen und App-Passwort als Rückfall im Simulator mit echten Berührungen durchgespielt. Der Chip selbst ist nur auf einem echten iPhone zu prüfen |
| Gleichbleibendes Zertifikat | eingerichtet, die Mac-Pakete sind damit signiert (siehe „Das Zertifikat“) |

---

## Benutzen am Mac

macOS 12 oder neuer, Apple-Chip und Intel. `BitDM-<fassung>-mac.dmg` öffnen,
BitDM in „Programme“ ziehen. Beim ersten Start warnt macOS; der Weg daran vorbei
(Systemeinstellungen → Datenschutz & Sicherheit → „Dennoch öffnen“) steht in der
Textdatei im DMG (`app/apple/ZUERST-LESEN.txt`).

* **Daten:** `~/Library/Containers/com.bitdm.bitdm/Data/Library/Application
  Support/com.bitdm.bitdm/`, die Datenbank verschlüsselt wie überall.
* **Schlüssel:** im Anmelde-Schlüsselbund, Eintrag „BitDM“. Mit App-Passwort
  wandert er in das Fach hinter dem Passwort.
* **Nach jeder neuen Fassung fragt macOS einmal nach dem Schlüsselbund**: Passwort des
  Macs eingeben, „Immer erlauben“. Auch mit demselben Zertifikat, denn an jedem Eintrag
  steht der genaue Stand des Programms, das ihn angelegt hat („Partition“), und nur mit
  Entwicklerkonto stünde dort statt dessen die Kennung des Kontos. Mit App-Passwort liegt
  dort nur noch die Wallet; ohne Wallet fragt dann nichts. Gemessen am 25.12.2026 mit zwei
  Bauten der Probe. Bis dahin stand hier das Gegenteil: das Testprogramm dafür hatte einen
  Schlüsselbund ohne diese Sicherung.
* **Ganz entfernen:** erst in BitDM alles löschen (das räumt den Schlüsselbund
  auf), dann die App in den Papierkorb.
* **„Alles löschen“ wartet nicht auf den Schlüsselbund.** Er kann nach dem Passwort fragen
  oder nein sagen. Chats, Wallet und Datenbank sind vorher weg (`RealMessengerCore.wipeEverything`,
  `AppState._vergissZustand`), die Dateien spätestens nach zwei Sekunden. Blieb der Eintrag
  stehen, sagt BitDM es und bietet es noch einmal an; nach Panik-Wort und Fernlöschung versucht
  es das still, und in jedem Fall beim nächsten Start.

### Liquid Glass

Auf Android, Windows, Linux und im Browser gibt es dasselbe Thema mit eigenem Glas, eigener Schrift
und eigenen Zeichen; dort heißt es „Glas“ ([GLAS.md](GLAS.md)).

Ein eigenes Thema: Einstellungen → Aussehen & Sprache, die breite Kachel oben. Am Mac ab
macOS 26, auf dem iPhone ab iOS 26 (dazu „Liquid Glass auf dem iPhone“), ab Werk nicht
gewählt, darunter nicht angeboten. BitDM sieht darin aus wie ein
Programm von Apple: schwebende Seitenleiste, Kopf und Schreibzeile aus Glas,
Systemschrift, SF Symbols, die Farben des Macs. Hell und Dunkel folgen dem System,
auch im Lauf.

**Die Seitenleiste** reicht ab macOS 27 bis an den Rand des Fensters, mit einer feinen Linie
zum Inhalt, wie in Apples Programmen dort. Auf macOS 26 schwebt sie mit Abstand und runden
Ecken (`GlasStand.buendig`; auf 26 selbst hat das niemand gesehen). Bündig wirft Apples Glas
trotzdem den breiten Schatten einer schwebenden Leiste; `GlasEbene.schneide` nimmt ihn an der
Kante weg. Gemessen am 25.12.2026: gleich rechts der Linie 255 von 255, vorher 232.

**Tag und Uhrzeit** („Später senden“, Ruhezeiten) wählt man hier nicht in Androids Kalender
(`home/apple_zeit.dart`): auf dem iPhone im Drehrad auf einem halben Blatt, am Mac in einem
kleinen Fenster mit zwei Feldern. Darüber stehen der nächste Abend und der nächste Morgen.
Geplantes geht auf beiden nur hinaus, wenn BitDM dann offen und entsperrt ist, sonst beim
nächsten Öffnen. iOS weckt BitDM dafür nicht, und so steht es auch da.

**Bewusst anders als Apple:** Die Einstellungen haben kein eigenes Fenster, sondern stehen neben
der Seitenleiste, erreichbar auch mit Befehl-Komma. BitDM hat nur ein Fenster, und dieselbe
Seite gibt es so auf allen Geräten. Unten in der Leiste stehen dafür drei Reiter mit Wort.

**Das Glas ist Apples echtes Material** (`NSGlassEffectView`), kein nachgemachtes
Verwischen, und es liegt ÜBER dem Inhalt. Drei Schichten im Stapel:

1. der Inhalt, von Flutter, über das ganze Fenster, und an seinen Rändern der weiche
   Rand (`lib/oberflaeche/glas_rand.dart`),
2. **eine** Ansicht aus AppKit mit allen Glasstücken (`macos/Runner/GlasEbene.swift`),
3. was auf dem Glas steht, wieder von Flutter.

Wo ein Stück Glas liegt, meldet `GlasForm` (`lib/oberflaeche/glas_ebene.dart`) nach
jedem Bild, das ohnehin entsteht. Dialoge, Blätter und Menüs bringen eine eigene
Ansicht mit (`GlasBlatt` in `apple_teile.dart`). Farben und Schrift stehen in
`apple_stil.dart`, der Aufbau in `home/apple_*.dart`. Die eine Weiche heißt `_apple`:
null in jedem anderen Thema, und dann läuft von alldem nichts.

**Der weiche Rand unter Kopf und Schreibzeile** ist nach Apples „Scroll Edge Effect“
gebaut, weil es den hier nicht gibt. Ausprobiert am 24.12.2026 auf macOS 27.3.1
(SwiftUI, `scrollEdgeEffectStyle(.soft)`): er wirkt nur auf das, was in Apples eigener
Rollansicht steckt. Über fremdem Inhalt, also über allem, was Flutter zeichnet, geschieht
nichts, und AppKit bietet nichts anderes an. Von derselben Probe ist die Kurve abgelesen:
geradlinig zum Grund, null zehn Punkt hinter der Leiste, 85 % am Fensterrand. Zwei Dinge
macht BitDM anders:

* **Neben den Kapseln** verschwimmt der Inhalt auch, ein wenig (drei Punkt). Sonst stünden
  dort halbe Wörter; mit mehr franste ein Foto über seine Kante hinaus aus. Auf Seiten, über
  denen nichts schwebt, blendet er nur aus.
* **Unter den Kapseln** ist der Rand ausgespart. Dort ist der Inhalt nur ein wenig weich
  (keine Buchstaben unter der Schrift, aber die Formen eines Fotos) und in der Helligkeit
  gedämpft, in der Farbe nicht: hell um 36 %, dunkel um 64 %. Mehr Dämpfung nimmt dem
  Glas das Foto, weniger der Schrift die 4,5 : 1.

Wo nichts darunter liegt, ist er nicht zu sehen. Was in Ruhe unter dem Kopf steht, hält
mehr Abstand, als er hinausreicht (`_appleLuft`).

**Unter der Seitenleiste geht der Inhalt weiter**, wie bei Apples „Background Extension
Effect“: Fotos und fremde Blasen gespiegelt, Fotos dazu weich
(`apple_spiegel.dart`), und wo nichts hinreicht, ein Hauch Akzentfarbe. Ohne das läge
sie weiß auf weiß und wäre kein Glas, sondern eine Karte.

**Bedienungshilfen gehen vor.** Bei „Transparenz reduzieren“ und „Kontrast erhöhen“
bleibt es dasselbe Thema mit denselben Maßen, nur deckend. BitDMs eigener Schalter
„Hoher Kontrast“ macht Schrift und Linien kräftiger und lässt das Glas.

**Lesbarkeit, gemessen** am 24.12.2026 auf macOS 27.3.1 an Bildern des Fensters, mit
einem weißen, einem schwarzen und einem bunten Foto genau unter dem Glas oder neben
der Seitenleiste:

| Auf dem Glas | dunkel, schlechtester Fall | hell, schlechtester Fall |
| --- | --- | --- |
| Name im Kopf | 6,6 : 1 | 10,8 : 1 |
| Unterzeile im Kopf | 4,7 : 1 | 5,4 : 1 |
| „Nachricht“ im leeren Feld (25.12.) | 4,5 : 1 | 5,4 : 1 |
| Vorschau in der bündigen Seitenleiste (25.12.) | 5,2 : 1 | 5,7 : 1 |
| Platzhalter im Suchfeld | 4,6 : 1 | 4,9 : 1 |
| „Löschen“ in Rückfrage | 4,7 : 1 | 4,7 : 1 |
| „Für mich löschen“ im Menü | 5,6 : 1 | 5,8 : 1 |
| Zeichen im Glas (Mikrofon), verlangt sind 3 : 1 | 4,3 : 1 | 8,1 : 1 |

Dafür sorgen drei Dinge: unter den Kapseln ist der Inhalt gedämpft (`unterGlas` in
`glas_rand.dart`), unter der Schrift liegt ein Hauch Schwarz oder Weiß
(`AppleFarben.schleier`), und der Widerschein eines Fotos in der Seitenleiste wird nur bis
zu einer Grenze hell oder dunkel. Was das Glas selbst aus einem Grau macht, ist gemessen
und steht im Test „KONTRAST AUF GLAS“.

**Und es bricht sichtbar.** Farbigkeit in der Namenskapsel vor einem bunten Foto (Abstand
zwischen größtem und kleinstem Farbkanal, Mitte): hell 50, dunkel 43. Mit einem deckenden
Band darunter waren es 4 und 3.

**Flüssig, gemessen** in der Release-Fassung auf einem M2 Pro mit 120 Hz (25.12.2026): beim
Rollen durch den Verlauf Bauen in der Mitte 0,2 ms, 99 von 100 Bildern unter 1,0 ms;
Zeichnen in der Mitte 1,3 bis 1,5 ms und unter 3,2 ms, je nach Lauf. In Ruhe kein einziges Bild; steht die
Schreibmarke im Feld, zwei in der Sekunde, wie in jedem Thema.

**Fallen:**

* In der Titelzone nimmt sich AppKit jeden Klick zum Ziehen des Fensters. Bedienbares
  dort braucht einen Griff (`GlasForm(griff: true)`). Seiten über dem ganzen Fenster
  beginnen deshalb darunter (`UnterDemTitel`).
* Liegt das Fenster hinten, nimmt macOS getöntem Glas die Farbe. Weiße Schrift darauf
  ist dann weg (`AppleFarben.aufTon`).
* Getöntes Glas wird über Weiß heller statt dunkler. Für Kontrast taugt `ton` nicht.
* Beim Wechsel der Titelleiste hält AppKit den Inhalt gleich groß und nicht das Fenster
  (`GlasKanal.swift` stellt den Rahmen wieder her).
* **Mischen in der Ebene eines `BackdropFilter`** (`dstIn`, `dstOut`) braucht
  `setWillChangeHint`. Sonst hebt Flutter die Zeichnung als eigenes Bild auf, sobald sie ein
  paar Bilder lang gleich bleibt, und sie wirkt nicht mehr. Im Test fällt das nicht auf.
* **Ein Filter je Seite:** viele schmale Streifen mit wachsender Unschärfe sehen fast gleich
  aus und kosteten beim Rollen fast das Dreifache (9,6 statt 3,6 ms).
* **Im schmalen Fenster ist die Liste der Inhalt** und liegt unter der Glasebene. Eigenes
  Glas darin (`_glasForm`) läge über den Wörtern.
* **Glas auf Glas** (Reiter und „Neu“ auf der Seitenleiste) braucht einen
  zweiten `NSGlassEffectContainerView`. In demselben geht das obere im unteren auf.
* **Meldungen überholen sich.** Baut sich das Fenster um, wartet Flutter in einer
  Schleife in der Schleife, und was davor losging, kommt danach an. Deshalb zählt
  `GlasFormen` mit, und der Mac wirft Überholtes weg.
* **Im Vollbild keine leere Werkzeugleiste:** macOS legt sie als eigenes Fenster über den
  ganzen Kopf. Und außerhalb nur mit `displayMode = .iconOnly`, sonst ist die Titelzone
  66 statt 52 Punkt hoch.
* **Glas, das geht, muss dasselbe Stück bleiben.** Baut Flutter den Baum dafür anders (etwa mit
  einem `IgnorePointer` mehr), ist es ein neues Glas, und das alte verschwindet auf einen Schlag,
  während sein Zeichen noch da steht (`_KommtUndGeht`).
* **Eigenes `p` in Bau-Funktionen:** `_mitPalette` gilt nur, solange der Baum gebaut wird.
  Was später baut (`AppleDruck.bau`), muss sich die Farben vorher holen.

Wer in der Vorschau vom Dezember 2026 den Schalter „Liquid Glass“ an hatte, bekommt das
Thema (`ChatRepository.ladeEinstellungen`). Den Schalter gibt es nicht mehr.

Bilder und Bildzeiten: `tools/apple_glas.sh`. Rechnen und Schalten prüft
`test/oberflaeche/glas_test.dart`.

### Menüs

„Einstellungen …“ (Befehl-Komma) und „BitDM-Hilfe“ stehen in `MainMenu.xib`, holen das
Fenster nach vorn, auch aus dem Dock, und fragen über `FensterKanal.zeige` in Dart nach der
Seite. Gesperrt, in der Einrichtung oder unter einem offenen Blatt geschieht nichts
(`_ausDemMenue`).

**Die Hilfe hat kein eigenes Kürzel.** In der Datei steht Befehl-?, wie in Apples Vorlage. Das
nimmt sich aber macOS für sein eigenes „Hilfemenü anzeigen“ (Systemeinstellungen → Tastatur →
Kurzbefehle, ab Werk an): es klappt das Menü auf, und dort steht „BitDM-Hilfe“.

### Menüleiste

Fenster zu heißt nicht beendet: BitDM bleibt als Zeichen in der Menüleiste und
empfängt weiter (`macos/Runner/Menueleiste.swift`). Ab Werk an, abschaltbar unter
Einstellungen → Meldungen & Empfang. Ganz beenden: Befehl-Q oder das Menü am Zeichen. Das
Zeichen zeigt nie, ob etwas Neues da ist.

**Es sagt aber, wenn nichts ankommt.** Mit App-Passwort sperrt sich BitDM nach der Frist (ab
Werk fünf Minuten, nachdem das Fenster zuging oder der Mac gesperrt wurde), und gesperrt empfängt
es nichts. Dann trägt das Zeichen ein Schloss, und oben in seinem Menü steht „Gesperrt:
Nachrichten kommen nach dem Entsperren“, nach einer Minute ohne Netz „Keine Verbindung seit …“.
Dasselbe steht beim Einrichten des Passworts und beim
Schalter, mit dem Weg zu „Nie“. Geprüft ist das an der Probe und an `Menueleiste.swift` für
sich; wie das Schloss oben in der Leiste wirkt, hat noch niemand gesehen.

**Weggelegt oder nicht, entscheidet am Mac nur `FensterKanal.swift`** (`Fenster.horche`): im Dock,
in der Menüleiste, ausgeblendet, oder der Mac selbst ist gesperrt. Flutter taugt dafür nicht. Es
meldete BitDM mit dem Fenster im Dock als sichtbar, und ein Fenster, das nur hinter einem anderen
liegt, als weg; dann sperrte sich BitDM, obwohl es offen dastand (gemessen am 24. und 25.12.2026).
Die Bildschirmsperre kommt als `com.apple.screenIsLocked`. Das ist undokumentiert und hier nur
gebaut, nicht geprüft: den Mac hat dafür niemand gesperrt.

**Nach einem Ausfall verbindet sich BitDM von selbst**, auch ohne Fenster, spätestens nach
45 Sekunden. Sagt der Relay „gesperrt“ oder „zu viele Geräte“, sieht es alle 15 bis 20 Minuten
wieder nach: vielleicht sprach da nur ein Ersatz-Relay mit älterem Stand. Mit gestellter Uhr
prüft das `test/net/wiederverbinden_uhr_test.dart`, am echten Relay `ersatz_relay_test.dart`.

### Passwörter und Bedienungshilfen

Flutter gibt den Bedienungshilfen am Mac beim Tippen den Klartext, auch wenn das Feld
Punkte zeigt. `macos/Runner/VerdecktesFeld.swift` antwortet stattdessen wie Apples
eigenes Passwortfeld, solange die Schreibmarke in einem verdeckten Feld steht. Nach
einer neuen Flutter-Fassung nachsehen: `tools/apple_felder.swift`.

**Den Namen eines Textfelds** verschweigt Flutter ihnen am Mac ebenso, VoiceOver sagte überall
nur „Textfeld“. `lib/core/feldnamen.dart` sagt dem Mac, wo welches Feld liegt, und
`macos/Runner/Feldname.swift` gibt den Namen weiter. Nur, solange jemand zuhört.

**Was sich von selbst meldet** (neue Nachricht, „Damit ging es nicht auf.“), ist überall als
`liveRegion` ausgezeichnet. Am Mac reicht Flutter das nicht weiter. `lib/core/ansagen.dart` sieht
deshalb nach jedem Bild im Vorlesebaum nach und sagt Neues selbst an. An neuen Stellen genügt
also weiter `liveRegion`.

### Menü „Bearbeiten“

Seine Punkte gingen an ein unsichtbares Textfeld von Flutter und taten in BitDM nichts.
`macos/Runner/Bearbeiten.swift` nimmt sie an sich und schickt sie an `lib/core/bearbeiten.dart`,
das dasselbe tut wie die Taste dazu. Umgekehrt sagt Dart dem Menü, welche Punkte gerade etwas
täten. In Fenstern von macOS (Datei wählen) gehen sie wie gewohnt an macOS.

### Touch ID und Face ID

Einstellungen → App-Sperre, nur auf Geräten mit Sensor. Eine Datei für Mac und iPhone:
`apple/SchluesselfachKanal.swift`. Der Schlüssel liegt im gesicherten Bereich des Chips. Das
geht ohne Entwicklerkonto, weil CryptoKit dafür den Schlüsselbund nicht braucht; ohne Finger
oder Gesicht verweigert der Chip die Rechnung. Kommt ein neuer Finger oder ein neues Gesicht
dazu, gilt das Fach nicht mehr, dann hilft das App-Passwort oder die zwölf Wörter.

Auf dem iPhone fragt iOS beim ersten Mal, ob BitDM Face ID benutzen darf
(`NSFaceIDUsageDescription`). Wer nein sagt oder kein Gesicht eingerichtet hat, bekommt in
BitDM den Grund und den Weg in die Einstellungen.

**Beim Öffnen fragt Face ID einmal von selbst**, wie bei jeder App damit. Nach „Abbrechen“ oder
einem fremden Gesicht nur noch auf Tipp (`_frageBioVonSelbst`).

* **Der Simulator kann nur die halbe Frage.** `evaluateAccessControl` antwortet dort mit „This
  call is not supported on iOS Simulator“ (iOS 27.3). In Bauten für den Simulator, und nur
  dort, fragt BitDM deshalb mit `evaluatePolicy`, und der Schlüssel hängt an keinem Gesicht.
  Bedienung und Texte lassen sich so prüfen, die Sperre im Chip nicht. Gesicht eintragen und
  zeigen: `xcrun simctl spawn <gerät> notifyutil -s com.apple.BiometricKit.enrollmentChanged 1`,
  dann `-p` mit demselben Namen, danach `-p com.apple.BiometricKit_Sim.pearl.match` oder
  `…nomatch`.
* **Kein Vorhang hinter der eigenen Frage.** Der Dialog verdeckt BitDM, und dann fällt sonst
  der Vorhang für die App-Übersicht (`SceneDelegate.swift`). Solange gefragt wird, bleibt er
  oben; ist BitDM danach nicht gleich wieder vorn, fällt er doch.

### Liquid Glass auf dem iPhone

Dasselbe Thema mit Apples echtem Glas (`UIGlassEffect`), aufgebaut wie eine App von Apple:
große Überschriften, die beim Rollen klein in die Mitte wandern, unten eine schwebende Leiste
aus Glas, Seiten, die von rechts hereinfahren und sich vom Rand zurückwischen lassen, eine
Schreibzeile, die mit der Tastatur wandert. Farben, Blasen, Zeichen und Blätter sind dieselben
wie am Mac, nur größer. Weiche dafür ist `appleHand` (`lib/core/glas.dart`); Maße mit zwei
Werten stehen als `mass(mac, hand)` im Code. Der Aufbau steht in
`lib/oberflaeche/home/apple_hand.dart`.

**Was anders ist als am Mac, weil es auf dem iPhone anders ist:**

* **Gedrückt halten** (`apple_halten.dart`): die Blase oder die Zeile bleibt scharf stehen, alles
  andere wird weich und dunkler, die Reaktionen liegen darüber, die Befehle darunter. Reicht die
  Höhe nicht, rücken sie daneben. Eine Zeile der Liste wird dafür schmaler, nie kleiner: sie steht
  obenauf noch einmal, neu gebaut (`_Karte`), eine Blase als Bild.
* **Ein Blatt über die ganze Höhe ist kein Glas** (`apple_bogen.dart`): es schließt an die Ränder
  an, und sein Grund deckt. Glas sind nur die Knöpfe oben. So sind auch Umfrage, Gruppe, Name
  und Passwort gebaut: links schließen, rechts der Haken, beide immer über der Tastatur. Der Haken
  bleibt grau, bis alles da ist, was er braucht. Ein halbes Blatt schwebt und ist Glas; wird es
  fast so hoch wie der Schirm, wechselt es von selbst.
* **Die zwölf Wörter** (eingeben, aufschreiben, prüfen) sind aufgebaut wie „Kontakt hinzufügen“:
  Zurück auf Glas, große Überschrift, der Knopf fest unten, Langes hinter „Mehr erfahren“
  (`home/apple_woerter.dart`).
* **Einrichtung und Sperre ohne Karte**, die Knöpfe fest unten. Mit offener Tastatur bleiben auf
  der Sperre nur Feld, Meldung und Knopf.
* **Kein Ring um das Feld**, in dem man schreibt, und runde Haken.
* **Der Pfeil nach unten** kommt nur, solange man nach unten rollt oder Neues wartet.

**Drei Schichten wie am Mac, mit zwei Unterschieden** (`lib/oberflaeche/glas_ebene.dart`,
`ios/Runner/GlasEbene.swift`):

* Kein `UiKitView`, sondern eine eigene Ebene. Flutter setzt auf iOS den Rahmen einer Ansicht
  nur, wenn sich ihre Werte ändern; Swift erführe nie, mit welchem Bild neue Formen gelten.
  Deshalb wird die Ansicht genau dann um 1/64 Punkt flacher oder höher.
* Jede Seite und jedes Blatt hat eine eigene Glasebene (`GlasSeite`), und die Lagen zählen von
  deren Rand. Nur so geht das Glas beim Zurückwischen mit.

**Der weiche Rand unter Kopf und Fuß ist zur Hälfte Apples.** `UIScrollEdgeEffect` wirkt hier,
anders als am Mac, auch auf das, was Flutter zeichnet: eine leere, durchsichtige Rollansicht
liegt über dem Inhalt, und iOS verwischt ihn. Er nimmt ihm aber kaum etwas. Zwei Dinge macht
BitDM dazu (`lib/oberflaeche/glas_rand.dart`):

* `GlasSchwund` blendet zum Grund aus, bis an die Kante der Kapseln fast ganz und auf den
  Punkten davor schnell: neben ihnen bleibt kein Buchstabe stehen. **Unter den Kapseln ist es
  ausgespart.** Hinter dem kleinen Titel der anderen Seiten bleiben 5 % übrig: er steht ohne
  eigenes Glas, wie bei Apple, und eine Kapsel läge als Deckel auf den Namen der Liste.
* `GlasWeich` dämpft den Inhalt unter den Kapseln und macht ihre Mitte ein wenig weich. **Ein
  Ring von neun Punkt am Rand bleibt scharf:** dort sitzt Apples Linse, und aus Nebel kann sie
  nichts biegen. Mit einem Nebel über die ganze Kapsel färbte das Glas nur noch. Prüfen mit
  schrägen Streifen, senkrechte zeigen an der langen Kante keine Brechung.

**Lesbarkeit, gemessen** am 25.12.2026 im Simulator (iPhone 17 und SE, iOS 27.3), mit einem
weißen, einem schwarzen und einem bunten Foto genau unter dem Glas, jeweils der schlechteste
Fall:

| Auf dem Glas | dunkel | hell |
| --- | --- | --- |
| Name im Kopf | 7,0 : 1 | 10,8 : 1 |
| Unterzeile im Kopf | 5,2 : 1 | 5,9 : 1 |
| „Nachricht“ im leeren Feld | 5,4 : 1 | 5,8 : 1 |
| Zeichen im Glas (Mikrofon), verlangt sind 3 : 1 | 7,2 : 1 | 11,4 : 1 |
| Uhr in der Statusleiste | 15,3 : 1 | 12,2 : 1 |

Farbigkeit in den Kapseln vor dem bunten Foto (Abstand zwischen größtem und kleinstem
Farbkanal, Mitte): 31 bis 37, am Mac sind es 43 bis 50.

**Das Blau der Blasen und Hauptknöpfe** (`AppleFarben.blase`) ist auf dem iPhone #0072EF statt
Apples #007AFF: weiße Schrift hat darauf 4,5 : 1 statt 4,0 : 1. Mit „Kontrast erhöhen“ gilt
Apples eigenes dunkleres Blau.

**Schrift folgt der Textgröße des iPhones** und zusätzlich der Einstellung in BitDM. Sie wächst
wie bei Apple, um fast gleich viele Punkte statt im gleichen Verhältnis (`AppleSkalierer`):
aus 17 wird höchstens 40, aus dem großen Titel mit 34 dann 50,6. Das ist Apples dritte von
fünf Stufen der Bedienungshilfen; darüber wächst sie in diesem Thema nicht weiter. Leisten
wachsen nur wenig mit.

**Bedienungshilfen:** „Transparenz reduzieren“ macht iOS am Glas selbst, der Rand wird bei
BitDM ein deckender Balken. „Kontrast erhöhen“ kommt mit Apples kräftigeren Farben. „Bewegung
reduzieren“ lässt Seiten springen statt fahren. VoiceOver ist nicht mit Ton geprüft.

**Fallen:**

* `UIGlassEffect` wird kopiert: Änderungen gelten erst, wenn `effect` neu gesetzt wird. Die
  Lage immer vor der Wirkung setzen.
* „Bewegung reduzieren“ kommt auf iOS als `accessibilityFeatures.reduceMotion` an, und
  `MediaQuery.disableAnimations` bleibt dabei false. Immer `Bewegung.aus` fragen.
* Glas blendet man nicht mit `alpha` ein, sondern über die Wirkung (`GlasForm.blende`).
* Mit der Vorlesefunktion, und im Simulator immer, legt Flutter eigene Rollansichten an, denen
  iOS einen zweiten weichen Rand gibt. `FremdeRaender` schaltet ihn ab.
* Was in Swift abgefragt wird, muss vor dem ersten Bild von Dart angemeldet sein
  (`GlasKanal.melde`), danach fragt Flutter die Fabrik nicht mehr.
* **`Offstage` nimmt den Fokus nicht weg.** Die Liste unter einem Chat bleibt im Baum; ohne
  `ExcludeFocus` landete das Getippte im verdeckten Suchfeld.
* **Kein Behälter für die Vorlesefunktion in einer verdeckten Seite** (`_vorgelesen`): ändert
  sich dort etwas, wirft Flutter 3.44.8 in `_buildSemanticsSubtree`, aber nur manchmal.
* **Alles, was iOS über BitDM legt** (Dateivorschau, Teilen, Speichern), geht über
  `FensterKanal.zeige`. Nur so kann es beim Sperren weg. Die Vorschau liegt ÜBER BitDM
  (`overFullScreen`): an seiner Stelle meldete Flutter „weggelegt“, und BitDM sperrte sich bei
  jedem Ansehen.
* **Hell und Dunkel beim Tippen:** Flutter sagt der Tastatur ihr Aussehen nur beim Öffnen, den
  Wechsel übernimmt `GlasKanal.faerbeTastatur`.
* **Empfangene Bilder nur über `geprueftes_bild.dart` zeigen**, oder vorher `BildMasse` fragen.
  Das Thema hat eigene Blasen und ein eigenes Spiegelbild (`apple_chat.dart`,
  `apple_spiegel.dart`); was an der gewöhnlichen Blase gilt, gilt dort nicht von selbst.
* **Der Streifen am unteren Rand (`_hinweis`) liegt hinter offenen Fenstern**, auf dem iPhone
  ganz verdeckt. Wer noch eines offen hat, sagt es darin (`frischBestaetigt(melde: …)`).

Rechnen und Schalten prüft `test/oberflaeche/glas_hand_test.dart`, das Bedienen auf iPhone und
Mac (Tipp, Tastatur, Vorlesebaum) `test/oberflaeche/glas_bedienung_test.dart`. Ob es gut aussieht, zeigt
nur der Simulator.

## Was auf Apple-Geräten fehlt

| | Mac | iPhone | Warum |
|---|---|---|---|
| Nachrichten bei geschlossenem Fenster | ja, aus der Menüleiste | nein | iOS hält eine verdeckte App nach Sekunden an. Wecken ginge nur mit Apples Push, und der braucht das Bezahlkonto |
| Benachrichtigungen | solange BitDM offen ist, auch verkleinert | keine | wie oben. BitDM fragt auf dem iPhone deshalb gar nicht erst nach der Erlaubnis |
| In der Nähe (Bluetooth), auch „Für andere weiterreichen“ | nein | nein | iOS darf das Leuchtfeuer von BitDM nicht senden: Dienstdaten sind dort nicht erlaubt. Am Mac ist es nicht gebaut. Die Schalter dafür erscheinen auf beiden nicht |
| Screenshot-Schutz | ab macOS 27.3 | nein | auf 27.3.1 gemessen: Das Fenster bleibt in Bild- und Videoaufnahmen anderer Programme leer. Die Aufnahme des ganzen Schirms ist nicht geprüft. Darunter verspricht BitDM nichts, das steht dann in den Einstellungen. iOS hat keinen; dort verdeckt BitDM sich in der App-Übersicht |
| Touch ID, Face ID | ja | ja | siehe „Touch ID und Face ID“ |
| Sicherheitsschlüssel | nein | nein | NFC bräuchte das Bezahlkonto |
| Sprachnachrichten | ja | ja | `apple/SprachKanal.swift`, für beide dieselbe Datei |
| QR-Code scannen | ja, mit der Kamera, dazu „QR-Bild öffnen“ | ja | am Mac `macos/Runner/QrKamera.swift`, weil das Kamera-Paket den Mac nicht kennt |
| Foto aufnehmen | nein | ja | wie eben |
| Tor | wie unter Linux | ungeprüft | braucht einen SOCKS-Proxy auf dem Gerät. Antwortet keiner, verbindet sich BitDM nicht |

Alles davon steht in der App, wo man es sucht (`lib/texte/n_apple.dart`), statt
als Schalter, der nichts tut.

---

## Bauen

```bash
cd secure-messenger/app
flutter pub get --enforce-lockfile
tools/apple_lauf.sh mac        # bauen und zwei Instanzen schreiben lassen
tools/apple_lauf.sh iphone
BITDM_ART=release tools/apple_lauf.sh mac
BITDM_PHASEN=hand tools/apple_lauf.sh mac     # echte Tasten, Dialoge, Menüleiste
BITDM_PHASEN=hand tools/apple_lauf.sh iphone  # Fotos, Datei, Sprachnachricht
tools/apple_paket.sh mac       # DMG und ZIP
tools/apple_paket.sh iphone    # unsignierte IPA
```

Nötig: Xcode mit iOS-Simulator (`xcodebuild -downloadPlatform iOS`), Flutter in
der Fassung aus `.github/workflows/ci.yml`, CocoaPods, für die Läufe Python 3.12
mit `server/requirements.txt` (`BITDM_PYTHON`). Rust nicht: libsignal kommt wie
unter Windows und Linux fertig, gegen SHA-256 geprüft.

### Fallen

* **`xcode-select` zeigt auf die CommandLineTools:** `DEVELOPER_DIR` setzen
  reicht für Xcode und Flutter, aber die Bau-Hooks von Dart reichen die Variable
  nicht weiter. Dann fehlt beim iPhone-Bau „SDK iphonesimulator“. Abhilfe:
  `sudo xcode-select -s /Applications/Xcode.app`, oder ein eigenes `xcrun` vorn im
  `PATH`, das `DEVELOPER_DIR` setzt.
* **Mindestsystem:** Xcode 27 baut nur noch ab macOS 12 und iOS 15. Beide
  Podfiles heben die Platzhalter von Flutter darauf an.
* **`flutter create` hebt `pubspec.lock` an.** Danach die alte Datei zurücklegen,
  sonst baut jede Plattform mit anderen Paketen.
* **path_provider nennt am Mac einen Ordner, den es nicht gibt**
  (`Library/Caches/com.bitdm.bitdm`). Kurzlebige Dateien nur über
  `zwischenordner()`. Vorher gingen Fotos nicht ohne Ort und Kamera hinaus.
* **`initialize()` der Meldungen antwortet am Mac mit false**, solange man nicht
  nach der Erlaubnis fragt. Das heißt nicht „geht nicht“.
* **Echte Tasten** schickt `tools/apple_tasten.swift` an genau einen Prozess. Der
  Mac muss dafür entsperrt sein, sonst bekommen Dialoge und Menüs nichts. Apples
  Datei-Dialog ist ein eigener Prozess.
* **Zwei Test-Relays gleichzeitig:** ein übrig gebliebener bremst mit seinen
  vollen Zählern den nächsten Lauf aus. `apple_lauf.sh` prüft die Ports vorher.
* **`enterText` tut in Release-Bauten nichts**, der Text muss über
  `userUpdateTextEditingValue` hinein. Und beides geht an der Tastatur vorbei:
  dass echte Tasten ankommen, zeigt es nicht.

## Das Zertifikat

Ein selbst erzeugtes, Name „BitDM“, bei jeder Fassung dasselbe. Daran erkennt macOS
BitDM nach einem Update wieder, bei Kamera und Mikrofon; beim Schlüsselbund reicht es
nicht („Benutzen am Mac“). Es kostet nichts und braucht kein Apple-Konto; die
Warnung beim allerersten Öffnen („Dennoch öffnen“) nimmt es nicht weg.

* **Wo es liegt:** auf Henriks Mac, in einem eigenen Schlüsselbund
  (`~/Library/Keychains/bitdm-signatur.keychain-db`), das Kennwort dazu in
  `~/BitDM-Zertifikat`. Diesen Ordner verwahrt Henrik wie den Schlüssel von Android.
  Nie ins Repo, nie auf einen Server.
* **Benutzt wird es nur über `tools/apple_signieren.sh`.** Pakete verlangen es
  (`tools/apple_paket.sh mac` bricht sonst mit 7 ab), Proben gehen auch ohne.
* **Geht es verloren**, geht nichts kaputt: mit einem neuen fragt jeder Mac wieder
  einmal nach Kamera und Mikrofon.
* **Kommt es in fremde Hände**, könnte jemand ein Programm bauen, das der Mac für
  BitDM hält. An den Schlüsselbund-Eintrag kommt es nur, wenn jemand die Nachfrage
  bestätigt. Wer ein App-Passwort gesetzt hat, ist auch dann geschützt.

## Neue Fassungen am Mac

BitDM lädt das Paket auf Tipp, prüft es und öffnet es (`macos/Runner/UpdateKanal.swift`).
In „Programme“ ziehen muss es der Mensch. **Ohne Entwicklerkonto von Apple bleibt es dabei:**

* Im Sandkasten darf sich BitDM nicht selbst ersetzen. Sparkle 2 löst das mit einem Helfer
  außerhalb davon, und der nimmt ohne Team-Kennung jede Verbindung an
  (`SUCodeSigningVerifier.m`, `validateConnection`). Eine Team-Kennung vergibt nur Apple.
* Von selbst wäre es auch damit nicht: nach jeder Fassung fragt der Mac nach dem
  Schlüsselbund („Das Zertifikat“).

**Ungeprüft** (der Mac war beim Bauen aus): ob macOS ein DMG aus dem Ordner des Sandkastens
öffnet, und ob „Dennoch öffnen“ bei jeder Fassung wiederkommt. Geht es nicht auf, fragt BitDM,
wohin es das Paket legen soll.

## Entscheidungen

* **Pakete:** alle außer `webcrypto` kommen über den Swift Package Manager.
  `webcrypto` (BoringSSL) hängt nur an UnifiedPush für Linux und wird auf Apple
  nie gerufen; ein leerer Platzhalter ersetzt es (`apple/webcrypto_leer`).
* **`flutter_secure_storage_darwin` 0.4.3** statt 0.3.2, per
  `dependency_overrides`. Mit der alten brach „Alles löschen“ am Mac mittendrin
  ab (-34018). Andere Plattformen benutzen das Paket nicht.
* **Anmelde-Schlüsselbund am Mac.** Der neuere („Data Protection“) verlangt ein
  Recht, das Apple nur mit Entwicklerkonto vergibt.
* **Löschen im Schlüsselbund am Mac macht BitDM notfalls selbst**
  (`macos/Runner/Schluesselbund.swift`, gerufen aus `loescheEintrag` in
  `core/geraetespeicher.dart`). Der Weg des Pakets (`SecItemDelete`) nimmt einen Eintrag nur
  dem Programm ab, das ihn angelegt hat. Nach jedem Update ist BitDM dafür ein anderes, auch
  mit demselben Zertifikat: -25244, ohne Rückfrage, der Eintrag bleibt. Lesen und
  Überschreiben gehen weiter. Über den Eintrag selbst (`SecKeychainItemDelete`) klappt es,
  auch bei gesperrtem Schlüsselbund und ohne Fenster (gemessen am 25.12.2026, macOS 27.3.1).
* **Mit eigenem Zertifikat signiert und mit gehärteter Laufzeit**
  (`tools/apple_signieren.sh`). Gemessen am 24.12.2026: in Xcodes gewöhnlichen
  Release-Bau ließ sich mit `DYLD_INSERT_LIBRARIES` fremder Code laden, in das
  fertige Paket nicht mehr.
* **Geöffnete Dateien:** HTML, SVG und Skripte gehen unter einem zweiten Namen als Text auf
  (`Oeffnungskopie.swift`). Der geht beim Sperren und Löschen weg, wie die Kopie selbst.
* **Sandkasten:** hinaus ins Netz, ausgewählte Dateien, Kamera und Mikrofon,
  sonst nichts (`macos/Runner/Release.entitlements`). Nach Kamera und Mikrofon
  fragt macOS beim ersten Mal.
* **iPhone, Neuinstallation:** iOS löscht den Schlüsselbund nicht mit der App.
  BitDM leert ihn beim ersten Start in einem leeren Ordner, damit das Löschen der
  App dasselbe bedeutet wie unter Android.
* **`bitdm://`** ist auf beiden angemeldet; macOS und iOS reichen den Link immer
  an das laufende BitDM.

## xtool

Geprüft an der Doku vom 23.12.2026 ([README](https://github.com/xtool-org/xtool),
[Installation](https://github.com/xtool-org/xtool/blob/main/Documentation/xtool.docc/Installation-Linux.md)):

* 1.26 baut SwiftPM-Pakete, keine Flutter-Projekte
  ([Issue 28](https://github.com/xtool-org/xtool/issues/28)). 2.0 ist Beta und
  baut Xcode-Projekte, unter Linux aber noch ohne Asset-Kataloge und Storyboards
  ([PR 449](https://github.com/xtool-org/xtool/pull/449)); BitDM hat beides.
* Es braucht Apples `Xcode.xip`, also ein Apple-Konto, und unter Linux gibt es
  keinen Simulator ([Issue 311](https://github.com/xtool-org/xtool/issues/311)).
* **Nützlich bleibt `xtool install`:** es signiert eine fertige IPA mit einem
  kostenlosen Apple-Konto und spielt sie per Kabel auf, auch von Linux aus. Nach
  sieben Tagen läuft sie ab. Die Anmeldung geht über eine private Schnittstelle
  von Apple; das Projekt rät selbst zu einem Zweitkonto.

Den Mac ersetzt es für BitDM heute nicht.
