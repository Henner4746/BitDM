"""Regressionstests fuer Verfuegbarkeit, Grenzen und Randbedingungen des Relays.

Die Tests laufen gegen Modulfunktionen und Attrappen, ohne laufenden Dienst.
Die Grenzen sind klein gewaehlt; wo eine echte Uhr noetig ist, wird sie nur um
wenige Sekunden oder Minuten verschoben.

Die Hilfsfunktionen und die Fixture `relay` stehen absichtlich in
test_relay.py, damit diese Datei denselben isolierten Aufbau benutzt.
"""

import asyncio
import os
import re
import time
from pathlib import Path

import pytest
from fastapi import HTTPException
from pydantic import ValidationError

from test_relay import (
    _Anfrage,
    _Leitung,
    _StummerSocket,
    _beitritt,
    _bitte,
    _geraet,
    _lege_an,
    _liste,
    _melde_an_mit,
    _setze,
    _sitzung,
    _sperre,
    _verbinde,
    _Zuhoerer,
    make_user,
    relay,
)


async def _warte_bis(bedingung, frist=1.0):
    """Wartet bis die Bedingung wahr wird, ohne eine feste Schlafdauer."""
    ende = asyncio.get_running_loop().time() + frist
    while not bedingung():
        if asyncio.get_running_loop().time() >= ende:
            raise TimeoutError("Bedingung wurde nicht rechtzeitig wahr")
        await asyncio.sleep(0.005)


# --------------------------------------------------------------------------- #
#  Eine Challenge-Adresse ist ein Schluessel, kein beliebiger String
# --------------------------------------------------------------------------- #

def test_challenge_speichert_nur_die_kurze_kanonische_adresse(relay):
    rs = relay
    user = make_user()
    aufgeblaeht = user["user_id"] + " " * 200_000

    # Die HTTP-Schicht wuerde aus der Pydantic-Ablehnung einen 422 machen.
    # Hier wird direkt geprueft, was der Endpunkt ueberhaupt annehmen kann.
    with pytest.raises((ValidationError, HTTPException)):
        rs.register_challenge(rs.ChallengeRequest(user_id=aufgeblaeht), _Anfrage())
    assert not rs._nonces, "die ueberlange Adresse hat trotzdem einen Nonce belegt"
    assert all(len(schluessel[0]) <= 100 for schluessel in rs._nonces)

    # Eine alte App darf ihre lesbare Schreibweise schicken. Gespeichert wird
    # die Form, die auch /register und /ws verlangen.
    getippt = " ".join(user["user_id"][i:i + 4] for i in range(0, 56, 4))
    rs.register_challenge(rs.ChallengeRequest(user_id=getippt), _Anfrage())
    assert list(rs._nonces) == [(user["user_id"], None)]


# --------------------------------------------------------------------------- #
#  Verdraengen einer Verbindung darf nicht von await close() abhaengen
# --------------------------------------------------------------------------- #

class _WartendeLeitung(_StummerSocket):
    """Angemeldete Attrappe, die nach der Anmeldung auf Rahmen wartet."""

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self._warteschlange = asyncio.Queue()

    async def receive_json(self):
        if self._antworten:
            return await super().receive_json()
        wert = await self._warteschlange.get()
        if isinstance(wert, BaseException):
            raise wert
        return wert

    async def close(self, code=None):
        self.geschlossen = code
        # Starlettes close setzt den Zustand vor dem Warten auf DISCONNECTED.
        # Ein bereits wartendes receive_json beendet sich beim echten Socket
        # ebenfalls mit einem Disconnect.
        self._warteschlange.put_nowait(
            __import__("relay_server").WebSocketDisconnect(1000))

    def schicke(self, rahmen):
        self._warteschlange.put_nowait(rahmen)


