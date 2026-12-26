# -*- coding: utf-8 -*-
"""Die Zeichen des Themas "Glas" (Android, Windows, Linux, Browser) als Schrift.

WOZU. SF Symbols duerfen nur auf Apple-Geraeten gezeigt werden, auch nicht nachgezeichnet.
Alle Formen hier kommen aus EINEM freien Paket: Phosphor Icons 2.0.8, MIT
(github.com/phosphor-icons/core). Von Apple stammen nur Masse aus glas_masse.json: wie gross
das Bild eines Zeichens ist und wo die Tinte darin liegt, damit nichts verrutscht.

WIE. Phosphor liefert jede Form auch als Strich (raw/regular). Den ziehen wir in der
Staerke, die am Mac neben der Schrift steht, in vier Gewichten. Gefuellte Zeichen kommen
aus assets/fill oder entstehen hier aus dem Umriss mit ausgespartem Strich. Wo Phosphor eine
Verbindung fehlt (Hand mit Schraegstrich, Person mit x), ist sie hier aus Phosphor-Teilen
zusammengesetzt.

Aufruf (nur hierfuer noetig, nicht fuer den Bau der App):

    py -m pip install fonttools==4.69.1 skia-pathops==0.9.2
    py tool/schrift/glas_zeichen.py            (Quellen: tool/schrift/phosphor/)

Schreibt assets/fonts/PhosphorIcons-BitDM.ttf und lib/oberflaeche/glas_zeichen_tafel.dart.
"""
import hashlib
import json
import math
import pathlib
import sys
import xml.etree.ElementTree as ET

import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path
from fontTools.svgLib.path.shapes import PathBuilder

HIER = pathlib.Path(__file__).resolve().parent
APP = HIER.parents[1]
QUELLE = HIER / 'phosphor'
EM = 2048
# Staerke eines freien Strichs je Gewicht (normal, mittel, halbfett, fett), in em, gemessen
# am Mac; umschlossene Formen (Kreis, Kasten) sind dort etwas duenner.
FREI = (0.083, 0.105, 0.120, 0.143)
RAND = (0.081, 0.097, 0.111, 0.131)
PUNKT = 1.25  # So viel dicker als der Strich ist der Punkt an ! und i.

# Kaesten mit groesserem Eckenradius als bei Phosphor (dort 8): sie stehen im Thema neben
# Knoepfen und Tafeln mit weichen Ecken.
RUND = {'square': 34, 'check-square': 34, 'terminal-window': 28, 'credit-card': 28, 'image': 28,
        'lock-simple': 24, 'qr-code': 12}

# Name im Thema -> Bauplan. Ein Text ist eine Datei aus raw/regular; "f:" eine aus
# assets/fill. Sonst (Bauart, ...), siehe baue().
PLAN = {
    'archivebox': 'archive',
    'arrow.clockwise': 'arrow-clockwise',
    'arrow.up': 'arrow-up',
    'arrow.uturn.backward': 'arrow-u-up-left',
    'arrowshape.turn.up.left': ('gespiegelt', 'share-fat'),
    'arrowshape.turn.up.right': 'share-fat',
    'bell': 'bell',
    'bell.slash': 'bell-slash',
    'bell.slash.fill': 'f:bell-slash',
    'bubble.left.and.bubble.right': 'chats-circle',
    'bubble.left.and.bubble.right.fill': 'f:chats-circle',
    'camera': 'camera',
    'chart.bar': 'chart-bar',
    'checkmark': 'check',
    'checkmark.circle': 'check-circle',
    'checkmark.circle.fill': ('voll', 'check-circle'),
    'checkmark.seal.fill': ('voll', 'seal-check'),
    'checkmark.square.fill': ('voll', 'check-square'),
    'chevron.down': 'caret-down',
    'chevron.left': 'caret-left',
    'chevron.right': 'caret-right',
    'chevron.up': ('gekippt', 'caret-down'),
    'circle': 'circle',
    'clock': 'clock',
    'creditcard': 'credit-card',
    'doc.on.doc': 'copy',
    'ellipsis': ('punkte', 'dots-three'),
    'exclamationmark.bubble': ('aus', 'chat', 'warning', 1, (0, -20)),
    'exclamationmark.octagon.fill': ('voll', 'warning-octagon'),
    'exclamationmark.triangle.fill': ('voll', 'warning'),
    'eye': 'eye',
    'eye.slash': 'eye-slash',
    'faceid': 'user-focus',
    'gearshape': 'gear',
    'gearshape.fill': 'f:gear',
    'hand.raised': 'hand-palm',
    'hand.raised.slash': ('durch', 'hand-palm'),
    'info.circle': 'info',
    'key': ('gedreht', ('umriss', 'f:key')),
    'key.fill': ('gedreht', 'f:key'),
    'lock.fill': ('kasten', 'lock-simple'),
    'magnifyingglass': 'magnifying-glass',
    'megaphone': 'megaphone',
    'megaphone.fill': 'f:megaphone',
    'message': 'chat-circle',
    'message.badge': ('punkt', 'chat-circle', (204, 52), 36),
    'mic': 'microphone',
    'minus': 'minus',
    'note.text': 'note',
    'paperclip': 'paperclip',
    'pause.fill': 'f:pause',
    'pencil': 'pencil-simple',
    'person.2.badge.plus': ('dazu', 'users', 'plus', (218, 196), 0.40),
    'person.2.fill': 'f:users',
    'person.3.fill': 'f:users-three',
    'person.badge.plus': 'user-plus',
    'person.crop.circle': 'user-circle',
    'person.crop.circle.badge.xmark': ('dazu', 'user-circle', 'x', (212, 208), 0.42),
    'photo': 'image',
    'pin': ('gedreht', 'push-pin'),
    'pin.fill': ('gedreht', 'f:push-pin'),
    'pin.slash': ('durch', ('gedreht', 'push-pin')),
    'play.fill': 'f:play',
    'plus': 'plus',
    'plus.circle.fill': ('voll', 'plus-circle'),
    'qrcode': 'qr-code',
    'rectangle.portrait.and.arrow.right': 'sign-out',
    'safari': 'globe-simple',
    'square': 'square',
    'square.and.arrow.down': 'download-simple',
    'square.and.arrow.up': 'export',
    'square.and.pencil': 'note-pencil',
    'star': 'star',
    'star.fill': 'f:star',
    'star.slash': ('durch', 'star'),
    'terminal': 'terminal-window',
    'timer': 'timer',
    'touchid': 'fingerprint',
    'trash': 'trash',
    'xmark': 'x',
    'xmark.circle.fill': ('voll', 'x-circle'),
}


