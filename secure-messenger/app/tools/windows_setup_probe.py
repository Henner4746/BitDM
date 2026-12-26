#!/usr/bin/env python3
"""windows_setup_probe.py — windows/bitdm.iss und windows/runner/update_setup.cpp in echt, mit einem
erfundenen BitDM, das nur aufschreibt, wie es gestartet wurde. Laeuft unter Linux mit Wine.

    python3 tools/windows_setup_probe.py <arbeitsordner> [hand|app|falsch|eigenes|fest|voll|offen|strom|danach ...]

Braucht x86_64-w64-mingw32-g++, wine und darin Inno Setup 6 (Umgebung ISCC, sonst C:\\inno\\ISCC.exe).

WOFUER, wo es doch tools/windows_pruefung.py gibt: die braucht ein echtes Windows, zwei Bauten und
eine Stunde. Hier dauert ein Lauf ein paar Minuten, und jeder Abbruch laesst sich nachstellen: das
Setup abgeschossen, die neue Fassung kaputt, die Platte voll, eine Datei festgehalten. ERSETZEN
KANN ES DEN LAUF DORT NICHT. Wine ist nicht Windows: Virenscanner, SmartScreen und das Anmelden
fehlen.
"""

from __future__ import annotations

import hashlib
import os
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path

APP = Path(__file__).resolve().parents[1]
AUFSCHRIFT = "Software\\Microsoft\\Windows\\CurrentVersion"
EINTRAG = f"HKCU\\{AUFSCHRIFT}\\Uninstall\\{{7E2A9C41-5B3D-4F18-9A6C-BD1E0F3A8C52}}_is1"
EINMAL = f"HKCU\\{AUFSCHRIFT}\\RunOnce"

HAUPT = r"""
#include <windows.h>
#include <cstdio>
#include <string>
#include "update_setup.h"
static std::string Schmal(const wchar_t* w) {
  char b[4000]; WideCharToMultiByte(CP_UTF8, 0, w, -1, b, sizeof b, nullptr, nullptr); return b;
}
int wmain(int argc, wchar_t** argv) {
  const std::wstring was = argc > 1 ? argv[1] : L"-";
  if (was == L"--startprobe") { HALTEN return Startprobe(); }
  if (was == L"--mit-setup") { printf("%d\n", MitSetupInstalliert() ? 1 : 0); return 0; }
  HANDLE m = CreateMutexW(nullptr, FALSE, L"BitDM.Messenger.Instanz");
  if (was == L"--starte") {
    // Das alte BitDM: pruefen, starten, und wenn es laeuft, gehen.
    const std::string a = StarteSetup(argv[2], _wtoi64(argv[3]), Schmal(argv[4]));
    printf("%s\n", a.c_str()); fflush(stdout);
    if (a == "laeuft") {
      // Festgehalten, solange beide leben.
      HANDLE h = CreateFileW(argv[2], GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                             nullptr, OPEN_EXISTING, 0, nullptr);
      printf("%s\n", h == INVALID_HANDLE_VALUE ? "gesperrt" : "OFFEN");
      Sleep(argc > 5 ? _wtoi(argv[5]) : 700);
    }
    return 0;
  }
  if (FILE* f = _wfopen(L"C:\\protokoll.txt", L"a")) {
    wchar_t hier[1000]; GetCurrentDirectoryW(1000, hier);
    fprintf(f, "%s %s [%s]\n", FASSUNG, Schmal(was.c_str()).c_str(), Schmal(hier).c_str());
    fclose(f);
  }
  Sleep(400);
  CloseHandle(m);
  return 0;
}
"""

# Eine neue Fassung, die hier nicht startet, und ein "Virenscanner", der sich dabei eine ihrer
# Dateien ansieht und sie nicht hergibt. Wie lange, steht in C:\\halten.txt; ohne die Datei gar nicht.
HALTEN = r"""
  if (FILE* f = _wfopen(L"C:\\halten.txt", L"r")) {
    int ms = 0;
    const bool da = fscanf(f, "%d", &ms) == 1;
    fclose(f);
    wchar_t e[1000]; GetModuleFileNameW(nullptr, e, 1000);
    std::wstring o(e); o = o.substr(0, o.find_last_of(L"\\/"));
    std::wstring b = L"C:\\halter.exe \"" + o + L"\\data\\app.so\" " + std::to_wstring(ms);
    STARTUPINFOW s = {sizeof s}; PROCESS_INFORMATION p;
    if (da && CreateProcessW(nullptr, b.data(), nullptr, nullptr, FALSE, 0, nullptr, L"C:\\", &s, &p)) Sleep(300);
  }
  return 4;
"""
HALTER = r"""
#include <windows.h>
int wmain(int, wchar_t** a) {
  // Ohne FILE_SHARE_DELETE: solange laesst sich die Datei nicht loeschen.
  HANDLE h = CreateFileW(a[1], GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr);
  Sleep(_wtoi(a[2]));
  CloseHandle(h);
  return 0;
}
"""


