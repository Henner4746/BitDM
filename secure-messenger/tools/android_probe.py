#!/usr/bin/env python3
"""android_probe.py — die nativen Android-Wege der App einmal wirklich gehen.

WOFUER
Einladungslinks (bitdm://add/<ID> und https://bitdm.net/add#<ID>) und das
Teilen aus anderen Apps laufen durch Kotlin (Manifest, Umweg-Activities,
MethodChannel). Die Dart-Tests sehen davon nichts. Dieser Lauf installiert die
fertige Release-APK in einem Emulator und schickt ihr die echten Intents.

GEPRUEFT WIRD
  1. Link VOR dem Einrichten: der Startbildschirm sagt, dass er wartet.
  2. Einrichten bis zur eigenen ID; danach oeffnet sich "Add contact" von
     selbst mit der ID aus dem Link, und NICHTS wird von allein gesendet.
  3. https-Link in die laufende App: dieselbe Activity, derselbe Prozess.
  4. Geteilter Text; ein Bild ohne Leseerlaubnis; ein Bildschirmfoto ueber
     den Teilen-Knopf von Android: die Auswahl bzw. ein Hinweis kommt.
  5. Kein Absturz im Protokoll.

WELCHER SERVER: nur ein Relay auf diesem Rechner (server/tools/testaufbau.py),
fest im Bau: --dart-define=BITDM_RELAY=http://10.0.2.2:8611. Nie der echte.

Aufruf:  python3 android_probe.py <apk> <ausgabe-ordner>
"""

from __future__ import annotations

import html
import re
import subprocess
import sys
import time
from pathlib import Path

PAKET = "com.bitdm.bitdm"
# Eine gueltige ID mit richtiger Pruefsumme (steht so auch in den Tests).
GAST = "muwlhp6gz5ctvhas35udstzqe3ilaay5gdceqgamn4whunuo55ji2cnf"
GAST_LANG = "-".join(GAST[i:i + 4] for i in range(0, 56, 4)).upper()

aus = Path(sys.argv[2] if len(sys.argv) > 2 else "probe")
aus.mkdir(parents=True, exist_ok=True)
nr = 0
fehler: list[str] = []


def adb(*a: str, still: bool = False, timeout: int = 60) -> str:
    r = subprocess.run(["adb", *a], capture_output=True, text=True,
                       encoding="utf-8", errors="replace", timeout=timeout)
    if r.returncode and not still:
        raise RuntimeError(f"adb {' '.join(a)}: {r.stdout}{r.stderr}")
    return r.stdout


def bild(name: str) -> None:
    global nr
    nr += 1
    r = subprocess.run(["adb", "exec-out", "screencap", "-p"],
                       capture_output=True, timeout=60)
    (aus / f"{nr:02d}-{name}.png").write_bytes(r.stdout)


