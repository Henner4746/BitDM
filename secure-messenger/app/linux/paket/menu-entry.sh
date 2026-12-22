#!/bin/sh
# menu-entry.sh — BitDM ins Anwendungsmenue / add BitDM to the application menu
#
#   ./menu-entry.sh            eintragen / add
#   ./menu-entry.sh --remove   austragen / remove
#
# Schreibt nur in deinen Benutzerordner (~/.local/share), ohne sudo:
#   applications/com.bitdm.bitdm.desktop
#   icons/hicolor/256x256/apps/com.bitdm.bitdm.png
# Mit dem Eintrag oeffnen auch Einladungslinks (bitdm://add/…) BitDM. Verschiebst
# du den Programmordner, das Skript noch einmal starten. Deine Nachrichten
# liegen woanders und werden hier nie angefasst.
set -eu

KENNUNG=com.bitdm.bitdm
HIER=$(CDPATH='' cd -- "$(dirname -- "$(readlink -f -- "$0")")" && pwd -P)
DATEN=${XDG_DATA_HOME:-$HOME/.local/share}
EINTRAG=$DATEN/applications/$KENNUNG.desktop
SYMBOL=$DATEN/icons/hicolor/256x256/apps/$KENNUNG.png

case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in
  de*) sag() { printf '%s\n' "$1"; } ;;
  *)   sag() { printf '%s\n' "$2"; } ;;
esac

if [ "$(id -u)" -eq 0 ]; then
  sag 'Bitte ohne sudo starten: der Eintrag gehört in deinen eigenen Benutzerordner.' \
      'Please run this without sudo: the entry belongs in your own home folder.' >&2
  exit 1
fi

# Damit das Menue und die Links den neuen Stand sofort kennen. Fehlt das
# Werkzeug, merkt es der Desktop spaetestens beim naechsten Anmelden.
frische_auf() {
  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q "$DATEN/applications" || true
  fi
}

if [ "${1:-}" = --remove ]; then
  rm -f -- "$EINTRAG" "$SYMBOL"
  frische_auf
  sag 'BitDM steht nicht mehr im Menü. Programm und Nachrichten sind noch da.' \
      'BitDM is no longer in the menu. The program and your messages are still there.'
  exit 0
fi

if [ ! -x "$HIER/bitdm" ]; then
  sag "Neben diesem Skript liegt kein BitDM ($HIER/bitdm)." \
      "There is no BitDM next to this script ($HIER/bitdm)." >&2
  exit 1
fi

# Anfuehrungszeichen NUR, WENN DER PFAD SIE BRAUCHT: ohne GNOME oder KDE (i3,
# Sway, Openbox) versteht xdg-open sie nicht, und kein Link ginge auf. In
# ihnen brauchen \ " ` $ einen Schraegstrich davor, ein % wird verdoppelt, und
# als Wert der Datei jeder Schraegstrich noch einmal (Desktop Entry
# Specification, "The Exec key").
case $HIER in
  *[!A-Za-z0-9/._+-]*)
    exec_pfad=\"$(printf '%s' "$HIER/bitdm" | sed -e 's/[\\"`$]/\\&/g' -e 's/\\/\\\\/g' -e 's/%/%%/g')\" ;;
  *) exec_pfad=$HIER/bitdm ;;
esac
try_pfad=$(printf '%s' "$HIER/bitdm" | sed -e 's/\\/\\\\/g')

mkdir -p -- "$(dirname -- "$EINTRAG")" "$(dirname -- "$SYMBOL")"
cp -- "$HIER/data/bitdm.png" "$SYMBOL"
{
  # TryExec: ist der Programmordner weg, verschwindet auch der Eintrag.
  grep -v '^Exec=' "$HIER/$KENNUNG.desktop"
  printf 'Exec=%s %%u\n' "$exec_pfad"
  printf 'TryExec=%s\n' "$try_pfad"
} > "$EINTRAG"
chmod 644 "$EINTRAG" "$SYMBOL"
frische_auf

sag 'BitDM steht jetzt im Menü. Austragen: ./menu-entry.sh --remove' \
    'BitDM is now in your menu. To remove it: ./menu-entry.sh --remove'
