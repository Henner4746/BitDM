# Weiterreichen: Nachrichten über fremde Handys

Stand 25.12.2026. **Angeschlossen und ab Werk aus; BitDM fragt einmal.** Unter
Einstellungen › Verbindung, „In der Nähe“ gibt es den Schalter „Für andere weiterreichen“.
Geprüft ist alles mit gespielten Handys und im Emulator. **Mit echten Handys ist es noch
nie gelaufen.**

Die Idee (Henrik, 24.12.2026): Du → Fremder → Freund. Ohne Netz und ohne
Server nimmt ein fremdes BitDM-Handy das Paket mit und gibt es weiter, wenn es
dem Freund begegnet.

| Datei | Aufgabe |
|---|---|
| `lib/core/nah/reisepaket.dart` | wie ein Paket aussieht |
| `lib/core/nah/rucksack.dart` | was ein Handy trägt, wie viel und wie lange |
| `lib/core/nah/weiterreichen.dart` | wer wem was gibt, Bestätigung |
| `lib/core/nah/reisefunk.dart` | wen man wann über Bluetooth anruft und wann alles gesagt ist |
| `lib/core/nah/funk.dart`, `NahfunkKanal.kt` | „Begegnung“: eine Verbindung, die offen bleibt und in beide Richtungen trägt |
| `lib/core/real_messenger_core.dart` | was auf Reisen geht, was hereinkommt, wann der Haken entsteht |
| `lib/oberflaeche/home/nahbereich.dart`, `lib/texte/n_weiter.dart` | der Schalter und die Frage dazu |
| `lib/core/store/rucksack_ablage.dart` | der Rucksack in der verschlüsselten Datenbank |
| `test/support/funk_netz.dart` | mehrere echte Nahbereiche an einem gespielten Funk |
| `test/support/handyfeld.dart` | viele gespielte Handys, Übergabe gelingt immer |
| `test/support/funkwelt.dart`, `funkszenarien.dart` | dieselben über einen Funk, der verliert, Zeit braucht und abreißt |
| `tool/weiterreichen_simulation.dart` | rechnet die Tabellen weiter unten |

---

## Was Fremde sehen und was nicht

**Nicht:**

- den Inhalt. Er bleibt die gewohnte Signal-Nachricht.
- von wem und für wen. Auf dem Paket steht statt einer Adresse eine Zufallszahl
  und ein kurzer Prüfwert, den nur Absender und Empfänger nachrechnen können.
  Auch wer mit beiden befreundet ist, erkennt sie nicht.
- ob es eine lange oder kurze, eine erste oder zehnte Nachricht ist. Jedes Paket
  ist 4096 Byte groß.
- ob zwei Pakete zusammengehören.

**Schon:**

- dass hier ein BitDM-Paket durchkam, wann, und von welchem Gerät im Funk.
- wie viele Übergaben es noch vor sich hat.
- ob es inzwischen angekommen ist (sonst könnten sie ihre Kopie nicht löschen).
- ob ein Handy überhaupt weiterreicht. Ist der Schalter aus, zeigt es das beim
  ersten Anruf, und die anderen lassen es dann 15 Minuten in Ruhe.

### Was sich nicht verstecken lässt

- **Wer neben dem Empfänger stehen bleibt**, sieht dessen Bestätigung. Sie kommt
  erst nach 10 bis 60 Sekunden, und bis dahin benimmt sich das Handy wie jeder
  Träger. Ist aber sonst niemand in der Nähe, liegt der Schluss nahe: Es war für
  dieses Handy. Einen Namen oder eine Adresse erfährt man dadurch nicht.
- **Ein neues Paket fällt auf.** Wer ein Handy dauernd beobachtet, merkt, wenn es
  plötzlich ein Paket anbietet, das vorher niemand hatte. Hat es nur dieses
  eine, ist es wahrscheinlich ein eigenes.
