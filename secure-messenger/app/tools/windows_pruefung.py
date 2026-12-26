#!/usr/bin/env python3
"""windows_pruefung.py — bedient zwei Testbauten von BitDM auf einem echten Windows, ohne Zusehen.

    python tools/windows_pruefung.py [--nur-update] <ordner mit den Testbauten> <ordner fuer Bilder und Protokoll>

Der erste Ordner kommt aus tools/windows_testbau.py --installer und enthaelt
    TEST-bitdm-test-setup-<alt>.exe    TEST-bitdm-test-setup-<neu>.exe    bitdm-test-b-<alt>/
und fuer das Update aus der App heraus
    neuer/TEST-bitdm-test-setup-<neuer>.exe    neuer/bitdm-test-<neuer>/    schluessel.json
Relay und Zwischenlager laufen auf diesem Rechner (server/tools/testaufbau.py).

GEPRUEFT WIRD DAS FERTIGE PROGRAMM: Starten, Einrichten, Schreiben mit 2.3.1, das Update mit
Daten, die Schluesselablage (kaputt, festgehalten), Panik-Wort, "Alles loeschen", Beenden mitten
im Loeschen, das Thema "Glas", ein stilles Update bei offenem BitDM mit App-Passwort, stilles
Deinstallieren. Danach DAS UPDATE, DAS BitDM SELBST HOLT (core/update/): falsche Unterschrift,
andere Datei, abgerissenes Laden, eine neue Fassung, die nicht startet, und der gute Fall mit
Daten. Gefuehrt wird es ueber test_manuell/pruef_hand.dart. NICHT GEPRUEFT: die Fragen,
die der Installer jemandem stellt, der davorsitzt.

INS PROTOKOLL KOMMEN NIE WOERTER, PASSWOERTER ODER IDS, nur ob etwas stimmt. Die Seite mit den
zwoelf Woertern wird nie geoeffnet und nie fotografiert.

UNTER LINUX ist es nur die Generalprobe fuer dieses Skript: ausgepackte Bauten in alt/, neu/ und
neuer/ statt der Installer; alles, was Windows braucht, wird uebersprungen. NUR DAS UPDATE AUS DER
APP ist dort der Ernstfall: es geht denselben Weg wie bei jedem, der BitDM unter Linux benutzt.
"""

from __future__ import annotations

import ctypes
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from contextlib import contextmanager
from pathlib import Path

from update_probe import Schluessel, UpdateServer

WIN = sys.platform == "win32"
SERVER = Path(__file__).resolve().parents[2] / "server"
NAME, GEGEN = "bitdm-test", "bitdm-test-b"
PASSWORT, PANIK = "ein ziemlich langes Passwort 123", "weg damit"
ABLAGE = "flutter_secure_storage.dat"


# ═════════════════════════════════════════════════════════════════ Protokoll

class Protokoll:
    def __init__(self, ordner: Path):
        self.ordner = ordner
        ordner.mkdir(parents=True, exist_ok=True)
        self.zeilen: list[str] = []
        self.gut = self.schlecht = 0

    def schreib(self, zeile: str) -> None:
        print(zeile, flush=True)
        self.zeilen.append(zeile)
        (self.ordner / "protokoll.md").write_text("\n".join(self.zeilen) + "\n", "utf-8")

    def teil(self, name: str) -> None:
        self.schreib(f"\n## {name}\n")

    def pruefe(self, was: str, ja: bool, dazu: object = "") -> bool:
        self.gut += bool(ja)
        self.schlecht += not ja
        self.schreib(f"- {'ok' if ja else '**FEHLER**'}: {was}{f' ({dazu})' if dazu != '' and not ja else ''}")
        return bool(ja)

    def notiz(self, was: str) -> None:
        self.schreib(f"- {was}")


P: Protokoll


# ═════════════════════════════════════════════════════════════════ Ein BitDM

class Bitdm:
    def __init__(self, name: str, programm: Path):
        self.name, self.programm = name, programm
        self.probe = Path(tempfile.mkdtemp(prefix=f"probe-{name}-"))
        self.daten = (Path(os.environ["APPDATA"]) / "com.bitdm" / name if WIN
                      else self.probe / "daten" / "com.bitdm.bitdm")
        self.p: subprocess.Popen | None = None
        self.nr = 0

    def start(self) -> "Bitdm":
        for f in ("befehl", "antwort"):
            (self.probe / f).unlink(missing_ok=True)
        umgebung = {**os.environ, "BITDM_PROBE": str(self.probe)}
        if not WIN:
            umgebung["XDG_DATA_HOME"] = str(self.probe / "daten")
        with (self.probe / "ausgabe.log").open("ab") as log:
            self.p = subprocess.Popen([str(self.programm)], env=umgebung, stdout=log, stderr=log,
                                      cwd=self.programm.parent)
        return self

    def ende(self) -> None:
        """Hart, wie ueber den Task-Manager."""
        if self.p:
            self.p.kill()
            self.p.wait(30)
            self.p = None
        time.sleep(0.3)

    def tu(self, was: str, frist: float = 60, warten: bool = True, **angaben) -> dict:
        self.nr += 1
        antwort = self.probe / "antwort"
        antwort.unlink(missing_ok=True)
        (self.probe / "befehl.neu").write_text(json.dumps({"tu": was, "nr": self.nr, **angaben}), "utf-8")
        ende = time.monotonic() + frist
        # Erst wenn der vorige gelesen ist: sonst ersetzte ihn dieser hier.
        while (self.probe / "befehl").exists() and time.monotonic() < ende:
            time.sleep(0.01)
        os.replace(self.probe / "befehl.neu", self.probe / "befehl")
        while warten and time.monotonic() < ende:
            try:
                a = json.loads(antwort.read_text("utf-8"))
                if a.get("nr") == self.nr:
                    return a
            except (FileNotFoundError, PermissionError, ValueError):
                pass
            if self.p and self.p.poll() is not None:
                return {"beendet": self.p.returncode}
            time.sleep(0.03)
        return {}

    def warte_auf(self, wenn, frist: float = 60) -> dict:
        """Bis [wenn] vom Stand gilt. Gibt den letzten zurueck, "traf" sagt, ob es dazu kam."""
        ende = time.monotonic() + frist
        while True:
            a = self.tu("stand", frist=15)
            a["traf"] = bool(a) and "beendet" not in a and bool(wenn(a))
            if a["traf"] or time.monotonic() > ende or "beendet" in a:
                return a
            time.sleep(0.2)

    def warte(self, frist: float = 60, **soll) -> dict:
        return self.warte_auf(lambda a: all(a.get(k) == v for k, v in soll.items()), frist)

    def dateien(self) -> list[str]:
        """Was von jemandem erzaehlt. Die Sperrdatei und den Platz des Fensters legt auch ein
        frisches BitDM an."""
        return inhalt(self.daten)

    def bild(self, datei: str) -> None:
        time.sleep(2)  # Bis alles gezeichnet ist und keine Bewegung mehr laeuft.
        try:
            fotografiere(self, P.ordner / f"{datei}.png")
        except Exception as e:  # noqa: BLE001 — ohne Bild geht die Pruefung weiter
            P.notiz(f"kein Bild {datei} ({type(e).__name__})")
        self.tu("bild", wohin=str(P.ordner / f"{datei}-innen.png"))


