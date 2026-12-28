# Das Thema „Glas“ auf Android, Windows, Linux und im Browser

Stand: 25.12.2026, Flutter 3.44.8. Auf Mac und iPhone heißt dasselbe Thema „Liquid Glass“ und
benutzt Apples eigenes Material ([APPLE.md](APPLE.md)). Hier zeichnet BitDM das Glas selbst.

Einstellungen → Aussehen & Sprache, die breite Kachel oben. Ab Werk nicht gewählt. Handys (Android,
Browser am Handy) sehen aus wie die iPhone-Fassung, Fenster (Windows, Linux, Browser am Rechner)
wie die Mac-Fassung.

## Was von Apple ist und was nicht

| | Mac und iPhone | sonst |
|---|---|---|
| Name | Liquid Glass | Glas |
| Glas | `NSGlassEffectView`, `UIGlassEffect` | `glas_eigen.dart`, `shaders/glas.frag` |
| Schrift | SF Pro, SF Mono, vom System | Inter und Geist Mono (OFL 1.1), `glas_schrift.dart` |
| Zeichen | SF Symbols, vom System gemalt | Phosphor Icons (MIT), `glas_zeichen.dart` |
| Farben | vom System | dieselben Werte, fest in `apple_stil.dart` |
| Stand (hell, Kontrast) | `GlasKanal.swift` | `core/glas_stand_eigen.dart` |

**SF Pro, SF Mono und SF Symbols dürfen nicht auf andere Geräte**, auch nicht nachgezeichnet. Die
Anordnung in `home/apple_*.dart` gehört niemandem und gilt für alle. Die Weiche heißt
`eigenesGlas` (`core/glas.dart`): auf Mac und iPhone immer falsch, und dann läuft von allem hier
nichts. `appleHand` heißt „unter dem Finger“, gleich, von wem das Glas ist.

Schrift, Zeichen und Shader stecken nicht in den Paketen für Mac und iPhone (`platforms:` in der
`pubspec.yaml`). Der Browser holt die Schriften erst mit den Einstellungen, wo die Themenauswahl
steht; nur die Zeichen (72 KB) kommen gleich, sie stehen in jedem Thema vor den Menüpunkten. Weckt Android BitDM ohne Bildschirm, kommen sie mit dem Fenster (`glas_start.dart`).

## Das Glas

Von unten nach oben: der Inhalt, die Glasebene, der weiche Rand, Schrift und Zeichen.

1. **Nebel:** ein Hintergrundfilter, weich und in Helligkeit und Farbe gedämpft.
2. **Brechung:** am Rand sieht man, was bis zu 17,6 Punkt weiter innen liegt, gespiegelt und mit
   Farbsaum. Tiefe, Breite und Farben sind an Apples Glas abgelesen.
3. **Schatten, Ton, Glanzkante** und das Zeichen im Knopf malt `GlasForm`.

**Anders als bei Apple liegt der weiche Rand über dem Glas** und spart es aus. Darunter nähme er
ihm, was es brechen soll.

| System | Womit gebrochen wird |
|---|---|
| Android ab 10 | Hintergrundfilter mit eigenem Shader (nur Impeller kann das) |
| Windows, Linux, Android 9 | derselbe Shader liest ein kleines Bild vom Inhalt (Skia) |
| Browser | der Inhalt in sechs gestreckten Lagen, ohne Shader und ohne Farbsaum |

Unter Menüs, Dialogen und Blättern wird nicht gebrochen: ihr Schleier ist so dicht, dass man es
nicht sähe. Die Seitenleiste reicht bis an den Rand des Fensters, auch sie hat keine Linse.

## Schwächere Geräte

Drei Stufen (`GlasStufe`): `brechend`, `einfach` (ohne Brechung), `flach` (fast deckend, kein
Filter). Beim Rollen sieht `GlasWache` auf den Takt. Stockt es zweimal nacheinander, probiert
`GlasUrteil` die nächste Stufe und misst noch einmal. **Hilft es, bleibt sie und wird gemerkt. Hilft
es nicht, war es nicht das Glas:** dann kommt die schöne Fassung zurück, und bis zum nächsten Start
ist Ruhe. Tippt man die Kachel noch einmal an, beginnt es von vorn. Bei weniger als sechs Bildern
in der Sekunde wird `einfach` übersprungen: das Weichzeichnen ist das Teure, und das hat sie auch.

