"""Spielt Du und Freund fuer den Weiterreichen-Test im Android-Emulator.

Der Emulator ist der Fremde (app/integration_test/weiterreichen_funk_test.dart,
mit dem echten Nahbereich und NahfunkKanal.kt). Dieses Skript haengt sich mit
eigenen Bluetooth-Geraeten an denselben simulierten Funk (netsim) und spielt:

    Du kommt, ruft den Fremden an, gibt ein Paket ab und geht. Solange Du noch
        da ist, darf der Fremde ihm nicht sein eigenes Paket anbieten.
    Der Freund kommt spaeter und wird ANGERUFEN. Er bekommt das Paket, ruft
        nach einer Weile selbst an, bestaetigt und geht.
    Du kommt mit NEUER Funkadresse wieder, bietet das Paket noch einmal an und
        bekommt statt eines Wunsches die Bestaetigung.

DU UND FREUND WERBEN UNTER EINER ANDEREN ADRESSE, ALS SIE ANRUFEN, so wie jedes
echte Android-Handy. Antworten kommen deshalb ueber die Verbindung, die schon
steht (Indications), und der Gruss sagt dem Angerufenen, wessen Werbung das ist.

Die Nachrichten sind hier ein zweites Mal gebaut, nach docs/WEITERREICHEN.md und
dem Kopf von reisepaket.dart, nicht aus dem Dart-Code uebersetzt. Verstehen sich
beide, stimmt das Format.

    python weiterreichen_gegenstelle.py <hci-port aus netsim.ini>

Braucht bumble (0.0.236) und cryptography.
"""
from __future__ import annotations

import asyncio
import hashlib
import hmac
import os
import struct
import sys
import time

from bumble.core import AdvertisingData, UUID
from bumble.device import (
    AdvertisingEventProperties, AdvertisingParameters,
    ConnectionParametersPreferences, Device, Peer)
from bumble.gatt import Characteristic, CharacteristicValue, Service
from bumble.hci import Address, Phy
from bumble.transport import open_transport
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey
from cryptography.hazmat.primitives.ciphers.aead import ChaCha20Poly1305
from cryptography.hazmat.primitives.kdf.hkdf import HKDF

LEUCHTFEUER, POST, POSTFACH = 0xB27D, 0xB282, 0xB283
ANGEBOT, WUNSCH, PAKET, QUITTUNG, GRUSS = 1, 2, 3, 4, 5
KTX = b"bitdm-reise-v1"
ANFANG = time.time()


def sag(*a: object) -> None:
    print(f"{time.time() - ANFANG:6.1f}s", *a, flush=True)


# ─────────────────────────────────────────────────────────── das Paket

def kurz16(b: bytes) -> bytes:
    return hashlib.sha256(b).digest()[:16]


class Weg:
    """Was sich aus Geheimnis, Richtung und Zufallszahl ergibt."""

    def __init__(self, geheim: bytes, von: bytes, an: bytes, zufall: bytes):
        self.g, self.va, self.z = geheim, von + an, zufall

    def _mac(self, zweck: bytes) -> bytes:
        return hmac.new(self.g, KTX + b" " + zweck + self.va + self.z, hashlib.sha256).digest()

    @property
    def pruefwert(self) -> bytes:
        return self._mac(b"pruefwert")[:8]

    @property
    def quittung(self) -> bytes:
        return self._mac(b"quittung")[:16]

    def huelle(self) -> ChaCha20Poly1305:
        return ChaCha20Poly1305(HKDF(
            hashes.SHA256(), 32, salt=self.z, info=KTX + b" huelle" + self.va).derive(self.g))


def schloss(quittung: bytes) -> bytes:
    return kurz16(KTX + b" schloss" + quittung)


def packe(geheim: bytes, von: bytes, an: bytes, umschlag: bytes, spruenge: int) -> bytes:
    z = os.urandom(16)
    w = Weg(geheim, von, an, z)
    kopf = bytes([1]) + z + w.pruefwert + schloss(w.quittung)
    klar = (len(umschlag).to_bytes(2, "big") + umschlag).ljust(4096 - 42 - 16, b"\0")
    p = kopf[:1] + bytes([spruenge]) + kopf[1:] + w.huelle().encrypt(z[:12], klar, kopf)
    assert len(p) == 4096
    return p


def kennung(p: bytes) -> bytes:
    return kurz16(p[:1] + p[2:])


# ─────────────────────────────────────────────────── Haeppchen, 9 Byte Rahmen

def crc16(b: bytes) -> int:
    c = 0xFFFF
    for x in b:
        c ^= x << 8
        for _ in range(8):
            c = ((c << 1) ^ 0x1021 if c & 0x8000 else c << 1) & 0xFFFF
    return c


