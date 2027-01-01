#!/usr/bin/env python3
"""webseite_bauen.py: baut die Startseite und die Themenseiten von bitdm.net.

    python deploy/webseite_bauen.py

Texte: deploy/webseite/inhalt.py, Aussehen: deploy/webseite/stil.css. Das Ergebnis liegt fertig in
website/ und wird mit eingecheckt; auf dem Server laeuft nichts davon. Vergleich, Datenschutz,
SideStore-Anleitung und so weiter kommen aus deploy/webseite/alt/. Nicht von hier: add und 404.

GOOGLE: Bei der Suche "BitDM" soll diese Seite vorn stehen. Darum bleiben Titel, Beschreibung und
JSON-LD der Startseite, und "BitDM" steht in der Ueberschrift (seit 25.10.2026, siehe dort).
"""
import json
import re
import subprocess
import sys
from pathlib import Path

HIER = Path(__file__).resolve().parent
WEB = HIER.parent / 'website'
sys.path.insert(0, str(HIER / 'webseite'))
from inhalt import GRUPPEN, SEITEN, WERTE, V  # noqa: E402
import bilder  # noqa: E402
import suche  # noqa: E402

STAND = '2026-12-29'
STIL = re.sub(r'\n+', '\n', re.sub(r'(?s)/\*.*?\*/', '', (HIER / 'webseite/stil.css').read_text('utf-8')))


def z(t, tag='span'):
    """Beide Sprachen. Ist der Text in beiden gleich, steht er einmal da."""
    if isinstance(t, str) or t[0] == t[1]:
        return t if isinstance(t, str) else t[0]
    return f'<{tag} class="de">{t[0]}</{tag}><{tag} class="en">{t[1]}</{tag}>'


SPRACHE = '''(function () {
  try { var l = localStorage.getItem('bitdm-lang'); } catch (e) {}
  if (l !== 'de' && l !== 'en') l = /^de/i.test((navigator.language || '')) ? 'de' : 'en';
  var r = document.documentElement;
  r.setAttribute('data-lang', l);
  r.setAttribute('lang', l);
%s})();'''
GERAET = '''  try {
    var ua = navigator.userAgent || '';
    var p = (navigator.userAgentData && navigator.userAgentData.platform) || '';
    var tippMac = /Macintosh/.test(ua) && navigator.maxTouchPoints > 1;   // iPad im Desktop-Modus
    var karte = /Android/i.test(ua + p) ? 'android' :
      /iPhone|iPad|iPod/.test(ua) || tippMac ? 'web' :
      /Windows/i.test(ua + p) ? 'windows' :
      /CrOS|Chrome OS/i.test(ua + p) ? 'chromeos' :
      /Macintosh|Mac OS X|macOS/i.test(ua + p) ? 'mac' :
      /Linux|X11/i.test(ua + p) ? 'linux' : '';
    if (karte) r.setAttribute('data-karte', karte);
  } catch (e) {}
  // Alte Spruenge auf der langen Startseite: die Abschnitte haben jetzt eigene Seiten.
  var neu = {'#faq': 'faq', '#grenzen': 'limits', '#desktop': 'devices', '#adresse': 'your-id', '#experimentell': 'drafts'}[location.hash];
  // "So geht es" auf den Vergleichsseiten: zur Anleitung fuer das eigene Geraet.
  if (location.hash === '#schritte') neu = 'install-' + ({web: 'iphone', chromeos: 'browser'}[karte] || karte || 'browser');
  if (neu) location.replace(neu + '.html');
'''
UMSCHALTER = '''(function () {
  'use strict';
  var root = document.documentElement, titel = document.querySelector('title');
  function setLang(l, merken) {
    root.setAttribute('data-lang', l);
    root.setAttribute('lang', l);
    document.title = titel.getAttribute('data-' + l) || document.title;
    document.querySelectorAll('[data-set-lang]').forEach(function (b) {
      b.setAttribute('aria-pressed', String(b.dataset.setLang === l));
    });
    // Gemerkt wird nur, was jemand selbst umschaltet (privacy.html sagt das zu).
    if (merken) { try { localStorage.setItem('bitdm-lang', l); } catch (e) {} }
  }
  document.querySelectorAll('[data-set-lang]').forEach(function (b) {
    b.addEventListener('click', function () { setLang(b.dataset.setLang, true); });
  });
  setLang(root.getAttribute('data-lang') === 'de' ? 'de' : 'en', false);
  // Auf grossen Schirmen ist Platz: Antworten gleich offen.
  if (window.matchMedia('(min-width:1120px)').matches) document.querySelectorAll('details').forEach(function (d) { d.open = true; });
  // Aus der Suche auf eine einzelne Frage: aufklappen.
  var ziel = location.hash.length > 1 && document.getElementById(location.hash.slice(1));
  if (ziel && ziel.tagName === 'DETAILS') { ziel.open = true; ziel.scrollIntoView({block: 'center'}); }
  // "Herunterladen" auf der Startseite fuehrt hierher mit #laden: Datei holen, Hilfe zeigen.
  var datei = document.querySelector('[data-laden]');
  if (datei && location.hash === '#laden') {
    history.replaceState(null, '', location.pathname);
    datei.click();
  }
})();'''


