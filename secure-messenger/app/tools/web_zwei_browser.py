#!/usr/bin/env python3
"""web_zwei_browser.py — zwei Browser schreiben sich ueber die Web-Fassung.

    python tools/web_zwei_browser.py dienste  <arbeitsordner> <web-ordner>
    python tools/web_zwei_browser.py lauf     <arbeitsordner> [chromium|firefox|webkit]

`dienste` stellt alles auf diesen Rechner und bleibt stehen: Relay, Zwischenlager,
push_bote.py, einen nachgestellten Push-Dienst und davor nginx mit den Zeilen AUS
UNSEREN ANLEITUNGEN (deploy/README.md, deploy/webapp/README.md): dieselbe CSP,
dasselbe CORS. Was hier geht, geht mit der Anleitung auch dort. NIE DER ECHTE
RELAY: die Web-Fassung muss mit
    --dart-define=BITDM_RELAY=http://localhost:8721
    --dart-define=BITDM_LAGER=http://localhost:8722
gebaut sein, sonst haelt der Lauf an. Mit BITDM_PORT=8921 (bei beiden) laeuft ein
zweiter Aufbau daneben; der Bau braucht dann 8921 und 8922.

`lauf` faehrt Anna und Ben: anlegen, Kontakt, Fotos (mit Ort darin), Dateien ueber
mehrere Stuecke, speichern, neu laden, Meldungen, Browser-Push, Sicherung, alles
loeschen, aus der Sicherung zurueckholen.
Bilder und Bericht liegen danach im Arbeitsordner.

Braucht: `dienste` docker (nginx:stable-alpine) und server/requirements.txt +
requirements-bote.txt; `lauf` Playwright, am einfachsten aus dessen Bild:
    docker run --rm --network host --ipc host -v <repo>:/r -v <arbeit>:/a \\
        mcr.microsoft.com/playwright/python:v1.66.1-noble \\
        bash -c "pip install -q playwright==1.66.1; python /r/app/tools/web_zwei_browser.py lauf /a chromium"

FIREFOX braucht eine frische Fassung: die 142 aus Playwright 1.56 stuerzt mittendrin
ab, die 162 aus 1.66.1 nicht. Mit BITDM_ECHT=1 (bei `dienste` und `lauf`) geht der
Anstoss dort ueber den echten Dienst von Mozilla. In Chrome ist der Push-Dienst
nachgestellt, und WebKit laesst im Test gar keine Meldungen zu. WebKit ist der Kern
von Safari, aber KEIN IPHONE; was dort gilt, zeigt nur eines.
"""

from __future__ import annotations

import base64
import hashlib
import json
import os
import re
import secrets
import shutil
import signal
import sqlite3
import struct
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

APP = Path(__file__).resolve().parent.parent
SERVER = APP.parent / "server"
DEPLOY = APP.parent / "deploy"
# BITDM_ECHT=1 bei `dienste` UND `lauf firefox`: der Bote spricht mit dem echten
# Dienst von Mozilla statt mit dem nachgestellten.
ECHT = os.environ.get("BITDM_ECHT") == "1"

# BITDM_KURZ=1: nur Meldungen und Stoerungen in Chrome, zum schnellen Nachsehen.
KURZ = os.environ.get("BITDM_KURZ") == "1"

# BITDM_NEU=<ordner> bei `lauf`: `dienste` steht mit einer AELTEREN Web-Fassung, und
# mitten im Lauf kommt diese hier an ihre Stelle. Wer schon da war, muss alles behalten.
NEU = os.environ.get("BITDM_NEU")

# BITDM_NUR=push: nur der Wechsel der Identitaet bei eingeschaltetem Browser-Push.
# BITDM_NUR=tasten: nur Tab-Weg, Doppelklick und die Liste "Markiert".
# BITDM_NUR=einstellungen: jede Gruppe, Suche, Zurueck, Neuladen, Tab, Sperren; breit und schmal.
NUR = os.environ.get("BITDM_NUR")

# BITDM_GPU=1: Chrome zeichnet mit der Grafikkarte (docker run --device /dev/dri). Ohne sie
# braucht das Thema "Glas" beim Tippen rund eine Sekunde je Bild.
GPU = os.environ.get("BITDM_GPU") == "1"

# BITDM_THEMA=glas bei `lauf`: beide wechseln nach der ersten Nachricht dorthin.
THEMA = os.environ.get("BITDM_THEMA")

SEITE = int(os.environ.get("BITDM_PORT", "8721"))
LAGER = SEITE + 1                  # davor steht nginx
RELAY, BLOB, BOTE, PUSH = (SEITE + n for n in (10, 11, 12, 13))
URL = f"http://localhost:{SEITE}/app/"


# ═════════════════════════════════════════════════════════════════ Dienste

def _nginx_conf(arbeit: Path) -> str:
    """Aus den Anleitungen gebaut, nicht nachgeschrieben."""
    web = (DEPLOY / "webapp" / "README.md").read_text(encoding="utf-8")
    haupt = (DEPLOY / "README.md").read_text(encoding="utf-8")

    def block(text: str, anfang: str) -> str:
        i = text.index(anfang)
        tiefe, j = 0, text.index("{", i)
        while True:
            tiefe += {"{": 1, "}": -1}.get(text[j], 0)
            j += 1
            if tiefe == 0:
                return text[i:j]

    app = block(web, "location ^~ /app/ {").replace(
        "https://relay.bitdm.net wss://relay.bitdm.net https://dateien.bitdm.net",
        f"http://localhost:{SEITE} ws://localhost:{SEITE} http://localhost:{LAGER}")
    assert f"localhost:{LAGER}" in app, "die CSP nennt das Zwischenlager nicht"

    lager = haupt[haupt.index("    # Kein Protokoll: darin staende"):]
    lager = lager[:lager.index("\n}\n")]
    karte = re.search(r"^map \$http_origin.*$", web, re.M).group(0)
    # Gehoert in den http-Block, nicht zum Server: ohne sie startet nginx nicht.
    zone = re.search(r"^limit_conn_zone .*$", haupt, re.M).group(0)
    kopf = "\n".join(re.findall(r"^    add_header (?:Access|Vary).*$", web, re.M))
    vorab = re.search(r"^        if \(\$request_method = OPTIONS\).*$", web, re.M).group(0)
    assert len(kopf.splitlines()) == 5, kopf
    lager = re.sub(r"(    location ~ [^\n]*\{\n)", lambda m: m.group(1) + vorab + "\n", lager)
    # Der Block zum Holen hat eigene Kopfzeilen, also auch diese noch einmal.
    assert "add_header Content-Disposition" in lager
    lager = re.sub(r'(    location ~ "\^/blob/[^\n]*\{\n)', lambda m: m.group(1) + kopf + "\n", lager)
    lager = (lager.replace("http://127.0.0.1:8081", f"http://127.0.0.1:{BLOB}")
             .replace("/srv/storage/bitdm-blobs/", f"{arbeit}/blobs/")
             .replace("/var/log/nginx/", "/tmp/"))
    return f"""
worker_processes 1;
pid /tmp/nginx.pid;
error_log stderr warn;
events {{ worker_connections 256; }}
http {{
  client_body_temp_path /tmp/b; proxy_temp_path /tmp/p; fastcgi_temp_path /tmp/f;
  uwsgi_temp_path /tmp/u; scgi_temp_path /tmp/s;
  access_log off;
{karte.replace("https://bitdm.net", f"http://localhost:{SEITE}")}
{zone}
  server {{
    listen 127.0.0.1:{SEITE};
    root {arbeit}/seite;
{app}
    location / {{
      proxy_pass http://127.0.0.1:{RELAY};
      proxy_http_version 1.1;
      proxy_set_header Host $host;
      proxy_set_header Upgrade $http_upgrade;
      proxy_set_header Connection "upgrade";
      proxy_read_timeout 3600s;
    }}
  }}
  server {{
    listen 127.0.0.1:{LAGER};
{kopf}
{lager}
  }}
}}
"""


def _innen(was: str) -> None:
    """Der nachgestellte Push-Dienst: merkt sich, was ankommt."""
    import uvicorn
    from starlette.applications import Starlette
    from starlette.responses import JSONResponse, Response
    from starlette.routing import Route
    assert was == "push"
    da: list[dict] = []

    async def post(r):
        da.append({"pfad": r.url.path, "laenge": len(await r.body()),
                   "auth": r.headers.get("authorization", "")[:9]})
        return Response(status_code=201)

    async def get(r):
        return JSONResponse(da)
    uvicorn.run(Starlette(routes=[Route("/{p:path}", post, methods=["POST"]),
                                  Route("/{p:path}", get)]),
                host="127.0.0.1", port=PUSH, log_level="warning")


def dienste(arbeit: Path, web: Path) -> None:
    js = (web / "main.dart.js").read_text(encoding="utf-8", errors="ignore")
    if f"http://localhost:{SEITE}" not in js or "https://relay.bitdm.net" in js:
        raise SystemExit("Diese Web-Fassung ist nicht fuer den Testaufbau gebaut.")
    shutil.rmtree(arbeit / "dienste", ignore_errors=True)
    d = arbeit / "dienste"
    (d / "blobs").mkdir(parents=True)
    (d / "seite").mkdir()
    shutil.copytree(web, d / "seite" / "app")
    (d / "nginx.conf").write_text(_nginx_conf(d), encoding="utf-8")
    (d / "bote.pem").unlink(missing_ok=True)
    oeff = subprocess.run([sys.executable, str(SERVER / "push_bote.py"), "schluessel",
                           str(d / "bote.pem")], check=True, capture_output=True,
                          text=True).stdout.strip().split("=", 1)[1]
    umg = dict(
        os.environ, PYTHONUNBUFFERED="1", PYTHONPATH=str(SERVER),
        BITDM_DB=str(d / "relay.db"), BITDM_BLOB_DIR=str(d / "blobs"),
        BITDM_BLOB_SECRET=secrets.token_hex(32),
        BITDM_BLOB_BASE=f"http://localhost:{LAGER}", BITDM_BLOB_MIN_FREE=str(100 << 20),
        BITDM_KYBER_PFLICHT="1", BITDM_NEUE_ADRESSEN="5000", BITDM_NONCE_ORIGINS="200",
        BITDM_RELAY_NAMEN="localhost", BITDM_RATE_BURST="5000", BITDM_RATE_REFILL="50",
        BITDM_WEBPUSH_TARGET=f"http://127.0.0.1:{BOTE}", BITDM_WEBPUSH_KEY=oeff,
        BITDM_WEBPUSH_PAUSE="5", BITDM_WEBPUSH_QUITTUNG="4",
        BITDM_WEBPUSH_PEM=str(d / "bote.pem"),
        BITDM_WEBPUSH_KONTAKT="https://example.org",
        BITDM_WEBPUSH_TESTZIEL="" if ECHT else f"http://127.0.0.1:{PUSH}")

    def uvi(modul: str, port: int) -> list[str]:
        return [sys.executable, "-m", "uvicorn", f"{modul}:app", "--host", "127.0.0.1",
                "--port", str(port), "--log-level", "warning"]
    name = f"bitdm-web-nginx-{os.getpid()}"
    laeufe = [
        subprocess.Popen(uvi("relay_server", RELAY), env=umg),
        subprocess.Popen(uvi("blob_server", BLOB), env=umg),
        subprocess.Popen(uvi("push_bote", BOTE), env=umg),
        subprocess.Popen([sys.executable, __file__, "--innen", "push"], env=umg),
        subprocess.Popen(["docker", "run", "--rm", "--name", name, "--network", "host",
                          "--user", f"{os.getuid()}:{os.getgid()}", "-v", f"{d}:{d}:ro",
                          "nginx:stable-alpine", "nginx", "-c", f"{d}/nginx.conf",
                          "-g", "daemon off;"]),
    ]
    print("bereit", flush=True)

    def ende(*_):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, ende)
    try:
        while all(p.poll() is None for p in laeufe):
            time.sleep(1)
        print("ein Dienst ist beendet", [p.poll() for p in laeufe], flush=True)
    except KeyboardInterrupt:
        pass
    finally:
        subprocess.run(["docker", "rm", "-f", name], capture_output=True)
        for p in laeufe:
            p.terminate()


