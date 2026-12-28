# Das Thema „Material“

Stand: 28.12.2026, Flutter 3.44.8. Vorgabe auf Android für neue Installationen, auf jedem anderen
System wählbar. Gebaut nach **Material 3 Expressive** (m3.material.io). Ein „Material 4“ gibt es
nicht, und die App sagt das auch nirgends.

## Woher die Zahlen kommen

Farbrollen, Schriftgrade, Ecken, Höhen und Federn stehen in den Tokens von AndroidX
(`compose/material3/tokens`, Apache-2.0, gelesen am 27.12.2026). Übernommen sind Zahlen, kein Code.
Googles Zeichen, Bilder und Texte sind nicht dabei: die Zeichen kommen aus Phosphor Icons (MIT), wie
in jedem Thema, die Schrift ist die des Geräts.

## Aufbau im Code

| Datei | Was darin steht |
|---|---|
| `core/material_farben.dart`, `MaterialFarben.kt` | hell oder dunkel, und die Farben des Systems (Kanal `bitdm/farben`) |
| `oberflaeche/m3_stil.dart` | Farbrollen (`M3Farben`), Schriftgrade (`M3Schrift`), Ecken, Federn (`M3Feder`), `ThemeData` |
| `oberflaeche/m3_teile.dart` | Knopf, Symbolknopf, Knopfgruppe, Schalter, Zeile, Chip, Suchkapsel, Menü, Rückfrage, Balken, Ladeanzeige |
| `home/m3_einstieg.dart`, `m3_kontakt.dart` | die drei Schritte, Wiederherstellen, zwölf Wörter; Meine ID, Kontakt hinzufügen, eigene Anfrage |
| `home/m3_info.dart` | Chat-Info, Prüfnummer, Gruppe, Mitglied, Kontakte zum Ankreuzen |
| `home/m3_dialoge.dart` | Fenster mit Feldern, Teilen, Fotos, Verteilerliste, Kalender und Uhr |
| `home/m3_wallet.dart` | Wallet und Zahlungen |
| `oberflaeche/m3_schwarz.dart` | QR-Scanner und Kamera, immer dunkel |
| `oberflaeche/m3_fenster.dart` | Fenster mit viel Inhalt (`M3Fenster`), Gruppe, Eintrag, Karte, Wahlkreis, Haken, `M3Worte` |
| `home/m3_rahmen.dart` | Kopf, untere Leiste, Schiene, zwei Spalten, Seitenwechsel, Zurück-Geste |
| `home/m3_bausteine.dart` | was aus den Bausteinen von `bausteine.dart` wird |
| `home/m3_liste.dart`, `m3_chat.dart`, `m3_einst.dart`, `m3_sperre.dart` | die Bildschirme |
| `home/m3_seiten.dart` | Unterseiten der Einstellungen, Hilfe, Verbindungstest, Notfall, Karten über den Chats |

Die Weiche heißt `_m3` (`home/thema.dart`) und ist gebaut wie `_apple`. **Nie beide zugleich.** Wo sie
null ist, ändert sich nichts. `_eigeneForm` heißt „eines von beiden“.

Drei Einträge, eine Oberfläche: `materialAuto` folgt dem System, `material` ist immer dunkel,
`materialHell` immer hell. Die beiden alten Kennungen gelten weiter.

## Wer es bekommt

`AppState.neuesThema` ist auf Android `materialAuto`. Gespeichert wird es beim Anlegen und beim
Wiederherstellen auf einem neuen Gerät. **Wer BitDM schon hatte, behält sein Thema**, auch das alte
Grundthema, und bekommt in den Einstellungen einmal ein Angebot (`materialAngeboten`).

Ohne Identität gilt immer `neuesThema`. Nach dem Panik-Wort steht deshalb derselbe Bildschirm da wie
auf einem Gerät, auf dem BitDM nie war (`m3_panik_test.dart` vergleicht die Bilder Punkt für Punkt).

## Farben

Ab Android 14 nennt das System jede Rolle selbst. Auf Android 12 und 13 kommen die Rollen aus den
Tonreihen, belegt wie in Compose, und die Stufen der Flächen aus dem Neutralton. Compose rechnet dafür
in CAM16, BitDM in CIELAB. Darunter, und überall sonst, gilt Googles Grundfarbe.

Ein anderes Hintergrundbild gilt, sobald man zu BitDM zurückkommt.

## Wo BitDM abweicht, und warum