def kopf(datei, titel, besch, extra='', geraet=''):
    url = 'https://bitdm.net/' + ('' if datei == 'index' else datei + '.html')
    return f'''<!doctype html>
<html lang="en" data-lang="en">
<head>
<meta charset="utf-8">
<!-- Gebaut von deploy/webseite_bauen.py. Texte dort aendern, nicht hier. -->
<script>
{SPRACHE % geraet}
</script>
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title data-de="{titel[0]}" data-en="{titel[1]}">{titel[1]}</title>
<meta name="description" content="{besch}">
<link rel="canonical" href="{url}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="BitDM">
<meta property="og:url" content="{url}">
<meta property="og:title" content="{titel[1]}">
<meta property="og:description" content="{besch}">
<meta property="og:image" content="https://bitdm.net/bilder/vorschau-en.png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="BitDM: messenger without a phone number. On the right a chat in the app.">
<meta property="og:locale" content="en_US">
<meta property="og:locale:alternate" content="de_DE">
<meta name="twitter:card" content="summary_large_image">
<meta name="theme-color" content="#0b0c12">
<meta name="color-scheme" content="dark">
<meta name="robots" content="index,follow">
<link rel="icon" href="/favicon.ico?v=2" sizes="48x48">
<link rel="icon" href="/favicon.svg?v=2" type="image/svg+xml">
{extra}''' + rahmen()


# DATENSCHUTZ UND REGELN TRAGEN KEINE SPIELEREI: keine Suche, keine Sprueche, kein Chat. Die Lupe fuehrt
# dort zur Suche der Startseite.
SCHLANK = {'privacy', 'terms'}


def lupe(schlank=False):
    bild = pixel('suche') + pixel('suche').replace('"pixel"', '"pixel voll"')
    if schlank:
        return f'<a class="lupe" href="/#suche" aria-label="Suche / Search">{bild}</a>'
    return f'<button type="button" class="lupe" data-suche aria-label="Suche / Search">{bild}</button>'


def rahmen(schlank=False):
    return f'''<style>
{STIL}</style>
<noscript><style>.toggle,[data-suche]{{display:none!important}}</style></noscript>
</head>
<body>
<header class="bezel"><div class="wrap bezel-in">
  <a class="mark" href="/">BitDM</a>
  {lupe(schlank)}
  <a class="btn btn-primary" href="/#download">Download</a>
  <div class="toggle" role="group" aria-label="Sprache / Language">
    <button type="button" data-set-lang="de" aria-pressed="false">DE</button>
    <button type="button" data-set-lang="en" aria-pressed="true">EN</button>
  </div>
</div></header>
'''


def themen(hier=None, schlank=False):
    aus = []
    for k, name, mehr in GRUPPEN:
        links = [(d, s[1]) for d, s in SEITEN.items() if s[0] == k] + mehr
        aus.append(f'<div><span class="screen">{z(name)}</span>' + ''.join(
            ('<a href="/#suche">' + z(t) + '</a>' if schlank else '<button type="button" class="wort" data-suche>' + z(t) + '</button>') if d == 'suche' else
            f'<a href="/{d}.html"{" aria-current=page" if d == hier else ""}>{z(t)}</a>' for d, t in links) + '</div>')
    return '\n'.join(aus)


def fuss(mit_themen, schlank=False, chat=False, gross=False):
    r = [('privacy', ('Datenschutz', 'Privacy')), ('privacy.html#impressum', ('Impressum', 'Imprint')), ('terms', ('Nutzungsregeln', 'Rules of use')),
         ('https://github.com/Henner4746/BitDM', ('Quellcode', 'Source code')), ('https://www.youtube.com/@BitDM', 'YouTube'),
         ('what-bitdm-is-good-for', ('Wofür BitDM gut ist', 'What BitDM is good for')), ('messenger-without-phone-number', ('Messenger ohne Telefonnummer', 'Messenger without a phone number')),
         ('anonymous-messenger-without-account', ('Anonym, ohne Konto', 'Anonymous, no account')), ('drafts', ('Andere Entwürfe', 'Other designs'))]
    links = ''.join(f'<a href="{h if ":" in h else "/" + (h if "#" in h else h + ".html")}">{z(t)}</a>' for h, t in r)
    return f'''<footer><div class="wrap">
{'<nav class="themen" aria-label="BitDM">' + themen() + '</nav>' if mit_themen else ''}
<div class="recht">{links}<!--email_off--><a href="mailto:kontakt@bitdm.net">kontakt@bitdm.net</a><!--/email_off--></div>
<p class="klein">{z(('BitDM hatte noch kein unabhängiges Sicherheitsaudit. Die Bilder zeigen die echte App, alle Chats sind erfunden. Der Chat zum Ausprobieren auf der Startseite ist nachgebaut.', 'BitDM hasn’t had an independent security audit yet. The pictures show the real app, all chats are made up. The chat you can try on the home page is a replica.'))}</p>
</div></footer>
<script>
{UMSCHALTER}
</script>
{'<script>' + chr(10) + (HIER / 'webseite/bilder.js').read_text('utf-8') + '</script>' + chr(10) if gross else ''}{'' if schlank else suchfenster(chat)}
</body>
</html>
'''


KOPIEREN = '''(function () {
  if (!navigator.clipboard) return;
  document.querySelectorAll('[data-kopie]').forEach(function (k) {
    var ruhe = k.querySelector('.ruhe'), fertig = k.querySelector('.fertig'), uhr;
    k.style.display = '';
    k.addEventListener('click', function () {
      navigator.clipboard.writeText(k.dataset.kopie).then(function () {
        fertig.textContent = document.documentElement.lang === 'de' ? 'Kopiert' : 'Copied';
        ruhe.hidden = true; fertig.hidden = false;
        clearTimeout(uhr);
        uhr = setTimeout(function () { ruhe.hidden = false; fertig.hidden = true; fertig.textContent = ''; }, 2000);
      }, function () {});
    });
  });
})();'''