def inhalt(ordner: Path) -> list[str]:
    if not ordner.is_dir():
        return []
    return sorted(f.relative_to(ordner).as_posix() for f in ordner.rglob("*")
                  if f.is_file() and not f.name.endswith(".sperre") and f.name != "fenster.ini")


def fotografiere(b: Bitdm, ziel: Path) -> None:
    if not WIN:
        subprocess.run(["import", "-window", "root", str(ziel)], check=True, timeout=20)
        return
    u = ctypes.windll.user32
    gefunden: list[int] = []

    @ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)
    def jedes(h, _):
        pid = ctypes.c_ulong()
        u.GetWindowThreadProcessId(ctypes.c_void_p(h), ctypes.byref(pid))
        if pid.value == b.p.pid and u.IsWindowVisible(ctypes.c_void_p(h)):
            gefunden.append(h)
        return True

    u.EnumWindows(jedes, 0)
    if gefunden:
        u.SetForegroundWindow(ctypes.c_void_p(gefunden[0]))
        time.sleep(0.6)
    subprocess.run(
        ["powershell", "-NoProfile", "-Command",
         "Add-Type -AssemblyName System.Windows.Forms, System.Drawing;"
         "$r = [System.Windows.Forms.SystemInformation]::VirtualScreen;"
         "$b = New-Object System.Drawing.Bitmap $r.Width, $r.Height;"
         "[System.Drawing.Graphics]::FromImage($b).CopyFromScreen($r.Location, [System.Drawing.Point]::Empty, $r.Size);"
         "$b.Save($env:ZIEL)"],
        env={**os.environ, "ZIEL": str(ziel)}, check=True, timeout=60, capture_output=True)


@contextmanager
def festgehalten(datei: Path):
    """Wie ein Virenscanner: solange kommt niemand anders heran."""
    k = ctypes.windll.kernel32
    k.CreateFileW.restype = ctypes.c_void_p
    griff = k.CreateFileW(str(datei), 0x80000000, 0, None, 3, 0, None)
    if griff in (None, ctypes.c_void_p(-1).value):
        raise OSError(f"{datei.name} liess sich nicht festhalten")
    try:
        yield
    finally:
        k.CloseHandle(ctypes.c_void_p(griff))


def richte_ein(installer: Path) -> None:
    """Still, wie winget. Wartet, bis der Installer fertig ist."""
    subprocess.run([str(installer), "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/CURRENTUSER"],
                   check=True, timeout=300)


# ═════════════════════════════════════════════════════════════════ Pruefungen

FELDER = ("bereit", "identitaet", "gesperrt", "speicherZu", "alteDaten", "fehler", "beendet")


def lage(a: dict) -> dict:
    return {k: a[k] for k in FELDER if a.get(k) is not None}


def sieht_frisch_aus(a: dict) -> bool:
    return bool(a.get("bereit")) and not any(
        a.get(k) for k in ("identitaet", "gesperrt", "speicherZu", "alteDaten"))


def ist_frisch(b: Bitdm, a: dict, was: str) -> None:
    P.pruefe(f"{was}: die erste Seite wie frisch installiert", sieht_frisch_aus(a), lage(a))
    P.pruefe(f"{was}: keine Datei mehr da", not b.dateien(), b.dateien())


def verlauf(a: dict) -> list[str]:
    return sorted(t for texte in a.get("verlauf", {}).values() for t in texte)


def schreibe_hin_und_her(t: Bitdm, g: Bitdm, wann: str) -> None:
    tid, gid = t.tu("stand")["id"], g.tu("stand")["id"]
    for von, an, wohin, text in ((t, g, gid, f"{wann}: hin, äöü 😀"), (g, t, tid, f"{wann}: her")):
        von.tu("senden", id=wohin, text=text)
        P.pruefe(f"{wann}: Nachricht von {von.name} kommt an",
                 an.warte_auf(lambda a, text=text: text in verlauf(a), 60)["traf"])


def nur_einer_laeuft(t: Bitdm) -> None:
    zweiter = subprocess.Popen([str(t.programm)], env={**os.environ, "BITDM_PROBE": str(t.probe)})
    try:
        zweiter.wait(20)
        endet = True
    except subprocess.TimeoutExpired:
        zweiter.kill()
        endet = False
    P.pruefe("ein zweiter Start endet von selbst, das erste Fenster laeuft weiter",
             endet and t.tu("stand").get("bereit") is True)