class _HaengendeAlteVerbindung:
    """C1: close() sendet den Rahmen und wartet auf den Close-Handschlag."""

    def __init__(self):
        self.close_begonnen = asyncio.Event()
        self.close_freigeben = asyncio.Event()
        self.aufrufe = 0
        self.geschlossen = None

    async def send_json(self, obj):
        pass

    async def close(self, code=None):
        self.aufrufe += 1
        if self.aufrufe > 1:
            # genau der zweite Aufruf, der in Starlette/websockets sofort
            # RuntimeError/WebSocketDisconnected wirft
            raise RuntimeError("Verbindung ist schon DISCONNECTED")
        self.geschlossen = code
        self.close_begonnen.set()
        await self.close_freigeben.wait()


def test_verdraengung_ist_atomar_und_beendet_auch_die_verliererin(relay):
    rs = relay
    bob = make_user()
    gs1, gs7 = _geraet(), _geraet()
    assert _setze(rs, _liste(bob, 1, {1: gs1}, 1))["ok"]
    assert _melde_an_mit(rs, bob, 1, gs1)["ok"]
    # 7 steht in der Liste, hat aber absichtlich noch keine identities-Zeile:
    # so kann die dritte Fassung Geraet 1 sauber abmelden.
    assert _setze(rs, _liste(bob, 2, {1: gs1, 7: gs7}, 1))["ok"]

    async def lauf():
        alt = _HaengendeAlteVerbindung()
        _verbinde(rs, bob, alt, geraet=1, nachweis=True)
        c2 = _WartendeLeitung(bob["user_id"], bob["priv"], geraet=1,
                              geraete_priv=gs1["priv"], nachweis=True)
        c3 = _WartendeLeitung(bob["user_id"], bob["priv"], geraet=1,
                              geraete_priv=gs1["priv"], nachweis=True)
        t2 = asyncio.create_task(rs.ws_endpoint(c2))
        try:
            await asyncio.wait_for(alt.close_begonnen.wait(), 1.0)
            t3 = asyncio.create_task(rs.ws_endpoint(c3))
            try:
                await _warte_bis(
                    lambda: any(m.get("type") == "auth_result"
                                for m in c3.gesendet), 1.0)
                # Der Close-Handschlag von C1 kommt jetzt erst zurueck. C2
                # setzt in der alten Fassung seine Leitung ueber C3.
                alt.close_freigeben.set()
                await _warte_bis(
                    lambda: t2.done()
                    or rs.connections.get(bob["user_id"], {}).get(1) is c2,
                    1.0)

                # Neue signierte Liste: Geraet 1 ist abgemeldet, Geraet 7
                # bleibt. setze_geraeteliste darf die verwaiste Leitung weder
                # uebersehen noch den Aufruf daran haengen lassen.
                neu = _liste(bob, 3, {7: gs7}, 7)
                await asyncio.wait_for(
                    rs.setze_geraeteliste(neu, _Anfrage()), 1.0)
                await asyncio.wait_for(t3, 1.0)
                assert c2.geschlossen is not None
                assert c3.geschlossen is not None
            finally:
                alt.close_freigeben.set()
                for aufgabe in (t2, t3):
                    if not aufgabe.done():
                        aufgabe.cancel()
                await asyncio.gather(t2, t3, return_exceptions=True)
        finally:
            alt.close_freigeben.set()
            if not t2.done():
                t2.cancel()
            await asyncio.gather(t2, return_exceptions=True)

    asyncio.run(lauf())


# --------------------------------------------------------------------------- #
#  Eine volle Gegenstelle haelt den Absender nicht fest
# --------------------------------------------------------------------------- #

class _SchwarzesLoch:
    """send_json nimmt den Rahmen an und kehrt nie zurueck."""

    def __init__(self):
        self.begonnen = asyncio.Event()
        self.freigeben = asyncio.Event()
        self.geschlossen = None

    async def send_json(self, obj):
        self.begonnen.set()
        await self.freigeben.wait()

    async def close(self, code=None):
        self.geschlossen = code