# ═══════════════════════════════════════════════════════════════ Probedateien

def exif_dazu(jpeg: bytes) -> bytes:
    """Setzt Ort und Kamera vor ein JPEG. Das Bild selbst macht der Browser."""
    ifd = struct.pack("<H", 2)
    marke = b"GEHEIMKAMERA\0"
    ifd += struct.pack("<HHII", 0x010F, 2, len(marke), 8 + 2 + 24 + 4)
    ifd += struct.pack("<HHII", 0x8825, 4, 1, 8 + 2 + 24 + 4 + len(marke))
    ifd += struct.pack("<I", 0) + marke
    gps = struct.pack("<H", 1) + struct.pack("<HHI4s", 1, 2, 2, b"N\0\0\0") + struct.pack("<I", 0)
    tiff = b"II*\0" + struct.pack("<I", 8) + ifd + gps + b"GEHEIMORT-54.3N-10.1E"
    app1 = b"Exif\0\0" + tiff
    return jpeg[:2] + b"\xff\xe1" + struct.pack(">H", len(app1) + 2) + app1 + jpeg[2:]


# ═══════════════════════════════════════════════════════════════════ Lauf

BAUM = """() => {
  const q = [];
  const g = (r) => { for (const e of r.querySelectorAll('*')) { q.push(e); if (e.shadowRoot) g(e.shadowRoot); } };
  g(document);
  const p = q.find((e) => e.localName === 'flt-semantics-placeholder');
  if (p) { p.click(); return null; }
  return q.filter((e) => e.localName === 'flt-semantics' || /^(input|textarea)$/.test(e.localName)).map((e) => {
    const b = e.getBoundingClientRect();
    const t = e.getAttribute('aria-label') || [...e.childNodes].filter((n) => n.nodeType === 3 || n.localName === 'span')
      .map((n) => n.textContent).join(' ').trim() || '';
    const ro = e.getAttribute('role') || '';
    return { t, f: /^(input|textarea)$/.test(e.localName),
      k: /^(button|tab|menuitem|link|switch)$/.test(ro) || e.hasAttribute('flt-tappable'),
      x: b.x + b.width / 2, y: b.y + b.height / 2, w: b.width, h: b.height };
  }).filter((o) => (o.t || o.f) && o.w > 0 && o.h > 0);
}"""

# Der Push-Dienst des Browsers selbst laesst sich im Test nicht benutzen (er
# gehoert Google). Alles davor und danach ist echt.
PUSH_ERSATZ = """(() => {
  if (!('PushManager' in window && 'ServiceWorkerRegistration' in window)) return;
  const amt = PushManager.prototype;
  const lies = () => JSON.parse(localStorage.getItem('test-push') || 'null');
  const abo = (d) => d && ({ endpoint: d.e, options: { applicationServerKey: Uint8Array.from(d.k).buffer },
    unsubscribe: async () => { localStorage.removeItem('test-push'); return true; } });
  amt.getSubscription = async () => abo(lies());
  // Wie im Browser: mit dem Service Worker geht auch die Anmeldung.
  const weg = ServiceWorkerRegistration.prototype.unregister;
  ServiceWorkerRegistration.prototype.unregister = async function () {
    const ging = await weg.call(this);
    if (ging) localStorage.removeItem('test-push');
    return ging;
  };
  amt.subscribe = async (o) => {
    // Auch das wie im Browser: eine vorhandene gibt er noch einmal her.
    if (lies()) return abo(lies());
    const d = { e: 'https://fcm.googleapis.com/fcm/send/test:' + Math.random().toString(36).slice(2),
                k: [...new Uint8Array(o.applicationServerKey.buffer || o.applicationServerKey)] };
    localStorage.setItem('test-push', JSON.stringify(d));
    return abo(d);
  };
})()"""


# IndexedDB gibt die Dateien bei einem Start nicht her, die Datenbank schon.
KLEMMT = """(() => {
  const auf = IDBFactory.prototype.open;
  IDBFactory.prototype.open = function (name, ...rest) {
    if (name === 'bitdm-dateien' && sessionStorage.getItem('test-klemmt')) throw new DOMException('klemmt', 'UnknownError');
    return auf.call(this, name, ...rest);
  };
})()"""

# Das Abmelden beim Push-Dienst scheitert: 'abo' nur dort, 'alles' auch der Weg ueber den
# Service Worker (so sieht es aus, wenn die Seite vorher zuging).
KLEBT = """(() => {
  if (!('PushManager' in window && 'ServiceWorkerRegistration' in window)) return;
  window.testKlebt = '';
  const amt = PushManager.prototype, hole = amt.getSubscription, sw = ServiceWorkerRegistration.prototype.unregister;
  const klebe = (a) => { if (!a) return a; const ab = a.unsubscribe.bind(a);
    Object.defineProperty(a, 'unsubscribe', { configurable: true, value: async () => {
      if (window.testKlebt) throw new DOMException('klebt', 'NetworkError'); return ab(); } });
    return a; };
  amt.getSubscription = async function () { return klebe(await hole.call(this)); };
  ServiceWorkerRegistration.prototype.unregister = async function () {
    if (window.testKlebt === 'alles' && this.scope.endsWith('/melden/')) return false;
    return sw.call(this);
  };
})()"""

# Ein Antippen von aussen gibt es ohne Schreibtisch nicht. Der Rest von melder.js
# laeuft echt; nur `waitUntil` nimmt ein nachgemachtes Ereignis nicht an.
ANTIPPEN = """async () => {
  const [n] = await self.registration.getNotifications();
  self.testZiel = null;
  self.clients.openWindow = (u) => { self.testZiel = u; return Promise.resolve(null); };
  WindowClient.prototype.focus = function () { self.testZiel = this.url; return Promise.resolve(this); };
  const e = new NotificationEvent('notificationclick', { notification: n });
  e.waitUntil = (p) => { self.testWarte = p; };
  self.dispatchEvent(e);
  await self.testWarte;
  return self.testZiel;
}"""