def anker(t):
    return re.sub(r'[^a-z0-9]+', '-', t[1].lower().replace('’', '')).strip('-')


def umweg(u):
    """Ein Knopf in einer Antwort, der weitere Schritte aufklappt. Bleibt auch auf grossen Schirmen zu (der
    gemeinsame Teil oeffnet dort alle details), denn hier wird ein Schutz abgeschaltet: nur, wer es will."""
    knopf, satz, schritte, warnung = u
    return (f'<details data-zu style="padding:0 0 18px;border:0"><summary class="btn" style="display:inline-flex;padding:0 22px">{z(knopf)}</summary>'
            f'<p style="padding:16px 0 6px">{z(satz)}</p><ol style="margin:0 0 12px;padding-left:1.4em;max-width:46em">' + ''.join(f'<li>{z(s)}</li>' for s in schritte)
            + f'</ol><p style="padding:0">{z(warnung)}</p></details>'
            "<script>document.addEventListener('DOMContentLoaded',function(){document.querySelectorAll('[data-zu]').forEach(function(d){d.open=false})})</script>")


def block(b):
    art, inhalt = b
    if art == 'fakten':
        return '<dl class="reihen">' + ''.join(f'<div><dt>{z(t)}</dt><dd>{z(x)}</dd></div>' for t, x in inhalt) + '</dl>'
    if art == 'schritte':
        return '<ol class="schritte">' + ''.join(f'<li><h3>{z(t)}</h3><p>{z(x)}</p></li>' for t, x in inhalt) + '</ol>'
    if art == 'tabelle':
        return '<table>' + ''.join(f'<tr><td>{z(t)}</td><td>{z(x)}</td></tr>' for t, x in inhalt) + '</table>'
    if art == 'details':
        return '<div class="antworten">' + ''.join(f'<details id="{anker(t)}"><summary>{z(t)}</summary><p>{z(x)}</p>{umweg(*u) if u else ""}</details>' for t, x, *u in inhalt) + '</div>'
    if art == 'suche':   # auch hier; sonst die Lupe neben Download, das Menue unter Hilfe, die 404 und die Taste /
        return f'<p class="dritter"><button type="button" class="wort" data-suche>{z(inhalt)}</button></p>'
    if art == 'nebenknoepfe':   # der Hauptweg steht darueber
        return block(('knoepfe', inhalt)).replace(' btn-primary', '')
    if art == 'knoepfe':
        aus = ''
        for i, (ziel, de, en, *p) in enumerate(inhalt):
            w = WERTE.get(ziel)
            aus += (f'<a class="btn{" btn-primary" if not i or p else ""}" href="{w[0] if w else ziel}"'
                    f'{" download" if w and ":" not in w[0] else ""}{" data-laden" if w and not i and ":" not in w[0] else ""}>{z((de, en))}{"<span>" + w[1] + "</span>" if w else ""}</a>')
        # Mac und Linux kommen von einem Dritten: das steht da, und es laedt erst auf einen eigenen Klick.
        dritter = any(':' in WERTE[x[0]][0] for x in inhalt if x[0] in WERTE)
        return f'<div class="tun">{aus}</div>' + (f'<p class="dritter">{z(("Die Datei kommt direkt von GitHub.", "The file comes straight from GitHub."))}</p>' if dritter else '')
    if art == 'befehl':
        # Stil und Skript nur hier: im gemeinsamen Teil aenderte sich sonst jede Seite, auch der Vergleich.
        satz, befehl = inhalt
        return (f'<p class="dritter" style="margin:0 0 12px">{z(satz)}</p>'
                f'<div class="tun"><code style="display:flex;align-items:center;min-height:48px;padding:0 18px;border-radius:8px;background:var(--panel-2);color:var(--ink);font-size:15px;user-select:all">{befehl}</code>'
                f'<button type="button" class="btn btn-primary" style="display:none;cursor:pointer;min-width:190px" data-kopie="{befehl}"><span class="ruhe">{z(("Befehl kopieren", "Copy command"))}</span><span class="fertig" role="status" hidden></span></button></div>'
                f'<script>\n{KOPIEREN}\n</script>')
    if art == 'entwuerfe':
        e = [('kein-anschluss', 'Kein Anschluss'), ('tischtuch', 'Tischtuch'), ('klappscheiben', 'Klappscheiben'), ('funkstille', 'Funkstille'), ('nummernfeld', 'Nummernfeld'), ('wanderkarte', 'Wanderkarte')]
        return '<ul class="entwuerfe">' + ''.join(f'<li><a href="experimentell/{d}/index.html"><img src="bilder/experimentell/{d}.webp" width="480" height="300" alt="" loading="lazy">{n}</a></li>' for d, n in e) + '</ul>'
    raise SystemExit(art)