def lies(name):
    """Die Teile einer Datei: [(Pfad, gefuellt?)], in Phosphors Feld 256 x 256."""
    art, name = ('fill', name[2:] + '-fill') if name.startswith('f:') else ('regular', name)
    teile = []
    for el in ET.parse(QUELLE / art / f'{name}.svg').getroot().iter():
        tag = el.tag.split('}')[-1]
        if tag == 'svg' or (tag == 'rect' and el.get('width') == '256' and el.get('height') == '256'):
            continue
        assert el.get('transform') is None, name
        if tag == 'rect' and name in RUND:
            el.set('rx', str(RUND[name]))
        b = PathBuilder()
        b.add_path_from_element(el)
        p = pathops.Path()
        for d in b.paths:
            parse_path(d, p.getPen())
        teile.append((p, el.get('stroke') is None))
    return teile


def zug(p, staerke):
    q = pathops.Path(p)
    q.stroke(staerke, pathops.LineCap.ROUND_CAP, pathops.LineJoin.ROUND_JOIN, 4)
    q.convertConicsToQuads()
    q.simplify(fix_winding=True)
    return q


def eins(*ps):
    q = pathops.Path()
    for p in ps:
        q = pathops.op(q, p, pathops.PathOp.UNION)
    return q


def ohne(a, b):
    return pathops.op(a, b, pathops.PathOp.DIFFERENCE)


def verschoben(p, s, dx, dy, sx=None):
    q = pathops.Path()
    p.draw(TransformPen(q.getPen(), (sx if sx is not None else s, 0, 0, s, dx, dy)))
    return q


def linie(x1, y1, x2, y2):
    p = pathops.Path()
    pen = p.getPen()
    pen.moveTo((x1, y1))
    pen.lineTo((x2, y2))
    pen.endPath()
    return p


def gezogen(teile, t):
    """Alle Striche in Staerke [t]; Punkte wachsen mit."""
    return eins(*[_punkt(p, t) if voll else zug(p, t) for p, voll in teile])


def _punkt(p, t):
    x0, y0, x1, y1 = p.bounds
    s, mx, my = max(1, t * PUNKT / (x1 - x0)), (x0 + x1) / 2, (y0 + y1) / 2
    return verschoben(p, s, mx - mx * s, my - my * s)


