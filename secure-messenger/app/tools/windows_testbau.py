#!/usr/bin/env python3
"""windows_testbau.py — macht aus einem AUSGECHECKTEN BitDM einen Testbau fuer Windows.

    python tools/windows_testbau.py <app-ordner> <name> [--bauen] [--relay URL] [--lager URL]
                                    [--push URL] [--installer <ziel-ordner>]

WOFUER: Testkonten duerfen den echten Server nie treffen, und ein Testbau darf einem richtigen
BitDM auf demselben Rechner nichts tun. Also bekommt er einen eigenen Namen, und mit dem Namen
einen eigenen Datenordner (%APPDATA%\\com.bitdm\\<name>), eigene Eintraege in der Registry, eine
eigene Kennung fuer den Einzelstart, fuer Mitteilungen und fuer den Installer. Titel, Datei und
Installer sagen "TEST".

ER AENDERT DIE QUELLEN IM GENANNTEN ORDNER, deshalb nie im eigenen Arbeitsstand aufrufen, sondern
in einem frischen Auszug (.github/workflows/windows-pruefung.yml). Auch mit v2.3.1.

Findet er eine Stelle nicht genau so oft wie erwartet, bricht er ab: ein halber Testbau legte
seine Daten sonst in den Ordner des richtigen BitDM.
"""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
import uuid
from pathlib import Path

HIER = Path(__file__).resolve().parent


def kennung(name: str, wofuer: str) -> str:
    return str(uuid.uuid5(uuid.NAMESPACE_URL, f"https://bitdm.net/testbau/{name}/{wofuer}"))


def stellen(name: str) -> list[tuple[str, str, str, int]]:
    """Datei, was dasteht, was dastehen soll, wie oft."""
    gross = name.upper().replace("-", "_")
    return [
        ("windows/runner/main.cpp", 'L"BitDM"', f'L"BitDM TEST {name}"', 1),
        ("windows/runner/Runner.rc", '"ProductName", "bitdm"', f'"ProductName", "{name}"', 1),
        ("windows/runner/Runner.rc", '"FileDescription", "BitDM"', f'"FileDescription", "BitDM TEST {name}"', 1),
        ("windows/runner/einzelstart.cpp", 'L"BitDM.Messenger.Instanz"', f'L"BitDM.{name}.Instanz"', 1),
        ("windows/runner/einzelstart.h", 'L"BITDM_HAUPTFENSTER"', f'L"BITDM_HAUPTFENSTER_{gross}"', 1),
        ("windows/runner/fenster_platz.cpp", 'L"Software\\\\BitDM"', f'L"Software\\\\BitDM-{name}"', 1),
        ("lib/core/benachrichtigungen.dart", "windowsKennung = 'BitDM.Messenger'", f"windowsKennung = 'BitDM.{name}'", 1),
        ("lib/core/benachrichtigungen.dart", "a11736b7-de2b-4c8a-b870-2d9a054e0c80", kennung(name, "meldung"), 1),
        ("windows/bitdm.iss", '#define Name      "BitDM"', f'#define Name      "BitDM TEST {name}"', 1),
        ("windows/bitdm.iss", "7E2A9C41-5B3D-4F18-9A6C-BD1E0F3A8C52", kennung(name, "installer").upper(), 1),
        ("windows/bitdm.iss", "OutputBaseFilename=bitdm-windows-setup-", f"OutputBaseFilename=TEST-{name}-setup-", 1),
        ("windows/bitdm.iss", "Mutex = 'BitDM.Messenger.Instanz'", f"Mutex = 'BitDM.{name}.Instanz'", 1),
        ("windows/bitdm.iss", "ExpandConstant('{userappdata}\\com.bitdm')", f"ExpandConstant('{{userappdata}}\\com.bitdm\\{name}')", 1),
        ("windows/bitdm.iss", 'AppUserModelId\\BitDM.Messenger"', f'AppUserModelId\\BitDM.{name}"', 1),
        ("windows/bitdm.iss", 'Backup\\BitDM.Messenger"', f'Backup\\BitDM.{name}"', 1),
        ("windows/bitdm.iss", 'Subkey: "Software\\BitDM"', f'Subkey: "Software\\BitDM-{name}"', 1),
    ]


def stelle_um(app: Path, name: str) -> None:
    neu: dict[Path, str] = {}
    for datei, alt, ersatz, wie_oft in stellen(name):
        weg = app / datei
        # newline="" und utf-8 ohne -sig: Zeilenenden und die Kennung am Anfang bleiben, wie sie sind.
        text = neu.get(weg) or weg.open(encoding="utf-8", newline="").read()
        if (da := text.count(alt)) != wie_oft:
            raise SystemExit(f"{datei}: {alt!r} steht {da}-mal da, erwartet {wie_oft}.")
        neu[weg] = text.replace(alt, ersatz)
    for weg, text in neu.items():
        with weg.open("w", encoding="utf-8", newline="") as f:
            f.write(text)
    # 2.3.1 kennt die Fernbedienung noch nicht.
    ziel = app / "test_manuell" / "pruef_hand.dart"
    quelle = HIER.parent / "test_manuell" / "pruef_hand.dart"
    if quelle != ziel.resolve():
        ziel.parent.mkdir(exist_ok=True)
        shutil.copyfile(quelle, ziel)


