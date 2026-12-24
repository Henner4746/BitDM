#!/usr/bin/env bash
# Die Pakete fuer Mac und iPhone, ohne Apple-Entwicklerkonto.
#
#   tools/apple_paket.sh mac      BitDM-<fassung>-mac.dmg und .zip
#   tools/apple_paket.sh iphone   BitDM-<fassung>-unsigniert.ipa
#
# Ziel: BITDM_AUS, sonst build/apple-paket. Anleitung und was dabei fehlt:
# docs/APPLE.md.
set -euo pipefail
cd "$(dirname "$0")/.."
AUS="${BITDM_AUS:-$PWD/build/apple-paket}"
mkdir -p "$AUS"
V=$(sed -n 's/^version: *\([0-9.]*\)+.*/\1/p' pubspec.yaml)
BAU=$(mktemp -d)
trap 'rm -rf "$BAU"' EXIT

summe() { (cd "$AUS" && shasum -a 256 "$1" | tee "$1.sha256"); }

case "${1:-}" in
mac)
  flutter build macos --release
  ditto build/macos/Build/Products/Release/BitDM.app "$BAU/BitDM/BitDM.app"
  BITDM_SIGNATUR=zertifikat tools/apple_signieren.sh "$BAU/BitDM/BitDM.app"
  # Beide Prozessoren, sonst startet es auf der Haelfte der Macs nicht.
  for f in "$BAU"/BitDM/BitDM.app/Contents/{MacOS/BitDM,Frameworks/libsignal_frb.framework/libsignal_frb,Frameworks/sqlite3.framework/sqlite3}; do
    archs=$(lipo -archs "$f")
    [[ $archs == *arm64* && $archs == *x86_64* ]] || { echo "$f: nur $archs" >&2; exit 1; }
  done
  ditto -c -k --keepParent "$BAU/BitDM/BitDM.app" "$AUS/BitDM-$V-mac.zip"
  ln -s /Applications "$BAU/BitDM/Applications"
  cp apple/ZUERST-LESEN.txt "$BAU/BitDM/Zuerst lesen - Read first.txt"
  rm -f "$AUS/BitDM-$V-mac.dmg"
  hdiutil create -quiet -volname "BitDM $V" -srcfolder "$BAU/BitDM" -format UDZO "$AUS/BitDM-$V-mac.dmg"
  summe "BitDM-$V-mac.zip"
  summe "BitDM-$V-mac.dmg"
  ;;
iphone)
  flutter build ios --release --no-codesign
  mkdir -p "$BAU/Payload"
  ditto build/ios/iphoneos/Runner.app "$BAU/Payload/Runner.app"
  # Wirklich ohne Signatur: die setzt, wer sie auf sein iPhone laedt.
  find "$BAU/Payload" -name _CodeSignature -prune -exec rm -rf {} +
  rm -f "$AUS/BitDM-$V-unsigniert.ipa"
  (cd "$BAU" && zip -qry "$AUS/BitDM-$V-unsigniert.ipa" Payload)
  summe "BitDM-$V-unsigniert.ipa"
  ;;
*)
  echo "mac oder iphone?" >&2
  exit 2
  ;;
esac