def knoten() -> list[dict]:
    # Der erste Abzug ist bei Flutter leer: uiautomator meldet sich als
    # Barrierefreiheits-Client an, erst danach entsteht der Semantikbaum.
    xml = ""
    for _ in range(8):
        adb("shell", "uiautomator", "dump", "/sdcard/ui.xml", still=True)
        xml = adb("shell", "cat", "/sdcard/ui.xml", still=True)
        if "permissioncontroller" in xml:
            dialog_weg(xml)
            continue
        # "Pixel Launcher isn't responding": auf einem langsamen Runner haengt
        # der Startbildschirm, und seine Meldung liegt ueber BitDM (Lauf vom
        # 23.12.2026). Meldet sich BitDM selbst so, bleibt sie stehen und die
        # Probe rot.
        if fremde_meldung(xml):
            dialog_weg(xml)
            continue
        if len(re.findall(r"<node", xml)) >= 4:
            break
        time.sleep(0.8)
    liste = []
    for m in re.finditer(r"<node[^>]*/?>", xml):
        k = m.group(0)
        d = re.search(r'content-desc="([^"]*)"', k)
        t = re.search(r'\stext="([^"]*)"', k)
        b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', k)
        if not b:
            continue
        x0, y0, x1, y1 = map(int, b.groups())
        text = html.unescape((d.group(1) if d else "") or (t.group(1) if t else ""))
        liste.append({"text": text, "klick": 'clickable="true"' in k,
                      "x": (x0 + x1) // 2, "y": (y0 + y1) // 2})
    return liste


def fremde_meldung(xml: str) -> bool:
    t = html.unescape(xml)
    return re.search(r'text="[^"]*isn.t responding"', t) is not None and \
        re.search(r'text="BitDM[^"]*isn.t responding"', t) is None


def dialog_weg(xml: str) -> None:
    for m in re.finditer(r"<node[^>]*/?>", xml):
        k = m.group(0)
        t = re.search(r'\stext="([^"]*)"', k)
        if t and re.match(r"^(Allow|OK|While using the app|Don.t allow|Close app)$", t.group(1)):
            b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', k)
            x0, y0, x1, y1 = map(int, b.groups())
            adb("shell", "input", "tap", str((x0 + x1) // 2), str((y0 + y1) // 2))
            time.sleep(1)
            return


def finde(muster: str, k: list[dict] | None = None) -> dict | None:
    k = knoten() if k is None else k
    r = re.compile(muster, re.I | re.S)
    treffer = [n for n in k if r.search(n["text"])]
    return next((n for n in treffer if n["klick"]), treffer[0] if treffer else None)


def tippe(n: dict) -> None:
    adb("shell", "input", "tap", str(n["x"]), str(n["y"]))
    time.sleep(1.2)


def warte(muster: str, sekunden: int = 40) -> dict | None:
    ende = time.time() + sekunden
    while time.time() < ende:
        n = finde(muster)
        if n:
            return n
        time.sleep(1)
    return None


def texte() -> str:
    return " | ".join(n["text"] for n in knoten() if n["text"])


def pruefe(name: str, ok: bool, was: str = "") -> None:
    print(("OK      " if ok else "FEHLER  ") + name + (f"  ({was[:300]})" if was and not ok else ""),
          flush=True)
    if not ok:
        fehler.append(name)


def intent(*a: str) -> None:
    adb("shell", "am", "start", "-W", *a, still=True, timeout=90)
    time.sleep(5)


def prozess() -> str:
    return adb("shell", "pidof", PAKET, still=True).strip()


def activities() -> int:
    d = adb("shell", "dumpsys", "activity", "activities", still=True)
    return len(set(re.findall(r"ActivityRecord\{([0-9a-f]+)[^}]*" + re.escape(PAKET) + r"/\.MainActivity", d)))


def einrichten() -> None:
    n = warte(r"^create identity$", 60)
    if not n:
        raise RuntimeError("CREATE IDENTITY kam nicht: " + texte())
    tippe(n)
    n = warte(r"^i wrote them down$", 60)
    if not n:
        raise RuntimeError("die 12 Woerter kamen nicht: " + texte())
    tippe(n)
    # Kontrolle der Woerter, Faktoren, Rueckfrage: der kuerzeste ehrliche Weg.
    for _ in range(12):
        k = knoten()
        if finde(r"^my id$", k) or finde(r"invite link|send request", k):
            return
        for m in (r"^later$", r"^skip for now$", r"^continue without$",
                  r"^(ok|got it|not now)$", r"^continue$"):
            n = finde(m, k)
            if n and n["klick"]:
                tippe(n)
                break
        else:
            time.sleep(1.5)
    raise RuntimeError("das Einrichten blieb stehen: " + texte())


def main() -> int:
    apk = sys.argv[1]
    adb("uninstall", PAKET, still=True)
    out = adb("install", "-r", apk, timeout=300)
    if "Success" not in out:
        raise RuntimeError("Installation: " + out)
    adb("shell", "pm", "grant", PAKET, "android.permission.POST_NOTIFICATIONS", still=True)
    adb("logcat", "-c", still=True)

    # 1. Link vor dem Einrichten.
    intent("-a", "android.intent.action.VIEW", "-d", f"bitdm://add/{GAST_LANG}", "-p", PAKET)
    n = warte(r"your invitation is here", 60)
    bild("link-vor-dem-einrichten")
    pruefe("bitdm://-Link vor dem Einrichten wird angekuendigt", n is not None, texte())

    # 2. Einrichten, danach die Seite mit der ID.
    einrichten()
    n = warte(r"comes from an invite link", 30)
    bild("add-contact-aus-link")
    t = texte()
    pruefe("nach dem Einrichten steht Add contact mit der ID aus dem Link", n is not None, t)
    pruefe("die ID steht vollstaendig im Feld",
           GAST_LANG in t.upper() or GAST in t.lower().replace("-", ""), t)
    pruefe("nichts ging von selbst hinaus", not re.search(r"pending|waiting for (confirmation|accept)", t, re.I), t)

    # 3. https-Link in die laufende App.
    p0 = prozess()
    adb("shell", "input", "keyevent", "3")
    time.sleep(2)
    intent("-a", "android.intent.action.VIEW", "-d", f"https://bitdm.net/add#{GAST_LANG}", "-p", PAKET)
    n = warte(r"comes from an invite link", 30)
    bild("https-link")
    pruefe("https-Link oeffnet Add contact", n is not None, texte())
    pruefe("derselbe Prozess", prozess() == p0 and p0 != "", f"{p0} -> {prozess()}")
    pruefe("nur eine MainActivity", activities() == 1, str(activities()))

    # 4. Text teilen.
    intent("-a", "android.intent.action.SEND", "-t", "text/plain",
           "--es", "android.intent.extra.TEXT", "Probetext", "-p", PAKET)
    n = warte(r"share with|you have no chat yet", 30)
    bild("text-geteilt")
    pruefe("geteilter Text: Auswahl oder ehrlicher Hinweis", n is not None, texte())
    pruefe("nach dem Teilen nur eine MainActivity", activities() == 1, str(activities()))

    # 5. Bild ohne Leseerlaubnis: BitDM muss etwas sagen statt zu schweigen.
    # (`am start` gibt fuer EXTRA_STREAM keine Erlaubnis mit, echte Apps schon.)
    png = aus / "probe.png"
    png.write_bytes(bytes.fromhex(
        "89504e470d0a1a0a0000000d4948445200000001000000010802000000907753de"
        "0000000c49444154789c63f8cfc0000003010100c9fe92ef0000000049454e44ae426082"))
    adb("push", str(png), "/sdcard/Pictures/bitdm-probe.png")
    adb("shell", "content", "call", "--uri", "content://media", "--method", "scan_volume",
        "--arg", "external_primary", still=True)
    time.sleep(4)
    zeilen = adb("shell", "content", "query", "--uri", "content://media/external/images/media",
                 "--projection", "_id:_display_name", still=True)
    m = re.search(r"_id=(\d+), _display_name=bitdm-probe\.png", zeilen)
    pruefe("das Probebild ist im Medienspeicher", m is not None, zeilen)
    if m:
        adb("shell", "input", "keyevent", "3")
        time.sleep(1)
        intent("-a", "android.intent.action.SEND", "-t", "image/png",
               "--eu", "android.intent.extra.STREAM",
               f"content://media/external/images/media/{m.group(1)}", "-p", PAKET)
        n = warte(r"nothing arrived|could not be taken over|1 picture", 30)
        bild("bild-ohne-erlaubnis")
        pruefe("Bild ohne Leseerlaubnis: die App sagt es", n is not None, texte())

    # 6. Der echte Weg: Bildschirmfoto -> "Teilen" von Android -> BitDM.
    adb("shell", "input", "keyevent", "3")
    time.sleep(2)
    adb("shell", "input", "keyevent", "120")
    n = warte(r"^share( screenshot)?$", 15)
    bild("bildschirmfoto")
    if n:
        tippe(n)
        time.sleep(3)
        ziel = warte(r"^bitdm", 15)
        if not ziel:
            # Die Auswahl zeigt oben nur einige Apps: nach oben schieben.
            adb("shell", "input", "swipe", "540", "1900", "540", "700", "400")
            time.sleep(2)
            ziel = warte(r"^bitdm", 15)
        bild("auswahl-android")
        if ziel:
            tippe(ziel)
            n = warte(r"share with|you have no chat yet|1 picture", 30)
            bild("bild-geteilt")
            pruefe("Bildschirmfoto ueber Android geteilt kommt an",
                   n is not None and not finde(r"nothing arrived"), texte())
        else:
            pruefe("BitDM steht in der Teilen-Auswahl von Android", False, texte())
    else:
        pruefe("Android bot beim Bildschirmfoto kein Teilen an", False, texte())

    # 7. Abstuerze.
    log = adb("logcat", "-d", still=True, timeout=120)
    (aus / "logcat.txt").write_text(log, encoding="utf-8")
    abst = [z for z in log.splitlines()
            if "FATAL EXCEPTION" in z or ("flutter" in z.lower() and "unhandled" in z.lower())]
    pruefe("kein Absturz im Protokoll", not abst, "; ".join(abst[:5]))
    pruefe("die App laeuft noch", prozess() != "")
    return 1 if fehler else 0


if __name__ == "__main__":
    try:
        code = main()
    except Exception as e:  # noqa: BLE001 — der Bericht soll auch dann stehen
        print("ABBRUCH  " + str(e)[:1500], flush=True)
        try:
            bild("abbruch")
            (aus / "logcat.txt").write_text(adb("logcat", "-d", still=True), encoding="utf-8")
        except Exception:  # noqa: BLE001
            pass
        code = 2
    print("ERGEBNIS: " + ("alles gut" if code == 0 else f"{len(fehler)} Fehler, Code {code}"))
    sys.exit(code)