def schuss(name, breit, mittel=False):
    """Ein Bild der App mit Unterschrift, ein Klick macht es gross (webseite/bilder.js). [breit]: wie breit es dasteht (sizes)."""
    b, h = bilder.masse(name)
    u = bilder.NAMEN[name]
    mitte = ' {}-mittel.webp 540w,' if mittel else ''   # nur fuer die Startseite: spart auf feinen Schirmen ein Drittel
    aus = ''
    for sp, text, alt in (('de', u[0], 'BitDM-Bildschirmfoto: '), ('en', u[1], 'BitDM screenshot: ')):
        d = f'/bilder/app/{name}-{sp}'
        aus += (f'<a class="{sp}" href="{d}.webp" data-b="{b}" data-h="{h}" data-text="{text}"><img src="{d}-klein.webp" srcset="{d}-klein.webp {b // 2}w,{mitte.format(d)} {d}.webp {b}w" sizes="{breit}"'
                f' width="{b // 2}" height="{h // 2}" loading="lazy" decoding="async" alt="{alt}{text}"></a>')
    return f'<figure class="schuss{" quer" if bilder.quer(name) else ""}">{aus}<figcaption>{z(u)}</figcaption></figure>'


def schuesse(namen):
    return '<div class="schuesse">' + ''.join(schuss(n, '(min-width:1280px) 230px, (min-width:640px) 260px, 42vw' if not bilder.quer(n) else '(min-width:1280px) 480px, 88vw') for n in namen) + '</div>'


def teile():
    """Die Bilder. Fast alle kommen aus der App selbst (webseite/bilder.py). GEZEICHNET SIND NUR der Chat
    zum Ausprobieren auf der Startseite und zwei Skizzen: was der Server sieht, und der geteilte Schirm."""
    direkt = f'<span class="direkt">{z(("Direkt", "Direct"))}</span>'
    b = lambda t, f, ich='': f'<div class="blase{ich}">{z(t)}<div class="blase-fuss">{f}</div></div>'
    ja = '<span class="haken">✓✓</span>'
    karte = lambda datei, a, art='': ''.join(f'<img class="{x}{art}" src="/bilder/app/{datei}-{x}.webp" width="720" height="410" loading="lazy" alt="{y}">' for x, y in zip(('de', 'en'), a))
    panik = '<div class="sperrbild">' + karte('karte-panik', ('Der Sperrbildschirm von BitDM mit einem eingetippten Wort', 'The BitDM lock screen with a word typed in')) + karte('karte-nach-panik', ('BitDM danach: wie frisch installiert', 'BitDM afterwards: as if freshly installed'), ' nach') + '</div>'
    server = '<div class="app"><div class="sicht"><span class="app-unter">' + z(('Auf deinem Gerät', 'On your device')) + '</span><p>' + z(('Wir sind an der Hütte. Wo seid ihr?', 'We’re at the hut. Where are you?')) + '</p></div><div class="sicht"><span class="app-unter">' + z(('Auf dem Server', 'On the server')) + '</span><p class="salat">MwohBWtsemNtem5nYnFqbmZjaXlsd2txNTJlYmd5ZXJtMzNsY2U2cnBkbG1iN2p6YWg3c2hncXJlbGt2EiEF3pNcRq9yTfMoeGJ1aVdrTjhLcVp4RGZXbUxvUXlUZzAaMwohBW…</p></div></div>'
    schirm = '<div class="schirm" aria-hidden="true"><span></span><span></span><b>' + z(('Hier ist BitDM offen. Die anderen sehen nichts.', 'BitDM is open here. The others see nothing.')) + '</b></div>'
    B = {'start-panik': panik, 'what-the-server-sees': server,
         'start-pruefnummer': karte('karte-pruefnummer', ('Die Prüfnummer eines Kontakts in BitDM', 'The safety number of a contact in BitDM')),
         'start-nah': karte('karte-ohne-internet', ('Ein Chat über Bluetooth, jede Nachricht trägt die Marke Direkt', 'A chat over Bluetooth, every message is marked Direct')),
         'start-datei': karte('karte-datei', ('Ein Film mit 4,2 GB kommt gerade an', 'A 4.2 GB film is arriving'))}
    B |= {seite: schuesse(namen) for seite, namen in bilder.SEITENBILDER.items()}
    B['screenshot-protection'] = schirm + B['screenshot-protection']
    return b, ja, direkt, B


# Kleine Zeichen aus Punkten, passend zur Schrift Doto. Selbst gezeichnet.
PIXEL = {
    'suche': '..####... .#....#.. #......#. #......#. #......#. .#....#.. ..####... ......##. .......##',
    'what-the-server-sees': '..#####.. .#.....#. #..###..# #..###..# #..###..# .#.....#. ..#####..',
    'twelve-words': '##.###### ......... ##.###### ......... ##.###### ......... ##.######',
    'groups': '.##...##. .##...##. ......... ####.#### ####.#### ####.####',
    'devices': '#######.### #.....#.#.# #.....#.#.# #.....#.#.# #######.#.# ...#....#.# .#####..###',
    'screenshot-protection': '#.#.#.#.# ......... #.......# ......... #.......# ......... #.#.#.#.#',
}


def pixel(name):
    zeilen = PIXEL[name].split()
    b, h = len(zeilen[0]), len(zeilen)
    oben = (b - h) / 2   # quadratisch, senkrecht mittig
    punkte = ''.join(f'M{x} {y + oben:g}h.82v.82h-.82z' for y, r in enumerate(zeilen) for x, p in enumerate(r) if p == '#')
    return f'<svg class="pixel" viewBox="0 0 {b} {b}" aria-hidden="true"><path d="{punkte}"/></svg>'