def test_volle_empfaengerleitung_blockiert_weder_ack_noch_naechsten_rahmen(
        relay, monkeypatch):
    rs = relay
    alice, bob, carol = make_user(), make_user(), make_user()
    for benutzer in (alice, bob, carol):
        _lege_an(rs, benutzer, n_otk=30)
    monkeypatch.setattr(rs, "ZUSTELLFRIST", 0.05, raising=False)
    monkeypatch.setattr(rs, "ZUSTELLFRIST_HINTERGRUND", 0.05, raising=False)

    async def lauf():
        ziel = _SchwarzesLoch()
        _verbinde(rs, bob, ziel, nachweis=True)
        absender = _StummerSocket(alice["user_id"], alice["priv"], antworten=[
            {"type": "message", "to": bob["user_id"],
             "ciphertext": __import__("base64").b64encode(b"eins").decode(),
             "id": "m1"},
            {"type": "message", "to": carol["user_id"],
             "ciphertext": __import__("base64").b64encode(b"zwei").decode(),
             "id": "m2"},
        ])
        aufgabe = asyncio.create_task(rs.ws_endpoint(absender))
        try:
            await asyncio.wait_for(ziel.begonnen.wait(), 1.0)
            await _warte_bis(
                lambda: [m.get("id") for m in absender.gesendet
                         if m.get("type") == "ack"] == ["m1", "m2"], 0.8)
            assert len([m for m in absender.gesendet
                        if m.get("type") == "ack"]) == 2
        finally:
            ziel.freigeben.set()
            if not aufgabe.done():
                aufgabe.cancel()
            await asyncio.gather(aufgabe, return_exceptions=True)

    asyncio.run(lauf())


def test_abmelden_haengt_nicht_am_ersten_der_zwei_geraete(
        relay, monkeypatch):
    rs = relay
    bob = make_user()
    gs1, gs2, gs3 = _geraet(), _geraet(), _geraet()
    assert _setze(rs, _liste(bob, 1, {1: gs1}, 1))["ok"]
    assert _melde_an_mit(rs, bob, 1, gs1)["ok"]
    assert _setze(rs, _liste(bob, 2, {1: gs1, 2: gs2}, 1))["ok"]
    assert _melde_an_mit(rs, bob, 2, gs2)["ok"]
    monkeypatch.setattr(rs, "ZUSTELLFRIST", 0.05, raising=False)
    monkeypatch.setattr(rs, "ZUSTELLFRIST_HINTERGRUND", 0.05, raising=False)

    langsam = _SchwarzesLoch()
    normal = _Leitung()
    _verbinde(rs, bob, langsam, geraet=1, nachweis=True)
    _verbinde(rs, bob, normal, geraet=2, nachweis=True)
    neu = _liste(bob, 3, {3: gs3}, 3)

    async def lauf():
        try:
            return await asyncio.wait_for(
                rs.setze_geraeteliste(neu, _Anfrage()), 1.0)
        finally:
            langsam.freigeben.set()

    asyncio.run(lauf())
    assert normal.geschlossen == rs.WS_ABGEMELDET


# --------------------------------------------------------------------------- #
#  Geraetelisten brauchen ein Dach und einen eigenen Neuanlage-Eimer
# --------------------------------------------------------------------------- #

def _anfrage_aus(ip: str):
    anfrage = _Anfrage()
    anfrage.client = type("_Adresse", (), {"host": ip})()
    anfrage.headers = {}
    return anfrage


def test_geraetelisten_haben_ein_globales_dach(relay, monkeypatch):
    rs = relay
    monkeypatch.setattr(rs, "IDENTITAETEN_MAX", 3)
    ergebnisse = []
    for nr in range(5):
        user = make_user()
        gs = _geraet()
        anfrage = _anfrage_aus(f"2001:db8:{nr + 1:x}::1")
        try:
            asyncio.run(rs.setze_geraeteliste(
                _liste(user, 1, {1: gs}, 1), anfrage))
            ergebnisse.append(200)
        except HTTPException as exc:
            ergebnisse.append(exc.status_code)
    assert ergebnisse[:3] == [200, 200, 200], ergebnisse
    assert all(status in (429, 503) for status in ergebnisse[3:]), ergebnisse
    assert rs.db.execute("SELECT COUNT(*) FROM geraetelisten").fetchone()[0] == 3


