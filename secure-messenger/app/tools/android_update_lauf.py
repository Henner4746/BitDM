#!/usr/bin/env python3
"""android_update_lauf.py — das Update aus der App unter Android, bedient wie von einem Menschen:
ueber adb und das, was eine Vorlesehilfe sieht (uiautomator).

    python3 tools/android_update_lauf.py <ordner> <geraet> [hand] [fremd] [fdroid]

Im Ordner liegen
    bitdm-3.0.0-probe.apk   diese Fassung, als Testbau (--dart-define wie tools/windows_testbau.py)
    bitdm-3.0.1-probe.apk   dieselbe, eins hochgezaehlt, mit demselben Wegwerf-Schluessel
    bitdm-3.0.1-fremd.apk   dieselbe mit einem anderen
    schluessel.json         tools/update_probe.py schluessel
    F-Droid.apk             fuer den letzten Teil: einen Installierer, den es nicht gibt, traegt
                            Android nicht ein
Relay und Zwischenlager laufen daneben (server/tools/testaufbau.py) mit
BITDM_NEUESTE_FASSUNG=3.0.1; das Geraet erreicht sie ueber `adb reverse`. NUR MIT EINEM EMULATOR: es
deinstalliert BitDM. Das Geraet spricht Englisch.

Zuletzt gruen am 26.12.2026, Android 15 (API 35), x86_64: 18 Pruefungen.
"""
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

from update_probe import Schluessel, UpdateServer

if len(sys.argv) < 3 or not sys.argv[2].startswith("emulator-"):
    raise SystemExit(__doc__)
H, G = Path(sys.argv[1]), sys.argv[2]
PAKET = "com.bitdm.bitdm"
gut = schlecht = 0


def adb(*a, frist=120):
    return subprocess.run(["adb", "-s", G, *a], capture_output=True, text=True, errors="replace", timeout=frist).stdout


def pruefe(was, ja, dazu=""):
    global gut, schlecht
    gut += bool(ja); schlecht += not ja
    print(f"- {'ok' if ja else '**FEHLER**'}: {was}{'' if ja else f' ({dazu})'}", flush=True)
    return ja


def sicht():
    for _ in range(4):
        adb("shell", "uiautomator dump /sdcard/s.xml >/dev/null 2>&1")
        x = adb("exec-out", "cat /sdcard/s.xml")
        try:
            aus = []
            for n in ET.fromstring(x[x.index("<?xml"):] if "<?xml" in x else x).iter("node"):
                t = n.get("text") or n.get("content-desc") or ""
                b = [int(v) for v in re.findall(r"\d+", n.get("bounds", ""))]
                if t and len(b) == 4:
                    aus.append((t, b, n))
            return aus
        except (ET.ParseError, ValueError):
            time.sleep(1)
    return []


def finde(muster, frist=30):
    ende = time.time() + frist
    while True:
        for t, b, n in sicht():
            if re.search(muster, t, re.I | re.S):
                return t, b, n
        if time.time() > ende:
            return None
        time.sleep(0.7)


def tippe(muster, frist=30):
    f = finde(muster, frist)
    if not f:
        print("   nicht gefunden:", muster, "| da steht:", [t[:40] for t, _, _ in sicht() if len(t) > 9][:20], flush=True)
        return False
    b = f[1]
    adb("shell", f"input tap {(b[0]+b[2])//2} {(b[1]+b[3])//2}")
    time.sleep(1)
    return True


def bild(name):
    (H / "bilder").mkdir(exist_ok=True)
    with (H / "bilder" / f"{name}.png").open("wb") as f:
        subprocess.run(["adb", "-s", G, "exec-out", "screencap", "-p"], stdout=f, timeout=60)


def fassung():
    m = re.search(r"versionName=(\S+)", adb("shell", f"dumpsys package {PAKET}"))
    return m and m[1]


def starte():
    adb("shell", f"am start -W -n {PAKET}/.MainActivity")


def installiere(apk, *mehr):
    r = subprocess.run(["adb", "-s", G, "install", "-g", *mehr, str(H / apk)], capture_output=True, text=True, timeout=300)
    return "Success" in r.stdout, r.stdout + r.stderr


def frisch(*mehr):
    adb("uninstall", PAKET)
    ok, aus = installiere("bitdm-3.0.0-probe.apk", *mehr)
    pruefe("3.0.0 installiert", ok, aus)
    adb("shell", f"appops set {PAKET} REQUEST_INSTALL_PACKAGES default")
    for p in (8080, 8099, 8098):
        adb("reverse", f"tcp:{p}", f"tcp:{p}")
    starte()
    if not tippe("CREATE IDENTITY|IDENTITÄT ERSTELLEN", 60):
        return False
    finde("Your 12 words", 40)
    # Neu gestartet geht es gleich zur Chatliste, dort erinnert BitDM einmal an die Woerter.
    adb("shell", f"am force-stop {PAKET}"); time.sleep(1); starte()
    tippe("^NOT NOW$", 40)
    return True


def main():
    nur = set(sys.argv[3:])
    s = Schluessel.lies(H / "schluessel.json")
    neu = (H / "bitdm-3.0.1-probe.apk").read_bytes()
    u = UpdateServer()
    name = "bitdm-3.0.1.apk"

    if not nur or "hand" in nur:
        von_hand(s, u, name, neu)
    if not nur or "fremd" in nur:
        fremd(s, u, name)
    if not nur or "fdroid" in nur:
        fdroid(s, u, name, neu)