- **Der Zähler ist ein Hinweis, kein Beweis.** Absender starten mit 18, 19 oder 20,
  und auch Träger geben Pakete mit vollem Zähler weiter. Ein voller Zähler macht
  den Absender aber wahrscheinlicher.
- **Viele Lauscher** entlang eines Weges können nachzeichnen, wo ein Paket
  entlanglief.
- **Wiedererkennen über ein Paket.** Wer dir ein Paket gegeben hat, kann später
  prüfen, ob ein Handy dieses Paket kennt, bis zu 14 Tage lang. So lässt sich ein
  Handy wiedererkennen, auch mit neuer Bluetooth-Adresse. Wer das Paket nie
  hatte, kann es nicht: Die Angebote sehen jedes Mal anders aus.
- **Dass zwei Funkadressen dasselbe Handy sind.** Der Gruß am Anfang einer
  Begegnung sagt dem Angerufenen, wessen Werbung er da gerade hört. Das gilt nur für
  diesen Augenblick und nur für ihn.

---

## Wie eine Begegnung abläuft

Ein Handy sieht ein anderes mindestens zweimal in zehn Sekunden mit brauchbarem
Empfang (ab −88 dBm) und hat etwas für es. Dann ruft es an. **Die Verbindung bleibt
offen, und beide reden darüber.** Anders geht es nicht: Android wirbt unter einer
anderen Zufallsadresse, als es anruft, der Angerufene könnte also nicht
zurückrufen. Er antwortet über Indications auf derselben Leitung, und jede davon
wird bestätigt.

0. **Gruß** (nur der Anrufer): ein Leuchtfeuer, das er gerade aussendet. Daran
   erkennt der Angerufene, wessen Werbung das ist, und bietet demselben Handy
   nicht alles ein zweites Mal an.
1. **Angebot:** „Das hätte ich dabei.“ Nur gesalzene Kurzkennungen, keine Pakete.
2. **Wunsch:** „Davon kenne ich diese noch nicht.“
3. **Paket:** nur auf Wunsch. Ungebetenes fällt weg.
4. **Quittung:** „Das ist längst angekommen.“

Sagt 1,5 Sekunden lang niemand etwas, legt der Anrufer auf, spätestens nach einer
Minute. Als geführt gilt ein Gespräch nur, wenn alles drüben ankam; nach einem
Abriss kommt das Paket beim nächsten Mal wieder.

**Höchstens eine Verbindung je Seite zum selben Handy.** Es gibt immer nur einen
eigenen Anruf zur gleichen Zeit, und eine Nachricht an einen Kontakt geht über eine
schon offene Begegnung statt über eine zweite Leitung. Der Grund: Zwischen zwei
Emulatoren mit Android 16 verstummte sonst die zweite, sobald die erste endete
(Weitentest, 24.12.2026). Rufen sich beide im selben Augenblick an, stehen zwei
Leitungen, eine je Seite; das stört nicht, und jeder bietet trotzdem nur einmal an.

Die Bestätigung läuft auf demselben Weg zurück. Wer sie hat, gibt sie jedem
Nachbarn, der das Paket auch hatte: von selbst, solange er da ist, sonst als
Antwort, wenn er es später noch einmal anbietet. Jeder löscht dann seine Kopie.
Wer das Paket nie hatte, sieht auch die Quittung nicht.

Ob sich eine Verbindung überhaupt lohnt, sagt der Kern (`lohnt`): nur, wenn es
für diesen Nachbarn ein neues Paket oder eine neue Quittung gibt. Zwei Handys,
die nebeneinander liegen und sich nichts zu sagen haben, verbinden sich nicht.

Fälschen lässt sie sich nicht. Auf dem Paket steht ein Schloss (ein Hashwert),
die Quittung ist das passende Gegenstück. Nachprüfen kann das jeder, ausrechnen
können sie nur Absender und Empfänger.

## Warum eine Hülle um den Signal-Umschlag

Signal schützt den Text. Der Umschlag darum hat aber einen Kopf und eine Länge
(gemessen 364 bis über 2000 Byte bei gleichem Text), und ein Fremder soll nicht
einmal sehen, welche Pakete zusammengehören. In der Hülle sieht jedes Paket
anders aus und ist gleich groß.

