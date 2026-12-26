#!/usr/bin/env bash
# Zwei BitDM schreiben sich, auf einem Mac. Baut, startet, macht Bilder.
#
#   tools/apple_lauf.sh mac      Anna und Ben, zwei Instanzen am Mac
#   tools/apple_lauf.sh iphone   Anna im iPhone-Simulator, Ben am Mac
#
# Was dabei geprueft wird, steht in integration_test/apple_zwei_test.dart. Der
# Relay laeuft auf diesem Rechner (server/tools/testaufbau.py), nie der echte.
#
# Braucht: Xcode, Flutter, CocoaPods, fuer "iphone" einen Simulator, und Python
# 3.12 mit server/requirements.txt (BITDM_PYTHON, sonst python3).
# Umgebung:
#   BITDM_AUS       Ordner fuer Bilder und Protokolle (Vorgabe build/apple-lauf)
#   BITDM_ART       "release" baut die Mac-Seite so, wie sie ausgeliefert wird:
#                   vorab uebersetzt, gehaertet signiert, ohne Testrechte
#   BITDM_SIMULATOR Name des Geraets (Vorgabe "iPhone 17")
#   BITDM_MIKROFON  "ja": bei "hand" auch wirklich aufnehmen. Dafuer muss jemand
#                   am Mac das Mikrofon erlauben
#   BITDM_PHASEN    Vorgabe "erst wieder". "hand": Fotos, Datei, Sprache. Am Mac
#                   mit echten Tasten und durch Apples Dialoge, dazu Meldung und
#                   Menueleiste; dafuer muss er ENTSPERRT sein, und niemand
#                   sollte daran arbeiten
#
# EIN ECHTES BITDM AUF DIESEM MAC BLEIBT UNBERUEHRT, auch wenn es gerade laeuft:
# die Probe hat eine eigene Kennung, einen eigenen Ordner und einen eigenen
# Namen im Schluesselbund (tools/apple_probe.sh). Aufgeraeumt wird nur sie.
set -euo pipefail

WAS="${1:-mac}"
APP=$(cd "$(dirname "$0")/.." && pwd)
AUS="${BITDM_AUS:-$APP/build/apple-lauf}/$WAS"
PY="${BITDM_PYTHON:-python3}"
SIM="${BITDM_SIMULATOR:-iPhone 17}"
KENNUNG=com.bitdm.bitdm # im Simulator
PROBE=com.bitdm.probe    # am Mac
HEIM="$HOME/Library/Containers/$PROBE/Data/Library/Application Support/$PROBE"
PHASEN="${BITDM_PHASEN:-erst wieder}"
cd "$APP"

case "$WAS" in mac | iphone) ;; *) echo "mac oder iphone?" >&2; exit 2 ;; esac

if [ "$WAS" = mac ] && { [ -e "$HEIM/bitdm.db" ] ||
  security find-generic-password -s BitDM-Probe -a bitdm_identity_entropy_v1 >/dev/null 2>&1; }; then
  echo "Von einer frueheren Probe liegen noch Daten da ($HEIM, Schluesselbund BitDM-Probe). Erst ansehen, dann loeschen." >&2
  exit 3
fi

for port in 8611 8612 8613; do
  if nc -z 127.0.0.1 "$port" 2>/dev/null; then
    echo "Port $port ist belegt (laeuft noch ein Test-Relay?)." >&2
    exit 4
  fi
done

rm -rf "$AUS"
mkdir -p "$AUS"
PIDS=()
aufraeumen() {
  set +e
  pkill -f "$AUS/BitDM-Probe.app" 2>/dev/null || true
  # testaufbau.py beendet Relay und Zwischenlager selbst und raeumt seinen Ordner weg.
  # Darauf warten: ein Relay von gestern verfaelscht den naechsten Lauf. Haengt es, dann
  # mit Gewalt, und die Kinder dazu.
  for p in "${PIDS[@]:-}"; do [ -n "$p" ] && kill "$p" 2>/dev/null; done
  for _ in $(seq 1 24); do
    da=""
    for p in "${PIDS[@]:-}"; do [ -n "$p" ] && kill -0 "$p" 2>/dev/null && da=ja; done
    [ -n "$da" ] || break
    sleep 0.5
  done
  for p in "${PIDS[@]:-}"; do
    [ -n "$p" ] || continue
    pkill -P "$p" 2>/dev/null
    kill -9 "$p" 2>/dev/null
  done
  # Nur Eintraege, die dieser Lauf angelegt hat: mit Namen UND Kennung.
  for dienst in bitdm-probe-ben bitdm-probe-bund $([ "$WAS" = mac ] && echo BitDM-Probe); do
    for kennung in bitdm_identity_entropy_v1 bitdm_wallet_v1; do
      security delete-generic-password -s "$dienst" -a "$kennung" >/dev/null 2>&1
    done
  done
  # Oben ist geprueft, dass hier vorher niemand wohnte: es sind Probedaten.
  rm -rf "$HEIM/ben"
  [ "$WAS" = mac ] && rm -rf "$HEIM"
  [ "$WAS" = iphone ] && xcrun simctl uninstall "$GERAET" "$KENNUNG" 2>/dev/null
  return 0
}
trap aufraeumen EXIT