def von_hand(s, u, name, neu):
    print("\n## Von Hand installiert\n")
    u.gib_heraus(s, "3.0.1", "android", name, neu)
    if not frisch():
        bild("start"); return
    if not pruefe("Karte mit dem Angebot", finde("3\\.0\\.1 is available", 40), [t for t, _, _ in sicht()]):
        bild("ohne-karte"); return
    pruefe("bis dahin keine Anfrage", not u.anfragen, u.anfragen)
    bild("angebot")
    tippe("^DOWNLOAD")
    f = finde("straight from our server", 20)
    pruefe("Rueckfrage mit Groesse und Herkunft", f and "MB" in f[0] and "F-Droid" in f[0], f and f[0])
    bild("frage")
    tippe("^Cancel")
    pruefe("Nein: das Paket wurde nicht geholt", not u.pakete(), u.pakete())
    tippe("^DOWNLOAD"); finde("straight from our server", 20)
    # Der Knopf im Fenster, nicht der auf der Karte dahinter.
    knoepfe = [b for t, b, _ in sicht() if re.fullmatch("download", t, re.I)]
    b = max(knoepfe, key=lambda b: b[1])
    adb("shell", f"input tap {(b[0]+b[2])//2} {(b[1]+b[3])//2}")
    pruefe("geladen und geprueft", finde("downloaded and verified", 90), [t for t, _, _ in sicht()])
    bild("bereit")

    tippe("^INSTALL$")
    f = finde("Allow from this source|unknown apps", 20)
    pruefe("ohne Erlaubnis: Android zeigt den Schalter dafuer", f, [t for t, _, _ in sicht()])
    bild("erlaubnis")
    adb("shell", "input keyevent BACK"); time.sleep(2)
    pruefe("nicht erteilt: die Karte steht noch da", finde("^INSTALL$", 20), [t for t, _, _ in sicht()])
    tippe("^INSTALL$"); tippe("Allow from this source", 20); time.sleep(1)
    adb("shell", "input keyevent BACK"); time.sleep(2)
    if not finde("^INSTALL$", 8):
        # Manche Android beenden die App mit dem Schalter. Dann noch einmal von vorn, das Paket liegt ja da.
        print("- (Android hat BitDM beim Erteilen beendet)")
        starte()
    tippe("^INSTALL$", 60)
    f = finde("update this app|Do you want to", 40)
    pruefe("Android fragt selbst", f, [t for t, _, _ in sicht()])
    bild("android-fragt")
    tippe("^Cancel")
    time.sleep(2)
    pruefe("dort abgelehnt: BitDM laeuft weiter, die Karte steht noch da",
           finde("^INSTALL$", 20) and fassung() == "3.0.0", (fassung(), [t for t, _, _ in sicht()]))
    tippe("^INSTALL$"); finde("Do you want to", 40); tippe("^Update$", 20)
    ende = time.time() + 90
    while fassung() != "3.0.1" and time.time() < ende:
        time.sleep(1)
    pruefe("Android hat 3.0.1 eingerichtet", fassung() == "3.0.1", fassung())
    time.sleep(2); starte()
    pruefe("die Identitaet ist noch da", finde("^CHATS", 60) and not finde("CREATE IDENTITY", 3), [t for t, _, _ in sicht()])
    bild("danach")
    u.anfragen.clear(); time.sleep(15)
    pruefe("nichts mehr zu holen", not u.anfragen and not finde("is available", 2), u.anfragen)
    rest = adb("shell", f"run-as {PAKET} ls cache/update 2>&1")
    print("- cache/update:", rest.strip()[:100])


def fremd(s, u, name):
    print("\n## Eine APK mit fremder Unterschrift (von uns gelistet)\n")
    u.gib_heraus(s, "3.0.1", "android", name, (H / "bitdm-3.0.1-fremd.apk").read_bytes())
    if frisch():
        adb("shell", f"appops set {PAKET} REQUEST_INSTALL_PACKAGES allow")
        finde("3\\.0\\.1 is available", 40); tippe("^DOWNLOAD"); finde("straight from our server", 20)
        b = max([b for t, b, _ in sicht() if re.fullmatch("download", t, re.I)], key=lambda b: b[1])
        adb("shell", f"input tap {(b[0]+b[2])//2} {(b[1]+b[3])//2}")
        finde("downloaded and verified", 90); tippe("^INSTALL$")
        if finde("Do you want to", 15):
            tippe("^Update$", 5)
        f = finde("didn.t work", 40)
        bild("fremd")
        pruefe("Android weist sie ab, BitDM sagt es und laeuft weiter", f and fassung() == "3.0.0", (fassung(), [t for t, _, _ in sicht()]))


def fdroid(s, u, name, neu):
    print("\n## Aus F-Droid installiert\n")
    u.gib_heraus(s, "3.0.1", "android", name, neu)
    u.anfragen.clear()
    # F-Droid muss es dafuer geben: einen Installierer, der fehlt, traegt Android nicht ein.
    subprocess.run(["adb", "-s", G, "install", "-g", str(H / "F-Droid.apk")], capture_output=True)
    if frisch("-i", "org.fdroid.fdroid"):
        pruefe("Android nennt F-Droid als Installierer", "org.fdroid.fdroid" in adb("shell", f"pm list packages -i {PAKET}"),
               adb("shell", f"pm list packages -i {PAKET}"))
        f = finde("3\\.0\\.1 is available", 40)
        da = [t for t, _, _ in sicht()]
        pruefe("nur der Hinweis, ohne Knopf zum Laden, keine Anfrage",
               f and "don't have to" in f[0] and not [t for t in da if re.fullmatch("download", t, re.I)] and not u.anfragen, (da, u.anfragen))
        bild("fdroid")


try:
    main()
finally:
    print(f"\n**{gut} ok, {schlecht} Fehler**", flush=True)