Neu erfunden ist sie nicht: das vorhandene X25519-Geheimnis aus
`leuchtfeuer.dart`, HKDF-SHA256 und ChaCha20-Poly1305 aus demselben Paket,
dieselbe Bauart wie der Funkrahmen (`rahmen.dart`). Feste Testwerte stammen aus
einer unabhängigen Python-Rechnung.

Ihre Grenze: Der Schlüssel der Hülle hängt am dauerhaften Geheimnis zweier
Kontakte. Wer später an den privaten Schlüssel eines der beiden kommt und
Pakete aufgehoben hat, sieht, dass die beiden einander geschrieben haben. Den Text
sieht er nicht, der hängt weiter allein an Signal.

## Obergrenzen

Alle Zahlen stehen in `Reisegrenzen` (`rucksack.dart`). Es sind Vorschläge,
keine Messwerte.

| | |
|---|---|
| fremde Pakete | höchstens 5 MB, das sind 1280 Stück |
| Alter | höchstens 48 Stunden je Handy |
| jedes Paket | nur einmal, gemerkt für 14 Tage (höchstens 4096 Stück) |
| Übergaben | 18 bis 20; selten eine oder zwei mehr, siehe `_naechsterStand` |
| je Begegnung | 30 Pakete geholt, der Rest beim nächsten Mal, frühestens nach 7 s |
| fremde Anrufer zugleich | 2; die übrigen 2 der 4 Plätze bleiben für Kontakte |
| je Nachbar | 60 Pakete in der Stunde |
| alle Nachbarn zusammen | 240 Pakete in der Stunde |
| größte Nachricht | 4036 Byte Umschlag; was größer ist, geht nicht über Fremde |

Ist der Rucksack voll, weicht das älteste Paket des Nachbarn, der am meisten
beigetragen hat. Wer ihn vollschüttet, verdrängt also zuerst sich selbst. Eigene
Nachrichten weichen nie.

**Was das nicht aufhält:** Wer seine Bluetooth-Adresse ständig wechselt, zählt
jedes Mal als neuer Nachbar. Er kann die 240 je Stunde aufbrauchen; dann kommt in
dieser Stunde nichts anderes mehr herein, und nach gut fünf Stunden hat er einen
Rucksack einmal durchgespült. Dagegen hülfe eine kleine Rechenaufgabe je Paket.
Sie steht im Entwurf und ist nicht gebaut.

## Der Schalter „Für andere weiterreichen“

Unter „In der Nähe“, sichtbar, sobald „Bluetooth benutzen“ an ist. **Ab Werk aus**, und
BitDM fragt einmal, ob er an sein soll (Henrik, 25.12.2026).

- **Aus** heißt ganz aus: nichts tragen, nichts anbieten, nichts über Fremde senden
  und nichts über Fremde empfangen. Beim Ausschalten wird der Rucksack gelöscht.
  Wer dir über Fremde schreiben soll, braucht also auch dich mit Schalter an; das
  steht im Text darunter.
- **An** heißt: tragen und selbst senden. Nur das eine gibt es nicht. Ein Handy, das
  nur eigene Pakete hergibt und nie fremde, sagte mit jedem Paket „das ist von mir“.

**Die Frage „Auch für andere weiterreichen?“**

- Sie kommt **genau einmal**, gleich nach dem ersten Einschalten von „Bluetooth
  benutzen“. Wer es schon vorher an hatte, wird gefragt, wenn dieser Schalter in den
  Einstellungen das nächste Mal zu sehen ist und nichts mehr rollt, nie in einem Chat.
- **Ja und Nein sind gleich groß und gleich gefärbt**, keins ist vorausgewählt. Daneben
  tippen, wegwischen und Zurück heißen Nein. Der Schalter lässt sich danach jederzeit
  umlegen; wer ihn vorher selbst umlegt, wird nicht mehr gefragt.
