#!/usr/bin/env bash
# bilder_neu.sh: alle Bilder der App neu, fuer die Webseite, die README und F-Droid.
#
#   bash deploy/webseite/bilder_neu.sh                      # zeichnet hier (braucht Flutter)
#   BILD_RECHNER=<ssh-Name> bash deploy/webseite/bilder_neu.sh   # zeichnet dort
#
# Dort arbeitet es in ~/$BILD_ORDNER (Vorgabe: bitdm-bilder) und findet Flutter ueber BILD_PFAD (Vorgabe:
# der Pfad der Gegenstelle); BILD_VOR stellt dem Lauf einen Befehl voran, etwa eine Warteschlange.
# Danach wird die Webseite neu gebaut. Braucht hier Python mit Pillow.
set -euo pipefail
cd "$(dirname "$0")/../.."
ROH=${ROH:-$(mktemp -d)}
if [[ -n "${BILD_RECHNER:-}" ]]; then
  R=$BILD_RECHNER O=${BILD_ORDNER:-bitdm-bilder}
  ssh "$R" "rm -rf ~/$O/roh; mkdir -p ~/$O/secure-messenger"
  tar -c --exclude=app/build --exclude=app/.dart_tool app deploy | ssh "$R" "tar -x -C ~/$O/secure-messenger"
  ssh "$R" "${BILD_PFAD:+export PATH=$BILD_PFAD:\$PATH;} cd ~/$O/secure-messenger/app && flutter pub get >/dev/null && ${BILD_VOR:-} bash ../deploy/webseite/bilder_zeichnen.sh ~/$O/roh"
  ssh "$R" "cd ~/$O/roh && tar -c *.png" | tar -x -C "$ROH"
else
  bash deploy/webseite/bilder_zeichnen.sh "$ROH"
fi
python deploy/webseite/bilder.py "$ROH"
python deploy/webseite_bauen.py
echo "PNG und Uebersicht: $ROH"
