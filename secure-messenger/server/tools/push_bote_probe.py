#!/usr/bin/env python3
"""Browser-Push: Bote, Relay und ein nachgestellter Push-Dienst.

    python tools/push_bote_probe.py        (oder pytest test_push_bote.py)

Nichts davon geht ins Internet. Der "Push-Dienst" hier prueft die Unterschrift
wie ein echter und merkt sich, was ankam.
"""
import asyncio
import base64
import json
import os
import socket
import sys
import tempfile
import threading
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
ARBEIT = Path(tempfile.mkdtemp(prefix="bitdm-bote-"))


def freier_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


DIENST, BOTE = freier_port(), freier_port()
os.environ.update(
    BITDM_DB=str(ARBEIT / "relay.db"),
    BITDM_WEBPUSH_PEM=str(ARBEIT / "webpush.pem"),
    BITDM_WEBPUSH_TESTZIEL=f"http://127.0.0.1:{DIENST}",
    BITDM_WEBPUSH_TARGET=f"http://127.0.0.1:{BOTE}",
    BITDM_WEBPUSH_PAUSE="1.0",
    BITDM_WEBPUSH_UNBEANTWORTET="4.0",
    BITDM_WEBPUSH_QUITTUNG="0.6",
)

import push_bote  # noqa: E402

OEFFENTLICH = push_bote.lege_schluessel_an(ARBEIT / "webpush.pem")
os.environ["BITDM_WEBPUSH_KEY"] = OEFFENTLICH

import relay_server as r  # noqa: E402
import uvicorn  # noqa: E402
from cryptography.exceptions import InvalidSignature  # noqa: E402
from cryptography.hazmat.primitives import hashes  # noqa: E402
from cryptography.hazmat.primitives.asymmetric import ec  # noqa: E402
from cryptography.hazmat.primitives.asymmetric.utils import encode_dss_signature  # noqa: E402
from starlette.applications import Starlette  # noqa: E402
from starlette.responses import Response  # noqa: E402
from starlette.routing import Route  # noqa: E402

fehler = 0


def check(was: str, gut: bool) -> None:
    global fehler
    print(("  ok    " if gut else "  FEHLT ") + was)
    fehler += not gut


angekommen: list[dict] = []
antworte = 201


async def _dienst(request):
    angekommen.append({"pfad": request.url.path, "kopf": dict(request.headers),
                       "inhalt": await request.body()})
    return Response(status_code=antworte)


def _starte(app, port):
    s = uvicorn.Server(uvicorn.Config(app, host="127.0.0.1", port=port, log_level="error"))
    threading.Thread(target=s.run, daemon=True).start()
    while not s.started:
        time.sleep(0.02)


def _auf(t: str) -> bytes:
    return base64.urlsafe_b64decode(t + "=" * (-len(t) % 4))


def unterschrift_gilt(zeile: str) -> dict | None:
    art, _, rest = zeile.partition(" ")
    teile = dict(x.strip().split("=", 1) for x in rest.split(","))
    kopf, inhalt, sig = teile["t"].split(".")
    roh = _auf(sig)
    oeff = ec.EllipticCurvePublicKey.from_encoded_point(ec.SECP256R1(), _auf(teile["k"]))
    try:
        oeff.verify(encode_dss_signature(int.from_bytes(roh[:32], "big"),
                                         int.from_bytes(roh[32:], "big")),
                    f"{kopf}.{inhalt}".encode(), ec.ECDSA(hashes.SHA256()))
    except InvalidSignature:
        return None
    if art != "vapid" or json.loads(_auf(kopf))["alg"] != "ES256":
        return None
    return json.loads(_auf(inhalt))


GUT = [
    "https://web.push.apple.com/QGuQyavXutnMH-7Yh_x9k",
    "https://fcm.googleapis.com/fcm/send/dQw4:APA91bH_x-1",
    "https://fcm.googleapis.com/wp/dQw4:APA91bH_x-1",
    "https://updates.push.services.mozilla.com/wpush/v2/gAAAAABm-_x",
]
SCHLECHT = {
    "fremder Host": "https://evil.example.com/abc",
    "ohne TLS": "http://web.push.apple.com/abc",
    "Host im Nutzerteil": "https://web.push.apple.com@evil.example.com/abc",
    "Nutzerteil vor gutem Host": "https://x@web.push.apple.com/abc",
    "anderer Port": "https://web.push.apple.com:22/abc",
    "Unterdomain": "https://a.web.push.apple.com/abc",
    "Endung angehaengt": "https://web.push.apple.com.evil.example/abc",
    "Pfadwanderung": "https://web.push.apple.com/a/../b",
    "Abfrage": "https://web.push.apple.com/abc?x=1",
    "Zeilenumbruch": "https://web.push.apple.com/abc\r\nX: 1",
    "ohne Pfad": "https://web.push.apple.com",
    "zu lang": "https://web.push.apple.com/" + "a" * 1100,
    "leer": "",
    "kein Text": None,
    "Port ausserhalb": "https://web.push.apple.com:99999/abc",
}