- **Sie wartet, solange der Funk nicht geht** (Bluetooth aus, Erlaubnis fehlt), denn dann
  steht auch der Schalter nicht da. Sperrt sich BitDM oder wird es beendet, während sie
  offen ist, hat niemand geantwortet, und sie kommt später noch einmal.
- Gemerkt wird die Antwort in den Einstellungen (`weiterGefragt`), nicht in der Sicherung:
  Bluetooth und Weiterreichen sind auf einem neuen Handy ohnehin wieder aus.

## Was die App damit macht

- **Auf Reisen geht eine Nachricht nur, wenn es keinen anderen Weg gibt**: Text und
  Umfragen in Einzelchats, wenn weder der Server noch der Freund selbst erreichbar
  ist. Geheime Nachrichten, Gruppen, Anhänge und Anrufe gehen nie über Fremde.
- **Sie bleibt dabei „wird gesendet“.** Kommt vorher das Netz zurück, geht sie ganz
  normal hinaus. Der Empfänger bekommt sie zweimal und zeigt sie einmal, auch wenn
  er sie inzwischen gelöscht hat oder sie verfallen ist. Dafür merkt sich sein Handy
  40 Tage lang einen Hash jeder empfangenen Nachricht, solange der Schalter an ist.
- **Wer sie löscht oder zurücknimmt, hält sie auf**, soweit es geht: Das eigene Handy
  bietet sie nicht mehr an. Kopien auf fremden Handys laufen weiter; der Empfänger
  zeigt sie nicht, wenn die Rücknahme vorher bei ihm war.
- **Der Haken „zugestellt“ kommt erst mit der Bestätigung** des Empfängers.
  Bestätigt wird nur, was er wirklich lesen und ablegen konnte. Hat er mehrere
  Geräte, bekommen die übrigen sie nachgereicht, sobald wieder Netz da ist.
- **Das Zeichen „Direkt“ trägt sie nicht.** Es heißt „von Telefon zu Telefon“.
- **Es braucht eine bestehende Sitzung.** Die allererste Nachricht an jemanden geht
  nicht über Fremde.
- Der Rucksack liegt in der verschlüsselten Datenbank und übersteht Sperre und
  Neustart. Solange die App gesperrt ist, trägt sie nichts.
- **Sperren, Löschen, Abmelden:** siehe nächster Abschnitt.
- Wie der ganze Nahbereich läuft es nur auf dem ersten Gerät eines Kontos.

## Sperren, Löschen, Abmelden

**In allen drei Fällen ist sofort Schluss**, ohne auf das Telefon oder das Netz zu
warten: Die Geheimnisse der Kontakte, die Zuordnung „welches Paket ist welche
Nachricht an wen“ und alles über die Nachbarn fallen aus dem Arbeitsspeicher. Es
wird nichts mehr angenommen, beantwortet oder angeboten, und was gerade ver- oder
entschlüsselt wird, bleibt ohne Folge (`Weiterreichen.vergiss`).

Was mit den Paketen in der Datenbank geschieht:

| | fremde Pakete | eigene Pakete |
|---|---|---|
| Sperren | bleiben | bleiben |
| Schalter aus | weg | weg, die Nachricht wartet weiter im Verlauf |
| Abmelden | weg | weg, die Nachricht steht im Verlauf |
| Alles löschen | weg, mit der ganzen Datenbank | weg |

**Warum fremde Pakete das Sperren überstehen.** Beim Sperren wird die Datenbank
geschlossen, und ihr Schlüssel fällt aus dem Speicher. Wer das gesperrte Handy hat,
findet nur Rauschen, und selbst mit offener Datenbank sind es Hüllen, die nur der
Empfänger öffnen kann. Löschte jedes Sperren sie, kämen sie kaum je an, denn Handys
werden dauernd gesperrt. Getragen wird währenddessen nichts, und die 48 Stunden
laufen weiter: Was zu alt ist, fällt beim nächsten Aufschließen weg.

---

