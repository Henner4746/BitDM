#!/usr/bin/env python3
"""webseite_skripte.py: jede Seite von bitdm.net erlaubt nur ihre eigenen Skripte.

    python deploy/webseite_skripte.py website              # eintragen
    python deploy/webseite_skripte.py --pruefe website     # nur nachsehen

WARUM: Webseite und Web-App teilen sich eine Adresse. Wer auf irgendeiner Seite von
bitdm.net ein fremdes Skript unterbringt, liest den Speicher der App, und seit es "Im
Passwortmanager speichern" gibt, reicht ihm dort ein Passwortfeld: Chrome und Firefox
fuellen es mit den zwoelf Woertern, ohne zu fragen (gemessen am 26.12.2026).

Die Kopfzeile des Servers erlaubt jedes Skript, das im Dokument steht ('unsafe-inline').
Hier kommt eine zweite Regel in die Seite selbst, mit dem Fingerabdruck jedes Skripts
darin. Gelten beide, gewinnt die strengere: ein eingeschleustes Skript hat keinen
passenden Fingerabdruck. Am Server ist dafuer nichts zu aendern.

NACH JEDER AENDERUNG AN EINEM SKRIPT NEU LAUFEN LASSEN, sonst steht es still. Darueber
wacht app/test/web/webseite_skripte_test.dart. Auch fuer die Pakete, die nicht im Repo
liegen (website/experimentell/), VOR dem Packen.
"""

import base64
import hashlib
import re
import sys
from pathlib import Path

SKRIPT = re.compile(r"<script\b([^>]*)>(.*?)</script>", re.S | re.I)
MARKE = re.compile(r'<meta http-equiv="Content-Security-Policy"[^>]*>\n?')
ZEICHENSATZ = re.compile(r'<meta charset="utf-8">\n', re.I)


def regel(html: str) -> str:
    drucke = []
    for angaben, inhalt in SKRIPT.findall(html):
        if re.search(r"\bsrc\s*=", angaben):
            raise SystemExit("Skript aus einer Datei: das verbietet schon der Server")
        art = re.search(r'type="([^"]+)"', angaben)
        if art and art.group(1) not in ("module", "text/javascript"):
            continue  # nur Daten, wird nicht ausgefuehrt
        d = base64.b64encode(hashlib.sha256(inhalt.encode()).digest()).decode()
        drucke.append(f"'sha256-{d}'")
    erlaubt = " ".join(dict.fromkeys(drucke)) or "'none'"
    return f"script-src {erlaubt}; object-src 'none'; base-uri 'none'"


def mit_regel(html: str) -> str:
    html = MARKE.sub("", html)
    m = ZEICHENSATZ.search(html)
    if not m or SKRIPT.search(html, 0, m.start()):
        raise SystemExit('kein <meta charset="utf-8"> vor dem ersten Skript')
    zeile = f'<meta http-equiv="Content-Security-Policy" content="{regel(html)}">\n'
    return html[: m.end()] + zeile + html[m.end():]


def main() -> int:
    ziele = [a for a in sys.argv[1:] if a != "--pruefe"]
    pruefe = "--pruefe" in sys.argv
    if not ziele:
        raise SystemExit(__doc__)
    falsch = 0
    for ziel in map(Path, ziele):
        for datei in sorted(ziel.rglob("*.html")) if ziel.is_dir() else [ziel]:
            # Die Web-App hat ihren eigenen Block im nginx und kein Skript im Dokument.
            if ziel.is_dir() and datei.relative_to(ziel).parts[0].startswith("app"):
                continue
            roh = datei.read_bytes().decode("utf-8")
            alt = roh.replace("\r\n", "\n")
            neu = mit_regel(alt)
            if neu == alt:
                continue
            falsch += 1
            print(("falsch: " if pruefe else "eingetragen: ") + datei.as_posix())
            if not pruefe:
                ende = "\r\n" if "\r\n" in roh else "\n"
                datei.write_bytes(neu.replace("\n", ende).encode("utf-8"))
    return 1 if pruefe and falsch else 0


if __name__ == "__main__":
    sys.exit(main())
