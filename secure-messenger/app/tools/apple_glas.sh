#!/usr/bin/env bash
# Bilder und Bildzeiten von BitDM im Thema "Liquid Glass" am Mac, hell und dunkel:
#
#   tools/apple_glas.sh        nach BITDM_AUS, sonst build/apple-glas
#
# Braucht macOS 26 oder neuer, dazu was tools/apple_lauf.sh braucht. Was auf den
# Bildern ist: integration_test/apple_glas_test.dart. Hell und dunkel gelten nur fuer die
# Probe; am Mac selbst wird nichts umgestellt.
set -euo pipefail
cd "$(dirname "$0")/.."
AUS="${BITDM_AUS:-$PWD/build/apple-glas}"
PY="${BITDM_PYTHON:-python3}"
rm -rf "$AUS"
mkdir -p "$AUS"
PIDS=()
aufraeumen() {
  set +e
  pkill -f "$AUS/BitDM-Glas.app" 2>/dev/null
  for p in "${PIDS[@]:-}"; do [ -n "$p" ] && kill "$p" 2>/dev/null; done
  return 0
}
trap aufraeumen EXIT

flutter build macos --release -t integration_test/apple_glas_test.dart \
  --dart-define=BITDM_SCHLUESSELBUND=BitDM-Probe
tools/apple_probe.sh build/macos/Build/Products/Release/BitDM.app "$AUS/BitDM-Glas.app"
swiftc -o "$AUS/fensterbild" tools/apple_fensterbild.swift
swiftc -o "$AUS/hintergrund" tools/apple_hintergrund.swift

BITDM_SCHIRM="$AUS/fensterbild {ziel} mitgrund" "$PY" tools/apple_treffpunkt.py "$AUS" \
  >"$AUS/treffpunkt.log" 2>&1 &
PIDS+=($!)
sleep 1
FEHLER=0
"$AUS/hintergrund" bunt &
PIDS+=($!)
sleep 1
for art in hell dunkel; do
  # Nur fuer diesen einen Prozess, nicht als Einstellung.
  WIE=(-NSRequiresAquaSystemAppearance YES)
  [ "$art" = dunkel ] && WIE=(-AppleInterfaceStyle Dark)
  open -n --env BITDM_ART="$art" --stdout "$AUS/$art.log" --stderr "$AUS/$art.log" \
    "$AUS/BitDM-Glas.app" --args -AppleLanguages '(de)' -AppleLocale de_DE "${WIE[@]}"
  for _ in $(seq 1 240); do [ -f "$AUS/werte/ergebnis-$art" ] && break; sleep 1; done
  r=$(cat "$AUS/werte/ergebnis-$art" 2>/dev/null || echo "keine Antwort")
  echo "$art: $r  $(cat "$AUS/werte/bildzeiten-$art" 2>/dev/null || true)"
  [ "$r" = gut ] || FEHLER=1
  pkill -f "$AUS/BitDM-Glas.app" || true
  sleep 1
done
exit $FEHLER