## Gerechnet, nicht gemessen

Stand 24.12.2026. Henrik hat gerade keine zwei Handys, deshalb ist alles hier
**Rechnung**. Die gespielten Handys benutzen den echten Code: Paket, Rucksack,
Bestätigung, das Zerlegen in Häppchen und die Frage, ob sich eine Verbindung
lohnt. Gespielt ist nur der Funk. 400 Läufe je Zeile.

**Womit gerechnet wurde** (`Funkwerte` in `funkwelt.dart`):

| Wert | Zahl | Herkunft |
|---|---|---|
| BitDM heute | 60 m | angenommen; geschätzt sind 30 bis 100 m, gemessen nur 2 m |
| mittlerer Fall | 100 m | angenommen, wie in der Vorrechnung |
| Bluetooth lang | 275 m | gerechnet für S25 und S10; andere Handys gemessen 200 bis 475 m |
| am Rand | jedes 10. Funkpaket kommt durch | angenommen |
| Tasche oder Körper | 15 dB je Handy | gemessen 10 bis 20 dB (ETH Zürich) |
| Verbinden | 0,48 s | gemessen, 2 m Abstand |
| 500 Byte | 0,05 s, lang 0,12 s | gemessen in 2 m, lang angenommen |
| Abriss | nach 5 s Stille | Android-Quelltext |
| Verbindungsversuch | höchstens 10 s | gemessen |
| Suchen | ein Viertel der Zeit, 4 Werbungen je Sekunde | Android-Quelltext und App |

Eine Tasche kostet damit zwei Drittel der Reichweite, zwei Taschen neun Zehntel.

### Wanderweg, 1 km, Du und Freund warten an den Enden

Wanderer mit 4 km/h, Handy in der Tasche, Zahl je Stunde **und Richtung**.

| Leute | Funk | in 30 min | in 60 min | in 3 h | übliche Dauer | bestätigt in 3 h |
|---|---|---|---|---|---|---|
| 1 | heute 60 m | 18 % | 47 % | 92 % | 66 min | 8 % |
| 1 | lang 275 m | 22 % | 49 % | 92 % | 63 min | 9 % |
| 2 | heute 60 m | 39 % | 76 % | 100 % | 36 min | 18 % |
| 2 | lang 275 m | 45 % | 80 % | 100 % | 33 min | 23 % |
| 5 | heute 60 m | 71 % | 99 % | 100 % | 24 min | 37 % |
| 5 | lang 275 m | 79 % | 99 % | 100 % | 20 min | 67 % |
| 10 | heute 60 m | 91 % | 100 % | 100 % | 19 min | 67 % |
| 10 | lang 275 m | 94 % | 100 % | 100 % | 16 min | 99 % |

- **Auf die Leute kommt es an, kaum auf den Funk.** Die Nachricht reist zu Fuß.
- **Die Bestätigung kommt viel seltener zurück als die Nachricht an.** Sie
  braucht jemanden, der in die Gegenrichtung läuft und das Paket schon hatte.
  Die App darf „noch nicht bestätigt“ also nicht als „nicht angekommen“ zeigen.

**Passt es zur Vorrechnung `weiter.py`?** Ja. Mit denselben Vereinfachungen
(100 m, scharfer Rand, alles sofort) und 3000 Läufen ergibt der echte Kern nach
30 Minuten 25, 44, 78 und 95 % für 1, 2, 5 und 10 Leute; `weiter.py` sagt 25, 50,
80 und 94 %. Der Unterschied ist Zufall: `weiter.py` rechnet 400 Läufe, ein
zweiter Durchgang ergab dort 27, 45, 79 und 96 %. Finden, Verbinden und
Übertragen zusammen ändern höchstens einen Punkt, denn gegen das Gehen zählen
Sekunden nicht. Das Handy in der Tasche kostet nach 30 Minuten 3 bis 5 Punkte.
Die Bestätigung kennt `weiter.py` nicht.

### Stehende Kette, 1 km