def baue(plan, t, rand):
    """Die Flaeche eines Zeichens in Phosphors Feld; [t] und [rand] ebenso."""
    if isinstance(plan, str):
        teile = lies(plan)
        if plan.startswith('f:'):
            return eins(*[p for p, _ in teile])
        aussen = huelle(teile)
        return eins(*[gezogen([e], rand if e is aussen else t) for e in teile])
    art, *rest = plan
    if art == 'gespiegelt':
        p = baue(rest[0], t, rand)
        return verschoben(p, 1, 256, 0, sx=-1)
    if art == 'gekippt':
        return verschoben(baue(rest[0], t, rand), -1, 0, 256, sx=1)
    if art == 'gedreht':  # Um 45 Grad aufgerichtet: Nadel und Schluessel stehen am Mac.
        p, c, q = baue(rest[0], t, rand), math.sqrt(.5), pathops.Path()
        p.draw(TransformPen(q.getPen(), (c, -c, c, c, 128 - 256 * c, 128)))
        return q
    if art == 'durch':  # Phosphors Schraegstrich, daneben ausgespart.
        strich = linie(44, 36, 212, 220)
        luft = linie(44 + t * 1.25, 36 - t * 1.14, 212 + t * 1.25, 220 - t * 1.14)
        return eins(ohne(baue(rest[0], t, rand), eins(zug(strich, t), zug(luft, t * 1.35))),
                    zug(strich, t))
    if art == 'umriss':  # Aus einer gefuellten Form ihr Rand, innen angelegt; Loecher werden Punkte.
        teil = eins(*[p for p, _ in lies(rest[0])])
        ringe = []
        for c in teil.contours:
            q = pathops.Path()
            c.draw(q.getPen())
            ringe.append(q)
        aussen = max(ringe, key=lambda q: abs(q.area))
        strich = pathops.op(aussen, zug(aussen, 2 * rand), pathops.PathOp.INTERSECTION)
        return eins(strich, *[_punkt(verschoben(q, 1, 0, 0), t) for q in ringe if q is not aussen])
    teile = lies(rest[0])
    if art == 'punkte':  # So dick, wie das Bild hoch ist ([setze] gibt es als t).
        return gezogen(teile, t / PUNKT)
    if art == 'kasten':  # Der Kasten gefuellt, der Rest als Strich.
        kasten = max(teile, key=lambda e: e[0].area)
        return eins(kasten[0], gezogen(teile, t))
    if art == 'voll':  # Umriss gefuellt, das Innere ausgespart.
        aussen = huelle(teile)
        innen = [e for e in teile if e is not aussen]
        return ohne(eins(aussen[0], zug(aussen[0], rand)), gezogen(innen, t * 1.05))
    if art == 'aus':  # Rand von A, Strich und Punkt aus B, verkleinert und verschoben.
        _, b, ab, (dx, dy) = rest
        zeichen = [(verschoben(p, .92, 128 * .08 + dx, 144 * .08 + dy), v) for p, v in lies(b)[ab:]]
        return eins(gezogen(teile, rand), gezogen(zeichen, t))
    if art == 'punkt':
        _, (x, y), r = rest
        m = linie(x, y, x + .01, y)
        return eins(ohne(gezogen(teile, rand), zug(m, 2 * r + 2.2 * t)), zug(m, 2 * r))
    if art == 'dazu':  # Kleines Zeichen B unten rechts, ringsum ausgespart.
        _, b, (x, y), s = rest
        klein = [(verschoben(p, s, x - 128 * s, y - 128 * s), v) for p, v in lies(b)]
        return eins(ohne(gezogen(teile, rand), gezogen(klein, t * 3.1)), gezogen(klein, t))
    raise ValueError(art)


def huelle(teile):
    """Der Teil, in dem alle anderen liegen (Kreis, Kasten, Schild), oder None."""
    for e in teile:
        x0, y0, x1, y1 = e[0].bounds
        if len(teile) > 1 and all(
                x0 <= b[0] and y0 <= b[1] and x1 >= b[2] and y1 >= b[3]
                for b in (o[0].bounds for o in teile)):
            return e
    return None


def setze(plan, mass, w):
    """Zeichnet mit der vollen Strichstaerke. Hat das Zeichen dann mehr Tinte als am Mac, wird
    der Strich bis zu einem Fuenftel duenner: feine Formen sind dort auch feiner."""
    tinte = mass[6]
    k = 1.0
    for _ in range(6):
        p, s, dx, dy = _setze(plan, mass, w, k)
        zuviel = abs(p.area) * s * s / tinte
        neu = min(1.0, max(0.8, k / zuviel))
        if abs(neu - k) < .01:
            break
        k = neu
    return p, s, dx, dy


