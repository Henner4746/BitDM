#!/usr/bin/env python3
"""Der echte Zurueck-Knopf des Browsers, aus einer Gruppe der Einstellungen bis hinaus.

    python3 web_zurueck.py ARBEITSORDNER [firefox|chromium]

Die Dienste muessen laufen (web_zwei_browser.py dienste ...), dazu Xvfb und libXtst.

WARUM NICHT `page.go_back()`: das geht immer genau einen Eintrag zurueck. Der Knopf im Browser
ueberspringt Eintraege, auf denen niemand etwas angetippt hat, und fuehrte in Firefox bis
26.12.2026 aus BitDM hinaus (web/zurueck.js). Hier bekommt das Fenster selbst Alt+Links.
"""
import ctypes
import os
import sys
import time
from pathlib import Path

from playwright.sync_api import sync_playwright

import web_zwei_browser as w

VORHER = w.URL.replace("/app/", "/vorher")
ALT, LINKS = 0xFFE9, 0xFF51


class Knopf:
    """Drueckt Alt+Links im Fenster auf dem Bildschirm [name]."""

    def __init__(self, name: str):
        self.x, self.t = ctypes.CDLL("libX11.so.6"), ctypes.CDLL("libXtst.so.6")
        self.x.XOpenDisplay.restype = ctypes.c_void_p
        self.x.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
        self.x.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]
        self.t.XTestFakeKeyEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]
        self.t.XTestFakeMotionEvent.argtypes = [ctypes.c_void_p] + [ctypes.c_int] * 3 + [ctypes.c_ulong]
        self.d = self.x.XOpenDisplay(name.encode())

    def zurueck(self) -> None:
        # Ohne Fensterverwaltung bekommt die Tasten, wer unter der Maus liegt.
        self.t.XTestFakeMotionEvent(self.d, -1, 600, 500, 0)
        self.x.XSync(self.d, 0)
        time.sleep(0.1)
        alt, links = (self.x.XKeysymToKeycode(self.d, k) for k in (ALT, LINKS))
        for taste, an in ((alt, 1), (links, 1), (links, 0), (alt, 0)):
            self.t.XTestFakeKeyEvent(self.d, taste, an, 0)
            self.x.XSync(self.d, 0)
            time.sleep(0.05)


class MitFenster:
    """Chromium laeuft sonst ohne Fenster, und dann gibt es keinen Knopf."""

    def __init__(self, browser, art: str):
        self.browser, self.art = browser, art

    def launch_persistent_context(self, ordner, **e):
        if self.art == "chromium":
            e = {**e, "headless": False, "env": {**os.environ, "DISPLAY": w.Mensch._bildschirm()}}
        return self.browser.launch_persistent_context(ordner, **e)


def lauf(arbeit: Path, art: str) -> int:
    schirme: list[str] = []
    neuer = w.Mensch._bildschirm

    def merke() -> str:
        schirme.append(neuer())
        return schirme[-1]

    w.Mensch._bildschirm = staticmethod(merke)
    print(f"═══ {art}, der echte Knopf", flush=True)
    with sync_playwright() as echt:
        spiel = type("Spiel", (), {art: MitFenster(getattr(echt, art), art)})()
        for name, vorher, warten in (("gleich", True, 0), ("spaeter", True, 30), ("allein", False, 30)):
            m = w.Mensch(f"zurueck-{name}", spiel, arbeit, art)
            s, knopf = m.s, Knopf(schirme[-1])

            def druecke(s=s, knopf=knopf) -> str:
                knopf.zurueck()
                s.wait_for_timeout(1800)
                return s.url

            if name == "gleich":
                # Gegenprobe: auf gewoehnlichen Seiten kommt der Knopf an.
                s.goto(VORHER)
                s.mouse.click(300, 300)
                s.goto(VORHER + "2")
                s.mouse.click(300, 300)
                w.gut("Gegenprobe: der Knopf geht auf gewoehnlichen Seiten", druecke() == VORHER, s.url)
            if vorher:
                s.goto(VORHER)
                s.goto(w.URL)
            time.sleep(warten)
            m.anlegen()
            for mal in (1, 2, 3):
                m.uebersicht()
                n = m.rolle_zu("^Privatsph.re")
                s.mouse.click(n["x"], n["y"])
                m.warte("^Lesebest.tigung", 15)
                time.sleep(0.6)
                wo = druecke()
                w.gut(f"{name}: aus der Gruppe zur Uebersicht, {mal}. Mal",
                      wo.startswith(w.URL) and m.finde("^Einstellung suchen") is not None, wo)
                if not wo.startswith(w.URL):
                    break
            else:
                druecke()
                w.gut(f"{name}: dann zu den Chats", s.url.startswith(w.URL)
                      and m.finde("^Einstellung suchen") is None and m.finde("^Neue Gruppe") is not None)
                if vorher:
                    wo = druecke()
                    w.gut(f"{name}: und dann hinaus", wo == VORHER, wo)
            m.k.close()
    return 1 if any("FEHLT" in z for z in w.bericht) else 0


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    sys.exit(lauf(Path(sys.argv[1]).resolve(), sys.argv[2] if len(sys.argv) > 2 else "firefox"))
