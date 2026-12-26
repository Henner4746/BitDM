#!/usr/bin/env bash
# Loeschen unter Linux mit einem echten Schluesselbund: offen, gesperrt und ohne
# Antwort, jeweils mit Beenden mittendrin und Neustart.
#
# Fuehrt das echte Programm ueber test_manuell/linux_loeschen.dart (dort steht der
# Bau). Eigener Bildschirm, eigener Sitzungsbus, eigenes HOME: der eigene
# Schluesselbund bleibt unberuehrt.
#
# Braucht: Xvfb, openbox, dbus-run-session, dbus-monitor, gnome-keyring, gcr, xdotool,
# xwininfo, secret-tool, gdbus, python3; fuer Bilder ImageMagick.
#   tools/linux_loeschen_lauf.sh <bundle>/bitdm [Ordner fuer Bilder]
set -u
if [ "${1:-}" != --drin ]; then
  PROG=$(readlink -f "$1"); BILDER=${2:-}
  export PROBE_WURZEL; PROBE_WURZEL=$(mktemp -d); export PROG BILDER
  Xvfb :77 -screen 0 1280x800x24 -nolisten tcp >/dev/null 2>&1 & X=$!
  trap 'kill $X 2>/dev/null; rm -rf "$PROBE_WURZEL"' EXIT
  sleep 1; export DISPLAY=:77 LANG=C.UTF-8 LIBGL_ALWAYS_SOFTWARE=1 GDK_BACKEND=x11
  export HOME=$PROBE_WURZEL XDG_DATA_HOME=$PROBE_WURZEL/daten XDG_RUNTIME_DIR=$PROBE_WURZEL/lauf
  mkdir -p "$XDG_DATA_HOME" "$XDG_RUNTIME_DIR"; chmod 700 "$XDG_RUNTIME_DIR"
  dbus-run-session -- "$0" --drin; exit $?
fi

BUND=probe
FEHLER=0
export BITDM_PROBE=$PROBE_WURZEL/probe
ORDNER=$XDG_DATA_HOME/com.bitdm.bitdm
mkdir -p "$BITDM_PROBE"
dbus-update-activation-environment DISPLAY HOME XDG_DATA_HOME XDG_RUNTIME_DIR 2>/dev/null
openbox >/dev/null 2>&1 &
# Jede Nachfrage des Schluesselbunds laeuft ueber diesen Aufruf.
dbus-monitor --session "interface='org.freedesktop.Secret.Prompt',member='Prompt'" > "$PROBE_WURZEL/nachfragen" 2>/dev/null &

pruefe() { # <Text> <Bedingung...>
  if "${@:2}"; then echo "  ok      $1"; else echo "  FEHLER  $1"; FEHLER=$((FEHLER+1)); fi
}
nachfragen() { grep -c "member=Prompt" "$PROBE_WURZEL/nachfragen"; }
bund_an() { printf %s "$BUND" | gnome-keyring-daemon --unlock --components=secrets >/dev/null 2>&1; sleep 1; }
bund_pid() { pgrep -f "gnome-keyring-daemon --unlock" | head -1; }
bund_frisch() {
  pkill -CONT gnome-keyring-d; pkill -9 gnome-keyring-d; pkill gcr-prompter; sleep .5
  rm -rf "$XDG_DATA_HOME/keyrings" "$ORDNER"; bund_an
}
bund_neu() { pkill -CONT gnome-keyring-d; pkill -9 gnome-keyring-d; sleep .5; bund_an; }
sperre_bund() { gdbus call --session --dest org.freedesktop.secrets --object-path /org/freedesktop/secrets \
  --method org.freedesktop.Secret.Service.Lock "['/org/freedesktop/secrets/collection/login']" >/dev/null; }
