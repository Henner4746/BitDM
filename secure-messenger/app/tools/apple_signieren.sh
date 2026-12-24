#!/usr/bin/env bash
# Signiert eine fertige BitDM.app ohne Apple-Entwicklerkonto ("ad hoc").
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

# Von innen nach aussen: das Siegel der App umfasst das der Bibliotheken.
for f in "$APP"/Contents/Frameworks/*; do
  codesign --force --sign - --options runtime --timestamp=none "$f"
done
codesign --force --sign - --options runtime --timestamp=none --entitlements "$MIT" "$APP"
codesign --verify --deep --strict "$APP"