def test_ein_anschluss_legt_nicht_unbegrenzt_neue_listen_an(
    relay, monkeypatch):
    rs = relay
    monkeypatch.setattr(rs, "NEUE_LISTEN_JE_TAG", 2)
    monkeypatch.setattr(rs, "IDENTITAETEN_MAX", 100)
    ergebnisse = []
    for nr in range(5):
        user = make_user()
        gs = _geraet()
        # Alle im selben /48, aber in verschiedenen /64: die alte Fassung
        # hatte nur den allgemeinen Eimer mit 120 Marken und liess alle fuenf
        # durch.
        anfrage = _anfrage_aus(f"2001:db8:1:{nr + 1:x}::1")
        try:
            asyncio.run(rs.setze_geraeteliste(
                _liste(user, 1, {1: gs}, 1), anfrage))
            ergebnisse.append(200)
        except HTTPException as exc:
            ergebnisse.append(exc.status_code)
    assert ergebnisse.count(200) <= 2, ergebnisse
    assert 429 in ergebnisse, ergebnisse


# --------------------------------------------------------------------------- #
#  Die globale Bytes-Warteschlange darf den Live-Weg nicht verstopfen
# --------------------------------------------------------------------------- #

def test_volle_globale_warteschlange_nimmt_verbundenem_empfaenger_nichts(
        relay, monkeypatch):
    import base64

    rs = relay
    bob = make_user()
    _lege_an(rs, bob, n_otk=30)
    monkeypatch.setattr(rs, "QUEUE_BYTES_TOTAL", 1000)
    monkeypatch.setattr(rs, "QUEUE_LIVE_ANTEIL", 0.25, raising=False)
    monkeypatch.setattr(rs, "QUEUE_BYTES_JE_ABSENDER", 800)
    monkeypatch.setattr(rs, "QUEUE_BYTES_JE_PAAR", 2000)
    monkeypatch.setattr(rs, "QUEUE_BYTES_PER_USER", 2000)
    monkeypatch.setattr(rs, "QUEUE_MAX_JE_ABSENDER", 10_000)
    monkeypatch.setattr(rs, "QUEUE_MAX_JE_PAAR", 10_000)
    monkeypatch.setattr(rs, "QUEUE_MAX_PER_USER", 10_000)
    monkeypatch.setattr(rs, "QUEUE_MAX_TOTAL", 100_000)

    # Kleine, aber echte Sendungen ueber den Endpunkt. Die Stufen sind:
    # bis 500 Byte darf ein Absender 800 Byte, bis 750 Byte 80, danach 8.
    # Genau so waechst ein Angreifer mit vielen frischen Adressen.
    versuche = 0
    while versuche < 80 and rs.queue_summe()[1] < 1000:
        aktuell = rs.queue_summe()[1]
        anteil = 1.0 if aktuell < 500 else (0.1 if aktuell < 750 else 0.01)
        erlaubt = 500 if aktuell == 0 else max(1, int(800 * anteil))
        menge = min(erlaubt, 1000 - aktuell)
        absender = make_user()
        _lege_an(rs, absender)
        raus = _sitzung(rs, absender, [{
            "type": "message", "to": bob["user_id"],
            "ciphertext": base64.b64encode(b"x" * menge).decode(),
            "id": f"f{versuche}",
        }])
        if not [m for m in raus if m.get("type") == "ack"]:
            break
        versuche += 1

    # Die Tabelle ist auf 1000 Byte gefuellt; jetzt kommt ein unbeteiligter
    # Absender. Sein ack darf nicht "Warteschlange voll" sein.
    _verbinde(rs, bob, _Zuhoerer(), nachweis=True)
    alice = make_user()
    _lege_an(rs, alice)
    raus = _sitzung(rs, alice, [{
        "type": "message", "to": bob["user_id"],
        "ciphertext": base64.b64encode(b"y").decode(), "id": "live",
    }])
    assert [m.get("id") for m in raus if m.get("type") == "ack"] == ["live"], \
        (rs.queue_summe(), raus)