eintrag() { timeout 5 secret-tool search --all account com.bitdm.bitdm.secureStorage 2>&1 | grep -c "^label"; }
hat_eintrag() { [ "$(eintrag)" != 0 ]; }
kein_eintrag() { [ "$(eintrag)" = 0 ]; }
start() { rm -f "$BITDM_PROBE"/*; "$PROG" >> "$PROBE_WURZEL/bitdm.log" 2>&1 & APP=$!; }
ende() { kill -9 $APP 2>/dev/null; wait $APP 2>/dev/null; }
tu() { # Antwort auf stdout; leer nach 60 s
  rm -f "$BITDM_PROBE/antwort"; echo "$*" > "$BITDM_PROBE/befehl.neu"; mv "$BITDM_PROBE/befehl.neu" "$BITDM_PROBE/befehl"
  for _ in $(seq 1200); do [ -f "$BITDM_PROBE/antwort" ] && { cat "$BITDM_PROBE/antwort"; return; }; sleep .05; done
}
wert() { python3 -c 'import json,sys; print(json.dumps((json.loads(sys.argv[1] or "null") or {}).get(sys.argv[2])))' "$1" "$2"; }
warte() { # <Feld> <Wert> [Sekunden]
  for _ in $(seq $(( ${3:-40} * 5 ))); do S=$(tu stand); [ "$(wert "$S" "$1")" = "$2" ] && return 0; sleep .2; done; return 1
}
bild() { [ -n "$BILDER" ] && import -window root "$BILDER/$1.png"; true; }
# fenster.ini (Groesse und Ort des Fensters) legt auch ein frisches BitDM an.
dateien() { find "$ORDNER" -type f ! -name "*.sperre" ! -name fenster.ini -printf "%P\n" 2>/dev/null | sort; }
nur_vermerk() { dateien | grep -qxE "rest-[0-9a-f]{8}" && [ "$(dateien | wc -l)" = 1 ]; }
nichts_da() { [ -z "$(dateien)" ]; }
wie_neu() { # der erste Bildschirm auf Englisch, ohne ein Wort von frueher
  S=$(tu stand); python3 - "$S" <<'PY'
import json,sys
s=json.loads(sys.argv[1]); t=" ".join(s["text"]).lower()
gut=s["bereit"] and not(s["identitaet"] or s["gesperrt"] or s["speicherZu"] or s["alteDaten"]) and s["thema"]!="papier" \
    and "create identity" in t and not any(w in t for w in("delet","encrypted messages","keyring","failed"))
if not gut: print("         ",json.dumps(s,ensure_ascii=False)[:700])
sys.exit(not gut)
PY
}
panik() { tu fokus >/dev/null; xdotool search --name '^BitDM$' windowfocus >/dev/null 2>&1; sleep .3; tu null >/dev/null; xdotool type --delay 15 "weg damit"; xdotool key Return; }
fluessig() { [ "$(wert "$(tu stand)" luecke)" -lt "${1:-900}" ]; }
vorbereitet() { # frische Identitaet mit allem, danach beendet
  bund_frisch; start; warte bereit true || echo "  FEHLER  BitDM startet nicht"
  tu anlegen "$1" | grep -o '"fehler.*'; sleep 1; ende
  mkdir -p "$ORDNER/anhaenge"; echo klartext > "$ORDNER/anhaenge/alt"
  cp -a "$ORDNER" "$PROBE_WURZEL/kopie"
}
stelle() { case $1 in gesperrt) sperre_bund;; stumm) kill -STOP "$(bund_pid)";; esac; }
kein_neues_fenster() { [ "$(nachfragen)" = "$N" ] && ! pgrep gcr-prompter >/dev/null; }

for lage in offen gesperrt stumm; do
  echo "== Panik-Wort, Schluesselbund $lage"
  rm -rf "$PROBE_WURZEL/kopie"; vorbereitet sperre; pruefe "Voraussetzung: Eintrag da" hat_eintrag
  start; warte gesperrt true; N=$(nachfragen); stelle $lage
  VON=$(date +%s%N); panik; warte identitaet false 60; BIS=$(date +%s%N)
  echo "          Startseite nach $(( (BIS-VON)/1000000 )) ms, laengster Stillstand $(wert "$S" luecke) ms"
  sleep 1; bild "panik-$lage"
  pruefe "sieht aus wie frisch installiert" wie_neu
  pruefe "die Oberflaeche stand nie" fluessig
  pruefe "keine Nachfrage des Systems" kein_neues_fenster
  if [ $lage = offen ]; then pruefe "keine Datei mehr da" nichts_da; pruefe "kein Eintrag mehr" kein_eintrag
  else pruefe "nur der Vermerk liegt noch da" nur_vermerk; fi

  echo "   beendet und neu gestartet"
  ende; start; warte bereit true 20; bild "neustart-$lage"
  pruefe "sieht aus wie frisch installiert" wie_neu
  pruefe "keine Nachfrage des Systems" kein_neues_fenster
  if [ $lage != offen ]; then
    if [ $lage = stumm ]; then kill -CONT "$(bund_pid)"; else bund_neu; fi
    for _ in $(seq 80); do nichts_da && break; sleep 1; done
    pruefe "Schluesselbund wieder offen: der Eintrag ging von selbst" kein_eintrag
    pruefe "und der Vermerk mit ihm" nichts_da
  fi
  ende

  echo "   mittendrin beendet (sobald der Vermerk liegt)"
  rm -rf "$PROBE_WURZEL/kopie"; vorbereitet sperre
  start; warte gesperrt true; N=$(nachfragen); stelle $lage; panik
  for _ in $(seq 6000); do ls "$ORDNER" | grep -q "^rest-" && break; done
  ende; echo "          noch da: $(dateien | tr '\n' ' ')"
  # Der fruehste Abbruch: nur der Vermerk liegt schon, sonst ist alles noch da.
  VERMERK=$(find "$ORDNER" -name "rest-*")
  if [ -n "$VERMERK" ]; then cp -a "$PROBE_WURZEL/kopie/." "$ORDNER/"; fi
  start; warte bereit true 20
  pruefe "sieht aus wie frisch installiert" wie_neu
  pruefe "keine Nachfrage des Systems" kein_neues_fenster
  if [ $lage = offen ]; then pruefe "keine Datei mehr da" nichts_da; pruefe "kein Eintrag mehr" kein_eintrag
  else pruefe "nur der Vermerk liegt noch da" nur_vermerk; fi
  pkill -CONT gnome-keyring-d; ende
done

echo "== Fernloeschung ohne App-Sperre, Schluesselbund gesperrt"
rm -rf "$PROBE_WURZEL/kopie"; vorbereitet ohne; start; warte identitaet true; tu fern 25 >/dev/null
sleep 1; ende; start; warte identitaet true  # erst der Start stellt den Wecker
sperre_bund; N=$(nachfragen); tu null >/dev/null; warte identitaet false 60; sleep 1
pruefe "sieht aus wie frisch installiert" wie_neu
pruefe "die Oberflaeche stand nie" fluessig
pruefe "keine Nachfrage des Systems" kein_neues_fenster
pruefe "nur der Vermerk liegt noch da" nur_vermerk
ende; start; warte bereit true 20
pruefe "nach dem Neustart auch, die alte Identitaet kommt nicht wieder" wie_neu
bund_neu; tu anlegen ohne | grep -o '"fehler.*'
pruefe "neue Identitaet angelegt" warte identitaet true 10
pruefe "ohne Vermerk" test -z "$(dateien | grep '^rest-')"
ende; start; pruefe "sie ist nach dem Neustart noch da" warte identitaet true 20; ende

echo "== Alles loeschen ueber den Knopf, Schluesselbund gesperrt, Nachfrage abgelehnt"
rm -rf "$PROBE_WURZEL/kopie"; vorbereitet ohne; start; warte identitaet true; sperre_bund; N=$(nachfragen)
klick() { # <Text>
  P=$(tu wo "$1"); [ "$P" = null ] && { echo "  FEHLER  '$1' nicht gefunden"; return 1; }
  W=$(xdotool search --name '^BitDM$' | tail -1)
  X0=$(xwininfo -id "$W" | awk '/Absolute upper-left X/{print $4}'); Y0=$(xwininfo -id "$W" | awk '/Absolute upper-left Y/{print $4}')
  read -r A B < <(echo "$P" | tr -d '[]' | tr ',' ' '); xdotool mousemove $((X0+A)) $((Y0+B)) click 1; sleep 1; }
sleep 2; klick settings; klick "panic mode"; tu null >/dev/null; klick delete
sleep 2; bild knopf-nachfrage
pruefe "hier fragt das System" test "$(nachfragen)" -gt "$N"
pruefe "die Dateien sind schon weg" nur_vermerk
pruefe "und BitDM laeuft weiter" fluessig
W=$(xwininfo -root -tree | grep -i "unlock\|prompter" | grep -o "0x[0-9a-f]*" | head -1)
[ -n "$W" ] && xdotool windowfocus "$W" 2>/dev/null; xdotool key Escape; sleep 3; bild knopf-danach
tu stand | grep -q "Only the BitDM entry in your keyring"; pruefe "BitDM sagt, was noch offen ist" test $? = 0
bund_neu; for _ in $(seq 60); do nichts_da && break; sleep 1; done
pruefe "Schluesselbund offen: der Eintrag ging von selbst" kein_eintrag
ende

echo "== Passwort geaendert: das neue gilt sofort"
rm -rf "$PROBE_WURZEL/kopie"; vorbereitet sperre; start; warte gesperrt true
pruefe "als Nachweis angenommen" test "$(tu wechsel)" = true
ende
echo; echo "Fehler: $FEHLER"; [ $FEHLER = 0 ]
