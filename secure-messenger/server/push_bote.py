#!/usr/bin/env python3
"""push_bote.py — traegt leere Anstoesse zu den Push-Diensten der Browser.

WARUM EIN EIGENER DIENST
Der Relay darf nicht ins Internet hinaus (IPAddressDeny=any in seiner Unit), und
das ist nach dem Einbruch vom 12.07.2026 Absicht. Dieser hier darf es, weiss
dafuer aber nichts: keine BitDM-IDs, keine Geraete, keine Datenbank, keine
Nachrichten. Er bekommt ueber den Loopback eine Adresse und schickt dorthin
NICHTS ausser seiner Unterschrift.

WAS HINAUSGEHT
Ein POST ohne Inhalt (RFC 8030) mit VAPID-Unterschrift (RFC 8292). Kein
Absender, kein Text, keine Anzahl. Was der Push-Dienst trotzdem sieht, steht in
docs/WEB-PUSH.md.

    python push_bote.py schluessel /etc/bitdm/webpush.pem
        legt das Schluesselpaar an und nennt den oeffentlichen Teil
        (BITDM_WEBPUSH_KEY fuer den Relay)
    BITDM_WEBPUSH_PEM=/etc/bitdm/webpush.pem uvicorn push_bote:app --port 8092
        als Dienst: deploy/webapp/bitdm-push-bote.service

ES WIRD NICHTS PROTOKOLLIERT. Die Adresse fuehrt bei Apple und Google zu einem
Konto; sie steht deshalb auch in keiner Fehlermeldung.
"""

from __future__ import annotations

import base64
import json
import os
import re
import sys
import time
import urllib.parse
from contextlib import asynccontextmanager
from pathlib import Path

import httpcore
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature
from starlette.applications import Starlette
from starlette.requests import Request
from starlette.responses import JSONResponse
from starlette.routing import Route

# Dieselben Namen wie WEBPUSH_HOSTS im Relay, mit Absicht noch einmal: waere der
# Relay uebernommen, liesse sich hiermit trotzdem niemand anderes anschreiben.
HOSTS = {
    "web.push.apple.com",
    "fcm.googleapis.com",
    "updates.push.services.mozilla.com",
}

# Wen der Push-Dienst anschreiben kann, wenn etwas schieflaeuft (RFC 8292).
KONTAKT = os.getenv("BITDM_WEBPUSH_KONTAKT", "https://bitdm.net")

# NUR FUER DEN TESTAUFBAU: wohin statt zum echten Dienst. Die Unterschrift gilt
# weiter fuer den echten Namen.
TESTZIEL = os.getenv("BITDM_WEBPUSH_TESTZIEL", "").rstrip("/")

FRIST = dict.fromkeys(("connect", "read", "write", "pool"), 10.0)

# Laenger als einen Tag wartet kein Anstoss beim Push-Dienst. Danach ist er
# nichts mehr wert, und die Adresse laege dort umsonst.
HALTBAR = 24 * 3600

# Eine Unterschrift gilt laut RFC hoechstens 24 Stunden.
UNTERSCHRIFT_GILT = 12 * 3600


def b64(b: bytes) -> str:
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode()


def adresse_gut(url: object) -> bool:
    if not isinstance(url, str) or len(url) > 1024:
        return False
    try:
        teile = urllib.parse.urlsplit(url)
        port = teile.port
    except ValueError:
        return False
    return (teile.scheme == "https" and teile.hostname in HOSTS
            and teile.netloc in (teile.hostname, f"{teile.hostname}:443")
            and port in (None, 443)
            and not teile.query and not teile.fragment
            and ".." not in teile.path
            and re.fullmatch(r"/[A-Za-z0-9_\-:/.=~%]+", teile.path) is not None)