def adressen() -> None:
    print("Adressen")
    for url in GUT:
        check(f"angenommen: {url[:44]}", r.webpush_adresse(url) and push_bote.adresse_gut(url))
        check("  der UnifiedPush-Weg nimmt sie nicht", not r.push_endpunkt_gueltig(url))
    for name, url in SCHLECHT.items():
        check(f"abgelehnt: {name}",
              not r.webpush_adresse(url) and not push_bote.adresse_gut(url))
    check("Relay und Bote kennen dieselben Dienste", r.WEBPUSH_HOSTS == push_bote.HOSTS)


def schluessel() -> None:
    print("Schluessel")
    try:
        push_bote.lege_schluessel_an(ARBEIT / "webpush.pem")
        check("ein vorhandener wird nie ueberschrieben", False)
    except FileExistsError:
        check("ein vorhandener wird nie ueberschrieben", True)
    if os.name != "nt":
        check("nur fuer den Besitzer lesbar",
              (ARBEIT / "webpush.pem").stat().st_mode & 0o077 == 0)
    check("65 Byte, unkomprimiert", len(_auf(OEFFENTLICH)) == 65 and _auf(OEFFENTLICH)[0] == 4)


def geraet(user: str, nr: int, endpunkt: str | None) -> None:
    with r.schreibsperre, r.db:
        spalten = [z[1:4] for z in r.db.execute("PRAGMA table_info(identities)")]
        werte = {"user_id": user, "device_id": nr, "push_endpoint": endpunkt}
        namen, inhalte = [], []
        for name, art, pflicht in spalten:
            if name in werte:
                namen.append(name), inhalte.append(werte[name])
            elif pflicht:
                namen.append(name)
                inhalte.append(b"x" if "BLOB" in art else 0 if "INT" in art or "REAL" in art else "x")
        r.db.execute(f"INSERT OR REPLACE INTO identities ({','.join(namen)})"
                     f" VALUES ({','.join('?' * len(namen))})", inhalte)


def nachricht(user: str, nr: int) -> None:
    with r.schreibsperre, r.db:
        r.db.execute("INSERT INTO queue (recipient, recipient_device, sender,"
                     " sender_device, ciphertext, ts) VALUES (?,?,?,?,?,?)",
                     (user, nr, "absender", 1, b"geheim", time.time()))
    r.stosse_im_hintergrund_an(user, nr)


def live(user: str, nr: int) -> int:
    """Wie der Relay eine Nachricht an eine STEHENDE Leitung gibt. Zurueck kommt `q`,
    die Nummer, mit der das Geraet sie quittiert."""
    q = r.neue_queue_q()
    with r.schreibsperre, r.db:
        zeile = r.db.execute("INSERT INTO queue (recipient, recipient_device, sender,"
                             " sender_device, ciphertext, ts, q) VALUES (?,?,?,?,?,?,?)",
                             (user, nr, "absender", 1, b"geheim", time.time(), q)).lastrowid
    r.webpush_erwarte_quittung(user, nr, zeile)
    return q


def endpunkt_von(user: str, nr: int):
    return r.db.execute("SELECT push_endpoint FROM identities WHERE user_id=? AND device_id=?",
                        (user, nr)).fetchone()[0]