def themenseite(datei, s):
    _, _, h1, lead, besch, bloecke = s
    bild = teile()[3].get(datei, '')
    if bild:
        bild = f'<div class="display gb themenbild"{"" if "<img" in bild else " aria-hidden=true"}>{bild}</div>\n'
    holen = datei.startswith('install-')   # am Handy erst der Knopf zum Herunterladen, dann das Bild
    marke = lambda t: t if 'BitDM' in t or 'bitdm' in t else f'{t} | BitDM'
    return (kopf(datei, tuple(marke(t) for t in h1), besch)
            + f'<div class="wrap seite">\n<main class="inhalt{" mit-bild" if bild else ""}"><div class="oben"><h1>{z(h1)}</h1><p class="lead">{z(lead)}</p></div>\n'
            + ('' if holen else bild) + '<div class="text">' + '\n'.join(map(block, bloecke)) + '</div>' + (bild if holen else '')
            + f'</main>\n<nav class="themen" aria-label="BitDM">{themen(datei)}</nav>\n</div>\n' + fuss(False, gross='schuss' in bild))


def start():
    quelle = (HIER / 'webseite/suchmaschinen.json').read_text('utf-8')
    quelle, n = re.subn(r'("softwareVersion": ")[^"]+', rf'\g<1>{V}', quelle)
    assert n == 1
    ld = f'<script type="application/ld+json">\n{quelle}</script>\n'
    muster = ''.join(f'<i style="background:#{f}"></i>' for f in '9184d9 b5abfc 796cbf b5abfc 5d5294 796cbf 796cbf 5d5294 2b2d3a'.split())
    b, ja, direkt, B = teile()
    chat = f'''<figure class="display held-chat"><figcaption class="screen">{z(('Ein Chat in der App', 'A chat in the app'))}</figcaption>
<div class="app"><div class="app-kopf"><span class="app-knopf" aria-hidden="true">‹</span><span class="app-ident" aria-hidden="true">{muster}</span><span class="app-wer"><span class="app-id">Mara</span><span class="app-unter">UBLF…5DR5</span><span class="app-unter">{z(('Verschlüsselt · Details', 'Encrypted · Details'))}</span></span><span class="app-knopf" aria-hidden="true"><svg viewBox="0 0 16 16" width="13" height="13" fill="none" stroke="currentColor"><circle cx="8" cy="8" r="6.4"/><path d="M8 4v4h3.4"/></svg></span><span class="app-knopf app-info" aria-hidden="true">i</span></div>
<div class="app-verlauf"><p class="app-hinweis">{z(('Screenshot-Schutz aktiv · Ende-zu-Ende verschlüsselt', 'Screenshot protection on · End-to-end encrypted'))}</p><p class="app-tag">{z(('Heute', 'Today'))}</p>
{b(('Wir sind an der Hütte. Wo seid ihr?', 'We’re at the hut. Where are you?'), '14:02')}
{b(('Noch eine halbe Stunde. Ab hier gibt es kaum Netz.', 'Half an hour to go. Barely any signal from here on.'), '14:03' + ja, ' ich')}
{b(('Wir sehen euch schon vom Fenster aus.', 'We can already see you from the window.'), direkt + '14:29')}
{b(('Die Suppe steht auf dem Tisch.', 'The soup is on the table.'), direkt + '14:29')}</div>
<form class="app-eingabe"><span class="app-plus" aria-hidden="true">+</span><input class="app-feld" type="text" readonly maxlength="140" autocomplete="off" enterkeyhint="send" aria-label="Nachricht an Mara, nur zum Ausprobieren / Message to Mara, just to try" data-de="Sind gleich da!" data-en="Almost there!" value="Almost there!"><button class="app-pfeil" aria-label="Senden / Send"><svg viewBox="0 0 18 16" width="18" height="16"><path d="M0 0 18 8 0 16 5.4 8z"/></svg></button></form>
<div class="app-blatt" role="dialog" aria-label="BitDM" tabindex="-1" hidden><i></i><strong>{z(('Probier lieber die echte App', 'Better try the real app'))}</strong><p>{z(('Das hier ist nur ein Bild zum Spielen. Mara bekommt deine Nachricht nicht, und wir auch nicht.', 'This is just a picture to play with. Mara won’t get your message, and neither will we.'))}</p><div class="wege"></div><button type="button" class="weiter">{z(('Weiter hier spielen', 'Keep playing here'))}</button></div></div></figure>'''
    gruende = [(('Nur ihr könnt mitlesen', 'Only you can read it'), ('Jede Nachricht ist Ende-zu-Ende verschlüsselt. Auch unser Server kann sie nicht lesen.', 'Every message is end-to-end encrypted. Even our server can’t read it.'), B['start-pruefnummer'], 'encryption'),
               (('Schreiben ohne Internet', 'Messaging without internet'), ('Zwei Android-Handys in der Nähe schreiben sich direkt über Bluetooth.', 'Two Android phones close together message each other over Bluetooth.'), B['start-nah'], 'messaging-without-internet-bluetooth'),
               (('Dateien bis 5 GB', 'Files up to 5 GB'), ('Auch der ganze Urlaubsfilm kommt verschlüsselt an.', 'Even the whole holiday film arrives encrypted.'), B['start-datei'], 'large-files'),
               (('Panik-Wort', 'Panic word'), ('Ein geheimes Wort beim Entsperren löscht deine lokalen BitDM-Daten. Sonst nichts.', 'A secret word at unlock erases your local BitDM data. Nothing else.'), B['start-panik'], 'panic-word')]
    g = '\n'.join(f'<li><div class="display gb"{"" if "<img" in x else " aria-hidden=true"}>{x}</div><h2>{z(t)}</h2><p>{z(p)}</p><a class="mehr" href="{d}.html" aria-label="Mehr dazu / More: {t[0]} / {t[1]}">{z(("Mehr dazu ›", "More ›"))}</a></li>' for t, p, x, d in gruende)
    dl = lambda f, seite, de, en: f'<span class="held-dl" data-fuer="{f}"><a class="btn btn-primary" href="{seite}">{z((de, en))}</a>'
    aus = lambda p=False: f'<a class="btn{" btn-primary" if p else ""}" href="/app/">{z(("Im Browser ausprobieren", "Try it in the browser"))}</a></span>'
    knoepfe = (dl('android', 'install-android.html#laden', 'Für Android herunterladen', 'Download for Android') + aus()
               + dl('windows', 'install-windows.html', 'Für Windows herunterladen', 'Download for Windows') + aus()
               + dl('mac', 'install-mac.html', 'Für den Mac herunterladen', 'Download for Mac') + aus()
               + dl('linux', 'install-linux.html', 'Für Linux herunterladen', 'Download for Linux') + aus()
               + dl('web', 'install-iphone.html', 'Auf dem iPhone einrichten', 'Set up on iPhone') + f'<a class="nebenweg" href="/iphone/">{z(("Experimentelle iOS-App für Fortgeschrittene", "Experimental iOS app for advanced users"))}</a></span>'
               + '<span class="held-dl" data-fuer="chromeos">' + aus(True))
    # MEHR INFO NUR BEI GENUG PLATZ: auf schmalen Schirmen fuehren die Themen im Fuss dorthin.
    gut = [(('Was der Server sieht', 'What the server sees'), ('Wer wann wem schreibt, aber nie was.', 'Who writes to whom and when, but never what.'), 'what-the-server-sees'),
           (('Zwölf Wörter', 'Twelve words'), ('Sie bringen deine ID auf jedes neue Gerät. Schreib sie auf Papier.', 'They bring your ID to any new device. Write them on paper.'), 'twelve-words'),
           (('Gruppen bis 20', 'Groups of up to 20'), ('Mit Umfragen, Fotos und selbstlöschenden Nachrichten. Keine Anrufe.', 'With polls, photos and disappearing messages. No calls.'), 'groups'),
           (('Bis zu fünf Geräte', 'Up to five devices'), ('Handy, PC und Browser mit derselben ID.', 'Phone, PC and browser with the same ID.'), 'devices'),
           (('Unsichtbar beim Teilen', 'Hidden when sharing'), ('In Discord, OBS und Teams fehlt das BitDM-Fenster.', 'Discord, OBS and Teams don’t show the BitDM window.'), 'screenshot-protection')]
    info = ''.join(f'<li><a href="{d}.html">{pixel(d)}<div><h3>{z(t)}</h3><p>{z(p)}</p></div></a></li>' for t, p, d in gut)
    holen = [('android', ('Android', 'Android'), (f'ab Android 9 · {WERTE["apk"][1]}', f'Android 9+ · {WERTE["apk"][1]}')), ('iphone', ('iPhone', 'iPhone'), ('läuft in Safari', 'runs in Safari')), ('windows', ('Windows', 'Windows'), (f'64 Bit · {WERTE["exe"][1]}', f'64-bit · {WERTE["exe"][1]}')),
             ('mac', ('Mac', 'Mac'), (f'ab macOS 12 · {WERTE["dmg"][1]}', f'macOS 12+ · {WERTE["dmg"][1]}')), ('linux', ('Linux', 'Linux'), (f'64 Bit · {WERTE["tar"][1]}', f'64-bit · {WERTE["tar"][1]}')), ('browser', ('Browser', 'Browser'), ('ohne Installation', 'nothing to install'))]
    h = ''.join(f'<li><a href="install-{d}.html">{z(t)}<small>{z(x)}</small></a></li>' for d, t, x in holen)
    reihe = ''.join(schuss(n, '(min-width:1600px) 210px, (min-width:1120px) 16vw, (min-width:640px) 23vw, 44vw', True) for n in bilder.START)
    # Wohin die drei Woerter fuehren: eigene kurze Seiten, nur der Quellcode liegt woanders.
    fakten = (f'<li><a href="free.html">{z(("Kostenlos", "Free"))}</a></li>'
              f'<li><a href="https://github.com/Henner4746/BitDM" target="_blank" rel="noopener noreferrer">{z(("Quelloffen", "Open source"))}</a></li>'
              f'<li><a href="made-in-germany.html">{z(("Aus Deutschland", "Made in Germany"))}</a></li>')
    t = 'BitDM: encrypted messenger, no phone number, no account'
    return kopf('index', ('BitDM: Messenger ohne Telefonnummer, ohne Konto', t),
                'BitDM: no account, no phone number. An end-to-end encrypted messenger that also works over Bluetooth without internet. Free and open source.', ld, GERAET) + f'''<main id="top">
<div class="wrap start">
<section class="held"><div>
<h1><span class="screen">{z(('BitDM: Messenger ohne Telefonnummer', 'BitDM: messenger without a phone number'))}</span>
<span>{z(('Deine Nachrichten', 'Your messages'))}<i class="dp">.</i></span><span>{z(('Deine Identität', 'Your identity'))}<i class="dp">.</i></span></h1>
<p class="held-lede">{z(('BitDM ist ein verschlüsselter Messenger ohne Telefonnummer, Registrierung und Werbung.', 'BitDM is an encrypted messenger without a phone number, sign-up or ads.'))}</p>
<div class="zwei">{knoepfe}</div>
<ul class="held-fakten">{fakten}</ul>
</div>
{chat}
</section>
<ul class="gruende">
{g}
</ul>
</div>
<ul class="wrap gut">{info}</ul>
<section class="wrap ansehen"><h2>{z(('So sieht BitDM aus', 'What BitDM looks like'))}</h2><div class="reihe">{reihe}</div><a class="mehr" href="/screenshots.html">{z(('Alle Bilder ›', 'All screenshots ›'))}</a></section>
<section class="wrap holen" id="download"><h2>{z(('BitDM herunterladen', 'Download BitDM'))}</h2><ul>{h}</ul></section>
<p class="wrap" style="margin-top:16px;font-size:15px"><a href="code-signing.html">Code signing policy</a></p>
</main>
''' + fuss(True, chat=True, gross=True)


