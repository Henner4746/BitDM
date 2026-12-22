# Schrift-Ersatz für die Web-Fassung

Die Flutter-Engine holt im Browser für jedes Zeichen, das den Schriften der
App fehlt, eine Noto-Schrift. Ab Werk kommt sie von
`https://fonts.gstatic.com/s/`. Hier liegen dieselben Dateien unter denselben
Pfaden (`fontFallbackBaseUrl` in `web/flutter_bootstrap.js`), damit die
Web-Fassung nichts von Dritten lädt.

**Der erste Start wird davon nicht langsamer.** Er lädt nur Roboto (63 KB).
Alles andere kommt erst bei Bedarf und bleibt danach im Browser
(gemessen am 22.12.2026):

| Wann | Was der Browser lädt |
|---|---|
| der erste Chat oder die erste Vorschau in der Liste | alle Emoji außer Flaggen, 1,3 MB |
| eine Flagge kommt vor | 709 KB |
| ein Satz Hebräisch / Arabisch | 21 / 66 KB |
| ein Satz Chinesisch / Koreanisch | rund 120 / 35 KB |

Die Emoji holt `emojiImBrowserLaden()` (`lib/themen.dart`) ausdrücklich.
Allein nähme die Engine für „☕⚽✨“ die schwarz-weiße Noto Sans Symbols 2.

## Was wo liegt

`SHA256SUMS` nennt **alle** 725 Dateien, die diese Flutter-Fassung anfragen
kann, zusammen 22 MB.

- **Im Repo (43 Dateien, 4 MB):** Roboto, alle Emoji, Symbole, Mathematik
  (auch für 𝓢𝓬𝓱𝓶𝓾𝓬𝓴𝓼𝓬𝓱𝓻𝓲𝓯𝓽), Latein/Griechisch/Kyrillisch und die Schriften
  lebender Sprachen von Arabisch bis Tibetisch.
- **Beim Ausliefern dazugelegt (682 Dateien, 18 MB):** Chinesisch,
  Japanisch, Koreanisch (12 MB) und seltene oder historische Schriften. Das
  macht `tool/schrift/web_schriften.sh`, und zwar mit Prüfsumme. Im Repo
  würden sie es fast verdoppeln, und mit jeder neuen Fassung der Schriften
  noch einmal, ohne dass man sie je wieder los wird.

**Es müssen alle da sein, auch wenn niemand Keilschrift schreibt.** Die Engine
wählt die Datei, die die meisten fehlenden Zeichen abdeckt, nicht die, die man
erwartet: Griechisch mit Vietnamesisch holte beim Test ein Stück Noto Sans SC,
Japanisch zwei Stücke Noto Sans HK. Fehlt eine Datei, bleibt ein Kästchen
stehen. Antwortet der Server dabei mit 404, fragt die Engine sofort wieder,
etwa dreimal je Sekunde. Darum liefert nginx dann die `index.html`: daran gibt
sie nach einem Versuch auf (`deploy/webapp/README.md`).

## Die eigenen Zeichen der App kommen nicht von hier

✓ ◷ ★ ● ○ ◌ ◍ ◎ ⇉ ≡ ∿ → ≈ stehen seit 17.10.2026 als kleine Untermengen in
der App selbst (`assets/fonts/*-BitDM.ttf`, `symbolSchriften` in
`lib/themen.dart`). Emoji gehören ausdrücklich **nicht** dorthin: eine
Ersatzschrift der App kommt vor der Emoji-Schrift des Telefons.

## Lizenzen

Alle Noto-Schriften: SIL OFL 1.1, Urheber je Schrift in `OFL.txt`.
Roboto: diese Fassung (2.137) steht noch unter der Apache License 2.0, Text in
`Apache-2.0-Roboto.txt`. Beide Texte werden mit ausgeliefert. Die Dateien sind
unverändert.

## Wenn Flutter aktualisiert wird

Pfad und Fassung stehen in der Engine
(`flutter_web_sdk/lib/_engine/engine/font_fallback_data.dart`, Roboto in
`canvaskit/fonts.dart`) und ändern sich mit Flutter-Updates. Dann schlägt
`test/oberflaeche/schriftzeichen_test.dart` an, sofern auf dem Rechner einmal
ein Web-Bau lief. Neu schreiben, im App-Ordner:

    E=<flutter>/bin/cache/flutter_web_sdk/lib/_engine/engine
    mkdir /tmp/schriften && cd /tmp/schriften
    grep -ohE "[a-z0-9]+/v[0-9]+/[^']+\.woff2" $E/font_fallback_data.dart $E/canvaskit/fonts.dart |
      LC_ALL=C sort -u > liste
    sed 's#.*#url = "https://fonts.gstatic.com/s/&"\noutput = "&"#' liste |
      curl -fsS --parallel --retry 5 --create-dirs -K -
    xargs sha256sum < liste > SHA256SUMS

`SHA256SUMS` hierher, dazu die Dateien der Ordner, die es hier schon gibt (alte
Fassungen löschen). Kommt eine Schrift neu dazu, ihren Urheber in `OFL.txt`
nachtragen.