def pruefe_ablage(t: Bitdm, id_: str, wallet: str) -> None:
    """Identitaet und Wallet liegen in EINER Datei. Keine darf verschwinden."""
    datei = t.daten / ABLAGE
    if not P.pruefe("die Ablage liegt, wo sie immer lag", datei.is_file(), t.dateien()):
        return
    t.ende()
    heil = datei.read_bytes()

    def alles_da(was: str) -> None:
        a = t.warte(60, bereit=True, identitaet=True)
        P.pruefe(f"{was}: dieselbe Identitaet und dieselbe Wallet",
                 a.get("id") == id_ and a.get("wallet") == wallet, lage(a))

    def kommt_nicht_heran(was: str) -> None:
        a = t.warte(60, speicherZu=True)
        P.pruefe(f"Ablage {was}: BitDM sagt, dass es nicht herankommt, und bietet keinen ersten Start an",
                 a["traf"] and not a.get("identitaet"), lage(a))

    falsch = bytearray(heil)
    falsch[-20] ^= 1
    for was, kaputt in (("mit einem falschen Bit", bytes(falsch)), ("nur halb da", heil[: len(heil) // 2]),
                        ("leer", b"")):
        datei.write_bytes(kaputt)
        t.start()
        kommt_nicht_heran(was)
        if was == "leer":
            t.bild("ablage-kaputt")
        t.ende()
        P.pruefe(f"Ablage {was}: die Datei liegt unveraendert da",
                 datei.is_file() and datei.read_bytes() == kaputt)
    datei.write_bytes(heil)
    t.start()
    alles_da("die heile zurueckgelegt")
    t.ende()

    with festgehalten(datei):
        t.start()
        kommt_nicht_heran("lange von einem anderen Programm festgehalten")
        t.ende()
    P.pruefe("und danach ist sie unveraendert", datei.read_bytes() == heil)
    with festgehalten(datei):
        t.start()
        time.sleep(1.2)
    alles_da("nur beim Starten kurz festgehalten")


def pruefe_dateien(programm: Path, soll: Path, was: str, welche: str = "neuen") -> None:
    """Liegt nach dem Installieren jede Datei des Baus da? Halb ueberschrieben startet manches noch."""
    falsch = [r for r in inhalt(soll) if not (programm.parent / r).is_file()
              or (programm.parent / r).read_bytes() != (soll / r).read_bytes()]
    P.pruefe(f"{was}: jede Datei der {welche} Fassung liegt da", not falsch, falsch[:5])


def pruefe_update_mit_sperre(t: Bitdm, g: Bitdm, alt: Path, neu: Path, soll: Path, installiere) -> None:
    """BitDM ist offen und hat ein App-Passwort, da kommt ein stilles Update, wie von winget. Danach
    still deinstalliert und wieder installiert: die Daten bleiben beide Male, wie sie sind."""
    t.ende()
    installiere(alt)
    t.start().warte(120, bereit=True)
    t.tu("anlegen")
    t.tu("wallet")
    tid, gid = t.tu("stand").get("id"), g.tu("stand")["id"]
    t.tu("kontakt", id=gid)
    g.warte_auf(lambda a: any(k["id"] == tid for k in a["kontakte"]), 60)
    g.tu("annehmen", id=tid)
    t.warte_auf(lambda a: any(k["id"] == gid and k["zustand"] == "active" for k in a["kontakte"]), 60)
    schreibe_hin_und_her(t, g, "vor dem zweiten Update")
    a = t.tu("sperre", passwort=PASSWORT, panik=PANIK, frist=120)
    P.pruefe("alte Fassung: App-Passwort und Panik-Wort eingerichtet", a.get("ergebnis") is True, a.get("ausnahme"))
    vorher = t.tu("stand")
    P.pruefe("alte Fassung: Identitaet, Wallet und Verlauf sind da",
             bool(vorher.get("id") and vorher.get("wallet") and verlauf(vorher)), lage(vorher))
    if WIN:
        try:
            installiere(neu)
            P.pruefe("still aktualisiert, waehrend BitDM offen ist", True)
        except subprocess.SubprocessError as e:
            P.pruefe("still aktualisiert, waehrend BitDM offen ist", False, type(e).__name__)
        P.pruefe("der Installer hat das offene BitDM beendet", t.p is not None and t.p.poll() is not None)
        pruefe_dateien(t.programm, soll, "danach")
        t.ende()
    else:
        t.ende()
        installiere(neu)

    def oeffnet(was: str) -> None:
        a = t.start().warte(120, gesperrt=True)
        P.pruefe(f"{was}: gesperrt", a["traf"], lage(a))
        P.pruefe(f"{was}: ein falsches Passwort oeffnet nicht",
                 t.tu("entsperren", passwort="ganz falsch").get("gesperrt") is True)
        a = t.tu("entsperren", passwort=PASSWORT)
        P.pruefe(f"{was}: das Passwort von vorher oeffnet, Identitaet, Wallet und Verlauf sind da",
                 a.get("ergebnis") is True and all(a.get(k) == vorher.get(k) for k in ("id", "wallet"))
                 and verlauf(a) == verlauf(vorher), lage(a))

    oeffnet("nach dem Update")
    schreibe_hin_und_her(t, g, "nach dem zweiten Update")
    vorher = t.tu("stand")
    t.ende()
    if WIN:
        davor = {r: (t.daten / r).read_bytes() for r in t.dateien()}
        subprocess.run([str(t.programm.parent / "unins000.exe"), "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART"],
                       timeout=300)
        ende = time.monotonic() + 60  # Er arbeitet aus einer Kopie weiter und kommt vorher zurueck.
        while t.programm.exists() and time.monotonic() < ende:
            time.sleep(0.2)
        time.sleep(3)
        P.pruefe("still deinstalliert: das Programm ist weg", not t.programm.exists())
        P.pruefe("still deinstalliert: alle Daten liegen unveraendert da",
                 bool(davor) and davor == {r: (t.daten / r).read_bytes() for r in t.dateien()}, t.dateien())
        installiere(neu)
        oeffnet("wieder installiert")
        t.ende()
    t.start().warte(60, gesperrt=True)
    t.tu("eingabe", warten=False, text=PANIK)
    a = t.warte(60, bereit=True, identitaet=False, gesperrt=False)
    t.warte_auf(lambda _: not t.dateien(), 15)
    ist_frisch(t, a, "das Panik-Wort von vorher")


def pruefe_beenden(t: Bitdm, vorlage: Path, wie_oft: int) -> None:
    """Mitten im Loeschen beendet: danach ist alles weg oder alles heil, nie die Haelfte."""
    ganz = inhalt(vorlage)
    nach_dem_vermerk = [0, 2, 5, 10, 20, 35, 50, 80, 120, 200, 300, 500]
    begonnen = davor = 0
    for i in range(wie_oft):
        t.ende()
        shutil.rmtree(t.daten, ignore_errors=True)
        shutil.copytree(vorlage, t.daten)
        t.start()
        if not t.warte(60, gesperrt=True)["traf"]:
            P.pruefe(f"Lauf {i + 1}: startet gesperrt", False)
            continue
        t.tu("eingabe", warten=False, text=PANIK)
        if i % 4 == 3:  # Auch davor, solange noch gerechnet wird.
            time.sleep(0.15 * (i % 9))
        else:
            ende = time.monotonic() + 30
            while time.monotonic() < ende and (t.daten / "bitdm.db").exists() and not any(t.daten.glob("rest-*")):
                time.sleep(0.001)
            time.sleep(nach_dem_vermerk[i % len(nach_dem_vermerk)] / 1000)
        t.ende()
        rest = t.dateien()
        t.start()
        if any(r.startswith("rest-") for r in rest) or any(g not in rest for g in ganz):
            begonnen += 1
            a = t.warte(60, bereit=True)
            t.warte_auf(lambda _: not t.dateien(), 20)
            if not sieht_frisch_aus(a) or t.dateien():
                P.pruefe(f"Lauf {i + 1}, beendet bei {rest}: nach dem Neustart ist alles weg", False,
                         f"{lage(a)}, noch da: {t.dateien()}")
        else:
            davor += 1
            t.warte(60, gesperrt=True)
            a = t.tu("entsperren", passwort=PASSWORT)
            if a.get("ergebnis") is not True or not a.get("wallet"):
                P.pruefe(f"Lauf {i + 1}, vor dem Loeschen beendet: alles ist noch da", False, lage(a))
    P.pruefe(f"{wie_oft}-mal beendet: {begonnen}-mal mittendrin (danach muss alles weg sein), "
             f"{davor}-mal davor (danach muss alles heil sein)", begonnen >= wie_oft // 3)


# ═════════════════════════════════════════════════════════════════ Ablauf

def ablauf(bauten: Path) -> None:
    if WIN:
        setups = sorted(bauten.glob(f"TEST-{NAME}-setup-*.exe"),
                        key=lambda f: [int(x) for x in re.findall(r"\d+", f.stem.rsplit("-", 1)[1])])
        if len(setups) != 2:
            raise SystemExit(f"Gebraucht werden zwei Installer, da sind {len(setups)}.")
        alt, neu = setups
        gegen = next(d for d in bauten.glob(f"{GEGEN}-*") if d.is_dir()) / "bitdm.exe"
        soll = bauten / f"{NAME}-{neu.stem.rsplit('-', 1)[1]}"
        programm = Path(os.environ["LOCALAPPDATA"]) / "Programs" / f"BitDM TEST {NAME}" / "bitdm.exe"
    else:
        # Die Gegenseite braucht einen eigenen Schluesselbund: ein kleines Skript darum herum.
        alt, neu, gegen = bauten / "alt", bauten / "neu", bauten / "gegenseite"
        soll = neu
        programm = Path(tempfile.mkdtemp(prefix="jetzt-")) / "b" / "bitdm"

    def installiere(was: Path) -> None:
        if WIN:
            richte_ein(was)
        else:
            shutil.rmtree(programm.parent, ignore_errors=True)
            shutil.copytree(was, programm.parent, symlinks=True)

    P.teil("Die alte Fassung installieren und einrichten")
    installiere(alt)
    if not P.pruefe("der Installer legt BitDM ab", programm.is_file()):
        return
    t, g = Bitdm(NAME, programm), Bitdm(GEGEN, gegen)
    for b in (t, g):
        if b.dateien():
            raise SystemExit(f"{b.name} hat hier schon Daten. Nur auf einem frischen Rechner.")
    a = t.start().warte(120, bereit=True)
    if not P.pruefe("startet", a["traf"], lage(a)):
        return
    t.bild("alt-start")
    g.start().warte(120, bereit=True)
    for b in (t, g):
        a = b.tu("anlegen")
        P.pruefe(f"{b.name}: Identitaet angelegt", a.get("identitaet") is True, a.get("ausnahme"))
    P.pruefe("Wallet angelegt", bool(t.tu("wallet").get("wallet")))
    tid, gid = t.tu("stand")["id"], g.tu("stand")["id"]
    t.tu("kontakt", id=gid)
    P.pruefe("die Anfrage kommt an",
             g.warte_auf(lambda a: any(k["id"] == tid for k in a["kontakte"]), 60)["traf"])
    g.tu("annehmen", id=tid)
    P.pruefe("beide sind Kontakte", t.warte_auf(
        lambda a: any(k["id"] == gid and k["zustand"] == "active" for k in a["kontakte"]), 60)["traf"])
    schreibe_hin_und_her(t, g, "vor dem Update")
    vorher = t.tu("stand")
    t.ende()

    P.teil("Update auf die neue Fassung, mit Daten")
    installiere(neu)
    pruefe_dateien(programm, soll, "danach")
    if WIN:
        # Ein frisches Windows hat sie nicht, der Rechner hier vielleicht schon. Neben der .exe gehen sie vor.
        dlls = ("msvcp140.dll", "vcruntime140.dll", "vcruntime140_1.dll")
        P.pruefe("die C++-Laufzeit liegt neben dem Programm", all((programm.parent / d).is_file() for d in dlls))
    a = t.start().warte(120, bereit=True, identitaet=True)
    P.pruefe("startet mit derselben Identitaet", a["traf"] and a.get("id") == vorher["id"], lage(a))
    P.pruefe("dieselbe Wallet", a.get("wallet") == vorher["wallet"])
    P.pruefe("derselbe Verlauf", verlauf(a) == verlauf(vorher))
    schreibe_hin_und_her(t, g, "nach dem Update")
    if WIN:
        nur_einer_laeuft(t)
    t.bild("neu-normal")

    P.teil("Thema „Glas“")
    for thema, bild in (("liquidGlass", "neu-glas"), ("papier", "neu-papier")):
        a = t.tu("thema", thema=thema)
        P.pruefe(f"Thema {thema} gewaehlt, BitDM laeuft weiter", t.tu("stand").get("thema") == thema,
                 a.get("ausnahme"))
        t.bild(bild)

    if WIN:
        P.teil("Schlüsselablage")
        pruefe_ablage(t, vorher["id"], vorher["wallet"])

    P.teil("Sperren")
    a = t.tu("sperre", passwort=PASSWORT, panik=PANIK, frist=120)
    P.pruefe("App-Passwort und Panik-Wort eingerichtet", a.get("ergebnis") is True, a.get("ausnahme"))
    t.ende()
    a = t.start().warte(60, gesperrt=True)
    P.pruefe("nach dem Neustart gesperrt", a["traf"], lage(a))
    t.bild("neu-gesperrt")
    P.pruefe("ein falsches Passwort oeffnet nicht",
             t.tu("entsperren", passwort="ganz falsch").get("gesperrt") is True)
    a = t.tu("entsperren", passwort=PASSWORT)
    P.pruefe("das richtige oeffnet, Identitaet und Wallet sind da",
             a.get("ergebnis") is True and a.get("id") == vorher["id"] and a.get("wallet") == vorher["wallet"],
             lage(a))
    t.ende()
    # Ein Anhang im Klartext, wie ihn ein Absturz zuruecklaesst.
    (t.daten / "anhaenge").mkdir(exist_ok=True)
    (t.daten / "anhaenge" / "alt").write_text("klartext", "utf-8")
    vorlage = Path(tempfile.mkdtemp(prefix="vorlage-")) / "daten"
    shutil.copytree(t.daten, vorlage)

    P.teil("Panik-Wort")
    t.start().warte(60, gesperrt=True)
    t.tu("eingabe", warten=False, text=PANIK)
    a = t.warte(60, bereit=True, identitaet=False, gesperrt=False)
    t.warte_auf(lambda _: not t.dateien(), 15)
    ist_frisch(t, a, "gleich danach")
    t.bild("panik-danach")
    t.ende()
    ist_frisch(t, t.start().warte(60, bereit=True), "nach dem Neustart")

    P.teil("„Alles löschen“")
    t.tu("anlegen")
    P.pruefe("neu eingerichtet", bool(t.tu("wallet").get("wallet")))
    if WIN:
        (t.daten / "anhaenge").mkdir(exist_ok=True)
        offen = t.daten / "anhaenge" / "offen"
        offen.write_text("offen in einem anderen Programm", "utf-8")
        with festgehalten(offen):
            a = t.tu("loeschen", frist=90)
            P.pruefe("eine Datei ist woanders offen: alles andere ist trotzdem weg",
                     a.get("identitaet") is False
                     and not any((t.daten / d).exists() for d in (ABLAGE, "bitdm.db", "bitdm-faecher.json")),
                     t.dateien())
            t.ende()
        a = t.start().warte(60, bereit=True)
        t.warte_auf(lambda _: not t.dateien(), 30)
        ist_frisch(t, a, "danach neu gestartet")
        t.tu("anlegen")
    t.tu("loeschen", frist=90)
    ist_frisch(t, t.warte(30, bereit=True, identitaet=False), "gleich danach")

    P.teil("Mitten im Löschen beendet")
    if WIN:
        pruefe_beenden(t, vorlage, int(os.environ.get("BITDM_BEENDEN", "36")))
    else:
        P.notiz("nur unter Windows: ein Schluesselbund laesst sich nicht zuruecklegen wie eine Datei")
    t.ende()
    if WIN:  # Der letzte Lauf kann vor dem Loeschen beendet worden sein.
        shutil.rmtree(t.daten, ignore_errors=True)

    # Zuletzt: bleibt der Installer haengen, ist alles andere schon geprueft.
    P.teil("Update bei offenem BitDM, mit App-Passwort")
    pruefe_update_mit_sperre(t, g, alt, neu, soll, installiere)
    t.ende()
    g.ende()


# ═════════════════════════════════════════════════ Das Update aus der App heraus

def laeuft_noch(programm: Path) -> list[int]:
    """Die Prozesse, die genau dieses Programm sind."""
    if not WIN:
        def exe(p: Path) -> str:
            try:
                return os.readlink(p / "exe")
            except OSError:
                return ""
        return [int(p.name) for p in Path("/proc").iterdir() if p.name.isdigit() and exe(p) == str(programm)]
    aus = subprocess.run(
        ["powershell", "-NoProfile", "-Command",
         "Get-Process | Where-Object { $_.Path -eq $env:PROGRAMM } | ForEach-Object { $_.Id }"],
        env={**os.environ, "PROGRAMM": str(programm)}, capture_output=True, text=True, timeout=60).stdout
    return [int(z) for z in aus.split()]


def beende_alle(programm: Path) -> None:
    for pid in laeuft_noch(programm):
        if WIN:
            subprocess.run(["taskkill", "/F", "/PID", str(pid)], capture_output=True)
        else:
            os.kill(pid, 9)
    time.sleep(0.5)


def fassung_von(ordner: Path) -> str:
    if WIN:  # Dort legt Flutter kein version.json an. Der Ordner heisst nach der Fassung.
        return ordner.name.removeprefix(f"{NAME}-")
    return json.loads((ordner / "data" / "flutter_assets" / "version.json").read_text("utf-8"))["version"]


def registry(schluessel: str, wert: str) -> str | None:
    import winreg  # noqa: PLC0415 — gibt es nur dort

    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, schluessel) as k:
            return str(winreg.QueryValueEx(k, wert)[0])
    except FileNotFoundError:
        return None


EINMAL = r"Software\Microsoft\Windows\CurrentVersion\RunOnce"


def einmal_eintraege() -> list[tuple[str, str]]:
    import winreg  # noqa: PLC0415

    aus = []
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, EINMAL) as k:
            for i in range(winreg.QueryInfoKey(k)[1]):
                name, wert, _ = winreg.EnumValue(k, i)
                if "bitdm" in name.lower():
                    aus.append((name, str(wert)))
    except FileNotFoundError:
        pass
    return aus


def ablauf_update(bauten: Path) -> None:
    """BitDM holt sich die naechste Fassung selbst. Der Relay nennt sie, der Server hier gibt sie
    heraus, unterschrieben mit dem Schluessel aus dem Testbau."""
    s = Schluessel.lies(bauten / "schluessel.json")
    if WIN:
        setup = next((bauten / "neuer").glob(f"TEST-{NAME}-setup-*.exe"))
        soll = next(d for d in (bauten / "neuer").glob(f"{NAME}-*") if d.is_dir())
        hier = sorted(bauten.glob(f"TEST-{NAME}-setup-*.exe"),
                      key=lambda f: [int(x) for x in re.findall(r"\d+", f.stem.rsplit("-", 1)[1])])[-1]
        programm = Path(os.environ["LOCALAPPDATA"]) / "Programs" / f"BitDM TEST {NAME}" / "bitdm.exe"
        lager = Path(os.environ["LOCALAPPDATA"]) / "com.bitdm" / NAME / "update"
        neu = fassung_von(soll)
        system, name, paket = "windows-setup", f"bitdm-windows-setup-{neu}.exe", setup.read_bytes()
        richte_ein(hier)
    else:
        soll = bauten / "neuer"
        neu = fassung_von(soll)
        programm = Path(tempfile.mkdtemp(prefix="update ")) / "BitDM äöü" / "bitdm"
        shutil.copytree(bauten / "neu", programm.parent, symlinks=True)
        lager = None
        system, name = "linux-x64", f"bitdm-linux-x64-{neu}.tar.gz"
        paket = packe(soll)

    t = Bitdm(NAME, programm)
    if WIN:
        beende_alle(programm)
        shutil.rmtree(t.daten, ignore_errors=True)
    else:
        # Ein eigener Zwischenordner, damit sich hineinsehen laesst.
        os.environ["XDG_CACHE_HOME"] = str(t.probe / "zwischen")
        lager = t.probe / "zwischen" / "com.bitdm.bitdm" / "update"
    u = UpdateServer()

    def liegt() -> list[str]:
        return sorted(f.name for f in lager.iterdir()) if lager.is_dir() else []

    def frisch(was: str) -> dict:
        """Neu gestartet: "verworfen" gilt nur bis dahin."""
        t.ende()
        beende_alle(programm)
        shutil.rmtree(lager, ignore_errors=True)
        u.anfragen.clear()
        a = t.start().warte(120, bereit=True, identitaet=True)
        P.pruefe(f"{was}: BitDM startet", a["traf"], lage(a))
        return a

    def bleibt_beim_alten(was: str) -> None:
        a = t.tu("stand")
        P.pruefe(f"{was}: BitDM laeuft weiter, dieselbe Fassung, dieselbe Identitaet",
                 a.get("fassung") == alt and a.get("id") == vorher["id"], lage(a))

    def neu_starten() -> bool:
        """Wie jemand, der auf die Karte tippt."""
        ende = time.monotonic() + 20
        while time.monotonic() < ende:
            if t.tu("druecke", text="Neu starten", frist=30).get("ergebnis") is True:
                return True
            time.sleep(0.5)
        return False

    try:
        P.teil("Update aus der App heraus")
        # OHNE LISTE zuerst: ein Server, der nichts hat, haelt niemanden auf.
        a = t.start().warte(120, bereit=True)
        if not P.pruefe("startet", a["traf"], lage(a)):
            return
        alt = a["fassung"]
        P.notiz(f"von {alt} auf {neu}")
        t.tu("anlegen")
        t.tu("wallet")
        ich = t.tu("stand")["id"]
        t.tu("notizen")
        t.tu("senden", id=ich, text="vor dem Update, äöü 😀")
        t.tu("entwurf", id=ich, text="halb fertig")
        a = t.warte(60, update="hinweis")
        P.pruefe("keine Liste da: es bleibt beim Hinweis", a["traf"], a.get("update"))
        t.ende()
        a = t.start().warte(120, bereit=True, identitaet=True)
        vorher = t.tu("stand")
        P.pruefe("Identitaet, Wallet, Verlauf und Entwurf sind da",
                 bool(vorher.get("id") and vorher.get("wallet")) and "halb fertig" in vorher["entwuerfe"].values()
                 and verlauf(vorher) == ["vor dem Update, äöü 😀"], (lage(vorher), verlauf(vorher)))

        u.gib_heraus(Schluessel.neu(), neu, system, name, paket)
        frisch("fremder Schluessel")
        a = t.warte(60, update="verworfen")
        P.pruefe("fremder Schluessel: verworfen, das Paket nicht einmal geholt",
                 a["traf"] and not u.pakete() and not liegt(), (a.get("update"), u.pakete(), liegt()))
        t.bild("neu-update-verworfen")
        bleibt_beim_alten("fremder Schluessel")

        kaputt = bytearray(paket)
        kaputt[len(paket) // 2] ^= 1
        u.gib_heraus(s, neu, system, name, paket)
        u.dateien[f"/update/{neu}/{name}"] = bytes(kaputt)
        frisch("andere Datei als in der Liste")
        a = t.warte(90, update="verworfen")
        P.pruefe("andere Datei als in der Liste: verworfen und geloescht",
                 a["traf"] and not liegt(), (a.get("update"), liegt()))
        bleibt_beim_alten("andere Datei als in der Liste")

        u.gib_heraus(s, neu, system, name, paket, gueltig_bis="2026-01-01")
        frisch("abgelaufene Liste")
        a = t.warte(60, update="hinweis")
        P.pruefe("abgelaufene Liste: nur der Hinweis", a["traf"] and not u.pakete(), a.get("update"))

        # EIN BitDM, DAS SICH NICHT SELBST TAUSCHEN KANN: unter Windows ausgepackt statt installiert,
        # und ueberall mit etwas Eigenem im Programmordner. Der kommt nach dem Update weg, und eine
        # Sicherung darin ginge mit. Dort darf nicht einmal eine Anfrage hinaus.
        u.gib_heraus(s, neu, system, name, paket)
        t.ende()
        beende_alle(programm)
        faelle = [("aus der ZIP", bauten / f"{NAME}-{alt}" / "bitdm.exe", None)] if WIN else []
        faelle += [(f"mit {eigen} im Programmordner", programm, eigen)
                   for eigen in ("Sicherungen/meine.bitdm", "data/meine.bitdm")]
        for was, anders, eigen in faelle:
            if eigen:
                datei = anders.parent / eigen
                datei.parent.mkdir(exist_ok=True)
                datei.write_text("nicht wegwerfen", "utf-8")
            f = Bitdm(NAME, anders)
            f.probe, f.daten = t.probe, t.daten
            u.anfragen.clear()
            f.start().warte(120, bereit=True, identitaet=True)
            a = f.warte(60, update="hinweis")
            time.sleep(5)
            P.pruefe(f"{was}: nur der Hinweis, keine Anfrage", a["traf"] and not u.anfragen, (a.get("update"), u.anfragen))
            f.ende()
            beende_alle(anders)
            if eigen:
                P.pruefe(f"{was}: die Datei ist noch da", datei.is_file())
                datei.unlink()
                if datei.parent.name != "data":
                    datei.parent.rmdir()

        if klein := os.environ.get("BITDM_KLEIN"):
            # EINE WIRKLICH VOLLE PLATTE: ein Datentraeger, auf den das Paket nicht passt.
            vorige, os.environ["XDG_CACHE_HOME"] = os.environ["XDG_CACHE_HOME"], klein
            u.anfragen.clear()
            t.start().warte(120, bereit=True, identitaet=True)
            a = t.warte(60, update="angeboten")
            for _ in range(30):  # Bis er es versucht hat.
                if u.pakete():
                    break
                time.sleep(1)
            a = t.warte(60, update="angeboten")
            rest = [p.name for p in Path(klein).rglob("*") if p.is_file() and p.suffix == ".teil"]
            P.pruefe("Platte voll: kein halbes Paket bleibt liegen", a["traf"] and bool(u.pakete()) and not rest,
                     (a.get("update"), u.pakete(), rest))
            bleibt_beim_alten("Platte voll")
            t.bild("neu-update-voll")
            t.ende()
            os.environ["XDG_CACHE_HOME"] = vorige

        u.reisst_ab = len(paket) // 2
        frisch("Laden abgerissen")
        a = t.warte(90, update="hinweis")
        teil = lager / f"{name}.teil"
        da = teil.stat().st_size if teil.is_file() else 0
        P.pruefe("Laden abgerissen: der Anfang bleibt liegen", a["traf"] and 0 < da < len(paket),
                 (a.get("update"), da))
        t.ende()
        u.anfragen.clear()
        t.start().warte(120, bereit=True, identitaet=True)
        a = t.warte(90, update="bereit")
        P.pruefe("nach dem Neustart geht es dort weiter, und dann ist es bereit",
                 a["traf"] and u.pakete() == [f"bytes={da}-"], (a.get("update"), u.pakete()))
        P.pruefe("in der Anfrage steht nichts ueber den Nutzer",
                 all(set(k) <= {"host", "range", "content-length", "connection"} for _, _, k in u.anfragen),
                 [k for _, _, k in u.anfragen])
        t.bild("neu-update-bereit")

        # NACH DEM PRUEFEN GETAUSCHT, vor dem Tipp.
        (lager / name).write_bytes(bytes(kaputt))
        P.pruefe("getauscht nach dem Pruefen: „Neu starten“ laesst sich druecken", neu_starten())
        a = t.warte(60, update="verworfen")
        P.pruefe("getauscht nach dem Pruefen: verworfen, nichts eingerichtet", a["traf"], a.get("update"))
        bleibt_beim_alten("getauscht nach dem Pruefen")

        # EIN PAKET, DAS NICHT STARTET.
        if WIN:
            schlecht = (Path(os.environ["SystemRoot"]) / "System32" / "whoami.exe").read_bytes()
        else:
            ohne = Path(tempfile.mkdtemp()) / "b"
            shutil.copytree(soll, ohne, symlinks=True)
            (ohne / "lib" / "libsqlite3.so").write_bytes(b"keine Bibliothek")
            schlecht = packe(ohne)
        u.gib_heraus(s, neu, system, name, schlecht)
        frisch("neue Fassung startet hier nicht")
        t.warte(90, update="bereit")
        neu_starten()
        a = t.warte(60, update="misslungen")
        P.pruefe("neue Fassung startet hier nicht: BitDM sagt es", a["traf"], a.get("update"))
        bleibt_beim_alten("neue Fassung startet hier nicht")
        t.bild("neu-update-misslungen")
        pruefe_dateien(programm, bauten / "neu" if not WIN else bauten / f"{NAME}-{alt}",
                       "danach", "alten")

        u.gib_heraus(s, neu, system, name, paket)
        if WIN:
            pruefe_abgeschossenes_setup(t, u, programm, soll, neu, vorher, frisch, neu_starten)
            # Zurueck auf Anfang fuer den guten Fall.
            beende_alle(programm)
            richte_ein(hier)
        frisch("der gute Fall")
        a = t.warte(90, update="bereit")
        P.pruefe("der gute Fall: bereit", a["traf"], a.get("update"))
        P.pruefe("„Neu starten“ gedrueckt", neu_starten())
        try:
            t.p.wait(90)
            P.pruefe("das alte BitDM ist zu", True)
        except subprocess.TimeoutExpired:
            P.pruefe("das alte BitDM ist zu", False)
        t.p = None  # Ab hier antwortet ein anderer Prozess, gestartet von der neuen Fassung.
        pruefe_danach(t, programm, soll, neu, vorher)
        ende = time.monotonic() + 30
        while liegt() and time.monotonic() < ende:
            time.sleep(0.5)
        P.pruefe("das Paket ist weggeraeumt", not liegt(), liegt())
        u.anfragen.clear()
        beende_alle(programm)
        t.start().warte(60, bereit=True, identitaet=True)
        time.sleep(8)
        P.pruefe("noch einmal gestartet: nichts mehr zu holen, keine Anfrage",
                 t.tu("stand").get("update") == "nichts" and not u.anfragen, u.anfragen)
    finally:
        u.halt()
        t.ende()
        beende_alle(programm)


def packe(ordner: Path) -> bytes:
    """Wie .github/workflows/linux.yml."""
    ziel = Path(tempfile.mkdtemp()) / "p.tar.gz"
    subprocess.run(["tar", "-C", str(ordner), "--transform", r"s,^\.,bitdm,S", "-czf", str(ziel), "."], check=True)
    return ziel.read_bytes()


def pruefe_danach(t: Bitdm, programm: Path, soll: Path, neu: str, vorher: dict) -> None:
    a = t.warte(120, bereit=True, identitaet=True, fassung=neu)
    P.pruefe(f"BitDM ist von selbst wieder da, jetzt {neu}", a["traf"], (a.get("fassung"), lage(a)))
    P.pruefe("dieselbe Identitaet, dieselbe Wallet, derselbe Verlauf",
             all(a.get(k) == vorher[k] for k in ("id", "wallet")) and verlauf(a) == verlauf(vorher), lage(a))
    P.pruefe("der angefangene Text ist noch da", a.get("entwuerfe") == vorher["entwuerfe"], a.get("entwuerfe"))
    P.pruefe("genau ein BitDM laeuft", len(laeuft_noch(programm)) == 1, laeuft_noch(programm))
    t.bild("neu-update-fertig")
    pruefe_dateien(programm, soll, "danach")
    daneben = [f.name for f in programm.parent.parent.iterdir()
               if f != programm.parent and (f.name.startswith(".bitdm-tausch-") or f.name.endswith(".alt"))]
    P.pruefe("von der alten Fassung liegt nichts mehr herum", not daneben, daneben)
    if WIN:
        P.pruefe("kein Eintrag fuer das naechste Anmelden blieb zurueck", not einmal_eintraege(), einmal_eintraege())


def pruefe_abgeschossenes_setup(t, u, programm, soll, neu, vorher, frisch, neu_starten) -> None:
    """Strom weg, waehrend das Setup schreibt. Beim naechsten Anmelden macht es weiter."""
    was = "Setup mittendrin beendet"
    frisch(was)
    t.warte(90, update="bereit")
    neu_starten()
    try:
        t.p.wait(90)
    except subprocess.TimeoutExpired:
        P.pruefe(f"{was}: das alte BitDM ist zu", False)
        return
    t.p = None
    beiseite = programm.parent.with_name(programm.parent.name + ".alt")
    ende = time.monotonic() + 60
    while not beiseite.is_dir() and time.monotonic() < ende:
        time.sleep(0.02)
    time.sleep(0.3)
    subprocess.run(["powershell", "-NoProfile", "-Command",
                    "Get-Process | Where-Object { $_.Name -like 'bitdm-windows-setup*' } | Stop-Process -Force"],
                   capture_output=True, timeout=60)
    time.sleep(1)
    eintrag = einmal_eintraege()
    P.pruefe(f"{was}: die alte Fassung liegt daneben, und Windows weiss, wie es weitergeht",
             beiseite.is_dir() and len(eintrag) == 1 and len(eintrag[0][1]) <= 260, eintrag)
    if not eintrag:
        return
    # Wie Windows beim Anmelden: ausfuehren, und danach den Eintrag loeschen (das "!" davor).
    # Mit der Fernbedienung: das Setup startet BitDM danach selbst, und das erbt die Umgebung.
    subprocess.run(eintrag[0][1], timeout=300, check=False, env={**os.environ, "BITDM_PROBE": str(t.probe)})
    import winreg  # noqa: PLC0415

    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, EINMAL, 0, winreg.KEY_SET_VALUE) as k:
        winreg.DeleteValue(k, eintrag[0][0])
    pruefe_danach(t, programm, soll, neu, vorher)


@contextmanager
def server(neueste: str = ""):
    """Relay 8080 und Zwischenlager 8099, wie sie der Testbau eingebaut hat."""
    with (P.ordner / "server.log").open("ab") as log:
        p = subprocess.Popen([sys.executable, str(SERVER / "tools" / "testaufbau.py")], stdout=log, stderr=log,
                             env={**os.environ, "PYTHONUTF8": "1", "BITDM_NEUESTE_FASSUNG": neueste})
        try:
            for _ in range(60):
                if p.poll() is not None:
                    raise SystemExit("Der Test-Relay startet nicht, siehe server.log.")
                try:
                    urllib.request.urlopen("http://127.0.0.1:8080/", timeout=2).close()
                    break
                except urllib.error.HTTPError:
                    break  # Er antwortet, das genuegt.
                except OSError:
                    time.sleep(1)
            yield
        finally:
            if WIN:  # Sonst ueberleben die beiden Dienste darin.
                subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True)
            p.terminate()


