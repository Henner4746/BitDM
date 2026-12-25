# -*- coding: utf-8 -*-
"""Die zwei Schriften des Themas "Glas" (Android, Windows, Linux, Browser) schneiden.

WOZU. SF Pro und SF Mono duerfen nur auf Apple-Geraeten benutzt werden. Hier stehen
dafuer Inter und Geist Mono, beide SIL OFL 1.1, ohne reservierte Namen.

WAS GEAENDERT WIRD, damit derselbe Text an derselben Stelle steht wie am Mac:
- Das Geviert (unitsPerEm) ist so gewaehlt, dass die Grossbuchstaben bei gleichem
  Schriftgrad gleich hoch sind. Kein Schriftgrad muss umgerechnet werden.
- Ober- und Unterlaenge der Zeile sind die Masse, die macOS nennt (0,9668 und 0,2109 em).
- Die Festbreite laeuft 0,6182 em je Zeichen; ihre Zeichen sitzen mittig darin.
Die Laufweite je Schriftgrad steht in lib/oberflaeche/glas_schrift.dart.

WAS WEGFAELLT: Gewichte ausserhalb 400 bis 700, Schriften ausser Latein, Griechisch und
Kyrillisch, Zeichen mit Emoji-Gestalt (sonst waeren Reaktionen schwarz-weiss), und
"calt": Inter machte aus "->" einen Pfeil, in einer Nachricht stuende dann etwas
anderes da, als jemand getippt hat.

Aufruf (nur hierfuer noetig, nicht fuer den Bau der App):

    py -m pip install fonttools==4.69.1
    py tool/schrift/glas_schriften.py <ordner mit den zwei Quelldateien> [zielordner]

Quellen (24.12.2026):
    InterVariable.ttf aus github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip
    GeistMono[wght].ttf aus github.com/google/fonts, ofl/geistmono, als GeistMono.ttf
"""
import hashlib
import pathlib
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

VERSALHOEHE, OBEN, UNTEN, FESTBREITE = 0.70459, 0.9668, 0.2109, 0.61816

SHA = {
    'InterVariable.ttf': '4989b125924991b90d05b2d16e0e388c48f7d5bb8b30539bbf9c755278d0ccaf',
    'GeistMono.ttf': 'd00e590b8eb3a59acc329b2d044fd143ae935090b7da33199ebee27cc7de8196',
}

BEREICHE = [
    (0x20, 0x7E), (0xA0, 0x24F),  # Latein bis Extended-B
    (0x250, 0x2FF), (0x300, 0x36F),  # Lautschrift, Akzente zum Anhaengen
    (0x370, 0x3FF), (0x400, 0x52F),  # Griechisch, Kyrillisch
    (0x1E00, 0x1EFF),  # Vietnamesisch und Verwandtes
    (0x2000, 0x206F), (0x2070, 0x209F), (0x20A0, 0x20CF),  # Satz, Hochzahlen, Waehrungen
    (0x2100, 0x214F), (0x2150, 0x218F),  # Buchstabenaehnliches, Brueche
    (0x2190, 0x21FF), (0x2200, 0x22FF),  # Pfeile, Rechenzeichen
    (0xFB00, 0xFB06), (0xFFFD, 0xFFFD),
]
# Zeichen, die auch ein Emoji sind, bleiben beim System. (R), (C) und TM nicht: die
# stehen ohne Zusatz ueberall als Schrift da.
EMOJI = {0x203C, 0x2049, 0x2139, 0x21A9, 0x21AA, *range(0x2194, 0x219A)}


def schneide(quelle, ziel, familie, achsen, bereiche, fest=False):
    f = TTFont(quelle)
    opt = subset.Options()
    opt.name_IDs = ['*']  # Copyright und Lizenz muessen mit (OFL).
    opt.name_languages = ['*']
    opt.notdef_outline = True
    opt.hinting = False
    opt.layout_features = ['kern', 'mark', 'mkmk', 'ccmp', 'locl', 'tnum', 'case']
    opt.drop_tables += ['DSIG']
    s = subset.Subsetter(opt)
    s.populate(unicodes=[z for a, b in bereiche for z in range(a, b + 1) if z not in EMOJI])
    s.subset(f)
    f = instantiateVariableFont(f, achsen, inplace=True)
    if 'MVAR' in f:
        del f['MVAR']  # Verschoebe die Zeilenmasse je Gewicht; unten stehen sie fest.

    glyf, cmap = f['glyf'], f.getBestCmap()
    h = glyf[cmap[ord('H')]]
    h.recalcBounds(glyf)
    em = round(h.yMax / VERSALHOEHE)
    if fest:
        breite = round(FESTBREITE * em)
        # Zusammengesetzte Zeichen rutschen ueber ihre Teile mit.
        for name in f.getGlyphOrder():
            alt, lsb = f['hmtx'][name]
            if alt == 0:
                continue
            g, dx = glyf[name], (breite - alt) // 2
            if g.numberOfContours > 0:
                g.coordinates.translate((dx, 0))
                g.recalcBounds(glyf)
            f['hmtx'][name] = (breite, lsb + dx)
        f['hhea'].advanceWidthMax = breite
        f['OS/2'].xAvgCharWidth = breite
    f['head'].unitsPerEm = em
    oben, unten = round(OBEN * em), round(UNTEN * em)
    f['hhea'].ascent, f['hhea'].descent, f['hhea'].lineGap = oben, -unten, 0
    o = f['OS/2']
    o.sTypoAscender, o.sTypoDescender, o.sTypoLineGap = oben, -unten, 0
    o.usWinAscent, o.usWinDescent = oben, unten
    o.fsSelection |= 1 << 7  # USE_TYPO_METRICS
    ps = familie.replace(' ', '')
    for e in list(f['name'].names):
        neu = {1: familie, 16: familie, 3: f'{ps};{e.nameID}', 4: familie, 6: ps, 25: ps}.get(e.nameID)
        if neu:
            e.string = neu
    f['head'].modified = f['head'].created  # Gleiche Quelle, gleiche Datei.
    f.recalcTimestamp = False
    f.save(ziel)
    f = TTFont(ziel)
    print(f'{ziel.name}: {ziel.stat().st_size} Bytes, {len(f.getBestCmap())} Zeichen, '
          f'Geviert {em}, SHA-256 {hashlib.sha256(ziel.read_bytes()).hexdigest()}')


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    ordner = pathlib.Path(sys.argv[1])
    ziel = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else \
        pathlib.Path(__file__).resolve().parents[2] / 'assets' / 'fonts'
    for name, sha in SHA.items():
        ist = hashlib.sha256((ordner / name).read_bytes()).hexdigest()
        if ist != sha:
            print(f'ACHTUNG {name}: andere Fassung als beim letzten Schnitt ({ist}).')
    schneide(ordner / 'InterVariable.ttf', ziel / 'Inter-BitDM.ttf', 'BitDM Glas Text',
             {'wght': (400, 400, 700), 'opsz': (14, 14, 28)}, BEREICHE)
    # Festbreite steht nur fuer IDs, Pruefnummern und Adressen: Latein genuegt.
    schneide(ordner / 'GeistMono.ttf', ziel / 'GeistMono-BitDM.ttf', 'BitDM Glas Fest',
             {'wght': (400, 400, 700)}, [(0x20, 0x7E), (0xA0, 0x17F), (0x2010, 0x2026)], fest=True)


if __name__ == '__main__':
    main()