def _setze(plan, mass, w, k):
    """Skaliert, bis die Tinte so gross ist wie am Mac, und setzt sie an dieselbe Stelle."""
    _, _, x0, y0, x1, y1, _ = mass
    s = 1 / 210
    for _ in range(12):
        t = y1 - y0 if plan[0] == 'punkte' else FREI[w] * k
        p = baue(plan, t / s, RAND[w] * k / s)
        a0, b0, a1, b1 = p.bounds
        # Geometrisches Mittel aus Breite und Hoehe: gleich gross fuers Auge, auch wenn die
        # Form andere Verhaeltnisse hat.
        fw, fh = (x1 - x0) / ((a1 - a0) * s), (y1 - y0) / ((b1 - b0) * s)
        f = min(math.sqrt(fw * fh), 1.15 * min(fw, fh)) if min(a1 - a0, b1 - b0) * s > .3 else fw
        if abs(f - 1) < 5e-4:
            break
        s *= f
    dx = (x0 + x1) / 2 - (a0 + a1) / 2 * s
    dy = (y0 + y1) / 2 - (b0 + b1) / 2 * s
    return p, s, dx, dy


def main():
    masse = json.loads((HIER / 'glas_masse.json').read_text('utf-8'))
    assert set(masse) == set(PLAN), set(masse) ^ set(PLAN)
    ordnung, cmap, glyphen, breiten, tafel = ['.notdef'], {}, {}, {}, []
    leer = TTGlyphPen(None)
    glyphen['.notdef'], breiten['.notdef'] = leer.glyph(), (0, 0)
    for i, name in enumerate(sorted(PLAN)):
        code = 0xE000 + 4 * i
        reihe = []
        for w in range(4):
            m = masse[name][w]
            p, s, dx, dy = setze(PLAN[name], m, w)
            p.convertConicsToQuads()
            stift = TTGlyphPen(None)
            # Die Mitte des Bildes liegt auf der Grundlinie.
            ziel = TransformPen(Cu2QuPen(stift, 0.8, reverse_direction=False),
                                (s * EM, 0, 0, -s * EM, dx * EM, (m[1] / 2 - dy) * EM))
            p.draw(ziel)
            g = f'z{code + w:04X}'
            ordnung.append(g)
            cmap[code + w] = g
            glyphen[g] = stift.glyph()
            breiten[g] = (round(m[0] * EM), 0)
            reihe += [m[0], m[1]]
        tafel.append((name, code, reihe))
    fb = FontBuilder(EM, isTTF=True)
    fb.setupGlyphOrder(ordnung)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphen)
    glyf = fb.font['glyf']
    fb.setupHorizontalMetrics({g: (b, glyf[g].xMin if glyf[g].numberOfContours else 0)
                               for g, (b, _) in breiten.items()})
    fb.setupHorizontalHeader(ascent=EM * 3 // 4, descent=-EM * 3 // 4)
    lizenz = (QUELLE / 'LICENSE').read_text('utf-8').strip()
    fb.setupNameTable({
        'copyright': 'Copyright (c) 2023 Phosphor Icons',
        'familyName': 'BitDM Glas Zeichen', 'styleName': 'Regular',
        'uniqueFontIdentifier': 'BitDMGlasZeichen;Phosphor 2.0.8',
        'fullName': 'BitDM Glas Zeichen', 'psName': 'BitDMGlasZeichen',
        'version': 'Version 2.008',
        'licenseDescription': lizenz,
        'licenseInfoURL': 'https://github.com/phosphor-icons/core/blob/v2.0.8/LICENSE',
    }, mac=False)
    fb.setupOS2(version=4, sTypoAscender=EM * 3 // 4, sTypoDescender=-EM * 3 // 4, sTypoLineGap=0,
                usWinAscent=EM * 3 // 4, usWinDescent=EM * 3 // 4, fsSelection=0x40 | 0x80)
    fb.setupPost(keepGlyphNames=False)
    fb.font['head'].created = fb.font['head'].modified = 3849984000
    fb.font.recalcTimestamp = False
    ziel = APP / 'assets' / 'fonts' / 'PhosphorIcons-BitDM.ttf'
    fb.save(ziel)

    def z(v):
        return f'{v:.2f}'.rstrip('0').rstrip('.')

    zeilen = [
        '// Von tool/schrift/glas_zeichen.py geschrieben, nicht von Hand aendern.',
        '//',
        '// Je Zeichen das erste seiner vier Schriftzeichen (normal, mittel, halbfett, fett) und zu',
        '// jedem Breite und Hoehe seines Bildes in em. Formen: Phosphor Icons 2.0.8 (MIT).',
        '',
        'const glasZeichenTafel = <String, (int, List<double>)>{',
        *[f"  '{n}': (0x{c:X}, [{', '.join(z(v) for v in r)}])," for n, c, r in tafel],
        '};', '']
    (APP / 'lib' / 'oberflaeche' / 'glas_zeichen_tafel.dart').write_text(
        '\n'.join(zeilen), 'utf-8', newline='\n')
    print(f'{ziel.name}: {ziel.stat().st_size} Bytes, {len(PLAN)} Zeichen in 4 Gewichten, '
          f'SHA-256 {hashlib.sha256(ziel.read_bytes()).hexdigest()}')


if __name__ == '__main__':
    main()