def main() -> int:
    global P
    argumente = [a for a in sys.argv[1:] if a != "--nur-update"]
    bauten = Path(argumente[0]).resolve()
    P = Protokoll(Path(argumente[1]).resolve())
    P.schreib(f"# Prüflauf {'Windows' if WIN else '(Generalprobe unter Linux)'}, "
              f"{time.strftime('%d.%m.%Y, %H:%M')} Uhr")
    if WIN:
        P.schreib(f"\nWindows {'.'.join(map(str, sys.getwindowsversion()[:3]))}")
    try:
        if len(argumente) == len(sys.argv) - 1:
            with server():
                ablauf(bauten)
        # Mit einem eigenen Relay: der hier nennt eine neuere Fassung, und dann laedt BitDM.
        with server(neueste=fassung_von(next(d for d in (bauten / "neuer").glob(f"{NAME}-*") if d.is_dir())
                                        if WIN else bauten / "neuer")):
            ablauf_update(bauten)
    except BaseException as e:
        P.pruefe("der Prüflauf kam bis zum Ende", False, f"{type(e).__name__}: {e}")
        raise
    finally:
        P.schreib(f"\n**{P.gut} ok, {P.schlecht} Fehler**")
    return 1 if P.schlecht else 0


if __name__ == "__main__":
    raise SystemExit(main())
