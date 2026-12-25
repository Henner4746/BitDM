#!/usr/bin/env python3
"""apple_treffpunkt.py — wo sich die zwei Testinstanzen auf dem Mac treffen.

Laeuft neben dem Test-Relay und kennt keine Nachrichten, nur drei Dinge:

  PUT/GET /w/<name>     ein kurzer Wert (die IDs, "bin fertig", das Ergebnis)
  GET     /leer         alle Werte vergessen
  PUT     /bild/<name>  ein PNG der Oberflaeche. Zugleich entsteht ein Bild vom
                        echten Fenster, mit dem Befehl aus BITDM_SCHIRM ({ziel} ist
                        der Dateiname)
  PUT     /tasten/<art>-<pid>   echte Tastendruecke an diesen Prozess, mit dem
                        Programm aus BITDM_TASTEN (tools/apple_tasten.swift)

WARUM UEBER HTTP: die Mac-App laeuft im Sandkasten, das iPhone im Simulator.
Nach 127.0.0.1 duerfen beide, in einen gemeinsamen Ordner nicht.

Nur Standardbibliothek. Lauscht nur auf 127.0.0.1.
"""

import os
import re
import shlex
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ORDNER = Path(sys.argv[1]).resolve()
PORT = int(os.environ.get("BITDM_TREFF_PORT", 8613))
SCHIRM = os.environ.get("BITDM_SCHIRM", "")
TASTEN = os.environ.get("BITDM_TASTEN", "")
NAME = re.compile(r"[A-Za-z0-9_-]{1,80}")

werte: dict[str, bytes] = {}
schloss = threading.Lock()


class Treff(BaseHTTPRequestHandler):
    def _weg(self) -> tuple[str, str] | None:
        teile = self.path.strip("/").split("/")
        if len(teile) != 2 or not NAME.fullmatch(teile[1]):
            self.send_error(400)
            return None
        return teile[0], teile[1]

    def _antwort(self, code: int, was: bytes = b"") -> None:
        self.send_response(code)
        self.send_header("Content-Length", str(len(was)))
        self.end_headers()
        self.wfile.write(was)

    def do_GET(self) -> None:
        if self.path == "/leer":  # vor dem zweiten Lauf: alte IDs vergessen
            with schloss:
                werte.clear()
            self._antwort(200)
            return
        weg = self._weg()
        if weg is None:
            return
        with schloss:
            wert = werte.get(weg[1]) if weg[0] == "w" else None
        self._antwort(404) if wert is None else self._antwort(200, wert)

    def do_PUT(self) -> None:
        weg = self._weg()
        if weg is None:
            return
        roh = self._lies()
        art, name = weg
        if art == "w":
            with schloss:
                werte[name] = roh
            (ORDNER / "werte").mkdir(exist_ok=True)
            (ORDNER / "werte" / name).write_bytes(roh)
        elif art == "bild":
            if roh:
                (ORDNER / f"{name}.png").write_bytes(roh)
            if SCHIRM:
                ziel = ORDNER / f"{name}-schirm.png"
                befehl = [t.replace("{ziel}", str(ziel)) for t in shlex.split(SCHIRM)]
                try:
                    subprocess.run(befehl, timeout=20, check=False)
                except (OSError, subprocess.TimeoutExpired) as e:
                    print("Schirmbild:", e, flush=True)
        elif art == "tasten" and TASTEN:
            griff, _, pid = name.rpartition("-")
            r = subprocess.run([TASTEN, pid, griff, roh.decode()], timeout=60,
                               check=False, capture_output=True)
            self._antwort(200 if r.returncode == 0 else 500, r.stderr)
            return
        else:
            self._antwort(404)
            return
        self._antwort(200)

    def _lies(self) -> bytes:
        """Der Rumpf, mit Laenge oder in Stuecken (so schickt ihn dart:io)."""
        if "chunked" not in self.headers.get("Transfer-Encoding", ""):
            return self.rfile.read(int(self.headers.get("Content-Length", 0)))
        alles = b""
        while True:
            n = int(self.rfile.readline().split(b";")[0], 16)
            if n == 0:
                self.rfile.readline()
                return alles
            alles += self.rfile.read(n)
            self.rfile.readline()

    protocol_version = "HTTP/1.1"

    def log_message(self, *a) -> None:
        pass


ORDNER.mkdir(parents=True, exist_ok=True)
print(f"Treffpunkt auf 127.0.0.1:{PORT}, Bilder nach {ORDNER}", flush=True)
ThreadingHTTPServer(("127.0.0.1", PORT), Treff).serve_forever()
