# Das Thema „Retro“

Stand: 28.12.2026. Wählbar auf jedem System und im Browser, **nie voreingestellt**. Die App sieht aus
wie ein Programm auf einem alten PC der Neunziger: graue Fenster mit Kanten, Titelleisten, Kästchen
mit Haken.

## Alles selbst gezeichnet

Keine fremden Logos, Namen, Zeichen, Bilder oder Klänge, und nichts, was man damit verwechselt. Die
Bilder stehen Punkt für Punkt in `retro_zeichen.dart`, 16 mal 16. Wer eines ergänzt, zeichnet es
selbst. Fehlt eines, kommt das gewöhnliche Zeichen der App (Phosphor, MIT).

Schrift: Inter und Geist Mono (SIL OFL 1.1), die das Thema „Glas“ schon mitbringt, auf Mac und iPhone
Helvetica und Menlo vom Gerät. Geladen erst, wenn jemand das Thema oder die Themenwahl sieht.

## Aufbau im Code

| Datei | Was darin steht |
|---|---|
| `oberflaeche/retro_stil.dart` | Farben (`RetroFarben`), Kanten (`RetroArt`, `RetroKasten`, `RetroForm`), Schrift, `ThemeData` |
| `oberflaeche/retro_teile.dart` | Knopf, Bildknopf, Kästchen, Karteikarten, Gruppenrahmen, Titelleiste, Fenster, Rückfrage, Balken, Rollbalken |
| `oberflaeche/retro_zeichen.dart` | die Bilder |
| `home/retro_bausteine.dart` | die Weiche `_retro` und was aus den Bausteinen der App wird |
| `home/retro_rahmen.dart` | Schreibtisch, Fenster je Seite, Leiste unten, zwei Spalten, Bühne |
| `home/retro_liste.dart`, `retro_chat.dart`, `retro_einst.dart`, `retro_sperre.dart` | die Bildschirme |

**Retro zählt nicht als `_eigeneForm`.** Was niemand eigens gebaut hat, läuft den Weg der alten Themen.
Ihre Kästen kommen alle aus `_deko`, und das gibt hier Kanten: `p.surf2` mit Rahmen ist ein
eingedrücktes Feld, `p.tint` ein Zettel, alles andere kommt heraus. Ein neuer Bildschirm steht deshalb
richtig da, ohne dass er Retro kennt.

**Der Titel einer Seite** steht in der Titelleiste. `h2(...)` und `iconBtn('‹', ...)` dürfen im Inhalt
stehen bleiben, sie fallen dort weg.

## Regeln

* **Nichts bewegt sich von allein**, und unter der Maus ändert sich nur der Zeiger. Ein Knopf drückt
  sich ein, solange der Finger daraufliegt, und 90 ms danach.
* **Kontrast** mindestens 4,5 zu 1, auch in den Titelleisten; mit „Hoher Kontrast“ 7
  (`retro_stil_test.dart`).
* **Zu sehen 32, zu treffen 48:** `RetroTaste` bringt den Rand mit. Am PC sind die Knöpfe der
  Titelleiste 38.
* **Jeder Knopf in einer Titelleiste tut etwas.** Keine Attrappen.
* **Ohne Identität gilt nie Retro.** Nach dem Panik-Wort steht derselbe Bildschirm da wie auf einem
  Gerät, auf dem BitDM nie war (`retro_panik_test.dart` vergleicht die Bilder Punkt für Punkt).

## Tests

```
flutter test test/oberflaeche --dart-define=BITDM_THEMA=retro
flutter test test_manuell/retro_bilder_test.dart --dart-define=ZIEL=/tmp/bilder \
    --dart-define=BITDM_SPRUNGKNOPF=false
```
