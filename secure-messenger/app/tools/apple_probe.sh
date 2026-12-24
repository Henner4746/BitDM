#!/usr/bin/env bash
# Macht aus einer gebauten BitDM.app eine PROBE, die neben einem echten BitDM
# laufen kann, ohne es zu beruehren.
#
#   tools/apple_probe.sh <gebaute BitDM.app> <Ziel.app> [<rechte.entitlements>]
#
# Eigene Kennung (com.bitdm.probe) heisst: eigener Sandkasten mit eigenem
# Ordner, eigene Erlaubnisse, eigene Meldungen. Eigener Name (BitDM-Probe)
# heisst: die Werkzeuge finden nur ihre Fenster. Den Schluesselbund trennt das
# NICHT, den teilen sich am Mac alle; dafuer muss mit
# --dart-define=BITDM_SCHLUESSELBUND=BitDM-Probe gebaut sein, und das prueft
# dieses Skript.
set -euo pipefail
VON=$1 NACH=$2
HIER=$(cd "$(dirname "$0")" && pwd)
if ! grep -rqa 'BitDM-Probe' "$VON/Contents/Frameworks/App.framework"; then
  echo "Nicht als Probe gebaut (--dart-define=BITDM_SCHLUESSELBUND=BitDM-Probe fehlt)." >&2
  exit 6
fi
rm -rf "$NACH"
ditto "$VON" "$NACH"
P="$NACH/Contents/Info.plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier com.bitdm.probe' "$P"
/usr/libexec/PlistBuddy -c 'Set :CFBundleName BitDM-Probe' "$P"
/usr/libexec/PlistBuddy -c 'Set :CFBundleDisplayName BitDM-Probe' "$P" 2>/dev/null ||
  /usr/libexec/PlistBuddy -c 'Add :CFBundleDisplayName string BitDM-Probe' "$P"
# bitdm:// bleibt beim echten BitDM.
/usr/libexec/PlistBuddy -c 'Delete :CFBundleURLTypes' "$P" 2>/dev/null || true
"$HIER/apple_signieren.sh" "$NACH" ${3:+"$3"}
