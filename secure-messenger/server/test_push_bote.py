"""Browser-Push (push_bote.py und der Teil im Relay).

IN EINEM EIGENEN PROZESS: die Probe stellt den Relay ueber Umgebungsvariablen
um, und die liest er beim Laden. Hier im selben Prozess haetten es danach alle
anderen Tests mit einem eingeschalteten Browser-Push zu tun.
"""
import os
import subprocess
import sys
from pathlib import Path

import pytest


def test_browser_push():
    pytest.importorskip("cryptography", reason="requirements-bote.txt")
    lauf = subprocess.run(
        [sys.executable, str(Path(__file__).parent / "tools" / "push_bote_probe.py")],
        capture_output=True, text=True, timeout=120,
        env={**os.environ, "PYTHONIOENCODING": "utf-8"})
    assert lauf.returncode == 0, lauf.stdout + lauf.stderr
    assert "ALLES GUT" in lauf.stdout


def test_ab_werk_aus(monkeypatch):
    """Ohne beide Werte gibt es den Browser-Push nicht."""
    import relay_server as rs
    monkeypatch.setattr(rs, "WEBPUSH_ZIEL", "")
    monkeypatch.setattr(rs, "WEBPUSH_SCHLUESSEL", "")
    assert not rs.webpush_an()
    monkeypatch.setattr(rs, "WEBPUSH_ZIEL", "http://127.0.0.1:8092")
    assert not rs.webpush_an()