def zerlege(b: bytes, je: int = 491) -> list[bytes]:
    n, nr, s = -(-len(b) // je), int.from_bytes(os.urandom(2), "big"), crc16(b)
    return [struct.pack(">BHHHH", 1, nr, i, n, s) + b[i * je:(i + 1) * je] for i in range(n)]


class Sammler:
    def __init__(self) -> None:
        self.offen: dict[int, dict[int, bytes]] = {}

    def nimm(self, roh: bytes) -> bytes | None:
        _, nr, i, n, s = struct.unpack(">BHHHH", roh[:9])
        teile = self.offen.setdefault(nr, {})
        teile[i] = roh[9:]
        if len(teile) < n:
            return None
        del self.offen[nr]
        ganz = b"".join(teile[k] for k in range(n))
        assert crc16(ganz) == s, "Pruefsumme"
        return ganz


# ─────────────────────────────────────────────────────────────── ein Handy

class Handy:
    """Ein Bluetooth-Geraet mit Postfach. Redet nur mit dem Emulator."""

    def __init__(self, name: str, port: str, ruft_als: str, wirbt_als: str):
        self.name, self.port, self.ruft_als, self.wirbt_als = name, port, ruft_als, wirbt_als
        self.fremder: Address | None = None
        self.sammler = Sammler()
        self.post: asyncio.Queue[bytes] = asyncio.Queue()
        # Sechs Byte je Leuchtfeuer, zwanzig davon: wie die App.
        self.satz = os.urandom(120)
        self.angerufen = 0
        self.leitung = None  # (Verbindung, wie man darueber etwas sagt)

    async def __aenter__(self) -> "Handy":
        self._strecke = await open_transport(f"tcp-client:127.0.0.1:{self.port}")
        d = self.d = Device.with_hci(
            self.name, Address(self.ruft_als), self._strecke.source, self._strecke.sink)
        self.postfach = Characteristic(
            UUID.from_16_bits(POSTFACH),
            Characteristic.Properties.WRITE | Characteristic.Properties.INDICATE,
            Characteristic.WRITEABLE, CharacteristicValue(write=self._geschrieben))
        d.add_service(Service(UUID.from_16_bits(POST), [self.postfach]))
        d.on("connection", self._verbunden)
        await d.power_on()
        d.on("advertisement", self._gehoert)
        await d.start_scanning(active=False, legacy=False, filter_duplicates=False,
                               scanning_phys=[Phy.LE_1M])
        k = struct.pack("<H", LEUCHTFEUER)
        await d.create_advertising_set(
            advertising_parameters=AdvertisingParameters(
                primary_advertising_interval_min=250, primary_advertising_interval_max=250,
                advertising_event_properties=AdvertisingEventProperties(
                    is_connectable=True, is_scannable=False, is_legacy=False)),
            random_address=Address(self.wirbt_als),
            advertising_data=bytes(AdvertisingData([(3, k), (0x16, k + self.satz)])),
            auto_restart=True)
        sag(self.name, "ist da, ruft an als", self.ruft_als, "und wirbt als", self.wirbt_als)
        return self

    async def __aexit__(self, *_: object) -> None:
        try:
            await self.d.power_off()
        finally:
            await self._strecke.close()
        sag(self.name, "ist weg")

    def _gehoert(self, a) -> None:
        for typ, w in a.data.ad_structures:
            if typ == 0x16 and w[:2] == struct.pack("<H", LEUCHTFEUER) and a.is_connectable:
                if self.fremder is None:
                    sag(self.name, "hoert den Fremden:", a.address)
                self.fremder = a.address

    # ── angerufen werden: der Fremde ist Zentrale, wir antworten per Indication

    def _verbunden(self, c) -> None:
        if c.role != 1:
            return  # selbst angerufen
        self.angerufen += 1
        sag(self.name, "wird angerufen")

        async def sage(stueck: bytes) -> None:
            await self.d.indicate_subscriber(c, self.postfach, stueck, force=False)

        self.leitung = (c, sage)
        c.on("disconnection", lambda *_: self._zu(c))

    def _zu(self, c) -> None:
        if self.leitung and self.leitung[0] is c:
            self.leitung = None
            sag(self.name, "Verbindung ist zu")

    def _geschrieben(self, _verbindung, wert: bytes) -> None:
        ganz = self.sammler.nimm(bytes(wert))
        if ganz is not None:
            sag(self.name, f"bekommt Art {ganz[1]}, {len(ganz)} Byte")
            self.post.put_nowait(ganz)

    # ── selbst anrufen: abonnieren, gruessen, dann schreiben

    async def rufe_an(self) -> None:
        while self.fremder is None:
            await asyncio.sleep(0.1)
        werte = ConnectionParametersPreferences(
            connection_interval_min=30, connection_interval_max=50,
            max_latency=0, supervision_timeout=5000)
        los = time.time()
        c = await asyncio.wait_for(self.d.connect(
            self.fremder, connection_parameters_preferences={Phy.LE_1M: werte}), 10)
        p = Peer(c)
        await p.request_mtu(517)
        await p.discover_service(UUID.from_16_bits(POST))
        await p.discover_characteristics()
        m = p.get_characteristics_by_uuid(UUID.from_16_bits(POSTFACH))[0]
        await m.discover_descriptors()
        await m.subscribe(lambda w: self._geschrieben(None, w), prefer_notify=False)

        async def sage(stueck: bytes) -> None:
            await m.write_value(stueck, with_response=True)

        self.leitung = (c, sage)
        c.on("disconnection", lambda *_: self._zu(c))
        sag(self.name, f"hat angerufen, {time.time() - los:.2f} s")
        await self.sage(GRUSS, self.satz[:6])

    async def sage(self, art: int, inhalt: bytes) -> None:
        """Ueber die Verbindung, die steht, egal wer sie aufgebaut hat."""
        assert self.leitung, f"{self.name}: keine Verbindung"
        roh, los = bytes([0xA7, art]) + inhalt, time.time()
        for st in zerlege(roh):
            await self.leitung[1](st)
        sag(self.name, f"sagt Art {art}, {len(roh)} Byte in {time.time() - los:.2f} s")

    async def lege_auf(self) -> None:
        if self.leitung:
            await self.leitung[0].disconnect()

    async def warte(self, art: int, frist: float) -> bytes:
        ende = time.time() + frist
        while True:
            roh = await asyncio.wait_for(self.post.get(), max(0.1, ende - time.time()))
            if roh[0] == 0xA7 and roh[1] == art:
                return roh[2:]


def kurz(salz: bytes, p: bytes) -> bytes:
    return hashlib.sha256(salz + kennung(p)).digest()[:8]


async def main(port: str) -> int:
    a, b = X25519PrivateKey.generate(), X25519PrivateKey.generate()
    A, B = (k.public_key().public_bytes_raw() for k in (a, b))
    geheim = a.exchange(b.public_key())
    text = b"Signal-Umschlag " + os.urandom(1987)
    paket = packe(geheim, A, B, text, 18)
    weg = Weg(geheim, A, B, paket[2:18])

    # 1. Du kommt, ruft an und gibt das Paket ab.
    async with Handy("Du", port, "F0:F1:F2:F3:F4:A1", "F0:F1:F2:F3:F4:A2") as du:
        await asyncio.sleep(3)  # erst soll der Fremde unsere Werbung gehoert haben
        await du.rufe_an()
        salz = os.urandom(8)
        await du.sage(ANGEBOT, salz + kurz(salz, paket))
        w = await du.warte(WUNSCH, 20)
        assert w == salz + kurz(salz, paket), "Wunsch passt nicht zum Angebot"
        await du.sage(PAKET, paket)
        await asyncio.sleep(1)
        await du.lege_auf()
        await asyncio.sleep(15)
        assert du.angerufen == 0, "der Fremde bietet Du sein eigenes Paket an"

    # 2. Der Freund kommt, wenn Du weg ist, und wird angerufen.
    async with Handy("Freund", port, "F0:F1:F2:F3:F4:B1", "F0:F1:F2:F3:F4:B2") as freund:
        gruss = await freund.warte(GRUSS, 40)
        assert len(gruss) == 6
        an = await freund.warte(ANGEBOT, 10)
        salz, kurze = an[:8], [an[i:i + 8] for i in range(8, len(an), 8)]
        sag("Freund: im Angebot", len(kurze), "Paket(e)")
        await freund.sage(WUNSCH, salz + kurze[0])
        p = await freund.warte(PAKET, 40)
        v = Weg(b.exchange(a.public_key()), A, B, p[2:18])
        assert p[18:26] == v.pruefwert, "nicht fuer mich"
        klar = v.huelle().decrypt(p[2:14], p[42:], p[:1] + p[2:42])
        assert klar[2:2 + int.from_bytes(klar[:2], "big")] == text
        assert p[2:] == paket[2:], "unterwegs veraendert"
        sag(f"ANGEKOMMEN, Zaehler {paket[1]} -> {p[1]}")
        while freund.leitung:
            await asyncio.sleep(0.1)
        await asyncio.sleep(8)
        assert freund.angerufen == 1, "der Fremde ruft noch einmal an, ohne etwas zu haben"
        await freund.rufe_an()
        await freund.sage(QUITTUNG, v.quittung)
        await asyncio.sleep(1)
        await freund.lege_auf()

    # 3. Du kommt mit neuer Adresse wieder und bietet es noch einmal an.
    async with Handy("Du", port, "F0:F1:F2:F3:F4:C3", "F0:F1:F2:F3:F4:C4") as du:
        await asyncio.sleep(3)
        await du.rufe_an()
        salz = os.urandom(8)
        await du.sage(ANGEBOT, salz + kurz(salz, paket))
        q = await du.warte(QUITTUNG, 20)
        assert q == weg.quittung and schloss(q) == paket[26:42]
        sag("BESTAETIGT")
        await du.lege_auf()
    return 0


if __name__ == "__main__":
    raise SystemExit(asyncio.run(main(sys.argv[1])))