# --------------------------------------------------------------------------- #
#  Vorraumplätze gehoeren nicht einem einzigen /48
# --------------------------------------------------------------------------- #

class _StummeLeitung(_WartendeLeitung):
    """Antwortet nicht auf die Challenge und belegt bis zum Timeout einen Platz."""

    async def send_json(self, obj):
        self.gesendet.append(obj)


class _HaengenderAbschluss(_StummeLeitung):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.close_begonnen = asyncio.Event()
        self.close_freigeben = asyncio.Event()

    async def close(self, code=None):
        self.geschlossen = code
        self.close_begonnen.set()
        await self.close_freigeben.wait()


def test_eine_absage_haelt_den_vorraumplatz_nicht_bis_zum_close_handschlag(relay):
    rs = relay
    user = make_user()
    unbekannt = "".join(
        "abcdefghijklmnopqrstuvwxyz234567"[b % 32] for b in os.urandom(56))
    assert unbekannt != user["user_id"]

    async def lauf():
        sock = _HaengenderAbschluss(unbekannt, user["priv"])
        aufgabe = asyncio.create_task(rs.ws_endpoint(sock))
        try:
            await asyncio.wait_for(sock.close_begonnen.wait(), 1.0)
            await asyncio.sleep(0)
            # Der Platz muss schon zurueck sein, waehrend close noch auf den
            # Client wartet.
            assert rs._ws_im_vorraum == 0
            await asyncio.wait_for(asyncio.shield(aufgabe), 0.5)
        finally:
            sock.close_freigeben.set()
            if not aufgabe.done():
                aufgabe.cancel()
            await asyncio.gather(aufgabe, return_exceptions=True)

    asyncio.run(lauf())


def test_ein_48_verbraucht_nicht_alle_vorraumplaetze(relay, monkeypatch):
    rs = relay
    monkeypatch.setattr(rs, "WS_VORRAUM_MAX", 20)
    monkeypatch.setattr(rs, "WS_VORRAUM_JE_HERKUNFT", 2, raising=False)
    henrik = make_user()
    _lege_an(rs, henrik, n_otk=30)

    async def lauf():
        stumm = []
        socken = []
        for _ in range(2):
            sock = _StummeLeitung(henrik["user_id"], henrik["priv"])
            sock.client = type("_Adresse", (), {"host": "2001:db8:1::1"})()
            socken.append(sock)
            stumm.append(asyncio.create_task(rs.ws_endpoint(sock)))
        try:
            await _warte_bis(lambda: rs._ws_im_vorraum == 2, 1.0)
            assert all(any(m.get("type") == "challenge" for m in s.gesendet)
                       for s in socken)

            # Dritter aus demselben /48: er soll am Herkunftsdeckel scheitern.
            dritter = _StummerSocket(henrik["user_id"], henrik["priv"],
                                     geraet=1, geraete_priv=None)
            dritter.client = type("_Adresse", (), {"host": "2001:db8:1:5::1"})()
            await asyncio.wait_for(rs.ws_endpoint(dritter), 0.8)
            await _warte_bis(lambda: dritter.geschlossen == 1013, 0.8)
            assert not any(m.get("type") == "auth_result" and m.get("ok")
                           for m in dritter.gesendet), dritter.gesendet

            # Ein anderer Anschluss (/48) kommt weiterhin durch.
            anderer = _StummerSocket(henrik["user_id"], henrik["priv"],
                                     geraet=1)
            anderer.client = type("_Adresse", (), {"host": "2001:db8:2::1"})()
            await asyncio.wait_for(rs.ws_endpoint(anderer), 1.0)
            assert any(m.get("type") == "auth_result" and m.get("ok")
                       for m in anderer.gesendet), anderer.gesendet
        finally:
            for aufgabe in stumm:
                if not aufgabe.done():
                    aufgabe.cancel()
            await asyncio.gather(*stumm, return_exceptions=True)

    asyncio.run(lauf())