def bilderseite():
    """screenshots.html: alle Bilder, auf breiten Schirmen acht nebeneinander."""
    h1 = ('So sieht BitDM aus', 'What BitDM looks like')
    teil = ''
    for titel, spalten, liste in bilder.ABSCHNITTE:
        breit = ('(min-width:1120px) 31vw, (min-width:640px) 46vw, 92vw' if bilder.quer(liste[0][0]) else
                 '(min-width:1600px) 210px, (min-width:1120px) 16vw, (min-width:640px) 23vw, 44vw')
        teil += (f'<section class="s{spalten}" id="{anker(titel)}"><h2>{z(titel)}</h2><div class="reihe">'
                 + ''.join(schuss(n, breit) for n, _ in liste) + '</div></section>\n')
    spruenge = ''.join(f'<a href="#{anker(t)}">{z(t)}</a>' for t, _, _ in bilder.ABSCHNITTE)
    return (kopf('screenshots', ('Bilder aus der App | BitDM', 'Screenshots | BitDM'),
                 'Screenshots of BitDM: chats, groups, app lock, panic word, messaging over Bluetooth, and every theme on phone, tablet and PC.')
            + f'<main class="wrap galerie"><header><h1>{z(h1)}</h1><p class="lead">{z(("Echte Bilder aus der App. Namen und Chats sind erfunden.", "Real screenshots of the app. Names and chats are made up."))}</p>'
              f'<nav class="spruenge" aria-label="{"Abschnitte / Sections"}">{spruenge}</nav></header>\n{teil}</main>\n' + fuss(True, gross=True))