**Im Browser** zeichnet ein anderer Prozess, und Flutter erfährt nicht, wie lange
(`core/browser/glas_takt_web.dart`). Darum zweierlei:

* Nennt der Browser eine Grafik, die der Prozessor rechnet (SwiftShader, llvmpipe), oder bekommt
  BitDM gar keine, ist das Glas von Anfang an `flach`.
* Sonst wird der Browser nach jedem Bild gefragt, wann er wieder frei ist. Mit Grafikkarte dauert das
  einige Millisekunden, ohne fast eine Sekunde. Dann steht nach wenigen Sekunden `flach` da.

| Tippen im Chat, Chromium, 1200x800, Zeit je Bild | brechend | einfach | flach |
|---|---|---|---|
| ohne Grafikkarte (SwiftShader, drei Kerne) | 0,79 s | 0,73 s | 0,15 s |

Dort ist auch `flach` langsamer als die anderen Themen. Mit Grafikkarte (Mac) bleibt es `brechend`.

**Fährt eine Seite herein, ist sie ein Bild** (`GlasAbbild`). Sonst rechnete jedes Glas darauf bei
jedem Bild neu, jedes Mal mit einer anders großen Zwischenebene.

**Menüs und Blätter bekommen ihren Nebel erst, wenn sie stehen**, und ihr Inhalt blendet als Bild
ein. Aus demselben Grund: was wächst, braucht sonst bei jedem Bild eine neue Zwischenebene.

**Im Leerlauf** entsteht kein Bild, und niemand misst. Mit der Schreibmarke im Feld sind es zwei in
der Sekunde, wie in jedem Thema.

**Gemessen** am 25.12.2026 beim Rollen durch einen Verlauf mit Fotos. Android 14 in einem Container
mit Intel-Grafik (OpenGL ES, 60 Hz), der Browser ist Chrome 157 auf demselben Rechner. Andere
Programme liefen dort gleichzeitig.

| Bilder in 4,2 Sekunden Rollen | anderes Thema | flach | einfach | brechend |
|---|---|---|---|---|
| Android, 1080x2340 | 259 | 263 | 258 bis 262 | 235 bis 263 |
| Browser, Handymaß | 266 | 271 | 256 | 251 |
| Browser, Fenster | 279 | 268 | 264 | 255 |

**Ein echtes Handy war nicht dabei.** Über Adreno und Mali, 120 Hz, Wärme und Akku sagt das nichts.
Unter Linux lief es nur mit Grafik in Software; dort geht BitDM beim Rollen von selbst auf `flach`.

## Greifen und ziehen

Gilt auch für Mac und iPhone (`apple_gleiten.dart`): die Reiter, Felder nebeneinander und Schalter.

* **Unter dem Finger wird die Wahl zur Linse:** etwas größer, durchsichtig, in Fahrtrichtung
  gedehnt. Was darunter steht, ist in der Mitte ein Zehntel größer und am Rand gestaucht.
* **Sie folgt ohne Verzug** und bleibt dort, wo man sie angefasst hat. Wer daneben beginnt, zu dem
  kommt sie. Über jedem Feld ein Tick, gewählt wird beim Loslassen.
* **Eine Feder statt einer Kurve** (`GleitLauf`): man kann jederzeit dazwischengreifen. Übernimmt
  der Aufrufer die Wahl nicht in 0,6 Sekunden, federt sie zurück.
* **Kein Filter, kein Shader:** das Kind wird je Bild bis zu neunmal gezeichnet, in Ringen
  beschnitten. Auf der Stufe `einfach` zweimal, auf `flach` und bei hohem Kontrast einmal; dann
  bleibt die Wahl eine Fläche. Was darin eine eigene Ebene hat, wird nicht gebrochen.
* **„Weniger Bewegung“:** sie springt. Ziehen und Ticken bleiben. Tastatur und Vorlesehilfe wählen
  wie bisher die Felder selbst.

## Was man fühlt

Alles in `apple_haptik.dart`, nur in diesem Thema. Grundlage sind Apples Richtlinien
([Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics));
welche Stelle zu welcher Art gehört, ist unsere Wahl.