# --------------------------------------------------------------------------- #
#  Beitrittsanfragen sind weder unbefristet noch wiederholbar
# --------------------------------------------------------------------------- #

def test_alte_und_wiederholte_beitrittsanfrage_werden_abgewiesen(relay):
    rs = relay
    henrik = make_user()
    gs = _geraet()
    assert _setze(rs, _liste(henrik, 1, {1: _geraet()}, 1))["ok"]

    alt = _beitritt(henrik, 7, gs, zeit=int(time.time()) - rs.BEITRITT_ZEITFENSTER - 60)
    with pytest.raises(HTTPException) as fehler:
        _bitte(rs, alt)
    assert fehler.value.status_code in (400, 409)

    def wartend():
        return [z["anfrage"] for z in rs.hole_beitritte(
            henrik["user_id"], _Anfrage())["beitritte"]]

    # Ein neues Geraet stellt sich vor und schickt gleich danach die Anfrage
    # mit dem Code. Beide tragen dieselbe Sekunde, und beide gelten.
    jetzt = int(time.time())
    vorstellung = _beitritt(henrik, 7, gs, zeit=jetzt)
    mit_code = _beitritt(henrik, 7, gs, zeit=jetzt)
    assert _bitte(rs, vorstellung) == {"ok": True}
    assert _bitte(rs, mit_code) == {"ok": True}
    assert wartend() == [mit_code.anfrage]

    # Ging nur die Antwort verloren, ist dieselbe noch einmal kein Fehler.
    assert _bitte(rs, mit_code) == {"ok": True}
    # Die fruehere eingespielt: abgewiesen, und die neue bleibt liegen.
    with pytest.raises(HTTPException) as fehler:
        _bitte(rs, vorstellung)
    assert fehler.value.status_code == 409
    assert wartend() == [mit_code.anfrage]

    # Auch nach dem Aufraeumen, solange sie das Zeitfenster noch passierte.
    with rs.db:
        rs.db.execute("UPDATE beitritte SET ts=0")
    rs.raeume_beitritte_auf()
    for wieder in (vorstellung, mit_code):
        with pytest.raises(HTTPException):
            _bitte(rs, wieder)
    assert wartend() == []


# --------------------------------------------------------------------------- #
#  Eine Sperre darf sich nicht durch ein anderes Fuellverhalten verraten
# --------------------------------------------------------------------------- #

def test_gesperrt_und_abwesend_geben_am_paar_deckel_dasselbe(relay, monkeypatch):
    import base64

    rs = relay
    alice, bob, gesperrt = make_user(), make_user(), make_user()
    _lege_an(rs, alice, n_otk=30)
    _lege_an(rs, bob)
    _lege_an(rs, gesperrt)
    _sperre(rs, gesperrt["user_id"])
    monkeypatch.setattr(rs, "QUEUE_MAX_JE_PAAR", 3)
    monkeypatch.setattr(rs, "QUEUE_MAX_JE_ABSENDER", 1000)
    monkeypatch.setattr(rs, "QUEUE_MAX_PER_USER", 1000)
    monkeypatch.setattr(rs, "QUEUE_MAX_TOTAL", 1000)
    monkeypatch.setattr(rs, "MSG_CAPACITY", 100)
    monkeypatch.setattr(rs, "MSG_REFILL_PER_SEC", 0.0)

    def rahmen(an):
        return [{"type": "message", "to": an, "ciphertext": base64.b64encode(b"x").decode(),
                 "id": f"m{i}"} for i in range(4)]

    an_gesperrt = _sitzung(rs, alice, rahmen(gesperrt["user_id"]))
    an_abwesend = _sitzung(rs, alice, rahmen(bob["user_id"]))

    def antworten(raus):
        return [(m.get("type"), m.get("reason")) for m in raus
                if m.get("type") in ("ack", "error")]

    assert antworten(an_gesperrt) == antworten(an_abwesend)
    assert antworten(an_gesperrt)[-1] == ("error", "Warteschlange voll")


