# Das Thema „Glas“ auf Android, Windows, Linux und im Browser

Stand: 25.12.2026, Flutter 3.44.8. Auf Mac und iPhone heißt dasselbe Thema „Liquid Glass“ und
benutzt Apples eigenes Material ([APPLE.md](APPLE.md)). Hier zeichnet BitDM das Glas selbst.

Einstellungen → Erscheinungsbild, die breite Kachel oben. Ab Werk nicht gewählt. Handys (Android,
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
`pubspec.yaml`). Der Browser holt die Schriften erst, wenn sie jemand sieht.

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
ist Ruhe. Tippt man die Kachel noch einmal an, beginnt es von vorn.

**Fährt eine Seite herein, ist sie ein Bild** (`GlasAbbild`). Sonst rechnete jedes Glas darauf bei
jedem Bild neu, jedes Mal mit einer anders großen Zwischenebene.

**Im Leerlauf** entsteht kein Bild, und niemand misst.

## Bedienungshilfen

| | Android | Windows | Linux | Browser |
|---|---|---|---|---|
| Hell und dunkel, auch im Lauf | ja | ja | ja, über das XDG-Portal | ja |
| Hoher Kontrast: alles deckend | `Kontrast.kt` | ja | ja | `prefers-contrast` |
| Transparenz reduzieren | gibt es nicht | fragt BitDM nicht ab | gibt es nicht | `prefers-reduced-transparency` |
| Weniger Bewegung | ja | ja | ja | ja |
| Schriftgröße des Systems | ja, wie auf dem iPhone bis 40 Punkt | ja | ja | wie bisher |

## Der Rand des Schirms

* **Android:** Der Inhalt reicht unter Uhr und Knopfleiste durch. Über drei Knöpfen stehen Leiste
  und Schreibzeile darüber, und der Inhalt läuft dort zum Grund aus.
* **Windows und Linux behalten ihre Titelleiste** mit den Knöpfen des Systems. Sie nimmt die Farbe
  des Inhalts an (`Fenster.titelfarbe`): unter Windows ab 11, unter Linux dort, wo BitDM die
  Kopfleiste selbst zeichnet (GNOME, Wayland). Sonst bleibt sie, wie sie ist.
* **Die Überschrift „Chats“** steht im Fenster da, wo am Mac die drei Knöpfe liegen.