async def wege() -> None:
    global antworte
    print("Der ganze Weg")
    r.db = r.init_db(ARBEIT / "relay.db")
    geraet("anna", 1, GUT[0])
    nachricht("anna", 1)
    await asyncio.sleep(0.4)
    check("ein Anstoss kommt an", len(angekommen) == 1)
    a = angekommen[0]
    check("an der richtigen Stelle", a["pfad"] == "/QGuQyavXutnMH-7Yh_x9k")
    check("LEER: kein einziges Byte Inhalt", a["inhalt"] == b"")
    gilt = unterschrift_gilt(a["kopf"]["authorization"])
    check("gueltig unterschrieben", gilt is not None)
    check("fuer den echten Dienst, hoechstens 24 Stunden",
          gilt["aud"] == "https://web.push.apple.com" and 0 < gilt["exp"] - time.time() <= 86400)
    alles = json.dumps(a["kopf"]) + a["pfad"] + json.dumps(gilt)
    check("weder ID noch Absender noch Anzahl darin",
          not any(x in alles for x in ("anna", "absender", "geheim")))
    check("TTL und Topic stehen da", a["kopf"]["ttl"] == "86400" and a["kopf"]["topic"] == "bitdm")

    for _ in range(5):
        nachricht("anna", 1)
    await asyncio.sleep(1.5)
    check("unbeantwortet: weitere Nachrichten stossen nicht noch einmal an", len(angekommen) == 1)

    r.webpush_geraet_ist_da("anna", 1)
    geraet("berta", 1, GUT[3])
    nachricht("berta", 1)
    await asyncio.sleep(0.3)
    check("ein anderes Geraet bekommt seinen eigenen", len(angekommen) == 2)
    r.webpush_geraet_ist_da("berta", 1)
    nachricht("berta", 1)
    await asyncio.sleep(0.3)
    check("in der Pause noch keiner", len(angekommen) == 2)
    await asyncio.sleep(1.0)
    check("nach der Pause nachgeholt, genau einer", len(angekommen) == 3)
    r.webpush_geraet_ist_da("berta", 1)
    nachricht("berta", 1)
    await asyncio.sleep(0.1)
    r.webpush_geraet_ist_da("berta", 1)
    await asyncio.sleep(1.3)
    check("wer inzwischen da war, wird nicht mehr angestossen", len(angekommen) == 3)

    await asyncio.sleep(2.0)
    nachricht("anna", 1)
    await asyncio.sleep(0.3)
    check("nach langer Zeit noch einmal", len(angekommen) == 4)

    print("Abgemeldet")
    antworte = 410
    geraet("carla", 1, GUT[1])
    nachricht("carla", 1)
    await asyncio.sleep(0.4)
    check("410: die Adresse ist geloescht", endpunkt_von("carla", 1) is None)
    antworte = 500
    geraet("dora", 1, GUT[1])
    nachricht("dora", 1)
    await asyncio.sleep(0.4)
    check("500: die Adresse bleibt", endpunkt_von("dora", 1) == GUT[1])
    antworte = 201
    nachricht("dora", 1)
    await asyncio.sleep(0.4)
    check("und der naechste geht sofort hinaus", angekommen[-1]["pfad"].startswith("/fcm/send/"))

    print("Verbunden, aber eingefroren")
    geraet("frida", 1, GUT[2])
    r.connections["frida"] = {1: object()}
    vor = len(angekommen)
    zeile = live("frida", 1)
    await asyncio.sleep(0.1)
    r.nimm_nachweis([zeile], "frida", 1)
    await asyncio.sleep(0.9)
    check("wer quittiert, wird nicht angestossen", len(angekommen) == vor)
    zeile = live("frida", 1)
    await asyncio.sleep(0.4)
    check("vorher wird gewartet", len(angekommen) == vor)
    zweite = live("frida", 1)
    await asyncio.sleep(0.6)
    check("ohne Quittung ein Anstoss, obwohl die Leitung steht", len(angekommen) == vor + 1)
    await asyncio.sleep(1.2)
    check("und nur einer", len(angekommen) == vor + 1)
    r.nimm_nachweis([zeile, zweite], "frida", 1)
    live("frida", 1)
    await asyncio.sleep(1.0)
    check("nach einer Quittung gilt der letzte als beantwortet", len(angekommen) == vor + 2)
    geraet("gerd", 1, "https://push.bitdm.net/upAbc")
    live("gerd", 1)
    await asyncio.sleep(0.9)
    check("Android bleibt aussen vor", len(angekommen) == vor + 2)
    r.connections.clear()

    print("Bote falsch eingestellt")
    geraet("hanna", 1, GUT[1])
    vorher, r.WEBPUSH_ZIEL = r.WEBPUSH_ZIEL, r.WEBPUSH_ZIEL + "/daneben"
    nachricht("hanna", 1)
    await asyncio.sleep(0.4)
    check("ein 404 des Boten selbst loescht keine Adresse", endpunkt_von("hanna", 1) == GUT[1])
    r.WEBPUSH_ZIEL = vorher

    print("Eigene Plaetze")
    r._anstoss_nochmal.update({("x", i): False for i in range(r.PUSH_LAUFEND_MAX)})
    vor = len(angekommen)
    nachricht("hanna", 1)
    await asyncio.sleep(0.4)
    check("volle Android-Plaetze halten keinen Browser auf", len(angekommen) == vor + 1)
    r._anstoss_nochmal.clear()

    print("Ausgeschaltet")
    vorher, r.WEBPUSH_ZIEL = r.WEBPUSH_ZIEL, ""
    vor = len(angekommen)
    geraet("emma", 1, GUT[0])
    nachricht("emma", 1)
    await asyncio.sleep(0.3)
    check("ohne Einschalten geht nichts hinaus", len(angekommen) == vor and not r.webpush_an())
    live("emma", 1)
    check("und niemand wartet auf eine Quittung", not r._webpush_quittungen)
    r.vergiss_browser_adressen()
    check("der naechste Start vergisst alle Browser-Adressen",
          all(endpunkt_von(u, 1) is None for u in ("anna", "berta", "dora", "emma", "hanna")))
    check("die von Android nicht", endpunkt_von("gerd", 1) == "https://push.bitdm.net/upAbc")
    r.WEBPUSH_ZIEL = vorher


if __name__ == "__main__":
    _starte(Starlette(routes=[Route("/{p:path}", _dienst, methods=["POST"])]), DIENST)
    _starte(push_bote.app, BOTE)
    adressen()
    schluessel()
    asyncio.run(wege())
    print(f"\n{'ALLES GUT' if not fehler else f'{fehler} FEHLER'}")
    sys.exit(bool(fehler))
