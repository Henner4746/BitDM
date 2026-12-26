#!/usr/bin/env python3
"""update_probe.py — was ein Testlauf des Updaters braucht: ein Wegwerf-Schluessel und ein Server,
der sich wie dateien.bitdm.net benimmt, und auf Wunsch schlechter.

    python tools/update_probe.py schluessel <datei.json>

legt einen neuen Schluessel an und sagt, was der Testbau davon wissen muss
(--dart-define=BITDM_UPDATE_SCHLUESSEL=...). OHNE ZUSATZPAKETE, damit es auf jedem Runner geht.

DIESER SCHLUESSEL TAUGT NUR FUER TESTBAUTEN. Ein richtiges BitDM kennt allein den von Henrik
(lib/core/update/update_schluessel.dart).
"""

from __future__ import annotations

import base64
import hashlib
import json
import secrets
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


def _prim(z: int) -> bool:
    if any(z % p == 0 for p in (3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37)):
        return False
    d, r = z - 1, 0
    while d % 2 == 0:
        d, r = d // 2, r + 1
    for _ in range(24):
        x = pow(secrets.randbelow(z - 3) + 2, d, z)
        if x in (1, z - 1):
            continue
        for _ in range(r - 1):
            x = pow(x, 2, z)
            if x == z - 1:
                break
        else:
            return False
    return True


def _primzahl(bits: int, e: int) -> int:
    while True:
        z = secrets.randbits(bits) | 3 << (bits - 2) | 1
        if z % e != 1 and _prim(z):
            return z


class Schluessel:
    def __init__(self, kennung: str, n: int, d: int):
        self.kennung, self.n, self.d = kennung, n, d

    @classmethod
    def neu(cls) -> "Schluessel":
        e = 65537
        p, q = _primzahl(1024, e), _primzahl(1024, e)
        return cls(secrets.token_hex(4), p * q, pow(e, -1, (p - 1) * (q - 1)))

    @classmethod
    def lies(cls, datei: Path) -> "Schluessel":
        j = json.loads(datei.read_text("utf-8"))
        return cls(j["kennung"], int(j["n"], 16), int(j["d"], 16))

    def schreibe(self, datei: Path) -> None:
        datei.write_text(json.dumps({"kennung": self.kennung, "n": f"{self.n:x}", "d": f"{self.d:x}"}), "utf-8")

    @property
    def fuer_den_bau(self) -> str:
        return f"{self.kennung}:{self.n:x}"

    def unterschreibe(self, text: str) -> str:
        laenge = (self.n.bit_length() + 7) // 8
        ende = bytes.fromhex("003031300d060960864801650304020105000420") + hashlib.sha256(text.encode("ascii")).digest()
        block = b"\0\1" + b"\xff" * (laenge - 2 - len(ende)) + ende
        u = pow(int.from_bytes(block, "big"), self.d, self.n).to_bytes(laenge, "big")
        return f"{text}unterschrift {self.kennung} {base64.b64encode(u).decode()}\n"


def liste(s: Schluessel, fassung: str, system: str, name: str, paket: bytes, gueltig_bis: str = "2099-12-31") -> bytes:
    return s.unterschreibe(
        f"BitDM-Update 1\nfassung {fassung}\ngueltig-bis {gueltig_bis}\n"
        f"datei {system} {name} {len(paket)} {hashlib.sha256(paket).hexdigest()}\nende\n").encode("ascii")


class UpdateServer:
    """Auf 127.0.0.1. [dateien]: Pfad -> Bytes. [reisst_ab]: nach so vielen Bytes ist die Leitung zu,
    ein einziges Mal."""

    def __init__(self, port: int = 8098):
        self.dateien: dict[str, bytes] = {}
        self.reisst_ab: int | None = None
        self.anfragen: list[tuple[str, str | None, list[str]]] = []
        ich = self

        class Bediener(BaseHTTPRequestHandler):
            def do_GET(self):  # noqa: N802
                bereich = self.headers.get("Range")
                ich.anfragen.append((self.path, bereich, sorted(k.lower() for k in self.headers.keys())))
                b = ich.dateien.get(self.path)
                if b is None:
                    self.send_error(404)
                    return
                ab = int(bereich.removeprefix("bytes=").removesuffix("-")) if bereich else 0
                self.send_response(206 if ab else 200)
                if ab:
                    self.send_header("Content-Range", f"bytes {ab}-{len(b) - 1}/{len(b)}")
                self.send_header("Content-Length", str(len(b) - ab))
                self.end_headers()
                rest = b[ab:]
                if ich.reisst_ab is not None and len(rest) > ich.reisst_ab:
                    rest, ich.reisst_ab = rest[: ich.reisst_ab], None
                    self.close_connection = True
                try:
                    self.wfile.write(rest)
                except OSError:
                    pass

            def log_message(self, *_):
                pass

        self.server = ThreadingHTTPServer(("127.0.0.1", port), Bediener)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()

    def gib_heraus(self, s: Schluessel, fassung: str, system: str, name: str, paket: bytes, **mehr) -> None:
        self.dateien[f"/update/{fassung}/{name}"] = paket
        self.dateien[f"/update/{fassung}/liste"] = liste(s, fassung, system, name, paket, **mehr)

    def pakete(self) -> list[str | None]:
        """Die Bereiche der Anfragen nach dem Paket, None heisst von vorn."""
        return [b for p, b, _ in self.anfragen if not p.endswith("/liste")]

    def halt(self) -> None:
        self.server.shutdown()
        self.server.server_close()


def main() -> int:
    if len(sys.argv) != 3 or sys.argv[1] != "schluessel":
        raise SystemExit("python tools/update_probe.py schluessel <datei.json>")
    anfang = time.monotonic()
    s = Schluessel.neu()
    s.schreibe(Path(sys.argv[2]))
    print(s.fuer_den_bau)
    print(f"{s.n.bit_length()} Bit in {time.monotonic() - anfang:.1f} s", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
