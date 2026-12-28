#!/usr/bin/env bash
# bilder_zeichnen.sh: zeichnet die Bilder der App als PNG (app/test_manuell/galerie_bilder_test.dart).
#
#   bash deploy/webseite/bilder_zeichnen.sh <Zielordner> [NUR]
#
# IN DEN BILDERN IST ES IMMER GEGEN 18:42 UHR: die Zeitzone wird so verschoben, dass die Uhr das sagt.
# Sonst stuende in einem Bild, das nachts entsteht, "Samstag um acht" neben 03:39.
set -euo pipefail
ZIEL=$(mkdir -p "$1" && cd "$1" && pwd)
cd "$(dirname "$0")/../../app"
VOR=$(( 18 * 60 + 42 - 10#$(date -u +%H) * 60 - 10#$(date -u +%M) ))
if (( VOR >= 0 )); then ZEICHEN=-; else ZEICHEN=+; VOR=$(( -VOR )); fi
export TZ="BILD$ZEICHEN$(( VOR / 60 )):$(( VOR % 60 ))"
echo "Zeitzone $TZ, dort ist es $(date +%H:%M)"
flutter test --no-pub test_manuell/galerie_bilder_test.dart --dart-define=ZIEL="$ZIEL" \
  --dart-define=NUR="${2:-}" --dart-define=BITDM_SPRUNGKNOPF=false