# ---------------------------------------------------------------- Bau
FEST=(--dart-define=BITDM_RELAY=http://127.0.0.1:8611
  --dart-define=BITDM_LAGER=http://127.0.0.1:8612
  --dart-define=BITDM_SPRUNGKNOPF=false
  --dart-define=BITDM_SCHLUESSELBUND=BitDM-Probe
  -t integration_test/apple_zwei_test.dart)
ART="${BITDM_ART:-debug}"
flutter build macos "${FEST[@]}" "--$ART"
# Eine Kopie unter eigenem Namen: so trifft das Aufraeumen nur die Probe.
if [ "$ART" = release ]; then
  tools/apple_probe.sh build/macos/Build/Products/Release/BitDM.app "$AUS/BitDM-Probe.app"
else
  tools/apple_probe.sh build/macos/Build/Products/Debug/BitDM.app "$AUS/BitDM-Probe.app" macos/Runner/DebugProfile.entitlements
fi
if [ "$WAS" = iphone ]; then
  flutter build ios --simulator --debug "${FEST[@]}"
  GERAET=$(xcrun simctl list devices available -j | "$PY" -c "
import json, sys
name = sys.argv[1]
alle = [g for l in json.load(sys.stdin)['devices'].values() for g in l]
print(next(g['udid'] for g in alle if g['name'] == name))" "$SIM")
  xcrun simctl boot "$GERAET" 2>/dev/null || true
  xcrun simctl bootstatus "$GERAET" -b
  # Uhr und Balken wie auf Apples Bildern, damit nichts vom Mac im Bild steht.
  xcrun simctl status_bar "$GERAET" override --time 9:41 --batteryState charged --batteryLevel 100 || true
  # Ohne den Einfuehrungstext zur Wischtastatur, der sonst die Tasten verdeckt.
  xcrun simctl spawn "$GERAET" defaults write com.apple.keyboard.preferences \
    DidShowContinuousPathIntroduction -bool true || true
  xcrun simctl uninstall "$GERAET" "$KENNUNG" 2>/dev/null || true
  xcrun simctl install "$GERAET" build/ios/iphonesimulator/Runner.app
fi

# ---------------------------------------------------------------- Dienste
# Grosse Eimer wie in test/support/relay_process.dart: hier kommen alle von
# derselben Adresse.
(cd ../server && BITDM_KYBER_PFLICHT=1 BITDM_RATE_BURST=5000 BITDM_NEUE_ADRESSEN=5000 \
  BITDM_RELAY_NAMEN=127.0.0.1 BITDM_TEST_RELAY_PORT=8611 BITDM_TEST_LAGER_PORT=8612 \
  exec "$PY" tools/testaufbau.py) >"$AUS/relay.log" 2>&1 &
PIDS+=($!)
if [ "$WAS" = iphone ]; then
  SCHIRM="xcrun simctl io $GERAET screenshot {ziel}"
else
  # NUR DAS FENSTER VON BITDM, nie den ganzen Schreibtisch: dort steht, was der
  # Mensch gerade offen hat.
  swiftc -o "$AUS/fensterbild" tools/apple_fensterbild.swift
  SCHIRM="$AUS/fensterbild {ziel}"
fi
if [ "$PHASEN" = hand ]; then
  swiftc -o "$AUS/tasten" tools/apple_tasten.swift
  export BITDM_TASTEN="$AUS/tasten"
  # Ein Foto, wie ein iPhone es ablegt, und eine Datei mit Umlauten im Namen.
  mkdir -p "$AUS/probe/ziel"
  sips -s format heic -Z 1600 "/System/Library/CoreServices/DefaultDesktop.heic" \
    --out "$AUS/probe/Foto.heic" >/dev/null
  sips -s format jpeg -Z 1600 "$AUS/probe/Foto.heic" --out "$AUS/probe/Foto.jpg" >/dev/null
  # Eine Sprachnachricht, vorgelesen statt aufgenommen: das Mikrofon darf nur
  # ein Mensch freigeben. Fast stumm, damit sie niemanden erschreckt.
  say -o "$AUS/probe/Sprachnachricht-20261224-120000.m4a" --data-format=aac \
    "[[volm 0.05]] Das ist eine Probe von BitDM, sie dauert ein paar Sekunden."
  { echo "Prüfung mit Größe"; head -c 300000 /dev/urandom | base64; } >"$AUS/probe/Prüfung Größe.txt"
fi
BITDM_SCHIRM="$SCHIRM" "$PY" tools/apple_treffpunkt.py "$AUS" >"$AUS/treffpunkt.log" 2>&1 &
PIDS+=($!)
for _ in $(seq 1 60); do curl -sf http://127.0.0.1:8611/health >/dev/null && break; sleep 0.5; done
curl -sf http://127.0.0.1:8611/health >/dev/null

# ---------------------------------------------------------------- Lauf
starte() { # rolle phase
  local rolle=$1 phase=$2 log="$AUS/$1-$2.log"
  if [ "$WAS" = iphone ] && [ "$rolle" = anna ]; then
    SIMCTL_CHILD_BITDM_ROLLE=$rolle xcrun simctl launch --terminate-running-process --stdout="$log" --stderr="$log" \
      "$GERAET" "$KENNUNG" -AppleLanguages '(de)' -AppleLocale de_DE >/dev/null
  else
    # `open` statt des nackten Programms: nur so laeuft es in der Sitzung des
    # angemeldeten Benutzers, mit offenem Schluesselbund und Bildschirm.
    open -n --env BITDM_ROLLE="$rolle" \
      --stdout "$log" --stderr "$log" "$AUS/BitDM-Probe.app" \
      --args -AppleLanguages '(de)' -AppleLocale de_DE
  fi
}
warte() { # rolle -> gut/schlecht
  for _ in $(seq 1 480); do
    [ -f "$AUS/werte/ergebnis-$1" ] && { cat "$AUS/werte/ergebnis-$1"; echo; return; }
    sleep 1
  done
  echo "schlecht (keine Antwort)"
}
FEHLER=0
for phase in $PHASEN; do
  rm -rf "$AUS/werte"
  curl -sf http://127.0.0.1:8613/leer >/dev/null
  curl -sf -X PUT --data "$phase" http://127.0.0.1:8613/w/phase >/dev/null
  curl -sf -X PUT --data "$AUS/probe" http://127.0.0.1:8613/w/probe >/dev/null
  curl -sf -X PUT --data "${BITDM_MIKROFON:-nein}" http://127.0.0.1:8613/w/mikrofon >/dev/null
  if [ "$WAS" = iphone ] && [ "$phase" = hand ]; then
    curl -sf -X PUT --data-binary "@$AUS/probe/Foto.jpg" http://127.0.0.1:8613/w/foto >/dev/null
    xcrun simctl privacy "$GERAET" grant microphone "$KENNUNG"
    d="$(xcrun simctl get_app_container "$GERAET" "$KENNUNG" data)/Documents/probe"
    mkdir -p "$d"
    cp "$AUS"/probe/Foto.* "$AUS"/probe/Sprachnachricht-* "$d/"
    cp "$AUS/probe/Prüfung Größe.txt" "$d/Datei.txt"
  fi
  starte anna "$phase"
  sleep 2
  starte ben "$phase"
  for rolle in anna ben; do
    r=$(warte "$rolle")
    echo "$WAS, $phase, $rolle: $r"
    [ "$r" = gut ] || FEHLER=1
  done
  pkill -f "$AUS/BitDM-Probe.app" 2>/dev/null || true
  [ "$WAS" = iphone ] && { xcrun simctl terminate "$GERAET" "$KENNUNG" 2>/dev/null || true; }
  sleep 2
  [ "$FEHLER" = 0 ] || break
done
[ "$FEHLER" = 0 ] || grep -hE "FEHLER|Exception|Error" "$AUS"/*.log | head -20
exit $FEHLER