ALT = {'iphone-index': ('iphone/index', 'install-iphone'), 'vs': ('vs', 'vs'), 'docs': ('docs', 'docs'), 'privacy': ('privacy', None), 'terms': ('terms', None), 'what-bitdm-is-good-for': ('what-bitdm-is-good-for', None),
       'messenger-without-phone-number': ('messenger-without-phone-number', None), 'anonymous-messenger-without-account': ('anonymous-messenger-without-account', None)}


def alte_seite(name, hier):
    """Vergleich, Datenschutz und so weiter: Texte unveraendert aus webseite/alt/, nur in den neuen Rahmen gesetzt."""
    kopfteil, inhalt = (HIER / f'webseite/alt/{name}.html').read_text('utf-8').split('\n<!-- INHALT -->\n')
    # <!-- BILDER name name --> wird zu Bildern der App (webseite/bilder.py).
    inhalt, gross = re.subn(r'<!-- BILDER ([\w -]+?) -->', lambda m: schuesse(m[1].split()), inhalt)
    # KURZE ABSCHNITTE STEHEN ZU ZWEIT NEBENEINANDER, lange ueber die volle Breite in zwei Spalten.
    teile_ = re.split(r'(?=<section\b)', inhalt)
    def kurz(t):
        ohne = re.sub(r'(?s)<(\w+)[^>]*class="(?:[\w-]+ )*en"[^>]*>.*?</\1>|<!--.*?-->|<[^>]+>', ' ', t)
        return len(ohne.split()) < 95 and '<table' not in t and '<img' not in t and '<pre' not in t
    art, i = [''] * len(teile_), 1
    while i < len(teile_):
        if i + 1 < len(teile_) and kurz(teile_[i]) and kurz(teile_[i + 1]):
            art[i] = art[i + 1] = 'halb'
            i += 2
        else:
            art[i] = 'knapp' if kurz(teile_[i]) else 'voll'
            i += 1
    for n in range(1, len(teile_)):
        teile_[n] = re.sub(r'<section\b(?: class="([^"]*)")?', lambda m: f'<section class="{((m[1] or "") + " " + art[n]).strip()}"', teile_[n], count=1)
    return (f'''<!doctype html>
<html lang="en" data-lang="en">
<head>
<meta charset="utf-8">
<!-- Gebaut von deploy/webseite_bauen.py aus webseite/alt/{name}.html. Texte dort aendern, nicht hier. -->
<script>
{SPRACHE % ''}
</script>
{kopfteil}
''' + rahmen(name in SCHLANK) + f'<div class="wrap seite">\n<main class="inhalt alt">\n' + ''.join(teile_) + f'</main>\n<nav class="themen" aria-label="BitDM">{themen(hier, name in SCHLANK)}</nav>\n</div>\n' + fuss(False, name in SCHLANK, gross=gross > 0))


FAQ_WORTE = {'What does BitDM cost?': ['kosten'], 'Who is behind it?': ['kosten'], 'Can my friends join?': ['finden'], 'Does BitDM work on several devices?': ['mehrere'],
             'Has BitDM been audited?': ['grenzen'], 'Why do messages sometimes arrive late?': ['hintergrund', 'wartet'], 'What do the ticks mean?': ['haken'],
             'How do I get rid of someone?': ['nerven'], 'How do I delete everything?': ['alles']}