class Unterschrift:
    def __init__(self, geheim: ec.EllipticCurvePrivateKey):
        self._geheim = geheim
        self.oeffentlich = b64(geheim.public_key().public_bytes(
            serialization.Encoding.X962,
            serialization.PublicFormat.UncompressedPoint))
        self._fertig: dict[str, tuple[float, str]] = {}

    @classmethod
    def aus(cls, pfad: str) -> "Unterschrift":
        g = serialization.load_pem_private_key(Path(pfad).read_bytes(), None)
        if not isinstance(g, ec.EllipticCurvePrivateKey) or g.curve.name != "secp256r1":
            raise SystemExit("Der Schluessel ist kein P-256-Schluessel.")
        return cls(g)

    def fuer(self, herkunft: str) -> str:
        """Die Kopfzeile Authorization. Je Push-Dienst eine, sie sagt nichts
        darueber, wem der Anstoss gilt."""
        jetzt = time.time()
        bis, zeile = self._fertig.get(herkunft, (0.0, ""))
        if bis - jetzt > UNTERSCHRIFT_GILT / 2:
            return zeile
        bis = jetzt + UNTERSCHRIFT_GILT
        roh = ".".join(
            b64(json.dumps(t, separators=(",", ":")).encode()) for t in (
                {"typ": "JWT", "alg": "ES256"},
                {"aud": herkunft, "exp": int(bis), "sub": KONTAKT}))
        r, s = decode_dss_signature(
            self._geheim.sign(roh.encode(), ec.ECDSA(hashes.SHA256())))
        zeile = (f"vapid t={roh}.{b64(r.to_bytes(32, 'big') + s.to_bytes(32, 'big'))}"
                 f", k={self.oeffentlich}")
        self._fertig[herkunft] = (bis, zeile)
        return zeile


async def stoss(request: Request) -> JSONResponse:
    try:
        roh = await request.body()
        url = json.loads(roh)["endpunkt"] if len(roh) < 4096 else None
    except (ValueError, KeyError, TypeError):
        url = None
    if not adresse_gut(url):
        return JSONResponse({"detail": "Adresse ungueltig"}, status_code=400)
    teile = urllib.parse.urlsplit(url)
    herkunft = f"https://{teile.hostname}"
    ziel = (TESTZIEL or herkunft) + teile.path
    try:
        # KEINER UMLEITUNG FOLGEN, httpcore tut es nie. Vom Rest der Antwort
        # wird nichts gelesen als der Status.
        async with request.app.state.netz.stream("POST", ziel, headers={
                "Authorization": request.app.state.unterschrift.fuer(herkunft),
                "TTL": str(HALTBAR),
                "Urgency": "high",
                # Mehrere wartende Anstoesse werden beim Dienst zu einem.
                "Topic": "bitdm",
                "Content-Length": "0",
        }, extensions={"timeout": FRIST}) as antwort:
            return JSONResponse({"status": antwort.status})
    except Exception as e:
        # Ohne Adresse, siehe oben.
        return JSONResponse({"detail": type(e).__name__}, status_code=502)


@asynccontextmanager
async def _leben(app: Starlette):
    # systemd reicht den Schluessel als LoadCredential herein, siehe die Unit.
    app.state.unterschrift = Unterschrift.aus(
        os.getenv("BITDM_WEBPUSH_PEM")
        or os.path.join(os.environ["CREDENTIALS_DIRECTORY"], "webpush.pem"))
    async with httpcore.AsyncConnectionPool(
            ssl_context=httpcore.default_ssl_context(),
            max_connections=20, keepalive_expiry=30.0) as netz:
        app.state.netz = netz
        yield


app = Starlette(routes=[Route("/stoss", stoss, methods=["POST"])], lifespan=_leben)


def lege_schluessel_an(pfad: Path) -> str:
    """Schreibt nie ueber einen vorhandenen: mit ihm waeren alle Anmeldungen
    in den Browsern auf einen Schlag ungueltig."""
    geheim = ec.generate_private_key(ec.SECP256R1())
    pem = geheim.private_bytes(serialization.Encoding.PEM,
                               serialization.PrivateFormat.PKCS8,
                               serialization.NoEncryption())
    fd = os.open(pfad, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "wb") as f:
        f.write(pem)
    return Unterschrift(geheim).oeffentlich


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] != "schluessel":
        raise SystemExit(__doc__)
    print("BITDM_WEBPUSH_KEY=" + lege_schluessel_an(Path(sys.argv[2])))