| Handys dazwischen | Funk | in 5 min | in 30 min | übliche Dauer |
|---|---|---|---|---|
| 9 (alle 100 m) | 100 m | 1 % | 11 % | – |
| 12 (alle 77 m) | 100 m | 13 % | 68 % | 16 min |
| 15 (alle 63 m) | 100 m | 56 % | 97 % | 4 min |
| 19 (alle 50 m) | 100 m | 96 % | 100 % | 3 min |
| 3 (alle 250 m) | lang 275 m | 34 % | 63 % | 11 min |
| 4 (alle 200 m) | lang 275 m | 70 % | 89 % | 2 min |
| 5 (alle 167 m) | lang 275 m | 93 % | 100 % | 74 s |

Der Entwurf rechnete mit 9 Handys bei 100 m und 3 bei 300 m. Das reicht nur bei
scharfem Rand. Mit Verlust müssen die Handys etwa halb so weit auseinander
stehen, wie der Funk gerade noch reicht.

### Hütte mit einem liegenden Handy

Du gehst vorbei, der Freund zwei Stunden später, Du nach fünf Stunden wieder.
Die Nachricht kam **in 3599 von 3600 Läufen** an, auch im Vorbeigehen mit dem
Handy in der Tasche und mit dem Funk von heute. Bestätigt war sie bei Deiner
Rückkehr fast immer, außer im schwächsten Fall (heutiger Funk, Tasche, ohne
Rast: 69 %).

Ein liegendes Handy in der Mitte des Wanderwegs bringt dagegen fast nichts. Es
hilft, wenn Leute zu verschiedenen Zeiten am selben Ort sind, nicht über die
Strecke.

### Gruppe von vier

Alle gehen in dieselbe Richtung, Handys in der Tasche, Du vorn, der Freund hinten.
Angekommen in 30 Minuten:

| Abstand zum Nächsten | Funk | nur direkt | mit Weiterreichen |
|---|---|---|---|
| 30 m | heute 60 m | 1 % | 40 % |
| 30 m | lang 275 m | 15 % | 94 % |
| 60 m | heute 60 m | 0 % | 24 % |
| 60 m | lang 275 m | 4 % | 65 % |
| 120 m | heute 60 m | 0 % | 13 % |
| 120 m | lang 275 m | 1 % | 44 % |

Hier hilft das Weiterreichen am meisten, und hier zählt auch der bessere Funk.

Am 25.12.2026 kam die Wartezeit von 7 Sekunden zwischen zwei Angeboten an dasselbe
Handy dazu. Kette und Gruppe mit je 100 Läufen nachgerechnet: höchstens 4 Punkte
Unterschied zu den Tabellen, das ist bei so wenigen Läufen Zufall.

### Was die Rechnung am Kern geändert hat

- **20 statt 7 Übergaben.** Mit 7 kam über die stehende Kette fast nichts an.
- **Die Bestätigung läuft von selbst zurück.** Vorher wartete jedes Handy darauf,
  dass der Nachbar wieder etwas anbietet.
- **Nach einem Abriss mitten im Paket** wird es wieder angeboten. Eine erste
  Fassung hielt es für übergeben.

### Was sie für den Anschluss ergeben hat

- **Erst bei gutem Empfang verbinden.** Wer jede gehörte Werbung sofort anruft,
  erntet am Rand vor allem Abrisse: bei 5 Leuten je Stunde und Bluetooth lang im
  Schnitt 96 je Nachricht. Mit einer Schwelle sind es 0, das fleißigste Handy
  braucht 19 statt 71 Verbindungen, und nach 60 Minuten kommt genauso viel an. Die
  Schwelle ist eingebaut (`Reisetakt.abSignal`), ihr Wert ist geschätzt.
- **Die 30 Sekunden im Sammler** (`stueckelung.dart`) sind für 4 KB am Rand der
  Reichweite manchmal zu kurz. Dann ist jedes Häppchen bestätigt und das Paket
  trotzdem weg. Selten, höchstens 7 von 100 Läufen, aber still. Nach 15 Minuten
  wird es von selbst noch einmal angeboten.