def notlage():
    muster = [m for m in (HIER / 'webseite/notlage.txt').read_text('utf-8').splitlines() if m and not m.startswith('#')]
    return (HIER / 'webseite/notlage.js').read_text('utf-8').replace('__MUSTER__', json.dumps(muster))


def suchfenster(chat=False):
    """Steckt in jeder Seite, denn der Server erlaubt kein Nachladen; gelesen wird es erst beim Oeffnen."""
    ohne = lambda t: re.sub(r'\s+', ' ', re.sub(r'<[^>]+>', ' ', t)).strip()
    beide = lambda t: [ohne(t), ohne(t)] if isinstance(t, str) else [ohne(t[0]), ohne(t[1])]
    seiten = []
    for d, (listen, de, en) in suche.SEITEN_WORTE.items():
        _, kurz, h1, lead, *_ = SEITEN[d]
        seiten.append({'u': f'/{d}.html', 't': beide(h1), 'l': beide(lead), 'w': [f'{k} {x}' for k, x in zip(beide(kurz), suche.worte(listen, de, en))]})
    for t, x in dict(b for b in SEITEN['faq'][5] if b[0] == 'details')['details']:
        seiten.append({'u': '/faq.html#' + anker(t), 't': beide(t), 'l': beide(x), 'w': suche.worte(FAQ_WORTE.get(t[1], []))})
    for u, t, l, de, en in suche.WEITERE:
        seiten.append({'u': '/' + u, 't': list(t), 'l': list(l), 'w': [de, en]})
    daten = {'feld': ['Was suchst du?', 'What are you looking for?'], 'nichts': ['Nichts gefunden. Versuch ein einzelnes Wort, etwa „Passwort“.', 'Nothing found. Try a single word, such as “password”.'], 'fuell': suche.FUELL, 'seiten': seiten}
    return f'''<dialog id="suche" aria-label="Suche / Search"><canvas aria-hidden="true"></canvas>
<div class="tafel-suche"><h2>{z(('Suche', 'Search'))}</h2><button type="button" class="zu" aria-label="Schließen / Close"><svg viewBox="0 0 14 14" width="14" height="14" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M1 1l12 12M13 1 1 13"/></svg></button>
<form role="search" class="feld"><input id="suchfeld" type="search" autocomplete="off" autocapitalize="off" spellcheck="false" enterkeyhint="search" aria-label="Suche / Search"></form>
<ul id="treffer" aria-live="polite"></ul></div></dialog>
<script type="application/json" id="suchdaten">{json.dumps(daten, ensure_ascii=False, separators=(',', ':')).replace('<', chr(92) + 'u003c')}</script>
<script>
{notlage()}{(HIER / 'webseite/suche.js').read_text('utf-8')}</script>
<script>
{''.join((HIER / f'webseite/{n}.js').read_text('utf-8') for n in (['flug', 'chat', 'spiel'] if chat else []) + ['ostereier'])}</script>'''


def pruefe_bilder():
    """Jedes Bild auf einer Seite gibt es, und git nimmt es mit: am 28.12.2026 lagen 302 Bilder nur hier,
    weil eine Zeile in website/.gitignore ihren Ordner ausblendete."""
    namen = set()
    for seite in WEB.glob('*.html'):
        for m in re.findall(r'(?:src|href|content|srcset|data-gross)="((?:https://bitdm\.net)?/?bilder/[^" ]+)', seite.read_text('utf-8')):
            namen.add(m.replace('https://bitdm.net', '').lstrip('/').split('?')[0])
    fehlt = [n for n in sorted(namen) if not (WEB / n).is_file()]
    aus = subprocess.run(['git', 'check-ignore', '--no-index', '--stdin'], cwd=WEB, input='\n'.join(sorted(namen)), text=True, capture_output=True).stdout.split()
    if fehlt or aus:
        raise SystemExit(f'Bilder fehlen: {fehlt[:5]}  Von git ausgeblendet: {aus[:5]}')
    print(len(namen), 'Bilder auf den Seiten, alle da')


def main():
    for n, (ziel, hier) in ALT.items():
        (WEB / f'{ziel}.html').write_text(alte_seite(n, hier), 'utf-8', newline='\n')
    (WEB / 'index.html').write_text(start(), 'utf-8', newline='\n')
    for d, s in SEITEN.items():
        (WEB / f'{d}.html').write_text(themenseite(d, s), 'utf-8', newline='\n')
    (WEB / 'screenshots.html').write_text(bilderseite(), 'utf-8', newline='\n')
    karte = (WEB / 'sitemap.xml').read_text('utf-8')
    for d in [*SEITEN, 'screenshots']:
        u = f'https://bitdm.net/{d}.html'
        zeile = f'  <url><loc>{u}</loc><lastmod>{STAND}</lastmod></url>\n'
        karte = re.sub(rf'  <url><loc>{re.escape(u)}</loc>.*?\n', zeile, karte) if u in karte else karte.replace('</urlset>', zeile + '</urlset>')
    karte = re.sub(r'(<loc>https://bitdm\.net/</loc><lastmod>)[\d-]+', rf'\g<1>{STAND}', karte)
    (WEB / 'sitemap.xml').write_text(karte, 'utf-8', newline='\n')
    pruefe_bilder()
    subprocess.run([sys.executable, str(HIER / 'webseite_skripte.py'), str(WEB)], check=True)
    print(len(SEITEN) + 2 + len(ALT), 'Seiten gebaut, Version', V)


if __name__ == '__main__':
    main()