def nenne_um(app: Path, alt: str, neu: str) -> None:
    """Aus dem Testbau [alt] den Testbau [neu], ohne den Ordner neu auszuchecken."""
    for (datei, _, war, wie_oft), (_, _, wird, _) in zip(stellen(alt), stellen(neu)):
        weg = app / datei
        text = weg.open(encoding="utf-8", newline="").read()
        if (da := text.count(war)) != wie_oft:
            raise SystemExit(f"{datei}: {war!r} steht {da}-mal da, erwartet {wie_oft}.")
        with weg.open("w", encoding="utf-8", newline="") as f:
            f.write(text.replace(war, wird))


def hebe_an(app: Path, als: str) -> None:
    """Vor dem Hochzaehlen heisst der Arbeitsstand noch wie die letzte Fassung. Dann trueg sein
    Installer denselben Namen wie der alte, und ein Update waere keines."""
    def zahlen(f: str) -> list[int]:
        return [int(x) for x in f.split(".")]

    bau = app / "pubspec.yaml"
    text = bau.open(encoding="utf-8", newline="").read()
    hier = re.search(r"^version:\s*([0-9.]+)", text, re.M)[1]
    als = als.removeprefix("v")
    if zahlen(hier) > zahlen(als):
        return
    a, b, c = zahlen(als)
    neu = f"{a}.{b}.{c + 1}"
    dart = app / "lib" / "fassung.dart"
    zeile = dart.open(encoding="utf-8", newline="").read()
    if zeile.count(f"appFassung = '{hier}'") != 1:
        raise SystemExit(f"lib/fassung.dart nennt nicht {hier}.")
    for weg, inhalt in ((bau, text.replace(f"version: {hier}", f"version: {neu}", 1)),
                        (dart, zeile.replace(f"appFassung = '{hier}'", f"appFassung = '{neu}'"))):
        with weg.open("w", encoding="utf-8", newline="") as f:
            f.write(inhalt)
    print(f"Fassung nur fuer den Testbau: {neu} statt {hier}")


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("app", type=Path)
    p.add_argument("name")
    p.add_argument("--vorher", help="so heisst der Testbau in diesem Ordner bis jetzt")
    p.add_argument("--neuer-als", help="heisst der Stand noch wie diese Fassung, zaehlt der Testbau eins hoch")
    p.add_argument("--bauen", action="store_true")
    p.add_argument("--relay", default="http://127.0.0.1:8080")
    p.add_argument("--lager", default="http://127.0.0.1:8099")
    p.add_argument("--push", default="https://push.test.invalid")
    p.add_argument("--installer", type=Path, help="Installer und ausgepackter Bau hierhin")
    a = p.parse_args()
    if not re.fullmatch(r"bitdm-test(-[a-z0-9]+)*", a.name):
        raise SystemExit("Ein Testbau heisst bitdm-test oder bitdm-test-<etwas>.")
    for adresse in (a.relay, a.lager, a.push):
        if "bitdm.net" in adresse.lower():
            raise SystemExit("Ein Testbau spricht nie mit bitdm.net.")
    app = a.app.resolve()
    nenne_um(app, a.vorher, a.name) if a.vorher else stelle_um(app, a.name)
    if a.neuer_als:
        hebe_an(app, a.neuer_als)
    if not a.bauen:
        return 0

    def lauf(*befehl: str) -> None:
        print("+", *befehl, flush=True)
        subprocess.run(befehl, cwd=app, check=True, shell=sys.platform == "win32")

    lauf("flutter", "build", "windows", "--release", "-t", "test_manuell/pruef_hand.dart",
         f"--dart-define=BITDM_RELAY={a.relay}", f"--dart-define=BITDM_LAGER={a.lager}",
         f"--dart-define=BITDM_PUSH={a.push}")
    if a.installer:
        ziel = a.installer.resolve()
        ziel.mkdir(parents=True, exist_ok=True)
        fassung = re.search(r"^version:\s*([0-9.]+)", (app / "pubspec.yaml").read_text("utf-8"), re.M)[1]
        subprocess.run([r"C:\Program Files (x86)\Inno Setup 6\ISCC.exe", "/Qp", f"/DVersion={fassung}",
                        f"/O{ziel}", str(app / "windows" / "bitdm.iss")], check=True)
        shutil.copytree(app / "build/windows/x64/runner/Release", ziel / f"{a.name}-{fassung}", dirs_exist_ok=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