class Mensch:
    def __init__(self, name, spiel, arbeit: Path, art: str):
        self.name, self.art = name, art
        self.bilder = arbeit / f"bilder-{art}"
        self.bilder.mkdir(exist_ok=True)
        self.passwort = secrets.token_urlsafe(12)
        self.konsole: list[str] = []
        self.alles: list[str] = []
        self.auswahl: list = []
        self.pfad = ""
        browser = getattr(spiel, art)
        einstellung = {
            # Das echte Chrome ohne Fenster: die abgespeckte Fassung, die Playwright
            # sonst nimmt, verbietet jede Meldung.
            "chromium": {"channel": "chromium",
                         "args": ["--use-angle=gl-egl", "--ignore-gpu-blocklist", "--enable-gpu"]
                         if GPU else ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"]},
            # Ohne Fenster stuerzt Firefox hier ab, und ein verdecktes Fenster
            # zeichnet er nicht: jeder bekommt seinen eigenen Bildschirm.
            "firefox": {"headless": False, "env": {**os.environ, "DISPLAY": self._bildschirm()},
                        "firefox_user_prefs": {"dom.webnotifications.enabled": True,
                                               # Im Behaelter nimmt kein System Meldungen an,
                                               # dann zeigt Firefox sie selbst.
                                               "alerts.useSystemBackend": False,
                                               "webgl.force-enabled": True,
                                               "dom.push.enabled": True,
                                               "dom.push.connection.enabled": True,
                                               "dom.push.serverURL": "wss://push.services.mozilla.com/"}}
            if art == "firefox" else {},
            "webkit": {},
        }[art]
        ordner = arbeit / f"profil-{art}-{name}"
        shutil.rmtree(ordner, ignore_errors=True)
        self.k = browser.launch_persistent_context(
            str(ordner), **{"headless": True, "locale": "de-DE", "accept_downloads": True,
                            "viewport": {"width": 1280, "height": 860}, **einstellung})
        if art != "webkit":
            self.k.grant_permissions(["notifications"], origin=f"http://localhost:{SEITE}")
        if art == "chromium":
            self.k.add_init_script(PUSH_ERSATZ)
        self.k.add_init_script(KLEBT)
        self.k.add_init_script(KLEMMT)
        self.s = self.k.pages[0]
        self._horche(self.s)
        self.s.goto(URL)

    @staticmethod
    def _bildschirm() -> str:
        lies, schreib = os.pipe()
        subprocess.Popen(["Xvfb", "-displayfd", str(schreib), "-screen", "0", "1400x1000x24",
                          "-nolisten", "tcp"], pass_fds=[schreib], stderr=subprocess.DEVNULL)
        os.close(schreib)
        with os.fdopen(lies) as f:
            return ":" + f.readline().strip()

    def _horche(self, s):
        def zeile(m):
            self.alles.append(f"{m.type}: {m.text[:400]} {m.location.get('url', '')[:120]}")
            # Ein neues Geraet fragt den Relay, ob es seine Adresse schon gibt; das
            # Nein ist ein 404, und das schreibt jeder Browser in die Konsole.
            if m.type == "error" and not re.search(
                    r"/(prekey|geraeteliste)/", m.location.get("url", "")):
                self.konsole.append(f"{m.text[:300]} {m.location.get('url', '')[:100]}")
        s.on("console", zeile)
        # VON ANFANG AN: Playwright faengt die Auswahl erst ab, wenn jemand
        # horcht, und das Umschalten kommt sonst nach dem Klick.
        s.on("filechooser", lambda f: self.auswahl.append(f))
        s.on("pageerror", lambda e: self.konsole.append(
            f"FEHLER {e} {getattr(e, 'stack', '')}"[:900]))

    # ── bedienen ──
    def baum(self):
        for _ in range(30):
            b = self.s.evaluate(BAUM)
            if b:
                return b
            time.sleep(0.3)
        return []

    def finde(self, muster: str, nr: int = 0, feld: bool | None = None):
        t = [n for n in self.baum() if re.search(muster, n["t"], re.I | re.S)
             and (feld is None or n["f"] == feld)]
        t.sort(key=lambda n: (not (n["k"] or n["f"]), n["w"] * n["h"]))
        return t[nr] if len(t) > nr else None

    def warte(self, muster: str, sekunden: float = 40):
        ende = time.time() + sekunden
        while time.time() < ende:
            n = self.finde(muster)
            if n:
                return n
            time.sleep(0.4)
        self.bild("fehler")
        raise AssertionError(f"{self.name}: nicht erschienen: {muster}\n  da ist: "
                             + " · ".join(x["t"][:40] for x in self.baum())[:900])

    def ruhig(self, muster: str, nr: int = 0, sekunden: float = 40):
        """Wartet, bis es da ist UND stillsteht: ein Blatt faehrt erst herein."""
        n = self.warte(muster, sekunden)
        for _ in range(20):
            time.sleep(0.35)
            neu = self.finde(muster, nr)
            if neu and n and abs(neu["y"] - n["y"]) < 1 and abs(neu["x"] - n["x"]) < 1:
                return neu
            n = neu
        raise AssertionError(f"{self.name}: kommt nicht zur Ruhe: {muster}")

    def tippe(self, muster: str, nr: int = 0, sekunden: float = 40):
        n = self.ruhig(muster, nr, sekunden)
        self.s.mouse.click(n["x"], n["y"])
        time.sleep(0.7)

    def schreibe(self, muster: str, text: str):
        self.warte(muster)
        n = self.finde(muster, feld=True) or self.finde(muster)
        self.fuelle(n, text)

    def fuelle(self, n: dict, text: str):
        """Mit Vorlesebaum verliert ein Feld manchmal die Verbindung zu Flutter
        (web/feld_fokus.js): erst loslassen, dann antippen, dann nachsehen."""
        for _ in range(4):
            self.s.evaluate("() => document.activeElement && document.activeElement.blur()")
            time.sleep(0.4)
            self.s.mouse.click(n["x"], n["y"])
            time.sleep(0.8)
            self.s.keyboard.press("ControlOrMeta+a")
            # Leeres fuegt Firefox nicht ein, das ist dort ein Fehler.
            if text:
                self.s.keyboard.insert_text(text)
            else:
                self.s.keyboard.press("Backspace")
            time.sleep(0.5)
            steht = self.s.evaluate("""() => { let a = document.activeElement;
              while (a && a.shadowRoot && a.shadowRoot.activeElement) a = a.shadowRoot.activeElement;
              return a && 'value' in a ? a.value : null; }""")
            if steht == text:
                return
        raise AssertionError(f"{self.name}: das Feld nimmt nichts an ({steht!r:.40})")

    def bild(self, name: str):
        self.s.screenshot(path=str(self.bilder / f"{self.name}-{name}.png"))

    def waehle(self, punkt: str, dateien: list[Path]):
        self.tippe(r"^(Mehr|Anh.nge|Datei).*(anh.ng|send|mehr)|^\+$|anh.ngen, mehr|^Anhängen")
        self.gib(punkt, dateien)

    def gib(self, punkt: str, dateien: list[Path]):
        """Tippt [punkt] an und beantwortet die Dateiauswahl, die dann aufgeht."""
        n = self.ruhig(punkt)
        self.bild("menue")
        self.auswahl.clear()
        self.s.mouse.click(n["x"], n["y"])
        for _ in range(60):
            if self.auswahl:
                break
            self.s.wait_for_timeout(250)
        else:
            self.bild("keine-auswahl")
            raise AssertionError(f"{self.name}: die Dateiauswahl ging nicht auf")
        self.auswahl[0].set_files([str(d) for d in dateien])
        self.s.wait_for_timeout(1000)

    def lade(self, tun) -> tuple[str, bytes]:
        with self.s.expect_download(timeout=60000) as d:
            tun()
        return d.value.suggested_filename, Path(d.value.path()).read_bytes()

    def rolle_zu(self, muster: str) -> dict:
        """Der Vorlesebaum kennt auch, was unter dem Rand liegt."""
        self.warte(muster)
        vorher = None
        for _ in range(60):
            n = self.finde(muster)
            if n and 60 < n["y"] < 780:
                return self.ruhig(muster)
            # Weiter geht es nicht: die letzte Zeile steht dann tiefer, aber ganz im Bild.
            if n and n["y"] == vorher and n["y"] < self.s.viewport_size["height"] - 30:
                return self.ruhig(muster)
            vorher = n and n["y"]
            self.s.mouse.move(self.s.viewport_size["width"] / 2, 450)
            self.s.mouse.wheel(0, 500 if not n or n["y"] >= 780 else -300)
            time.sleep(0.3)
        raise AssertionError(f"{self.name}: nicht zu erreichen: {muster}")

    def uebersicht(self) -> None:
        """Die erste Seite der Einstellungen, auch aus einer Gruppe heraus."""
        self.tippe("^Einstellungen$")
        for _ in range(3):
            time.sleep(0.8)
            if self.finde("^Einstellung suchen"):
                return
            self.s.go_back()
        raise AssertionError(f"{self.name}: die Uebersicht der Einstellungen kommt nicht")

    def einstellung(self, gruppe: str, punkt: str) -> dict:
        """Oeffnet eine Gruppe der Einstellungen und rollt darin zu [punkt]."""
        self.uebersicht()
        n = self.rolle_zu(gruppe)
        self.s.mouse.click(n["x"], n["y"])
        time.sleep(1)
        return self.rolle_zu(punkt)

    def blaettere_hoch(self, muster: str) -> None:
        """Im Verlauf nach oben, bis es dasteht: was weiter weg ist, kennt auch der
        Vorlesebaum nicht."""
        self.warte("^Nachricht$")
        ruhig = False
        for _ in range(80):
            y = [n["y"] for n in self.baum() if re.search(muster, n["t"]) and n["x"] > 330]
            if any(180 < h < 640 for h in y):
                if ruhig:
                    return
                ruhig = True  # Der Verlauf gleitet noch nach: noch einmal hinsehen.
                time.sleep(1)
                continue
            ruhig = False
            self.s.mouse.move(790, 400)
            self.s.mouse.wheel(0, 150 if y and min(y) >= 640 else -150 if y else -350)
            time.sleep(0.6)
        self.bild("fehler")
        raise AssertionError(f"{self.name}: im Verlauf nicht zu finden: {muster}")

    def speichere(self, welche: str) -> tuple[str, bytes]:
        """Den Anhang mit diesem Namen, ueber "Speichern" und "Speichern unter"."""
        # Rechts in der Unterhaltung, nicht links in der Liste. Das kleinste
        # Stueck mit dem Namen, und davon das unterste.
        # Erst wenn die Liste steht: waehrend sie noch rollt, trifft der Klick daneben.
        ende, k, vorhin = time.time() + 40, None, None
        while k is None or vorhin is None or abs(k["y"] - vorhin["y"]) > 1:
            vorhin, k = k, None
            if time.time() > ende:
                self.bild("fehler")
                raise AssertionError(f"{self.name}: nichts zu speichern: {welche}")
            time.sleep(0.8)
            # Nur Sichtbares: der Baum kennt auch, was gerade ausserhalb liegt.
            baum = [x for x in self.baum() if 70 < x["y"] < 785]
            da = [x for x in baum if re.search(welche, x["t"]) and x["x"] > 330]
            if not da:
                continue
            klein = min(x["h"] for x in da)
            n = max((x for x in da if x["h"] <= klein + 2), key=lambda x: x["y"])
            k = min((x for x in baum if re.match("^Speichern$", x["t"])
                     and x["y"] > n["y"] - n["h"] / 2),
                    key=lambda x: abs(x["y"] - n["y"]), default=None)
        self.s.mouse.click(k["x"], k["y"])
        return self.lade(lambda: self.tippe("^Speichern unter|^Speichern .*…"))

    # ── Ablauf ──
    def anlegen(self) -> str:
        self.tippe(r"^Identit.t erstellen", sekunden=90)
        self.warte("notiert", 60)
        text = "\n".join(n["t"] for n in self.baum())
        zahlen = dict(re.findall(r"^(\d{1,2})\s+([a-z]{3,8})$", text, re.M))
        self.woerter = [zahlen.get(str(i + 1), "") for i in range(12)]
        self.tippe("notiert")
        self.tippe(r"^Sp.ter$")
        self.passwort_setzen()
        for n in self.baum():
            m = re.search(r"([A-Z2-7]{4}-){13}[A-Z2-7]{4}", n["t"], re.I)
            if m:
                return m.group(0)
        self.tippe("^Meine ID")
        for n in self.baum():
            m = re.search(r"([A-Z2-7]{4}-){13}[A-Z2-7]{4}", n["t"], re.I)
            if m:
                return m.group(0)
        raise AssertionError("keine ID gefunden")

    def passwort_setzen(self, danach: str = "^verbunden"):
        self.warte("^Passwort festlegen")
        self.schreibe("^Passwort$", self.passwort)
        self.schreibe("^Wiederholen", self.passwort)
        self.tippe("^Passwort festlegen")
        self.warte(danach, 60)

    def entsperre(self):
        self.warte("Entsperren|Passwort", 90)
        self.schreibe(r"^(App-)?Passwort", self.passwort)
        self.s.keyboard.press("Enter")
        self.warte("^(verbunden|Nicht jetzt)", 60)
        if self.finde("^Nicht jetzt"):
            self.tippe("^Nicht jetzt")
        self.warte("^verbunden", 60)

    def chat(self):
        if self.finde("^Jetzt nicht"):
            self.tippe("^Jetzt nicht")
        if self.finde(r"^Chat .ffnen"):
            self.tippe(r"^Chat .ffnen")
        elif not self.finde("^Nachricht$"):
            self.tippe("^[A-Z2-7]{4}…")
        self.warte("^Nachricht$")

    def steht_noch(self, *texte: str) -> list[str]:
        """Welche davon in irgendeinem Eingabefeld der Seite stehen."""
        werte = self.s.evaluate("""() => { const aus = []; const g = (r) => { for (const e of r.querySelectorAll('*')) {
          if (/^(input|textarea)$/.test(e.localName) && e.type !== 'file') aus.push(e.value);
          if (e.shadowRoot) g(e.shadowRoot); } }; g(document); return aus; }""")
        return [f"Text {i}" for i, t in enumerate(texte) if any(t in w for w in werte)]

    def sage(self, text: str):
        self.schreibe("^Nachricht$", text)
        self.s.keyboard.press("Enter")
        time.sleep(0.6)

    def ablage(self) -> dict:
        """Was wirklich in IndexedDB liegt. Gibt es die Datenbank nicht, wird sie
        auch nicht angelegt: das braechte BitDM durcheinander."""
        return self.s.evaluate("""async () => {
          if (!(await indexedDB.databases()).some((d) => d.name === 'bitdm-dateien')) return { zeilen: [], stuecke: 0, bytes: 0, koepfe: [], klartext: false };
          const db = await new Promise((ja, nein) => { const f = indexedDB.open('bitdm-dateien');
            f.onsuccess = () => ja(f.result); f.onerror = () => nein(f.error); });
          const alle = (l, was) => new Promise((ja) => { const f = db.transaction(l).objectStore(l)[was](); f.onsuccess = () => ja(f.result); });
          const zeilen = await alle('zeilen', 'getAllKeys'), stuecke = await alle('stuecke', 'getAll');
          const text = (b) => String.fromCharCode(...b.slice(0, 10));
          const sucht = (b, w) => { const z = new TextDecoder('latin1').decode(b); return w.some((x) => z.includes(x)); };
          const aus = { zeilen, stuecke: stuecke.length, bytes: stuecke.reduce((a, b) => a + b.length, 0),
            koepfe: stuecke.map(text), klartext: stuecke.some((b) => sucht(b, ['GEHEIMORT', 'KLARTEXTMARKE', 'IHDR'])) };
          db.close();
          return aus;
        }""")

    def merke_adresse(self) -> None:
        abo = self.s.evaluate("() => localStorage.getItem('test-push')")
        self.pfad = json.loads(abo)["e"].removeprefix("https://fcm.googleapis.com")

    def anstoesse(self) -> list[dict]:
        """Was beim nachgestellten Push-Dienst fuer DIESEN Browser ankam. Fragt die
        Seite nicht: die ist dabei zu oder angehalten."""
        alle = json.load(urllib.request.urlopen(f"http://127.0.0.1:{PUSH}/"))
        return [a for a in alle if a["pfad"] == self.pfad]

    def meldungen(self) -> list[dict]:
        return self.s.evaluate("""async () => {
          const r = await navigator.serviceWorker.getRegistration('/app/melden/');
          return r ? (await r.getNotifications()).map((n) => ({ titel: n.title, text: n.body, tag: n.tag, still: n.silent === true })) : [];
        }""")

    def hinterlegt(self) -> dict | None:
        """Was der Service Worker bei geschlossener App ueber die App weiss."""
        return self.s.evaluate("""async () => { const r = await (await caches.open('bitdm-melder')).match('/app/melder-text');
          return r ? r.json() : null; }""")


bericht: list[str] = []


def gut(was: str, ja: bool = True, dazu: str = "") -> None:
    bericht.append(("  ok    " if ja else "  FEHLT ") + was + (f"  ({dazu})" if dazu else ""))
    print(bericht[-1], flush=True)


def sha(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()[:12]


def lauf(arbeit: Path, art: str) -> int:
    from playwright.sync_api import sync_playwright
    proben = arbeit / f"proben-{art}"
    proben.mkdir(exist_ok=True)
    print(f"═══ {art}", flush=True)
    with sync_playwright() as spiel:
        anna, ben = Mensch("anna", spiel, arbeit, art), Mensch("ben", spiel, arbeit, art)
        try:
            _ablauf(anna, ben, proben, art)
        except Exception as e:
            for m in (anna, ben):
                try:
                    m.bild("abbruch")
                except Exception:
                    pass
            gut(f"ABBRUCH: {type(e).__name__}: {str(e)[:700]}", False)
        for m in (anna, ben):
            boese = [z for z in m.konsole if not re.search("GuardedBox|favicon", z)]
            gut(f"{m.name}: keine Fehler in der Konsole", not boese, " | ".join(boese)[:600])
            (m.bilder / f"{m.name}-konsole.txt").write_text("\n".join(m.alles), encoding="utf-8")
            m.k.close()
    (arbeit / f"bericht-{art}.txt").write_text("\n".join(bericht) + "\n", encoding="utf-8")
    fehlt = sum("FEHLT" in z for z in bericht)
    print("ALLES GUT" if not fehlt else f"{fehlt} FEHLT")
    return 1 if fehlt else 0


def _ablauf(anna: Mensch, ben: Mensch, proben: Path, art: str) -> None:
    anna.anlegen()
    id_ben = ben.anlegen()
    gut("zwei Identitaeten mit App-Passwort")
    if NUR == "push":
        _push_wechsel(ben, proben.parent)
        return
    if NUR == "einstellungen":
        _einstellungen(ben)
        return
    anna.tippe(r"^Kontakt hinzuf")
    feld = [n for n in anna.baum() if n["f"] and "suchen" not in n["t"].lower()][0]
    anna.fuelle(feld, id_ben)
    anna.tippe("^Anfrage senden")
    ben.tippe("^Annehmen", sekunden=60)
    time.sleep(2)
    anna.chat()
    ben.chat()
    anna.sage("Hallo Ben")
    ben.warte("Hallo Ben")
    ben.sage("Hallo Anna")
    anna.warte("Hallo Anna")
    gut("Text in beide Richtungen")
    if THEMA:
        for m in (anna, ben):
            m.sage(f"/theme {THEMA}")
            time.sleep(3)
            m.bild(f"thema-{THEMA}")
        anna.sage("Neues Thema")
        ben.warte("Neues Thema")
        gut(f"Thema {THEMA}: Text geht weiter")
    if NEU:
        for i in range(12):
            anna.sage(f"Vor dem Umstieg {i}")
        ben.warte("Vor dem Umstieg 11")
        time.sleep(2)
        seite = proben.parent / "dienste" / "seite" / "app"
        for m in (anna, ben):
            m.s.goto("about:blank")
        shutil.copytree(NEU, seite, dirs_exist_ok=True)
        for m in (anna, ben):
            m.s.goto(URL)
            m.entsperre()
            m.chat()
            m.warte("Vor dem Umstieg 11")
        _hin_und_her(anna, ben, "Nach dem Umstieg")
        ben.s.reload()
        ben.entsperre()
        ben.chat()
        ben.warte("Nach dem Umstieg, Anna 2")
        gut("neue Fassung ueber die alte: nichts fehlt, und es geht weiter")
        return
    _ohne_maus(anna)
    _doppelklick(anna)
    _markiert_und_geloescht(anna, ben)
    if NUR == "tasten":
        return
    _zeilen(anna, ben)
    if KURZ:
        _meldungen(anna, ben, art)
        _stoerungen(anna, ben, proben)
        _voller_speicher(anna, ben)
        _alter_stand(anna, ben)
        return

    # ── Foto mit Ort und Kamera darin ──
    roh = anna.s.evaluate("""async () => { const c = document.createElement('canvas'); c.width = 900; c.height = 600;
      const g = c.getContext('2d'); for (let i = 0; i < 60; i++) { g.fillStyle = `hsl(${i * 6} 70% 55%)`; g.fillRect(i * 15, 0, 15, 600); }
      return c.toDataURL('image/jpeg', 0.9).split(',')[1]; }""")
    foto = proben / "IMG_20261224_Strand.jpg"
    foto.write_bytes(exif_dazu(base64.b64decode(roh)))
    assert b"GEHEIMORT" in foto.read_bytes()
    anna.waehle("^Fotos ausw", [foto])
    anna.warte("Foto senden")
    anna.bild("1-foto-vorschau")
    anna.tippe("^Senden$")
    ben.tippe("^Datei holen|^Holen", sekunden=60)
    if THEMA:
        _anderes_thema(anna, ben, art)
        return
    ben.warte("^Speichern", 60)
    time.sleep(1.5)
    ben.bild("2-foto-empfangen")
    name, da = ben.speichere(r"bild-\w+\.jpg")
    gut("Foto gesendet, geholt und gespeichert", da[:3] == b"\xff\xd8\xff", f"{name}, {len(da)} Byte")
    gut("OHNE Ort und Kamera angekommen", b"GEHEIM" not in da and b"Exif" not in da)
    gut("unter neutralem Namen", "Strand" not in name and "2026" not in name, name)
    # Das Feld fuer die Bildunterschrift ist jetzt das juengste von Flutters Feldern
    # (B-012): das Schreibfeld muss trotzdem wieder das richtige sein.
    anna.sage("Nach dem Foto")
    ben.warte("Nach dem Foto")
    gut("nach dem Foto geht Schreiben weiter")

    # ── Datei ueber zwei Stuecke ──
    gross = proben / "Prüfung Größe.bin"
    if not gross.exists():
        gross.write_bytes(secrets.token_bytes(40 * 1024 * 1024))
    ben.waehle("^Datei anh.ngen", [gross])
    ben.tippe("^Senden$")
    t0 = time.time()
    anna.tippe("^Datei holen|^Holen", sekunden=180)
    t1 = time.time()
    while anna.finde("^Datei holen|%"):
        time.sleep(0.5)
    t2 = time.time()
    name, da = anna.speichere("Größe\\.bin")
    gut("40 MB in zwei Stuecken, Byte fuer Byte gleich", sha(da) == sha(gross.read_bytes()),
        f"hin {t1 - t0:.0f} s, her {t2 - t1:.0f} s")
    gut("der Name mit Umlauten bleibt", name == gross.name, name)

    # ── Was im Browserspeicher liegt ──
    a = ben.ablage()
    gut("im Browserspeicher liegt nur Verschluesseltes",
        a["stuecke"] > 1 and not a["klartext"] and all(z.startswith("anhaenge/") for z in a["zeilen"])
        and sum(k == "BITDM-RUHE" for k in a["koepfe"]) == len(a["zeilen"]),
        f"{len(a['zeilen'])} Dateien, {a['bytes'] >> 20} MB")

    # ── Eine Datei, die im Tab nicht laufen darf ──
    boese = proben / "seite.html"
    boese.write_text("<script>document.title='UEBERNOMMEN'</script>KLARTEXTMARKE", encoding="utf-8")
    anna.waehle("^Datei anh.ngen", [boese])
    anna.tippe("^Senden$")
    if anna.finde("^Trotzdem senden"):
        anna.tippe("^Trotzdem senden")
    ben.tippe("^Datei holen|^Holen", sekunden=60)
    time.sleep(3)
    vorher = len(ben.k.pages)
    name, da = ben.speichere(r"seite\.html")
    gut("HTML geht nur als Download, nie im Tab auf",
        da == boese.read_bytes() and len(ben.k.pages) == vorher and ben.s.title() != "UEBERNOMMEN")
    gut("und es gibt keinen Knopf „Öffnen“", ben.finde("^Öffnen$") is None)

    # ── Neu laden ──
    ben.s.goto("about:blank")
    ben.s.goto(URL)
    ben.entsperre()
    ben.chat()
    time.sleep(2.5)
    ben.bild("3-nach-neuladen")
    b = ben.ablage()
    gut("nach dem Neuladen ist alles noch da", set(a["zeilen"]) <= set(b["zeilen"])
        and len(b["zeilen"]) == 3, f"{len(b['zeilen'])} Dateien")
    name, da = ben.speichere("Größe\\.bin")
    gut("und laesst sich wieder entschluesseln und speichern", sha(da) == sha(gross.read_bytes()), name)
    _tabwechsel(anna, ben)

    if art != "webkit":
        _meldungen(anna, ben, art)
    else:
        gut("Meldungen: WebKit laesst sie im Test nicht zu", True, "nicht geprueft")

    if art == "chromium":
        _stoerungen(anna, ben, proben)
        _voller_speicher(anna, ben)
    _alter_stand(anna, ben)

    # ── Sicherung mit den Dateien darin ──
    ben.schreibe("^Nachricht$", "Nur ein Entwurf")
    ben.tippe("^Einstellungen$")
    time.sleep(1)
    gut("ein verlassenes Feld ist leer", ben.steht_noch("Nur ein Entwurf") == [])
    n = ben.einstellung("^Sicherung", "^Erstellen$")
    ben.s.mouse.click(n["x"], n["y"])
    ben.warte("^Mit Dateien$")
    t0 = time.time()
    name, da = ben.lade(lambda: ben.tippe("^Mit Dateien$"))
    sicherung = proben / name
    sicherung.write_bytes(da)
    gut("Sicherung mit Dateien, verschluesselt", len(da) > 40 << 20 and b"KLARTEXTMARKE" not in da,
        f"{name}, {len(da) >> 20} MB in {time.time() - t0:.0f} s")

    _loeschen_und_zurueck(ben)
    # Der Relay kennt noch die Geraeteliste von vorher. Hier gibt es kein anderes
    # Geraet, das dieses bestaetigen koennte.
    if ben.finde("^Alle anderen Ger.te abmelden"):
        ben.bild("8-nicht-bestaetigt")
        ben.tippe("^Alle anderen Ger.te abmelden")
        time.sleep(1.5)
        if knopf := [x for x in ben.baum() if x["k"] and re.search("^(Andere |Alle anderen )?.*abmelden$", x["t"], re.I)]:
            ben.bild("8-abmelden")
            ben.s.mouse.click(knopf[-1]["x"], knopf[-1]["y"])
        ben.warte("^verbunden", 60)
    ben.gib("^Sicherung einspielen", [sicherung])
    ben.warte("^[A-Z2-7]{4}…|^Jetzt nicht$", 90)
    if ben.finde("^Jetzt nicht$"):
        ben.tippe("^Jetzt nicht$")
    ben.tippe("^[A-Z2-7]{4}…")
    ben.blaettere_hoch("Größe\\.bin")
    ben.bild("8-aus-der-sicherung")
    name, da = ben.speichere("Größe\\.bin")
    gut("aus der Sicherung sind auch die Dateien wieder da", sha(da) == sha(gross.read_bytes()), name)


def _loeschen_und_zurueck(ben: Mensch) -> None:
    # ── Alles loeschen ──
    ben.uebersicht()
    # Die Meldung zur Sicherung liegt vier Sekunden ueber der letzten Zeile und nimmt den Klick.
    while ben.finde("^Gespeichert:"):
        time.sleep(0.5)
    n = ben.rolle_zu("^Panik-Modus")
    ben.s.mouse.click(n["x"], n["y"])
    ben.warte("^Alles l.schen")
    ben.bild("7-loeschen")
    knopf = [x for x in ben.baum() if x["k"] and re.search("l.schen", x["t"], re.I) and x["h"] < 80]
    ben.s.mouse.click(knopf[-1]["x"], knopf[-1]["y"])
    time.sleep(1.5)
    if ben.finde("^(App-)?Passwort"):
        ben.schreibe("^(App-)?Passwort", ben.passwort)
        ben.s.keyboard.press("Enter")
    ben.warte(r"^Identit.t erstellen", 40)
    c = ben.ablage()
    gut("„Alles löschen“ leert auch die Dateien", c["zeilen"] == [] and c["stuecke"] == 0)

    # ── Und zurueck: zwoelf Woerter, dann die Sicherung ──
    ben.tippe("^Ich habe schon 12")
    ben.warte("^Wiederherstellen$")
    ben.fuelle(ben.finde("", feld=True), " ".join(ben.woerter))
    n = ben.rolle_zu("^Wiederherstellen$")
    ben.s.mouse.click(n["x"], n["y"])
    ben.passwort_setzen("^Sicherung einspielen|^Alle anderen Ger.te abmelden")
    liegt = ben.steht_noch(ben.passwort, " ".join(ben.woerter[:3]), "Nur ein Entwurf")
    gut("nach dem Wiederherstellen auch", liegt == [], " ".join(liegt))


def _anderes_thema(anna: Mensch, ben: Mensch, art: str) -> None:
    """Was in "Glas" anders gebaut ist: Schreibfeld, Hinweise, Loeschen, Einrichten.
    Anhaenge haben dort keinen Knopf "Speichern" in der Blase."""
    ende = time.time() + 60
    while time.time() < ende and ben.finde("^Datei holen|^Holen|%$"):
        time.sleep(0.5)
    gut("Foto gesendet und geholt", bool(ben.finde("Anhang: bild-|^Bild .ffnen")))
    ben.bild("thema-foto")
    anna.sage("Nach dem Foto")
    ben.warte("Nach dem Foto")
    gut("nach dem Foto geht Schreiben weiter")
    ben.s.goto("about:blank")
    ben.s.goto(URL)
    ben.entsperre()
    ben.chat()
    _tabwechsel(anna, ben)
    if art == "chromium":
        _voller_speicher(anna, ben)
    _alter_stand(anna, ben)
    ben.bild("thema-ende")
    ben.schreibe("^Nachricht$", "Nur ein Entwurf")
    ben.tippe("^Einstellungen$")
    time.sleep(1)
    gut("ein verlassenes Feld ist leer", ben.steht_noch("Nur ein Entwurf") == [])
    _loeschen_und_zurueck(ben)


def _tabwechsel(anna: Mensch, ben: Mensch) -> None:
    """Ben hat die Vorlesehilfe, seit die Seite offen ist, und kommt aus einem anderen
    Tab zurueck. In Firefox ging danach die erste Nachricht meist ins Leere
    (web/feld_fokus.js, belebe)."""
    for i in (1, 2, 3):
        ben.warte("^Nachricht$")
        andere = ben.k.new_page()
        andere.goto("about:blank")
        andere.bring_to_front()
        ben.s.evaluate("""() => { Object.defineProperty(document, 'visibilityState', { get: () => 'hidden', configurable: true });
          document.dispatchEvent(new Event('visibilitychange')); window.dispatchEvent(new Event('blur')); }""")
        time.sleep(3)
        ben.s.evaluate("""() => { delete document.visibilityState;
          document.dispatchEvent(new Event('visibilitychange')); window.dispatchEvent(new Event('focus')); }""")
        andere.close()
        ben.s.bring_to_front()
        time.sleep(2)
        ben.sage(f"Wieder da {i}")
        anna.warte(f"Wieder da {i}")
    gut("nach einem Tabwechsel kommt gleich die erste Nachricht an")


def _meldungen(anna: Mensch, ben: Mensch, art: str) -> None:
    # ── Offen, aber niemand sieht hin ──
    andere = ben.k.new_page()
    andere.goto("about:blank")
    andere.bring_to_front()
    if art == "chromium":
        # Headless bleibt eine Seite sonst "sichtbar", egal was davor liegt.
        ben.s.evaluate("""() => { Object.defineProperty(document, 'visibilityState', { get: () => 'hidden', configurable: true });
          Object.defineProperty(document, 'hidden', { get: () => true, configurable: true });
          document.dispatchEvent(new Event('visibilitychange')); window.dispatchEvent(new Event('blur')); }""")
    else:
        ben.s.evaluate("""() => { Object.defineProperty(document, 'visibilityState', { get: () => 'hidden', configurable: true });
          document.dispatchEvent(new Event('visibilitychange')); window.dispatchEvent(new Event('blur')); }""")
    time.sleep(1.5)
    anna.sage("Geheime Worte fuer Ben")
    ende, da = time.time() + 20, []
    while time.time() < ende and not da:
        da = ben.meldungen()
        time.sleep(0.5)
    if not da:
        print("    ", ben.s.evaluate("() => [document.visibilityState, document.hasFocus(), Notification.permission, document.title].join(' | ')"),
              "|", " · ".join(x["t"][:30] for x in ben.baum())[-400:])
        ben.bild("4-keine-meldung")
    gut("offen im Hintergrund: eine Meldung kommt", len(da) == 1, json.dumps(da, ensure_ascii=False))
    gut("ohne Absender und ohne Inhalt",
        bool(da) and not re.search("Geheime|Anna|[A-Z2-7]{4}…", da[0]["text"]))
    if art == "chromium" and da:
        sw = [w for w in ben.k.service_workers if w.url.endswith("melder.js")]
        ben.s.evaluate("() => navigator.serviceWorker.addEventListener('message', (e) => { window.testAntippen = e.data; })")
        # Ein zweiter Tab, der nur wartet. Er liegt vorn, und er ist der falsche.
        zwei = ben.k.new_page()
        zwei.goto(URL + "?zwei")
        zwei.wait_for_timeout(4000)
        zwei.bring_to_front()
        ziel = sw[0].evaluate(ANTIPPEN)
        gut("zwei Tabs offen: nach vorn kommt der, in dem BitDM laeuft", ziel == URL, str(ziel))
        zwei.close()
        ben.s.wait_for_timeout(1500)
        antwort = ben.s.evaluate("() => window.testAntippen || null")
        gut("antippen sagt BitDM Bescheid, welcher Chat gemeint ist, und nimmt die Meldung weg",
            bool(antwort) and antwort.get("bitdm") == "angeklickt" and bool(antwort.get("marke"))
            and ben.meldungen() == [])
        ben.bild("4-nach-antippen")
    ben.s.evaluate("""() => { delete document.visibilityState; delete document.hidden;
      document.dispatchEvent(new Event('visibilitychange')); window.dispatchEvent(new Event('focus')); }""")
    andere.close()
    ben.s.bring_to_front()
    time.sleep(2)
    gut("wer zurueckkommt, sieht keine alte Meldung mehr", ben.meldungen() == [])
    if art != "chromium":
        if ECHT:
            _echter_anstoss(anna, ben)
        return

    # ── Geschlossen: Browser-Push, ab Werk aus ──
    push = ben.anstoesse
    vor = len(push())
    n = ben.einstellung("^Meldungen & Empfang", "^Melden, wenn BitDM geschlossen")
    ben.bild("4-schalter-aus")
    gut("der Schalter nennt Google beim Namen und ist aus",
        any("Google" in x["t"] for x in ben.baum()) and ben.s.evaluate("() => localStorage.getItem('test-push')") is None)
    ben.s.mouse.click(n["x"], n["y"])
    time.sleep(2.5)
    ben.bild("5-schalter-an")
    abo = ben.s.evaluate("() => localStorage.getItem('test-push')")
    gut("eingeschaltet: beim Browser angemeldet", abo is not None)
    ben.merke_adresse()
    ohne = ben.hinterlegt()
    n = ben.rolle_zu("^Ruhezeiten")
    ben.s.mouse.click(n["x"], n["y"])
    time.sleep(1)
    mit = ben.hinterlegt()
    ben.bild("5-ruhezeit")
    gut("die Ruhezeit kommt beim Service Worker an",
        ohne["von"] == -1 and (mit["von"], mit["bis"]) == (1320, 420), json.dumps(mit, ensure_ascii=False))
    # Der Service Worker bleibt, die Seite geht.
    leer = ben.k.new_page()
    # Dieselbe Herkunft, aber nicht BitDM: sonst gaelte es als offen.
    leer.goto(f"http://localhost:{SEITE}/health")
    ben.s.close()
    time.sleep(2)
    anna.sage("Noch ein Geheimnis")
    anna.sage("Und noch eins")
    ende = time.time() + 20
    while time.time() < ende and len(push()) == vor:
        time.sleep(0.5)
    time.sleep(2)
    neu = push()[vor:]
    gut("geschlossen: genau ein Anstoss, leer und unterschrieben",
        len(neu) == 1 and neu[0]["laenge"] == 0 and neu[0]["auth"].startswith("vapid")
        and neu[0]["pfad"] in json.loads(abo)["e"], json.dumps(neu))
    cdp = ben.k.new_cdp_session(leer)
    nummern: list[str] = []
    cdp.on("ServiceWorker.workerRegistrationUpdated", lambda e: nummern.extend(
        r["registrationId"] for r in e["registrations"] if r["scopeURL"].endswith("/melden/")))
    cdp.send("ServiceWorker.enable")
    leer.wait_for_timeout(1500)
    ben.s = leer
    # Einmal mitten in der Ruhezeit, einmal ausserhalb. Die Uhr des Rechners
    # bleibt, die hinterlegte Zeit wandert.
    still = []
    for um in (-30, 60):
        leer.evaluate("""async (um) => { const c = await caches.open('bitdm-melder'), wo = '/app/melder-text';
          const h = await (await c.match(wo)).json(), j = new Date();
          h.von = (j.getHours() * 60 + j.getMinutes() + um + 1440) % 1440; h.bis = (h.von + 120) % 1440;
          await c.put(wo, new Response(JSON.stringify(h))); }""", um)
        cdp.send("ServiceWorker.deliverPushMessage", {
            "origin": f"http://localhost:{SEITE}", "registrationId": nummern[0], "data": ""})
        leer.wait_for_timeout(1500)
        still += [m["still"] for m in ben.meldungen()]
    gut("in der Ruhezeit ohne Ton, sonst mit", still == [True, False], str(still))
    ende, da = time.time() + 15, []
    while time.time() < ende and not da:
        da = ben.meldungen()
        leer.wait_for_timeout(500)
    if not da:
        print("    Anmeldungen:", nummern, "| Service Worker:", [w.url for w in ben.k.service_workers],
              "| Erlaubnis:", leer.evaluate("() => Notification.permission"),
              "|", leer.evaluate("async () => (await navigator.serviceWorker.getRegistrations()).map((r) => r.scope + ' ' + (r.active && r.active.state))"))
    gut("der Anstoss wird zur Meldung, neutral und in BitDMs Sprache",
        len(da) == 1 and da[0]["text"] == "Vielleicht wartet eine neue Nachricht.",
        json.dumps(da, ensure_ascii=False))
    sw = [w for w in ben.k.service_workers if w.url.endswith("melder.js")]
    ziel = sw[0].evaluate(ANTIPPEN)
    gut("antippen oeffnet BitDM, nicht die Startseite", ziel == URL, str(ziel))
    ben.s = ben.k.new_page()
    ben._horche(ben.s)
    ben.s.goto(URL)
    leer.close()
    ben.entsperre()
    ben.chat()
    ben.warte("Und noch eins")
    ben.bild("6-wieder-da")
    time.sleep(1)
    gut("wieder offen: die Nachrichten sind da, die Meldung ist weg", ben.meldungen() == [])


def _stoerungen(anna: Mensch, ben: Mensch, proben: Path) -> None:
    ben.chat()
    # Chrome merkt sich bis zu 30 Sekunden, wie viel Platz noch ist. Deshalb faellt
    # die Grenze zuerst, und geprueft wird sie zum Schluss.
    cdp = ben.k.new_cdp_session(ben.s)
    ort = {"origin": f"http://localhost:{SEITE}"}
    viel = proben / "viel.bin"
    viel.write_bytes(secrets.token_bytes(12 << 20))
    anna.waehle("^Datei anh.ngen", [viel])
    anna.tippe("^Senden$")
    ben.warte("^Datei holen|^Holen", 60)
    time.sleep(1)
    cdp.send("Storage.overrideQuotaForOrigin", {**ort, "quotaSize": 1})
    seit = time.time()

    # ── Die gewaehlte Datei ist weg, bevor sie hinausgeht ──
    fort = proben / "fort.bin"
    fort.write_bytes(secrets.token_bytes(3 << 20))
    ben.waehle("^Datei anh.ngen", [fort])
    ben.warte("^Senden$")
    fort.unlink()
    ben.tippe("^Senden$")
    gut("die gewaehlte Datei ist weg: das steht da",
        ben.warte("kann diese Datei nicht lesen", 30) is not None)

    # ── Kein Platz mehr ──
    time.sleep(max(0, 33 - (time.time() - seit)))
    ben.tippe("^Datei holen|^Holen")
    ben.warte("gibt BitDM keinen Platz mehr", 40)
    ben.bild("7-kein-platz")
    cdp.send("Storage.overrideQuotaForOrigin", ort)
    ben.tippe("^Nochmal versuchen|^Datei holen|^Holen", sekunden=30)
    while ben.finde("^Datei holen|%"):
        time.sleep(0.5)
    name, da = ben.speichere(r"viel\.bin")
    gut("Speicher voll: es steht da, und danach geht es", sha(da) == sha(viel.read_bytes()), name)

    # ── Ein Start, bei dem IndexedDB klemmt ──
    vorher = set(ben.ablage()["zeilen"])
    ben.s.evaluate("() => sessionStorage.setItem('test-klemmt', '1')")
    ben.s.reload()
    ben.entsperre()
    ben.chat()
    time.sleep(1)
    n = [x for x in ben.baum() if re.match("^Speichern$", x["t"])][-1]
    ben.s.mouse.click(n["x"], n["y"])
    ben.tippe("^Speichern unter|^Speichern .*…")
    ben.warte("Lade die Seite neu", 20)
    ben.s.evaluate("() => sessionStorage.removeItem('test-klemmt')")
    ben.s.reload()
    ben.entsperre()
    ben.chat()
    name, da = ben.speichere(r"viel\.bin")
    gut("klemmt der Speicher, gilt nichts als weg: nach dem Neuladen ist alles da",
        sha(da) == sha(viel.read_bytes()) and vorher <= set(ben.ablage()["zeilen"]))

    # ── Verwaistes geht beim naechsten Start ──
    ben.s.evaluate("""() => new Promise((ja) => { const f = indexedDB.open('bitdm-dateien');
      f.onsuccess = () => { const t = f.result.transaction(['zeilen', 'stuecke'], 'readwrite');
        t.objectStore('zeilen').put({ id: 5, laenge: 3, geaendert: 1 }, 'anhaenge/verwaist');
        t.objectStore('stuecke').put(new Uint8Array(3), [5, 0]);
        t.oncomplete = () => { f.result.close(); ja(); }; }; })""")
    ben.s.reload()
    ben.entsperre()
    time.sleep(2)
    gut("was zu keiner Nachricht gehoert, raeumt der Start weg",
        set(ben.ablage()["zeilen"]) == vorher)

    # ── Eingefroren: die Leitung steht, aber niemand ist da ──
    push = ben.anstoesse
    ben.merke_adresse()
    vor = len(push())
    cdp = ben.k.new_cdp_session(ben.s)
    cdp.send("Debugger.enable")
    cdp.send("Debugger.pause")
    anna.sage("Bist du noch da")
    ende = time.time() + 25
    while time.time() < ende and len(push()) == vor:
        time.sleep(0.5)
    kam = len(push()) - vor
    cdp.send("Debugger.disable")
    gut("eingefroren bei stehender Leitung: der Anstoss kommt trotzdem", kam == 1, str(kam))
    ben.chat()
    ben.warte("Bist du noch da")


def _zeilen(anna: Mensch, ben: Mensch) -> None:
    """Funktionstest vom 25.12.2026, B-009: Umbrueche gingen verloren."""
    def tippe_zwei(eins: str, zwei: str) -> None:
        anna.s.keyboard.insert_text(eins)
        anna.s.keyboard.press("Shift+Enter")
        time.sleep(0.3)
        anna.s.keyboard.insert_text(zwei)
        time.sleep(0.3)
        anna.s.keyboard.press("Enter")

    anna.schreibe("^Nachricht$", "Anfang ")
    tippe_zwei("oben", "unten")
    ben.warte(r"Anfang oben\nunten")
    anna.schreibe("^Nachricht$", "eins\nzwei\ndrei")
    anna.s.keyboard.press("Enter")
    ben.warte(r"eins\nzwei\ndrei")
    time.sleep(0.6)
    gut("mehrere Zeilen, getippt und eingefuegt; die Eingabetaste schickt ab",
        not anna.finde("^Nachricht$")["t"].count("\n"))
    # OHNE VORLESEHILFE nimmt Flutter ein anderes Feld. Sie laesst sich nicht wieder
    # ausschalten; nach dem Neuladen ist sie es, bis jemand den Baum liest.
    feld = anna.finde("^Nachricht$")
    chat = next(n for n in anna.baum() if re.match("[A-Z2-7]{4}…", n["t"]) and n["x"] < 300)
    anna.s.goto("about:blank")
    anna.s.goto(URL)
    time.sleep(9)
    anna.s.keyboard.insert_text(anna.passwort)
    time.sleep(0.5)
    with anna.s.expect_websocket(timeout=60000):
        anna.s.keyboard.press("Enter")
    time.sleep(5)
    # Zweimal: der erste Klick schliesst nur die Frage nach den zwoelf Woertern.
    for n in (chat, chat, feld):
        anna.s.mouse.click(n["x"], n["y"])
        time.sleep(1.5)
    tippe_zwei("ohne Hilfe oben", "ohne Hilfe unten")
    anna.bild("1-ohne-vorlesehilfe")
    ben.warte(r"ohne Hilfe oben\nohne Hilfe unten")
    gut("dasselbe ohne Vorlesehilfe")
    # UND JETZT KOMMT SIE DAZU (B-012): in WebKit nahm danach kein Feld mehr etwas an.
    anna.chat()
    anna.sage("Hilfe kam spaeter dazu")
    ben.warte("Hilfe kam spaeter dazu")
    anna.s.goto("about:blank")
    anna.s.goto(URL)
    time.sleep(9)
    anna.entsperre()
    anna.chat()
    gut("Vorlesehilfe erst nach dem ersten Feld: Schreiben und Entsperren gehen")


def _push_adressen(arbeit: Path) -> dict[str, str]:
    """Welche Adresse der Relay je Identitaet kennt."""
    with sqlite3.connect(f"file:{arbeit}/dienste/relay.db?mode=ro", uri=True) as db:
        return dict(db.execute("SELECT user_id, push_endpoint FROM identities WHERE push_endpoint IS NOT NULL"))


def _push_wechsel(ben: Mensch, arbeit: Path) -> None:
    """Browser-Push an, "Alles loeschen", neue Identitaet, wieder an. Das Abmelden kommt
    nicht durch: einmal nur beim Dienst, einmal gar nicht. Der Relay darf beide trotzdem
    nie unter derselben Adresse sehen."""
    HOLE = """async () => { const r = await navigator.serviceWorker.getRegistration('/app/melden/');
      const a = r && await r.pushManager.getSubscription(); return a && a.endpoint; }"""

    def einschalten() -> str:
        n = ben.einstellung("^Meldungen & Empfang", "^Melden, wenn BitDM geschlossen")
        ben.s.mouse.click(n["x"], n["y"])
        ende = time.time() + 40
        while time.time() < ende:
            time.sleep(1)
            da = ben.s.evaluate(HOLE)
            if da and da in _push_adressen(arbeit).values():
                return da
        ben.bild("push-wechsel")
        raise AssertionError(f"Push geht nicht an (im Browser: {bool(da)})")

    def loeschen_und_neu(klebt: str) -> None:
        ben.s.evaluate("(w) => { window.testKlebt = w; }", klebt)
        ben.uebersicht()
        n = ben.rolle_zu("^Panik-Modus")
        ben.s.mouse.click(n["x"], n["y"])
        ben.warte("^Alles l.schen")
        knopf = [x for x in ben.baum() if x["k"] and re.search("l.schen", x["t"], re.I) and x["h"] < 80]
        ben.s.mouse.click(knopf[-1]["x"], knopf[-1]["y"])
        time.sleep(1.5)
        if ben.finde("^(App-)?Passwort"):
            ben.schreibe("^(App-)?Passwort", ben.passwort)
            ben.s.keyboard.press("Enter")
        ben.warte("^Identit.t erstellen", 40)
        ben.anlegen()

    adressen = [einschalten()]
    for klebt in ("abo", "alles"):
        vorher = set(_push_adressen(arbeit))
        loeschen_und_neu(klebt)
        time.sleep(3)
        gut(f"neue Identitaet ({klebt}): von selbst geht keine Adresse hin",
            set(_push_adressen(arbeit)) <= vorher)
        # Beim Einschalten klebt nur noch das Abonnement selbst.
        ben.s.evaluate("() => { window.testKlebt = 'abo'; }")
        adressen.append(einschalten())
        gut(f"neue Identitaet ({klebt}): beim Einschalten eine neue Adresse",
            len(set(adressen)) == len(adressen), f"{len(set(adressen))} verschiedene von {len(adressen)}")


FOKUS = """() => { let a = document.activeElement;
  while (a && a.shadowRoot && a.shadowRoot.activeElement) a = a.shadowRoot.activeElement;
  // Nicht `body` und nicht der Rahmen: deren Text ist die ganze Seite.
  return a && /^(flt-semantics|input|textarea)$/.test(a.localName)
      ? (a.getAttribute('aria-label') || a.textContent || a.localName).trim() : ''; }"""


def _ohne_maus(anna: Mensch) -> None:
    """Funktionstest vom 25.12.2026, B-022: Plus, Uhr, Infos und das Menue einer Nachricht
    kamen mit Tab nie dran."""
    anna.chat()
    soll = {"Plus": "Datei, Umfrage", "Uhr": "Selbstl.schend", "Infos": "Infos zum Chat",
            # Mit dem Absender vorn: die Zeile in der Chatliste nennt den Text auch.
            "Nachricht": r"^(Du|Gegen.ber)\s"}
    gesehen: list[str] = []
    for _ in range(45):
        anna.s.keyboard.press("Tab")
        time.sleep(0.12)
        gesehen.append(anna.s.evaluate(FOKUS))
        if all(any(re.search(m, g) for g in gesehen) for m in soll.values()):
            break
    fehlt = [n for n, m in soll.items() if not any(re.search(m, g) for g in gesehen)]
    gut("mit Tab: Plus, Uhr, Infos und die Nachricht", not fehlt,
        f"fehlt: {fehlt}, gesehen: {sorted({g[:30] for g in gesehen})}" if fehlt else f"{len(gesehen)} Drucke")
    for _ in range(45):
        if re.search(soll["Nachricht"], anna.s.evaluate(FOKUS)):
            break
        anna.s.keyboard.press("Tab")
        time.sleep(0.12)
    anna.bild("10-nachricht-fokus")
    anna.s.keyboard.press("Enter")
    anna.warte("^Antworten$", 10)
    anna.bild("10-menue-ohne-maus")
    anna.s.keyboard.press("Escape")
    time.sleep(1)
    gut("und Eingabe oeffnet ihr Menue", anna.finde("^Antworten$") is None)
    anna.sage("Ohne Maus")


# Je Gruppe der Einstellungen: ihre Zeile in der Uebersicht und etwas, das nur darin steht.
GRUPPEN = {
    "Identit.t & Ger.te": "^12 W.rter aufteilen",
    "App-Sperre": "^App-Passwort",
    "Privatsph.re": "^Lesebest.tigung",
    "Sicherung": "^Erstellen$",
    "Notfall": "^Panik-Wort",
    "Meldungen & Empfang": "^Ruhezeiten",
    "Chats & Fotos": "folgen",
    "Verbindung": "^Verbindung pr.fen",
    "Aussehen & Sprache": "^Schriftgr..e",
    "Bitcoin-Wallet": "Browser",
    "Hilfe": "^Wie |^Was |^Warum ",
    ".ber BitDM": "Nutzungsregeln",
}


def _einstellungen(m: Mensch) -> None:
    """Die Einstellungen seit dem 25.12.2026: eine Uebersicht, dahinter Gruppen."""
    s = m.s
    da = lambda muster: m.finde(muster) is not None  # noqa: E731

    def in_gruppe(name: str, drin: str) -> None:
        m.uebersicht()
        n = m.rolle_zu("^" + name)
        s.mouse.click(n["x"], n["y"])
        m.warte(drin, 15)
        time.sleep(0.6)

    if THEMA:
        m.chat() if not da("^Notiz an mich") else m.tippe("^Notiz an mich")
        m.sage(f"/theme {THEMA}")
        time.sleep(3)
    for art, breite, hoehe in (("breit", 1280, 860), ("schmal", 390, 844)):
        s.set_viewport_size({"width": breite, "height": hoehe})
        time.sleep(1.5)
        fehlt = []
        for i, (name, drin) in enumerate(GRUPPEN.items()):
            in_gruppe(name, drin)
            m.bild(f"e-{THEMA or 'nocturne'}-{art}-{i:02}")
            # DIE ZURUECK-TASTE DES BROWSERS fuehrt genau eine Seite zurueck.
            s.go_back()
            time.sleep(1.2)
            if not da("^Einstellung suchen"):
                fehlt.append(name)
        gut(f"{art}: jede Gruppe geht auf, und Zurueck fuehrt zur Uebersicht", not fehlt, ", ".join(fehlt))
        s.go_back()
        time.sleep(1.2)
        gut(f"{art}: noch einmal Zurueck fuehrt zu den Chats", not da("^Einstellung suchen") and da("^Neue Gruppe"))

        # ── Suche ──
        m.uebersicht()
        feld = m.finde("^Einstellung suchen", feld=True)["y"]
        for wort, ziel, drin in (("dunkel", "Erscheinungsbild", "^Schriftgr..e"),
                                 ("Backup", "^Sicherung", "^Erstellen$")):
            m.schreibe("^Einstellung suchen", wort)
            time.sleep(0.8)
            jetzt = m.finde("^Einstellung suchen", feld=True)["y"]
            gut(f"{art}: das Suchfeld bleibt, wo es ist", abs(jetzt - feld) < 2, f"{feld:.0f} und {jetzt:.0f}")
            m.bild(f"e-{THEMA or 'nocturne'}-{art}-suche-{wort}")
            treffer = [n for n in m.baum() if n["k"] and re.search(ziel, n["t"], re.I)]
            if not treffer:
                gut(f"{art}: die Suche findet „{wort}“", False, " · ".join(n["t"][:40] for n in m.baum())[:400])
                continue
            s.mouse.click(treffer[0]["x"], treffer[0]["y"])
            time.sleep(1.2)
            gut(f"{art}: die Suche nach „{wort}“ oeffnet die Gruppe", da(drin))
            s.go_back()
            time.sleep(1.2)
        m.uebersicht()
        m.schreibe("^Einstellung suchen", "")

    s.set_viewport_size({"width": 1280, "height": 860})
    time.sleep(1.5)

    # ── Nur mit der Tastatur ──
    m.uebersicht()
    s.evaluate("() => document.activeElement && document.activeElement.blur()")
    gesehen = _tabs(m, 60, lambda g: bool(re.match(".ber BitDM", g)))
    fehlt = [g for g in GRUPPEN if not any(re.search("^" + g, x) for x in gesehen)]
    gut("mit Tab kommt man an jede Gruppe", not fehlt,
        f"fehlt {fehlt}, gesehen {[g[:24] for g in gesehen]}" if fehlt else f"{len(gesehen)} Drucke")
    for name, drin, soll in (
            ("Privatsph.re", "^Lesebest.tigung", ["Lesebest.tigung", "Tipp"]),
            ("App-Sperre", "^App-Passwort", ["App-Passwort"]),
            ("Aussehen & Sprache", "^Schriftgr..e", ["Deutsch", "Nocturne", "Kontrast"])):
        m.uebersicht()
        for _ in range(60):
            if re.search("^" + name, s.evaluate(FOKUS)):
                break
            s.keyboard.press("Tab")
            time.sleep(0.12)
        s.keyboard.press("Enter")
        try:
            m.warte(drin, 10)
        except AssertionError:
            gut(f"Eingabe oeffnet „{name}“", False)
            continue
        time.sleep(0.8)
        # Der Rahmen um die ganze Seite heisst wie alles darin.
        gesehen = _tabs(m, 45, lambda g, soll=soll: len(g) < 200 and bool(re.search(soll[-1], g)))
        gesehen = [g for g in gesehen if len(g) < 200]
        fehlt = [x for x in soll if not any(re.search(x, g) for g in gesehen)]
        gut(f"mit Tab durch „{name}“", not fehlt,
            f"fehlt {fehlt}, gesehen {[g[:24] for g in gesehen]}" if fehlt else f"{len(gesehen)} Drucke")
        m.bild(f"e-{THEMA or 'nocturne'}-tab-{name[:4]}")
        s.keyboard.press("Escape")
        time.sleep(1)
        gut(f"Escape verlaesst „{name}“", da("^Einstellung suchen"))

    # ── Sperren, waehrend eine Gruppe offen ist, und neu laden ──
    in_gruppe("Notfall", "^Panik-Wort")
    s.reload()
    m.entsperre()
    time.sleep(1)
    m.bild("e-nach-neuladen")
    gut("neu geladen aus einer Gruppe: gesperrt, danach wieder bedienbar", da("^Einstellungen$"))
    in_gruppe("App-Sperre", "^App-Passwort")
    n = m.rolle_zu("^Sofort$|^Sofort")
    s.mouse.click(n["x"], n["y"])
    time.sleep(1.2)
    if da("^Trotzdem"):
        m.tippe("^Trotzdem")
    if m.finde("Best.tige, dass"):
        m.schreibe("^(App-)?Passwort", m.passwort)
        s.keyboard.press("Enter")
        time.sleep(3)
    in_gruppe("Identit.t & Ger.te", "^12 W.rter aufteilen")
    s.evaluate("""() => { Object.defineProperty(document, 'visibilityState', { get: () => 'hidden', configurable: true });
      document.dispatchEvent(new Event('visibilitychange')); window.dispatchEvent(new Event('blur')); }""")
    time.sleep(3)
    s.evaluate("""() => { delete document.visibilityState;
      document.dispatchEvent(new Event('visibilitychange')); window.dispatchEvent(new Event('focus')); }""")
    time.sleep(1.5)
    m.bild("e-gesperrt")
    gut("weggelegt bei offener Gruppe: gesperrt, und nichts davon ist zu lesen",
        da("Entsperren") and not da("^12 W.rter aufteilen"))
    # ZURUECK verlaesst hier die Seite, wie von der Chatliste aus. Nur in die Gruppe darf es nicht fuehren.
    # `wait_for_timeout` statt `sleep`: im Schlaf erfaehrt Playwright die neue Adresse nicht.
    s.go_back()
    s.wait_for_timeout(3000)
    weg = not s.url.startswith(URL)
    gut("Zurueck am Sperrbildschirm fuehrt nicht hinein",
        weg or da("Entsperren") and not da("^12 W.rter aufteilen"), s.url)
    if weg:
        s.goto(URL)
    m.entsperre()
    time.sleep(1)
    m.bild("e-entsperrt")
    gut("entsperrt: wieder bedienbar", da("^Einstellungen$"))
    in_gruppe("Verbindung", "^Verbindung pr.fen")


def _tabs(m: Mensch, hoechstens: int, genug) -> list[str]:
    """Was der Reihe nach den Fokus bekommt."""
    gesehen: list[str] = []
    for _ in range(hoechstens):
        m.s.keyboard.press("Tab")
        time.sleep(0.15)
        gesehen.append(m.s.evaluate(FOKUS))
        if genug(gesehen[-1]):
            break
    return gesehen


def _doppelklick(anna: Mensch) -> None:
    """B-021: mit Vorlesehilfe lagen danach zwei gleiche Fenster uebereinander."""
    for warten in (0, 120, 220):
        n = anna.rolle_zu("^Neue Gruppe")
        anna.s.mouse.click(n["x"], n["y"])
        if warten:
            anna.s.wait_for_timeout(warten)
        anna.s.mouse.click(n["x"], n["y"])
        time.sleep(1.5)
        offen = anna.finde("^Abbrechen$")
        if offen:
            anna.s.mouse.click(offen["x"], offen["y"])
            time.sleep(1.2)
        gut(f"Doppelklick ({warten} ms) oeffnet ein Fenster",
            bool(offen) and anna.finde("^Abbrechen$") is None,
            "keins" if not offen else "zwei" if anna.finde("^Abbrechen$") else "")


def _markiert_und_geloescht(anna: Mensch, ben: Mensch) -> None:
    """B-020: die offene Liste "Markiert" geht mit, wenn sich eine Nachricht aendert."""
    ben.sage("Bitte wieder vergessen")
    anna.warte("Bitte wieder vergessen")
    # Links die Chatliste, rechts der Verlauf. Dort steht der Text auch in der Ansage fuer
    # die Vorlesehilfe, und die ist einen Punkt gross.
    blase = lambda m: min((x for x in m.baum() if "Bitte wieder vergessen" in x["t"]
                           and x["x"] > 350 and x["h"] > 15 and x["w"] > 60),
                          key=lambda x: x["w"] * x["h"])
    n = blase(anna)
    anna.s.mouse.click(n["x"], n["y"], button="right")
    anna.tippe("^Markieren$")
    anna.tippe("^(★|Markiert)")
    time.sleep(1)
    links = lambda: [x["t"][:60] for x in anna.baum() if "Bitte wieder vergessen" in x["t"] and x["x"] < 350]
    da = bool(links())
    n = blase(ben)
    ben.s.mouse.click(n["x"], n["y"], button="right")
    ben.tippe("^F.r alle l.schen$")
    ben.warte("^Abbrechen$")
    knopf = [x for x in ben.baum() if x["k"] and re.search("l.schen$", x["t"], re.I) and x["h"] < 80]
    ben.s.mouse.click(knopf[-1]["x"], knopf[-1]["y"])
    anna.warte("Nachricht wurde gel.scht")
    time.sleep(1.5)
    anna.bild("10-markiert")
    gut("Markiert: fuer alle geloescht ist auch dort weg", da and not links()
        and not anna.finde("Bitte wieder vergessen"), "" if da else "stand nie dort")
    anna.tippe("^Alle($|,)")


def _voller_speicher(anna: Mensch, ben: Mensch) -> None:
    """Funktionstest vom 25.12.2026, B-001: Bens Browser nimmt nichts mehr an, beide
    schreiben, und dann laedt er neu. Danach fehlten Nachrichten, auch solche, die
    bei Anna "Gelesen" hiessen, und der Chat blieb fuer immer still."""
    ben.chat()
    anna.chat()
    cdp = ben.k.new_cdp_session(ben.s)
    ort = {"origin": f"http://localhost:{SEITE}"}
    cdp.send("Storage.overrideQuotaForOrigin", {**ort, "quotaSize": 1})
    time.sleep(33)
    t0 = time.time()
    ben.sage("Ben bei vollem Speicher")
    ben.warte("kann gerade nichts speichern", 30)
    gut("Speicher voll: der Chat sagt es", dazu=f"nach {time.time() - t0:.1f} s")
    for i in (1, 2, 3):
        anna.sage(f"Anna bei vollem Speicher {i}")
    ben.warte("Anna bei vollem Speicher 3")
    ben.sage("Ben noch einmal")
    ben.warte("^Nicht gesendet")
    time.sleep(4)
    ben.bild("9-speicher-voll")
    anna.bild("9-ben-ist-voll")
    gut("und nichts ging hinaus, auch keine Quittung",
        not anna.finde("Ben bei vollem|Ben noch einmal")
        and not anna.finde("vollem Speicher 3.*(Zugestellt|Gelesen)"))
    ben.s.reload()
    ben.entsperre()
    ben.chat()
    for i in (1, 2, 3):
        ben.warte(f"Anna bei vollem Speicher {i}")
    gut("neu geladen: Annas Nachrichten kommen noch einmal")
    cdp.send("Storage.overrideQuotaForOrigin", ort)
    ende = time.time() + 60
    while time.time() < ende and ben.finde("kann gerade nichts speichern"):
        time.sleep(1)
    _hin_und_her(anna, ben, "Wieder Platz")
    gut("wieder Platz: der Chat geht in beide Richtungen weiter")


def _hin_und_her(anna: Mensch, ben: Mensch, was: str) -> None:
    for i in (1, 2):
        anna.sage(f"{was}, Anna {i}")
        ben.warte(f"{was}, Anna {i}")
        ben.sage(f"{was}, Ben {i}")
        anna.warte(f"{was}, Ben {i}")


# Die ganze Datenbank von SQLite in IndexedDB, heraus und wieder hinein.
STAND = """async (hinein) => {
  const db = await new Promise((ja, nein) => { const f = indexedDB.open('bitdm');
    f.onsuccess = () => ja(f.result); f.onerror = () => nein(f.error); });
  const t = db.transaction(['files', 'blocks'], hinein ? 'readwrite' : 'readonly');
  const fertig = new Promise((ja, nein) => { t.oncomplete = ja; t.onabort = () => nein(t.error); });
  const aus = {};
  for (const wo of ['files', 'blocks']) {
    const l = t.objectStore(wo);
    if (hinein) {
      l.clear();
      for (const [k, w] of hinein[wo]) l.put(wo === 'files' ? w : Uint8Array.from(atob(w), (c) => c.charCodeAt(0)).buffer, k);
    } else {
      const f = l.openCursor(); aus[wo] = [];
      f.onsuccess = () => { const c = f.result; if (!c) return;
        aus[wo].push([c.key, wo === 'files' ? c.value : btoa(String.fromCharCode(...new Uint8Array(c.value)))]); c.continue(); };
    }
  }
  await fertig;
  db.close();
  return aus;
}"""


def _alter_stand(anna: Mensch, ben: Mensch) -> None:
    """Ben steht auf einem aelteren Stand, als Anna kennt. Beide Chats sagen es, und
    ein Knopf bringt sie wieder zusammen (core/sitzung_gestoert.dart)."""
    ben.chat()
    anna.chat()
    _hin_und_her(anna, ben, "Vorher")
    time.sleep(3)
    alt = ben.s.evaluate(STAND)
    _hin_und_her(anna, ben, "Dazwischen")
    ben.s.goto(f"http://localhost:{SEITE}/health")
    ben.s.evaluate(STAND, alt)
    ben.s.goto(URL)
    ben.entsperre()
    ben.chat()
    gut("zurueckgesetzt: Ben kennt das Letzte nicht mehr", not ben.finde("Dazwischen, Anna 2"))
    anna.sage("Liest du mich")
    ben.warte("gerade nicht lesen", 60)
    anna.warte("gerade nicht lesen", 60)
    ben.bild("10-alter-stand")
    anna.bild("10-alter-stand")
    gut("alter Stand: beide Chats sagen es", not ben.finde("Liest du mich"))
    ben.tippe("Verschl.sselung erneuern")
    ben.warte("Liest du mich", 60)
    _hin_und_her(anna, ben, "Erneuert")
    gut("erneuert: was nicht ankam, kommt nach, und es geht weiter",
        not ben.finde("gerade nicht lesen") and not anna.finde("gerade nicht lesen"))


def _echter_anstoss(anna: Mensch, ben: Mensch) -> None:
    """Firefox meldet sich bei Mozilla ohne Konto an. Deshalb geht hier der ganze
    Weg: Relay, Bote, Mozilla, Firefox, Meldung."""
    n = ben.einstellung("^Meldungen & Empfang", "^Melden, wenn BitDM geschlossen")
    gut("der Schalter nennt Mozilla beim Namen", any("Mozilla" in x["t"] for x in ben.baum()))
    ben.s.mouse.click(n["x"], n["y"])
    ende, wo = time.time() + 40, None
    while time.time() < ende and not wo:
        time.sleep(1)
        wo = ben.s.evaluate("""async () => { const r = await navigator.serviceWorker.getRegistration('/app/melden/');
          const a = r && await r.pushManager.getSubscription(); return a && new URL(a.endpoint).host; }""")
    ben.bild("5-schalter-an")
    gut("bei Mozilla angemeldet", wo == "updates.push.services.mozilla.com", str(wo))
    leer = ben.k.new_page()
    leer.goto(f"http://localhost:{SEITE}/health")
    ben.s.close()
    ben.s = leer
    time.sleep(2)
    anna.sage("Noch ein Geheimnis")
    anna.sage("Und noch eins")
    ende, da, t0 = time.time() + 60, [], time.time()
    while time.time() < ende and not da:
        da = ben.meldungen()
        leer.wait_for_timeout(300)
    dauer = time.time() - t0
    gut("geschlossen: der Anstoss kommt ueber Mozilla an und wird zur Meldung",
        len(da) == 1 and da[0]["text"] == "Vielleicht wartet eine neue Nachricht.",
        f"{dauer:.1f} s, {json.dumps(da, ensure_ascii=False)}")
    ben.s = ben.k.new_page()
    ben._horche(ben.s)
    ben.s.goto(URL)
    leer.close()
    ben.entsperre()
    ben.chat()
    ben.warte("Und noch eins")
    time.sleep(1)
    gut("wieder offen: die Nachrichten sind da, die Meldung ist weg", ben.meldungen() == [])


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--innen":
        _innen(sys.argv[2])
    elif len(sys.argv) >= 4 and sys.argv[1] == "dienste":
        dienste(Path(sys.argv[2]).resolve(), Path(sys.argv[3]).resolve())
    elif len(sys.argv) >= 3 and sys.argv[1] == "lauf":
        sys.exit(lauf(Path(sys.argv[2]).resolve(), sys.argv[3] if len(sys.argv) > 3 else "chromium"))
    else:
        raise SystemExit(__doc__)
