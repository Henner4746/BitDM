#!/usr/bin/env python3
"""vorschau.py: das Bild, das beim Teilen eines Links auf bitdm.net erscheint (1200 x 630).

    python deploy/webseite/vorschau.py        (braucht playwright mit Chromium und Pillow)

Die Telefone darin sind die echten Bilder aus website/bilder/app (bilder_neu.sh). Nach jedem neuen
Bildlauf noch einmal aufrufen.
"""
import io
from pathlib import Path

from PIL import Image
from playwright.sync_api import sync_playwright

WEB = Path(__file__).resolve().parents[2] / 'website'
TEXT = {
    'de': ('MESSENGER OHNE<br>TELEFONNUMMER', 'Kostenlos · Quelloffen<br>Aus Deutschland'),
    'en': ('MESSENGER<br>WITHOUT A PHONE<br>NUMBER', 'Free · Open source<br>Made in Germany'),
}
SEITE = '''<!doctype html><meta charset="utf-8"><style>
@font-face{{font-family:Doto;src:url({web}/fonts/Doto.woff2);font-weight:100 900}}
@font-face{{font-family:Chivo;src:url({web}/fonts/ChivoMono.woff2);font-weight:100 900}}
*{{box-sizing:border-box;margin:0}}
body{{width:1200px;height:630px;overflow:hidden;position:relative;color:#f3f5fe;
 background:radial-gradient(circle,#22253a 1px,transparent 1.4px) 0 0/16px 16px,linear-gradient(180deg,#101220,#0a0b10)}}
div{{position:absolute;left:64px;top:136px}}
b{{display:block;font:800 50px/1 Doto;color:#b5abfc;margin-bottom:30px}}
h1{{font:800 60px/62px Doto}}
p{{font:600 23px/35px Chivo;color:#cfd3e5;margin-top:32px}}
img{{position:absolute;width:258px;border-radius:26px;border:1px solid #3f424d;box-shadow:0 24px 60px #000a}}
</style><div><b>BITDM</b><h1>{titel}</h1><p>{unten}</p></div>
<img src="{web}/bilder/app/chatliste-{s}.webp" style="left:632px;top:48px">
<img src="{web}/bilder/app/umfrage-{s}.webp" style="left:910px;top:84px">'''


def main():
    with sync_playwright() as p:
        b = p.chromium.launch()
        for s, (titel, unten) in TEXT.items():
            seite = b.new_page(viewport={'width': 1200, 'height': 630})
            html = WEB / f'.vorschau-{s}.html'
            html.write_text(SEITE.format(web=WEB.as_uri(), titel=titel, unten=unten, s=s), 'utf-8')
            try:
                seite.goto(html.as_uri())
                seite.evaluate('document.fonts.ready')
                fehlt = seite.evaluate('[...document.images].filter(i => !i.naturalWidth).map(i => i.src)')
                assert not fehlt, fehlt
                roh = seite.screenshot()
            finally:
                html.unlink()
            bild = Image.open(io.BytesIO(roh)).convert('RGB')
            ziel = WEB / f'bilder/vorschau-{s}.png'
            bild.save(ziel, optimize=True)
            print(ziel.name, ziel.stat().st_size)
        b.close()


if __name__ == '__main__':
    main()