| Art | Wo | iPhone | Android |
|---|---|---|---|
| Auswahl | Reiter, Felder, Schalter, Zeitrad | `selectionChanged` | `CLOCK_TICK` |
| Stoß | weit genug zum Antworten gewischt, Senden, Aufnahme beginnt und ist abgeschickt | `light` | `VIRTUAL_KEY` |
| Gehalten | Nachricht, Zeile der Chatliste, Senden | `medium` | `LONG_PRESS` |
| Erfolg, Fehler | Entsperren mit Passwort, Stick oder den zwölf Wörtern; falsches Passwort | `success`, `error` | `CONFIRM`, `REJECT` (ab 11) |
| Warnung | der rote Knopf, der ein Löschen bestätigt | `warning` | `KEYBOARD_TAP` (ab 11) |

* **Ein Ereignis, ein Tick**, und nur, was man selbst getan hat.
* **Am Mac** tickt nur das Ziehen, über das Trackpad. Browser, Windows und Linux: nichts.
* **Finger, Gesicht und Geräte-PIN** ohne eigenen Tick: dort antwortet das System.
* **Das Panik-Wort fühlt sich an wie das richtige Passwort.** Mit ihm ist auch das gewählte Thema
  gelöscht. Ob es gilt, wird deshalb vor dem Versuch gefragt; danach bliebe das Gerät stumm, und
  das verriete es (`apple_haptik_test.dart`).

## Bedienungshilfen

| | Android | Windows | Linux | Browser |
|---|---|---|---|---|
| Hell und dunkel, auch im Lauf | ja | ja | ja, über das XDG-Portal | ja |
| Hoher Kontrast: alles deckend | `Kontrast.kt` | ja | ja | `prefers-contrast` |
| Transparenz reduzieren | gibt es nicht | fragt BitDM nicht ab | gibt es nicht | `prefers-reduced-transparency` |
| Weniger Bewegung | ja | ja | ja | ja |
| Schriftgröße des Systems | ja, wie auf dem iPhone bis 40 Punkt | ja | ja | wie bisher |

**Lesbarkeit, gemessen** an Bildern mit einem weißen, einem schwarzen und einem bunten Foto genau
unter dem Glas, jeweils der schlechteste Fall:

| Auf dem Glas | Handy dunkel | Handy hell | Fenster dunkel | Fenster hell |
|---|---|---|---|---|
| Name im Kopf | 7,1 : 1 | 7,6 : 1 | 7,3 : 1 | 12,6 : 1 |
| Unterzeile im Kopf | 6,0 : 1 | 4,9 : 1 | 5,4 : 1 | 6,6 : 1 |
| „Nachricht“ im leeren Feld | 5,7 : 1 | 4,9 : 1 | 5,4 : 1 | 6,6 : 1 |
| Zeichen im Glas, verlangt sind 3 : 1 | 7,0 : 1 | 7,8 : 1 | 7,3 : 1 | 12,6 : 1 |
| Vorschau in der Seitenleiste | – | – | 4,6 : 1 | 4,7 : 1 |
| „1 geplante Nachricht“ über dem Feld | 7,8 : 1 | 8,0 : 1 | – | – |
| „Keine Verbindung …“ über dem Feld | 6,5 : 1 | 5,1 : 1 | – | – |

Gerechnet über 27 Farben prüft das `test/oberflaeche/glas_eigen_test.dart`, auch für das farbige
Wort in den Reitern, und `glas_systeme_test.dart` für die Leisten über dem Feld, im Fenster wie am
Handy. **In diesen Leisten steht nichts in Blau** (`palInLeisten`): über einem schwarzen Foto waren
das 2,1 : 1. Farbigkeit in der Namenskapsel vor dem bunten Foto (Abstand zwischen größtem
und kleinstem Farbkanal, Mitte): 42 bis 54, bei Apples Glas am Mac 43 bis 50.

## Der Rand des Schirms

* **Android:** Der Inhalt reicht unter Uhr und Knopfleiste durch. Über drei Knöpfen stehen Leiste
  und Schreibzeile darüber, und der Inhalt läuft dort zum Grund aus.
* **Windows und Linux behalten ihre Titelleiste** mit den Knöpfen des Systems. Sie nimmt die Farbe
  des Inhalts an (`Fenster.titelfarbe`): unter Windows ab 11, unter Linux dort, wo BitDM die
  Kopfleiste selbst zeichnet (GNOME, Wayland). Sonst bleibt sie, wie sie ist.
* **Die Überschrift „Chats“** steht im Fenster da, wo am Mac die drei Knöpfe liegen.

## Wenn es eng wird