class Lauf:
    def __init__(self, arbeit: Path):
        self.arbeit = arbeit
        self.wurzel = Path(os.environ.get("WINEPREFIX", Path.home() / ".wine")) / "drive_c"
        self.iscc = os.environ.get("ISCC", "C:\\inno\\ISCC.exe")
        self.gut = self.schlecht = 0
        konto = os.environ.get("USER") or subprocess.run(["id", "-un"], capture_output=True, text=True).stdout.strip()
        self.lokal = self.wurzel / "users" / konto / "AppData" / "Local"
        self.programm = self.lokal / "Programs" / "BitDM"
        self.beiseite = self.programm.with_name("BitDM.alt")
        self.paketordner = self.lokal / "com.bitdm" / "bitdm" / "update"
        self.protokoll = self.wurzel / "protokoll.txt"

    # ── Werkzeug

    def pruefe(self, was: str, ja: bool, dazu: object = "") -> None:
        self.gut += bool(ja)
        self.schlecht += not ja
        print(f"- {'ok' if ja else '**FEHLER**'}: {was}{'' if ja or dazu == '' else f' ({dazu})'}", flush=True)

    def win(self, pfad: Path) -> str:
        return "C:\\" + str(pfad.relative_to(self.wurzel)).replace("/", "\\")

    def wine(self, *befehl: str, frist: float = 240) -> subprocess.CompletedProcess:
        return subprocess.run(["wine", *befehl], capture_output=True, text=True, errors="replace", timeout=frist)

    def warte(self, frist: float = 200) -> None:
        """Bis kein Programm mehr laeuft."""
        try:
            subprocess.run(["wineserver", "-w"], timeout=frist, check=False)
        except subprocess.TimeoutExpired:
            self.pruefe("alles kommt zum Ende", False, self.wine("tasklist").stdout)
            log = self.paketordner / "setup.log"
            print(log.read_text("utf-8", "replace")[-3000:] if log.is_file() else "ohne setup.log", flush=True)

    def eintrag(self, wert: str, wo: str = EINTRAG) -> str | None:
        r = self.wine("reg", "query", wo, "/v", wert)
        zeilen = [z for z in r.stdout.splitlines() if z.strip().startswith(wert)]
        return zeilen[0].split("REG_SZ")[-1].split("REG_DWORD")[-1].strip() if zeilen else None

    def gestartet(self) -> list[str]:
        return self.protokoll.read_text("utf-8").split("\n")[:-1] if self.protokoll.is_file() else []

    # ── Bauen

    def baue(self, fassung: str, kaputt: str = "", ballast: int = 0, halten: bool = False) -> Path:
        """Ein Setup der Fassung [fassung]. [kaputt]: eine Datei, die darin nichts taugt.
        [ballast]: so viele Bytes, die sich nicht packen lassen; dann dauert das Schreiben.
        [halten]: siehe HALTEN."""
        ziel = self.arbeit / (f"{fassung}{'-kaputt' if kaputt else ''}{'-gross' if ballast else ''}"
                              f"{'-halten' if halten else ''}")
        quelle = ziel / "app"
        shutil.rmtree(ziel, ignore_errors=True)
        bau = quelle / "build/windows/x64/runner/Release"
        (bau / "data/flutter_assets").mkdir(parents=True)
        shutil.copytree(APP / "windows", quelle / "windows", ignore=shutil.ignore_patterns("flutter"))
        (ziel / "haupt.cpp").write_text(HAUPT.replace("HALTEN ", HALTEN if halten else ""), "utf-8")
        subprocess.run(["x86_64-w64-mingw32-g++", "-std=c++17", "-O1", "-Wall", "-Werror", "-municode", "-static",
                        "-D_WIN32_WINNT=0x0A00", f'-DFASSUNG="{fassung}"', "-I", str(APP / "windows/runner"),
                        str(ziel / "haupt.cpp"), str(APP / "windows/runner/update_setup.cpp"), "-lbcrypt",
                        "-o", str(bau / "bitdm.exe")], check=True)
        (ziel / "leer.cpp").write_text('extern "C" __declspec(dllexport) int nichts() { return 0; }', "utf-8")
        subprocess.run(["x86_64-w64-mingw32-g++", "-shared", "-static", str(ziel / "leer.cpp"),
                        "-o", str(bau / "probe.dll")], check=True)
        (bau / "dartjni.dll").write_bytes(b"laedt nirgends")
        for datei in ("data/app.so", "data/icudtl.dat", "data/flutter_assets/a.txt",
                      f"data/flutter_assets/nur-in-{fassung}.txt"):
            (bau / datei).write_text(fassung * 1000, "utf-8")
        if kaputt:
            (bau / kaputt).write_bytes(b"kaputt")
        for i in range(ballast >> 20):
            (bau / "data/flutter_assets" / f"ballast{i}").write_bytes(os.urandom(1 << 20))
        aus = self.wurzel / "aus" / ziel.name
        aus.mkdir(parents=True, exist_ok=True)
        r = self.wine(self.iscc, "/Qp", f"/DVersion={fassung}", f"/O{self.win(aus)}",
                      "Z:" + str(quelle / "windows/bitdm.iss").replace("/", "\\"))
        if r.returncode != 0:
            raise SystemExit(f"ISCC: {r.stdout}\n{r.stderr}")
        return aus / f"bitdm-windows-setup-{fassung}.exe"

    # ── Vorgaenge

    def richte_ein(self, setup: Path, *mehr: str) -> None:
        self.wine(self.win(setup), "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/CURRENTUSER", *mehr)
        self.warte()

    def frisch(self, alt: Path) -> None:
        """Nur die alte Fassung, sonst nichts."""
        subprocess.run(["wineserver", "-k"], check=False)
        for o in (self.programm, self.beiseite, self.paketordner):
            shutil.rmtree(o, ignore_errors=True)
        self.protokoll.unlink(missing_ok=True)
        self.wine("reg", "delete", EINTRAG, "/f")
        self.wine("reg", "delete", EINMAL, "/f")
        self.richte_ein(alt)

    def aus_der_app(self, setup: Path, *, soll: bytes | None = None, warte_ms: int = 700,
                    nebenher: bool = False) -> list[str]:
        """Was das alte BitDM tut. Kommt erst zurueck, wenn auch das Setup fertig ist: das haelt
        dieselbe Ausgabe offen. [nebenher]: sofort."""
        self.paketordner.mkdir(parents=True, exist_ok=True)
        paket = self.paketordner / setup.name
        shutil.copyfile(setup, paket)
        b = soll if soll is not None else setup.read_bytes()
        befehl = (self.win(self.programm / "bitdm.exe"), "--starte", self.win(paket), str(len(b)),
                  hashlib.sha256(b).hexdigest(), str(warte_ms))
        if nebenher:
            subprocess.Popen(["wine", *befehl], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return []
        return self.wine(*befehl).stdout.split("\n")

    def liegt(self, fassung: str) -> bool:
        """Liegt am Platz genau [fassung], ganz und ohne etwas von einer anderen?"""
        try:
            return ([p.name for p in self.programm.rglob("nur-in-*.txt")] == [f"nur-in-{fassung}.txt"]
                    and (self.programm / "data/app.so").read_text("utf-8") == fassung * 1000
                    and (self.programm / "bitdm.exe").stat().st_size > 10000
                    and (self.programm / "unins000.exe").is_file())
        except OSError:
            return False

    def stand(self, was: str, fassung: str, start: str) -> None:
        """Was nach jedem Lauf gelten muss."""
        self.pruefe(f"{was}: am Platz liegt ganz {fassung}", self.liegt(fassung),
                    sorted(p.name for p in self.programm.glob("*")) if self.programm.is_dir() else "nichts")
        gestartet = self.gestartet()
        self.pruefe(f"{was}: gestartet wurde {fassung} mit {start}",
                    gestartet == [f"{fassung} {start} [{self.win(self.programm)}]"], gestartet)
        self.pruefe(f"{was}: Windows kennt {fassung}", self.eintrag("DisplayVersion") == fassung,
                    self.eintrag("DisplayVersion"))
        self.pruefe(f"{was}: nichts liegt daneben, nichts wartet aufs Anmelden",
                    not self.beiseite.exists() and self.eintrag("!BitDM-Update", EINMAL) is None,
                    (self.beiseite.exists(), self.eintrag("!BitDM-Update", EINMAL)))
        self.pruefe(f"{was}: das Symbol im Startmenue ist da", bool(self.symbole()), self.symbole())

    def direkt(self, setup: Path, *mehr: str) -> None:
        """Das Setup mit denselben Schaltern wie aus der App, ohne dass vorher ein BitDM nachsieht."""
        self.wine(self.win(setup), "/SILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/NOCANCEL", "/NOCLOSEAPPLICATIONS",
                  "/CURRENTUSER", *mehr)
        self.warte()

    def anmelden(self) -> None:
        """Was Windows beim naechsten Anmelden tut: den Vermerk ausfuehren, danach loeschen."""
        (self.wurzel / "weiter.bat").write_text(f"{self.eintrag('!BitDM-Update', EINMAL)}\r\n", "utf-8")
        self.wine("cmd", "/c", "C:\\weiter.bat")
        self.warte()
        self.wine("reg", "delete", EINMAL, "/v", "!BitDM-Update", "/f")

    def schiess_ab(self, alt: Path, setup: Path, zeit: float) -> None:
        """Ein Update auf [setup], abgeschossen [zeit] Sekunden, nachdem der alte Ordner beiseite war."""
        self.frisch(alt)
        self.aus_der_app(setup, nebenher=True)
        ende = time.monotonic() + 60
        while not self.beiseite.is_dir() and time.monotonic() < ende:
            time.sleep(0.01)
        time.sleep(zeit)
        # Nur das Setup, nicht ganz Wine: das haelt seine Registry im Speicher. Unter Windows
        # schreibt das Setup sie selbst sofort weg (RegFlushKey in bitdm.iss).
        subprocess.run(["pkill", "-9", "-f", "bitdm-windows-setup"], check=False)
        time.sleep(1)

    def halbe_dateien(self) -> None:
        """So heissen bei Inno Dateien, solange sie geschrieben werden. Damit es nicht vom Augenblick
        des Abbruchs abhaengt, liegt hier immer eine. Ausser es war schon fertig."""
        if self.eintrag("DisplayVersion") != "3.0.0":
            return
        echte = sorted(str(p.relative_to(self.programm)) for p in self.programm.rglob("is-*.tmp"))
        print(f"  (halb geschrieben: {echte})", flush=True)
        for o in (self.programm, self.programm / "data"):
            o.mkdir(parents=True, exist_ok=True)
            (o / "is-ABCDE.tmp").write_text("halb", "utf-8")

    def bietet_an(self, programm: Path | None = None) -> bool:
        return self.wine(self.win((programm or self.programm) / "bitdm.exe"), "--mit-setup").stdout.strip() == "1"

    def symbole(self) -> list[str]:
        return [str(p.relative_to(self.wurzel)) for p in self.wurzel.rglob("BitDM.lnk") if "Desktop" not in str(p)]


def main() -> int:
    arbeit = Path(sys.argv[1]).resolve()
    arbeit.mkdir(parents=True, exist_ok=True)
    x = Lauf(arbeit)
    alt, neu = x.baue("3.0.0"), x.baue("3.0.1")
    teile = {"hand": von_hand, "app": aus_der_app, "falsch": was_nicht_stimmt, "eigenes": etwas_eigenes,
             "fest": festgehalten, "voll": platte_voll, "offen": bleibt_offen, "strom": strom_weg, "danach": von_hand_danach}
    for name in sys.argv[2:] or teile:
        teile[name](x, alt, neu)
    print(f"\n**{x.gut} ok, {x.schlecht} Fehler**")
    return 1 if x.schlecht else 0


def von_hand(x: Lauf, alt: Path, neu: Path) -> None:
    print("\n## Von Hand, wie immer\n")
    x.frisch(alt)
    x.pruefe("installiert", x.liegt("3.0.0"))
    x.pruefe("BitDM weiss, dass es ein Setup hat",
             x.bietet_an())
    ausgepackt = x.wurzel / "zip"
    shutil.rmtree(ausgepackt, ignore_errors=True)
    shutil.copytree(x.programm, ausgepackt)
    x.pruefe("aus einer ZIP: kein Setup, obwohl daneben eines installiert ist",
             not x.bietet_an(ausgepackt))
    x.richte_ein(neu)
    x.pruefe("darueber installiert, wie winget: die neue Fassung, niemand gestartet",
             (x.programm / "data/flutter_assets/nur-in-3.0.1.txt").is_file() and not x.gestartet() and not x.beiseite.exists(),
             x.gestartet())
    x.wine(x.win(x.programm / "unins000.exe"), "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART")
    x.warte()
    x.pruefe("deinstalliert: Programm und geladene Pakete sind weg",
             not x.programm.exists() and not x.paketordner.exists(), (x.programm.exists(), x.paketordner.exists()))


def aus_der_app(x: Lauf, alt: Path, neu: Path) -> None:
    print("\n## Update aus der App\n")
    x.frisch(alt)
    a = x.aus_der_app(neu)
    x.pruefe("das Setup laeuft, und die Datei ist dabei gesperrt", a[:2] == ["laeuft", "gesperrt"], a)
    x.warte()
    x.stand("der gute Fall", "3.0.1", "--nach-update")
    x.pruefe("ein Protokoll liegt beim Paket", (x.paketordner / "setup.log").is_file())
    x.pruefe("kein Symbol auf dem Schreibtisch, wo vorher keines war",
             not list(x.wurzel.rglob("Desktop/BitDM.lnk")))

    x.frisch(alt)
    x.richte_ein(alt, "/TASKS=desktopicon")
    symbol = next(iter(x.wurzel.rglob("Desktop/BitDM.lnk")), None)
    x.pruefe("mit Symbol auf dem Schreibtisch installiert", symbol is not None)
    x.aus_der_app(neu)
    x.warte()
    x.pruefe("das Symbol bleibt", symbol is not None and symbol.is_file())
    if symbol:
        symbol.unlink()
    x.richte_ein(alt, "/TASKS=")
    x.protokoll.unlink(missing_ok=True)
    x.aus_der_app(neu)
    x.warte()
    x.pruefe("geloescht bleibt geloescht", symbol is not None and not symbol.exists())


def was_nicht_stimmt(x: Lauf, alt: Path, neu: Path) -> None:
    print("\n## Was nicht stimmt\n")
    x.frisch(alt)
    kaputt = bytearray(neu.read_bytes())
    kaputt[len(kaputt) // 2] ^= 1
    a = x.aus_der_app(neu, soll=bytes(kaputt))
    x.pruefe("anderer Inhalt als in der Liste: nicht gestartet", a[0] == "falscheDatei", a)
    a = x.aus_der_app(neu, soll=neu.read_bytes() + b"x")
    x.pruefe("andere Groesse: nicht gestartet", a[0] == "falscheDatei", a)
    keins = x.wurzel / "keins.exe"
    keins.write_bytes((x.wurzel / "windows/system32/whoami.exe").read_bytes()
                      if (x.wurzel / "windows/system32/whoami.exe").is_file()
                      else (x.programm / "bitdm.exe").read_bytes())
    a = x.aus_der_app(keins)
    x.pruefe("ein Programm, das gleich endet: BitDM laeuft weiter", a[0] == "gleich zu Ende", a)
    muell = x.wurzel / "muell.exe"
    muell.write_bytes(b"gar kein Programm" * 100)
    a = x.aus_der_app(muell)
    x.pruefe("gar kein Programm: BitDM laeuft weiter", a[0].startswith("starten "), a)
    x.pruefe("dabei blieb alles, wie es war", x.liegt("3.0.0") and not x.beiseite.exists())

    dll_kaputt = x.baue("3.0.1", kaputt="probe.dll")
    x.frisch(alt)
    x.aus_der_app(dll_kaputt)
    x.warte()
    x.stand("die neue laedt hier nicht", "3.0.0", "--update-misslungen")

    # DER ORDNER LAESST SICH NICHT UMBENENNEN. Unter Windows genuegt dafuer eine offene Datei darin;
    # Wine stoert sich daran nicht, also steht hier schon etwas anderes unter dem Namen.
    x.frisch(alt)
    x.beiseite.write_text("im Weg", "utf-8")
    x.aus_der_app(neu)
    x.warte()
    x.pruefe("der Ordner laesst sich nicht umbenennen: nichts angefasst, die alte wieder da",
             x.liegt("3.0.0") and x.gestartet() == [f"3.0.0 --update-misslungen [{x.win(x.programm)}]"],
             x.gestartet())
    x.pruefe("und nichts wartet aufs Anmelden", x.eintrag("!BitDM-Update", EINMAL) is None)
    x.beiseite.unlink()


def etwas_eigenes(x: Lauf, alt: Path, neu: Path) -> None:
    """Der alte Ordner kommt nach dem Update weg. Was jemand hineingelegt hat, darf nicht mitgehen."""
    print("\n## Etwas Eigenes im Programmordner\n")
    aus_der_app = f"/BITDMUPDATE={x.win(x.programm / 'bitdm.exe')}"

    def lege(wo: Path) -> Path:
        wo.parent.mkdir(parents=True, exist_ok=True)
        wo.write_text("wichtig", "utf-8")
        return wo

    for wo in ("Sicherungen/bitdm-sicherung.bitdm", "data/bitdm-sicherung.bitdm"):
        x.frisch(alt)
        eigen = lege(x.programm / wo)
        x.pruefe(f"{wo}: BitDM bietet das Update nicht an", not x.bietet_an())
        a = x.aus_der_app(neu)
        x.warte()
        x.pruefe(f"{wo}: das Setup startet nicht einmal", a[0] == "ort", a)
        # DAS SETUP SIEHT SELBST AUCH NACH: es kommt aus der neuen Fassung, und die weiss mehr.
        x.frisch(alt)
        eigen = lege(x.programm / wo)
        x.direkt(neu, f"/DIR={x.win(x.programm)}", aus_der_app)
        x.pruefe(f"{wo}: auch das Setup laesst alles, wie es war", x.liegt("3.0.0") and eigen.is_file()
                 and not x.beiseite.exists() and x.eintrag("!BitDM-Update", EINMAL) is None, eigen.is_file())
        x.pruefe(f"{wo}: und die alte laeuft wieder",
                 x.gestartet() == [f"3.0.0 --update-misslungen [{x.win(x.programm)}]"], x.gestartet())

    x.frisch(alt)
    eigen = lege(x.beiseite / "Fotos" / "urlaub.jpg")
    x.aus_der_app(neu)
    x.warte()
    x.pruefe("daneben liegt ein fremder Ordner BitDM.alt: er bleibt, die alte Fassung auch",
             eigen.is_file() and x.liegt("3.0.0"), eigen.is_file())
    shutil.rmtree(x.beiseite, ignore_errors=True)

    # EINGERICHTET, WO SCHON ETWAS LAG.
    x.wine("reg", "delete", EINTRAG, "/f")
    shutil.rmtree(x.programm, ignore_errors=True)
    daten = x.wurzel / "Daten"
    eigen = lege(daten / "Fotos" / "urlaub.jpg")
    x.richte_ein(alt, "/DIR=C:\\Daten")
    x.pruefe("in einem Ordner mit Fotos eingerichtet: BitDM bietet das Update nicht an",
             (daten / "bitdm.exe").is_file() and not x.bietet_an(daten))
    x.pruefe("und die Fotos sind da", eigen.is_file())
    shutil.rmtree(daten)

    # WEITERMACHEN, wo inzwischen eine ganze neue Fassung mit etwas Eigenem liegt.
    x.frisch(alt)
    merk = x.wurzel / "merk"
    shutil.rmtree(merk, ignore_errors=True)
    shutil.copytree(x.programm, merk)
    x.richte_ein(neu)
    shutil.copytree(merk, x.beiseite)
    eigen = lege(x.programm / "meins.txt")
    x.direkt(neu, "/BITDMWEITER=1")
    x.pruefe("beim Weitermachen liegt etwas Eigenes am Platz: es bleibt, und nichts geht von selbst auf",
             eigen.is_file() and (x.programm / "bitdm.exe").is_file() and not x.gestartet(),
             (sorted(p.name for p in x.programm.glob("*")), x.gestartet()))

    # DEINSTALLIEREN: bis 2.3.1 kam der ganze Ordner weg, auch wenn darin Fotos lagen.
    def weg() -> None:
        x.wine(x.win(x.programm / "unins000.exe"), "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART")
        x.warte()

    for wo in ("urlaub.jpg", "Fotos/urlaub.jpg", "data/urlaub.jpg"):
        x.frisch(alt)
        eigen = lege(x.programm / wo)
        weg()
        rest = sorted(str(p.relative_to(x.programm)) for p in x.programm.rglob("*") if p.is_file())
        x.pruefe(f"{wo}: beim Deinstallieren bleibt genau das liegen", rest == [wo], rest)
    x.frisch(alt)
    lege(x.programm / "data/flutter_assets/von-einem-abbruch.txt")
    weg()
    x.pruefe("nur ein Rest von einem Abbruch: der Ordner kommt ganz weg", not x.programm.exists(),
             sorted(p.name for p in x.programm.rglob("*")))


def festgehalten(x: Lauf, alt: Path, neu: Path) -> None:
    """Die neue Fassung startet nicht, und beim Zuruecktauschen haelt jemand eine ihrer Dateien offen."""
    print("\n## Eine Datei festgehalten, waehrend es zurueckgeht\n")
    (x.arbeit / "halter.cpp").write_text(HALTER, "utf-8")
    subprocess.run(["x86_64-w64-mingw32-g++", "-municode", "-static", str(x.arbeit / "halter.cpp"),
                    "-o", str(x.wurzel / "halter.exe")], check=True)
    schlecht = x.baue("3.0.1", halten=True)
    halten = x.wurzel / "halten.txt"
    for ms in (1500, 9000, 25000):
        halten.write_text(str(ms), "utf-8")
        x.frisch(alt)
        x.aus_der_app(schlecht)
        x.warte()
        x.stand(f"{ms / 1000} s festgehalten", "3.0.0", "--update-misslungen")

    # LAENGER, ALS DAS SETUP WARTET. Dann laeuft die alte von nebenan, und Windows weiss Bescheid.
    halten.write_text("95000", "utf-8")
    x.frisch(alt)
    x.aus_der_app(schlecht)
    x.warte()
    x.pruefe("zu lange festgehalten: die alte laeuft trotzdem, von nebenan",
             x.gestartet() == [f"3.0.0 --update-misslungen [{x.win(x.beiseite)}]"], x.gestartet())
    x.pruefe("und Windows bringt es beim naechsten Anmelden in Ordnung", x.eintrag("!BitDM-Update", EINMAL) is not None)
    halten.unlink()
    x.protokoll.unlink(missing_ok=True)
    x.anmelden()
    x.stand("nach dem Anmelden", "3.0.0", "--update-misslungen")


def platte_voll(x: Lauf, alt: Path, neu: Path) -> None:
    """Braucht einen kleinen Datentraeger unter /klein (docker run --tmpfs /klein:size=30m)."""
    print("\n## Platte voll\n")
    klein = Path("/klein")
    if not klein.is_dir():
        print("- (ohne /klein uebersprungen)")
        return
    gross = x.baue("3.0.1", ballast=40 << 20)
    x.frisch(alt)
    # Programs liegt dann dort; umbenannt wird darin.
    programme = x.programm.parent
    shutil.copytree(programme, klein / "Programs", dirs_exist_ok=True)
    shutil.rmtree(programme)
    programme.symlink_to(klein / "Programs")
    try:
        x.aus_der_app(gross)
        x.warte(200)
        x.stand("mitten im Schreiben war kein Platz mehr", "3.0.0", "--update-misslungen")
    finally:
        programme.unlink()
        programme.mkdir()


def bleibt_offen(x: Lauf, alt: Path, neu: Path) -> None:
    print("\n## BitDM geht nicht zu\n")
    x.frisch(alt)
    # Bleibt laenger offen, als das Setup wartet.
    f = threading.Thread(target=x.aus_der_app, args=(neu,), kwargs={"warte_ms": 75000})
    f.start()
    f.join(120)
    x.warte()
    x.pruefe("das Setup gibt auf und startet nichts", x.liegt("3.0.0") and not x.gestartet(), x.gestartet())


def strom_weg(x: Lauf, alt: Path, neu: Path) -> None:
    print("\n## Strom weg, mittendrin\n")
    gross = x.baue("3.0.1", ballast=40 << 20)
    mittendrin = 0
    for nr, zeit in enumerate((0.0, 0.2, 0.5, 1.0, 1.6, 2.4)):
        x.schiess_ab(alt, gross, zeit)
        wann = f"Lauf {nr + 1}, {zeit} s nach dem Umbenennen"
        eintrag = x.eintrag("!BitDM-Update", EINMAL)
        if not x.beiseite.is_dir():
            x.pruefe(f"{wann}: schon fertig, die neue liegt da", x.liegt("3.0.1"))
            continue
        mittendrin += 1
        x.halbe_dateien()
        x.pruefe(f"{wann}: die alte liegt heil daneben", (x.beiseite / "data/flutter_assets/nur-in-3.0.0.txt").is_file()
                 and (x.beiseite / "bitdm.exe").is_file())
        x.pruefe(f"{wann}: Windows weiss, wie es weitergeht", eintrag is not None and len(eintrag) <= 260, eintrag)
        if eintrag is None:
            continue
        x.protokoll.unlink(missing_ok=True)
        x.anmelden()
        x.stand(wann, "3.0.1", "--nach-update")

    x.pruefe(f"mindestens zweimal wirklich mittendrin ({mittendrin})", mittendrin >= 2)


def von_hand_danach(x: Lauf, alt: Path, neu: Path) -> None:
    """Das Update wurde abgeschossen, und jemand richtet von Hand (oder mit winget) eine noch neuere ein."""
    print("\n## Nach dem Abbruch von Hand eine neuere\n")
    gross, neuere = x.baue("3.0.1", ballast=40 << 20), x.baue("3.0.2")

    def ist_302() -> bool:
        return (x.programm / "data/app.so").read_text("utf-8") == "3.0.2" * 1000 and x.eintrag("DisplayVersion") == "3.0.2"

    x.schiess_ab(alt, gross, 0.3)
    vermerk = x.eintrag("!BitDM-Update", EINMAL)
    x.pruefe("abgeschossen: die alte liegt daneben, der Vermerk ist da", x.beiseite.is_dir() and vermerk is not None)
    x.halbe_dateien()
    x.richte_ein(neuere)
    x.pruefe("von Hand eingerichtet: 3.0.2 liegt da", ist_302(), x.eintrag("DisplayVersion"))
    x.pruefe("damit ist auch das halbe Update erledigt",
             not x.beiseite.exists() and x.eintrag("!BitDM-Update", EINMAL) is None,
             (x.beiseite.exists(), x.eintrag("!BitDM-Update", EINMAL)))
    x.pruefe("und das naechste Update aus der App geht wieder", x.bietet_an(),
             sorted(str(p.relative_to(x.programm)) for p in x.programm.rglob("*") if p.is_file())[:20])
    # UND WENN DER VERMERK DOCH NOCH DASTEHT, etwa weil ein aelteres Setup von Hand lief.
    x.wine("reg", "add", EINMAL, "/v", "!BitDM-Update", "/d", vermerk or "", "/f")
    x.pruefe("(der alte Vermerk steht wieder da)", x.eintrag("!BitDM-Update", EINMAL) == vermerk,
             x.eintrag("!BitDM-Update", EINMAL))
    x.protokoll.unlink(missing_ok=True)
    x.anmelden()
    x.pruefe("ein alter Vermerk setzt die neuere nicht zurueck und startet nichts", ist_302() and not x.gestartet(),
             (x.eintrag("DisplayVersion"), x.gestartet()))

    x.frisch(neu)
    shutil.copytree(x.programm, x.beiseite)
    x.wine("reg", "add", EINMAL, "/v", "!BitDM-Update", "/d", "C:\\gibt\\es\\nicht.exe", "/f")
    x.wine(x.win(x.programm / "unins000.exe"), "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART")
    x.warte()
    x.pruefe("deinstalliert: auch davon bleibt nichts",
             not x.programm.exists() and not x.beiseite.exists() and x.eintrag("!BitDM-Update", EINMAL) is None,
             (x.programm.exists(), x.beiseite.exists(), x.eintrag("!BitDM-Update", EINMAL)))


if __name__ == "__main__":
    raise SystemExit(main())
