#!/usr/bin/env bash
# Signiert eine fertige BitDM.app ohne Apple-Entwicklerkonto.
#
# MIT DEM EIGENEN ZERTIFIKAT "BitDM", wenn dessen Schluesselbund auf diesem Mac
# liegt (docs/APPLE.md, "Das Zertifikat"), sonst "ad hoc". Das Zertifikat bleibt ueber alle
# Fassungen dasselbe. Daran erkennt macOS BitDM nach einem Update wieder und
# fragt nicht neu nach Kamera und Mikrofon. Nach dem Schluesselbund fragt er
# trotzdem einmal (docs/APPLE.md).
#
#   tools/apple_signieren.sh <BitDM.app> [<rechte.entitlements>]
#
# Xcode signiert auch schon ad hoc, laesst dabei aber die gehaertete Laufzeit
# weg. Ohne sie kann ein anderes Programm desselben Benutzers BitDM beim Start
# eigenen Code unterschieben (DYLD_INSERT_LIBRARIES) und kommt so an den
# Schluesselbund-Eintrag. Mit ihr nicht.
#
# EINE AUSNAHME BLEIBT NOETIG, "disable-library-validation": macOS laedt sonst
# nur Bibliotheken mit derselben Entwickler-Kennung, und ohne Konto gibt es
# keine. Die Bibliotheken liegen in der App und sind von derselben Signatur
# versiegelt.
set -euo pipefail
APP=$1
HIER=$(cd "$(dirname "$0")/.." && pwd)
RECHTE=${2:-$HIER/macos/Runner/Release.entitlements}
MIT=$(mktemp -t bitdm-rechte)
trap 'rm -f "$MIT"' EXIT
cp "$RECHTE" "$MIT"
/usr/libexec/PlistBuddy -c "Add :com.apple.security.cs.disable-library-validation bool true" "$MIT"

WER=(-)
BUND="${BITDM_SIGNATUR_BUND:-$HOME/Library/Keychains/bitdm-signatur.keychain-db}"
KENNWORT="${BITDM_SIGNATUR_KENNWORT:-$HOME/BitDM-Zertifikat/kennwort.txt}"
if [ "${BITDM_SIGNATUR:-}" != adhoc ] && [ -f "$BUND" ] && [ -r "$KENNWORT" ]; then
  # UEBER DIE EINGABE, nicht als Argument: das stuende fuer jeden lesbar in der
  # Prozessliste. `printf` ist ein Befehl der Shell selbst.
  printf 'unlock-keychain -p "%s" "%s"\n' "$(sed 's/[\\"]/\\&/g' "$KENNWORT")" "$BUND" | security -i >/dev/null
  ID=$(security find-identity -p codesigning "$BUND" | awk '/"BitDM"/ {print $2; exit}')
  [ -n "$ID" ] && WER=("$ID" --keychain "$BUND")
fi
if [ "${WER[0]}" = - ]; then
  # EINE AUSGELIEFERTE FASSUNG OHNE ZERTIFIKAT liesse jeden Mac neu fragen.
  [ "${BITDM_SIGNATUR:-}" = zertifikat ] && { echo "Zertifikat BitDM nicht gefunden." >&2; exit 7; }
  echo "Signiert ad hoc, ohne Zertifikat." >&2
fi

# Von innen nach aussen: das Siegel der App umfasst das der Bibliotheken.
for f in "$APP"/Contents/Frameworks/*; do
  codesign --force --sign "${WER[@]}" --options runtime --timestamp=none "$f"
done
codesign --force --sign "${WER[@]}" --options runtime --timestamp=none --entitlements "$MIT" "$APP"
codesign --verify --deep --strict "$APP"