# --------------------------------------------------------------------------- #
#  q ist eine undurchsichtige Kennung, keine globale Laufnummer
# --------------------------------------------------------------------------- #

def test_zwei_selbstnachrichten_verraten_nicht_die_globalen_zeilennummern(relay):
    import base64

    rs = relay
    alice, bob = make_user(), make_user()
    _lege_an(rs, alice, geraet=1, n_otk=30)
    _lege_an(rs, alice, geraet=2, n_otk=30)
    _lege_an(rs, bob, n_otk=30)

    def schicke(user, an, text, kennung, *, geraet=1, an_geraet=2):
        return _sitzung(rs, user, [{
            "type": "message", "to": an, "id": kennung,
            "to_device": an_geraet,
            "ciphertext": base64.b64encode(text).decode()}])

    # Absender ist Geraet 1 von alice, Empfaenger ihr Geraet 2. Das ist
    # waehrend des Sendens nicht verbunden, die Zeile wird also gepuffert.
    schicke(alice, alice["user_id"], b"a1", "a1")
    for i in range(3):
        schicke(bob, alice["user_id"], f"b{i}".encode(), f"b{i}",
                an_geraet=2)
    schicke(alice, alice["user_id"], b"a2", "a2")

    from test_relay import _warteschlange
    qs = _warteschlange(rs, alice["user_id"])
    assert len(qs) == 5
    assert all(isinstance(q, int) and 0 < q <= rs.Q_MAX for q in qs)
    # Die Web-App rechnet in Gleitkommazahlen: was dort ankommt und als Nachweis
    # zurueckgeht, muss dieselbe Zahl sein.
    assert all(int(float(q)) == q for q in qs)
    assert int(float(rs.Q_MAX)) == rs.Q_MAX
    assert qs[-1] - qs[0] != 4, qs
    assert len(set(qs)) == 5


# --------------------------------------------------------------------------- #
#  Installationspfad aus dem Arbeitsbaum bzw. ungepruefter Bootstrap
# --------------------------------------------------------------------------- #

def test_post_merge_ist_eine_root_eigene_kopie_und_senkt_die_rechte():
    root = Path(__file__).resolve().parent.parent
    hook = (root / "deploy" / "git-hooks" / "post-merge").read_text(encoding="utf-8")
    assert "ln -sf ../../secure-messenger/deploy/git-hooks/post-merge" not in hook
    assert "/usr/local/sbin/bitdm-post-merge" in hook
    assert "runuser -u bitdm-waechter" in hook
    for rel in ("deploy/README.md", "website/README.md"):
        text = (root / rel).read_text(encoding="utf-8")
        assert "ln -sf ../../secure-messenger/deploy/git-hooks/post-merge" not in text
        assert "/usr/local/sbin/bitdm-post-merge" in text


def test_install_relay_pinnt_auch_den_bootstrap_mit_pruefsummen():
    root = Path(__file__).resolve().parent.parent
    skript = (root / "deploy" / "install-relay.sh").read_text(encoding="utf-8")
    logisch = skript.replace("\\\n", " ")
    assert "pip install --quiet uv" not in logisch
    assert "pip install --quiet --upgrade pip" not in logisch
    assert re.search(r'uv"? python install 3\.12\.\d+', logisch)
    for zeile in logisch.splitlines():
        if zeile.lstrip().startswith("#"):
            continue
        if "pip" in zeile and " install " in zeile:
            assert "--require-hashes" in zeile, zeile
    for name in ("requirements-bootstrap-uv.txt", "requirements-bootstrap-pip.txt"):
        text = (root / "deploy" / name).read_text(encoding="utf-8")
        assert "--hash=sha256:" in text and "==" in text