* **Zeilen in Gruppen:** außen Ecken 20 statt 16, wie in den Einstellungen von Android 16.
* **Fremde Blase:** `surfaceContainerHigh`, im Dunkeln `surfaceContainerHighest`. Dafür gibt es keinen Token.
* **Menüs im Dunkeln:** `surfaceContainerHigh` statt `surfaceContainerLow`. Sonst sah man sie auf der
  Fläche darunter nicht.
* **Fokusring:** nur bei Bedienung mit der Tastatur. Wer tippt oder klickt, sieht nie einen Rahmen.
* **Überfahren mit der Maus:** nur Googles Deckschicht (8 Prozent), keine Bewegung.
* **Kein Wellenbalken:** er bewegt sich von allein. Der gerade Balken hat dieselben Maße.
* **Ladeanzeige:** eigene Näherungen von Googles sieben Formen.
* **Fenster mit viel Inhalt** (Geräte, Server, Fernlöschung) nehmen am Handy den ganzen Bildschirm,
  Googles „full-screen dialog“. Ab 600 Punkt Breite schweben sie.
* **Wischen zwischen den Reitern** gibt es hier nicht. Google rät bei einer unteren Leiste davon ab,
  und am Rand stört es die Zurück-Geste.

## Tests

```
flutter test test/oberflaeche                                        # altes Grundthema
flutter test test/oberflaeche --dart-define=BITDM_THEMA=materialAuto # dieselben in Material
flutter test test_manuell/material_bilder_test.dart --dart-define=ZIEL=/tmp/bilder
flutter test test_manuell/material2_bilder_test.dart --dart-define=ZIEL=/tmp/bilder --dart-define=NUR=360-hell-100
flutter test test_manuell/material_seiten_test.dart --dart-define=ZIEL=/tmp/bilder   # Unterseiten und Fenster
    # dazu --dart-define=NUR=360-hell-100,tablet  TEIL=karten,fenster,seiten  RTL=true  KONTRAST=true
```

Im zweiten Lauf stehen Beschriftungen in Großbuchstaben (`M3Stil.versalienImTest`), damit die
vorhandenen Suchen nach „SETTINGS“ weiter treffen. In der App ist das immer aus. Zeichen und Knöpfe,
die hier gezeichnet statt geschrieben sind, findet `test/support/zeichen_finder.dart` (`zeichen('‹')`,
`rueckfrageKnopf()`, `kopfDetails`); was in Material anders sein soll, steht dort hinter `inMaterial`.

## Fallen

* **Viel Inhalt im Fenster:** `Rueckfrage(vollbild: true)`, der erste Knopf schließt, der zweite tut es.
  `showDialog` dabei mit `useSafeArea: false`, sonst bleibt unter der Uhr ein Streifen der Seite dahinter.
* **Doppelte Schrift:** `M3Worte` statt `Text`, wo neben einem Zeichen wenig Platz ist. Nicht in Fenstern,
  die sich nach ihrem Inhalt richten (`AlertDialog`): ein `LayoutBuilder` geht dort nicht.
* **Tippflächen: `M3Treffer`.** Ein `ConstrainedBox` von 48 reicht nicht, der Tipp neben einem runden
  Knopf ginge ins Leere.
* **`_mitPalette` und `_mitSchirm` gelten nur, solange gebaut wird.** Was erst später baut (`Builder`),
  muss Farbe und Bildschirm vorher lesen.
* **Schrift ohne Stil** in Dialogen: `M3Rueckfrage` nimmt von Überschrift und Text nur die Worte. Die
  Stile der Rufer sind für die Pixelschrift gesetzt.
* **`appleHand` ist auf Android immer wahr**, auch in diesem Thema. `mass()` und `Zeichen` ohne `genau`
  darum hier nicht benutzen, sondern `M3Zeichen`.
* **`LayoutBuilder` nie in eine `Rueckfrage`.** Ein `AlertDialog` fragt seinen Inhalt, wie breit er sein
  will, und darauf hat er keine Antwort: das Fenster bleibt leer, aber nur auf breiten Schirmen. Den
  ganzen Inhalt in `SizedBox(width: double.maxFinite)` legen.
* **Gefärbte Zeilen in einer Liste** (`CheckboxListTile`) brauchen ein eigenes durchsichtiges `Material`.
  Sonst malt das Fenster ihre Farbe, und beim Rollen steht sie über dem Rand.
* **`_zeigeEingabe(voll: true)`** ist am Telefon eine ganze Seite. Daneben ist dort nichts, statt
  „Abbrechen“ steht oben ein ×, das nachfragt. Tests nehmen `tippeDaneben` und `schliesser`.