Quer mit offener Tastatur sind zwischen Kopf und Tasten keine hundert Punkt. Was über der
Schreibzeile steht, stapelt `LeistenSaeule` und wächst nie in den Kopf:

1. Zuerst weichen „… geplante Nachrichten“ und „Keine Verbindung“. Beides steht auch im Verlauf und
   in der Liste.
2. Dann wird das Feld kürzer. Alles andere rollt, wenn es nicht ganz passt.
3. Reicht das nicht und steht eine Antwort, ein Befehl oder eine Fehlermeldung da, weicht der Kopf,
   bis die Tastatur wieder zu ist.

Kurze Meldungen stehen am Handy über der Tastatur. Das `Scaffold` weicht ihr dort nicht selbst aus,
der Inhalt läuft darunter durch (`_meldungsRand`).

## Stand je System

| | gebaut | angesehen | bedient |
|---|---|---|---|
| Android | ja | Android 14 im Container, hell und dunkel, quer, sehr große Schrift, kleiner Schirm, Tablet-Maß, hoher Kontrast, ohne Bewegung, Wischgesten und drei Knöpfe | einrichten, Thema wählen, Neustart, Gerätesperre, später senden, Fotos wählen, Verschlüsselung erneuern |
| Browser | ja | Chrome 157, Handymaß und Fenster, hell und dunkel | einrichten, Chat zwischen zwei Browsern, Thema wählen, neu laden, entsperren, Verschlüsselung erneuern |
| Linux | ja | Xvfb mit und ohne eigene Kopfleiste, hell und dunkel | über eine Probe mit erfundenen Chats |
| Windows | **nein** | **nein** | **nein**, nur `test/oberflaeche/glas_systeme_test.dart` |

Auf Tablets bleibt es bei einer Spalte, wie dort in jedem Thema.

Nicht geprüft: echte Handys und Tablets, Android 9 bis 13, ein echter Sicherheitsschlüssel, Firefox,
Safari, ein echter Linux-Desktop (Wayland, KDE), TalkBack mit Ton.

**Offen (25.12.2026):** Im Browser mit Vorlesehilfe nimmt das Schreibfeld nichts an, wenn man „Glas“
in derselben Sitzung wählt, in der man BitDM eingerichtet hat. Neu laden behebt es. Ohne
Vorlesehilfe und nach dem ersten Neuladen tritt es nicht auf.

## Fallen

* **`backdropId`:** Nebel und Brechung einer Ebene teilen sich eine Nummer, dann holt Impeller den
  Hintergrund einmal. Zwei Filter mit einer Nummer dürfen aber nie gleich sein, sonst schneidet eine
  Maske darin ein Loch bis ins Schwarze (`ungleich`).
* **Keine `Opacity` um eine Glasebene:** ihre Zwischenebene ist für das Glas ein leerer Hintergrund.
  Dialoge gehen deshalb ohne Flutters Überblenden auf (`showDialog` in `apple_teile.dart`).
* **Impeller rechnet eine Farbmatrix nach dem Weichzeichner in Kästchen.** Dort erst die Farbe.
* **`drawRSuperellipse` mit Verlauf ist in CanvasKit verschoben.** Als Pfad zeichnen (`glasPfad`).
* **CanvasKit liest jedes `toImageSync` von der Grafikkarte zurück.** Im Browser also kein Bild als
  Umweg, weder für die Brechung noch für eine fahrende Seite.
* **Wechselnde Größen kosten Speicher:** Impeller hebt Zwischenebenen nur für dieselbe Größe auf.
  Was sich bewegt oder wächst, darf keine mit sich führen.
* **Flutter kennt den hohen Kontrast unter Android nicht** (`AccessibilityBridge.java`,
  „NOT SUPPORTED“). BitDM fragt selbst, beim Start und bei jedem Zurückkommen.
* **`_mitPalette` gilt nur, solange gebaut wird.** Was erst später baut (`Builder`, `bau:`), muss
  seine Farbe vorher lesen, sonst bekommt es die für festen Grund. So stand „Keine Verbindung“ grau
  auf Grau.
* **Menüs unter dem Finger wachsen aus ihrem Knopf** (`WaechstAus`). `ScaleTransition` kann das
  nicht: wo das Menü liegt, steht erst fest, wenn seine Größe bekannt ist.
* **Neue Zeichen im Thema** brauchen ein Gegenstück in `tool/schrift/glas_zeichen.py`. Fehlt eins,
  wird `glas_schrift_test.dart` rot.