---

## Im Emulator geprüft

**Ein Android-Emulator zwischen zwei Python-Geräten.** Am 25.12.2026 mit den offenen
Verbindungen („Begegnungen“), Android 15: **fünf von fünf Durchgängen**, drei davon
vor und zwei nach der Zusammenführung mit den Änderungen nach 2.3.1. Der Emulator war der Fremde, mit echtem Nahbereich und
echtem `NahfunkKanal.kt`. Du und der Freund waren zwei Python-Geräte (Bumble) am
selben simulierten Funk, mit einer eigenen, zweiten Umsetzung des Protokolls. Beide
warben wie echte Handys unter einer anderen Adresse, als sie anriefen.

- Du gibt das Paket ab. Solange Du da ist, bekommt er es nicht wieder angeboten.
- Der Fremde ruft den Freund an, sobald der auftaucht. Das Paket kommt unverändert
  an, der Zähler steht um eins niedriger.
- Der Freund bestätigt. Du kommt mit neuer Funkadresse wieder, bietet das Paket noch
  einmal an und erfährt stattdessen, dass es angekommen ist. Der Fremde trägt danach
  nichts mehr.

4 KB brauchten 0,45 s, ein Anruf 0,5 bis 1 s. Gefunden und behoben: Der Fremde rief
Du nach überbrachter Bestätigung noch einmal an, nur um sie zu wiederholen.

Derselbe Durchgang gelang auch mit **Android 16** als Fremdem.

**Zwei Android-Emulatoren miteinander** (Android 16, ebenfalls 25.12.2026), auf beiden
Seiten also echtes `NahfunkKanal.kt`, jeder Fall zweimal von zweimal:

- **Du und der Freund direkt:** Die Nachricht kam an, die Bestätigung zurück.
- **Du → Fremder → Freund:** Du gibt ab und wird beendet, danach kommt der Freund und
  bekommt die Nachricht vom Fremden. Die Bestätigung erreicht den Fremden, er trägt
  danach nichts mehr. Dass Du sie später abholt, zeigen nur die Durchgänge mit Python.

Aufgefallen: Sind die beiden **Kontakte**, kann der erste Anruf auf die Probe treffen,
mit der sie sich gerade erkennen. Dann wird er erst nach 10 Sekunden wiederholt. Es geht
nichts verloren, und zwischen Fremden gibt es diese Probe nicht. Nicht geändert.

Der Test ist `app/integration_test/weiterreichen_funk_test.dart` mit den Rollen
`fremder`, `du` und `freund`, die Gegenstelle `tools/weiterreichen_gegenstelle.py`; die
Befehle stehen im Kopf der ersten Datei. Drei Emulatoren zugleich liefen noch nicht.

---

## Was nur echte Handys klären können

- Wie weit ein Sprung wirklich reicht, mit S25 und S10, in Hand und Tasche.
- Ob eine Begegnung im Gehen reicht, wenn der Bildschirm aus ist und Android das
  Suchen im Hintergrund drosselt. Die Rechnung kennt keine Drosselung.
- Was das an Akku kostet.
- Wie Samsung mit Verbindungen zu fremden Geräten umgeht, auch zu mehreren.
- Gelände, Wetter, Menschenmengen und andere Funker im selben Band.

---

## Was noch fehlt

- **Test mit drei echten Handys:** Du, Fremder, Freund, wobei Du und Freund einander
  nicht erreichen. Zurückgestellt, bis Henrik wieder Handys zur Hand hat. Was er
  klären muss, steht im Abschnitt darüber.
- **Akku:** Pause bei niedrigem Ladestand, Rechenaufgabe gegen Zumüllen. Nichts
  davon ist gebaut oder gemessen. Unnötige Verbindungen vermeidet `lohnt` schon.
- **iPhone, Mac und PC:** Begegnungen gibt es nur in `NahfunkKanal.kt`, also nur auf
  Android.
