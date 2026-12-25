#!/usr/bin/env bash
# install-relay.sh — richtet den BitDM-Relay auf einem Debian/Ubuntu-Server ein.
#
# Laesst sich gefahrlos wiederholen. Aendert nichts an bestehenden Diensten und
# oeffnet KEINEN neuen Port nach aussen.
#
# Die Begruendungen zu den Entscheidungen stehen in README.md — sie sind
# wichtiger als die Befehle hier.
#
#   sudo ./install-relay.sh relay.bitdm.net deine@mail.example
#
# Voraussetzungen:
#   - nginx laeuft, certbot ist da, /var/www/acme existiert
#   - der DNS-Name zeigt auf DIESEN Server, in Cloudflare mit GRAUER Wolke
#   - das Repo liegt unter /opt/bitdm

set -euo pipefail

DOMAIN="${1:?Aufruf: install-relay.sh <domain> <email>}"
EMAIL="${2:?Aufruf: install-relay.sh <domain> <email>}"

REPO=/opt/bitdm
SRC="$REPO/secure-messenger/server"
DEPLOY="$REPO/secure-messenger/deploy"
APP=/opt/bitdm-relay
STATE=/var/lib/bitdm-relay
USER=bitdm-relay
PORT=8465

# Wohin der UnifiedPush-Anstoss geht. Der Client nennt die oeffentliche
# Adresse (https://push.bitdm.net/up...), hinaus geht sie nicht: der Relay
# uebernimmt nur den PFAD und haengt ihn hier an. push.bitdm.net liegt auf
# derselben Maschine, es braucht also keine Tuer nach draussen — siehe
# IPAddressDeny weiter unten.
#
# HIER STEHT ABSICHTLICH KEINE ZAHL. Der Loopback-Port des Push-Servers ist
# nirgends im Repo hinterlegt, und eine geratene Zahl waere ein leerer POST an
# irgendeinen anderen lokalen Dienst. Nachsehen und dann setzen:
#
#   grep -E 'listen-http|base-url' /etc/ntfy/server.yml
#   ss -tlnp | grep -i ntfy
#   curl -si -X POST -d '' http://127.0.0.1:<port>/upProbe     # muss 200 sein
#   BITDM_PUSH_TARGET=http://127.0.0.1:<port> ./install-relay.sh <domain> <mail>
#
# Verlangt der Push-Server einen Token, gehoert der als weitere
# Environment-Zeile in die Unit, nicht in den Quelltext.
#
# Bleibt es leer, verhaelt sich der Relay wie bisher (POST an den Endpunkt
# selbst) — auf dieser Maschine scheitert das an IPAddressDeny, aber seit dem
# 26.07.2026 nicht mehr stumm: im Journal steht dann "Anstoss geht nicht raus".
PUSH_TARGET="${BITDM_PUSH_TARGET:-}"
if [[ -n "$PUSH_TARGET" ]]; then
    PUSH_ENV="Environment=BITDM_PUSH_TARGET=$PUSH_TARGET"
else
    PUSH_ENV="# BITDM_PUSH_TARGET nicht gesetzt — der Anstoss kommt nicht an."
fi

# SPEICHER UND VERBINDUNGEN GEHOEREN ZUSAMMEN (gemessen am 22.12.2026, siehe
# WS_MAX in relay_server.py): mit 512 MiB traegt der Relay 9000 angemeldete
# Verbindungen, bei 10 000 beendet ihn das System, immer wieder. Mehr Speicher
# heisst mehr Verbindungen, deshalb nur EINE Zahl zum Drehen:
#
#   BITDM_SPEICHER_MIB=1024 ./install-relay.sh <domain> <mail>
SPEICHER_MIB="${BITDM_SPEICHER_MIB:-512}"
WS_MAX=$((SPEICHER_MIB * 7500 / 512))
# Jede WebSocket ist ein Dateideskriptor: angemeldete plus Vorraum (1000) plus
# SQLite und Loopback. Nie unter 16384, siehe die Unit.
DATEIEN=$((WS_MAX * 2 > 16384 ? WS_MAX * 2 : 16384))

# Hebt eine Zahl in nginx.conf an, wenn sie fehlt oder kleiner ist. Nie
# herunter: auf derselben Maschine koennen andere Seiten mehr brauchen.
#   hebe_an <datei> <direktive> <mindestwert> <vor|in>
# vor: fehlt sie, kommt sie als eigene Zeile vor den events-Block (Hauptteil),
# in: in den events-Block hinein.
hebe_an() {
    local datei="$1" name="$2" soll="$3" wo="$4" ist
    ist=$(sed -nE "s/^([^#]*[[:space:]{;])?$name[[:space:]]+([0-9]+)[[:space:]]*;.*/\2/p" "$datei" | head -n1)
    if [[ -n "$ist" ]]; then
        if ((ist < soll)); then
            sed -E -i "s/^(([^#]*[[:space:]{;])?$name[[:space:]]+)[0-9]+([[:space:]]*;)/\1$soll\3/" "$datei"
        fi
    elif [[ "$wo" == vor ]]; then
        sed -E -i "0,/^[[:space:]]*events\b/s//$name $soll;\n&/" "$datei"
    else
        sed -E -i "0,/^[[:space:]]*events[[:space:]]*\{/s//&\n    $name $soll;/" "$datei"
    fi
}

[[ $EUID -eq 0 ]] || { echo "Run as root."; exit 1; }
[[ -d "$SRC" ]]   || { echo "Source missing: $SRC"; exit 1; }

# ─────────────────────────── Precondition: is one already running here?
#
# APP, STATE, USER and the service name are FIXED. Only one relay can run per
# machine — which is right for the intended case (someone runs one for
# themselves and their people) and simpler than anything else. But without this
# warning a second run with a DIFFERENT domain takes over the existing relay in
# silence: same service, same nginx config, new name. Every phone pointing at
# the old name loses its connection, and nobody saw it coming.
LAEUFT=$(systemctl show -p FragmentPath --value bitdm-relay 2>/dev/null || true)
if [[ -n $LAEUFT ]]; then
  echo
  echo "!! A BitDM relay is already set up on this machine."
  echo "   This run will point it at $DOMAIN — same service, same directories."
  echo "   Phones pointing at the old name will lose their connection."
  echo
  if [[ -z ${BITDM_TAKE_OVER:-} ]]; then
    read -rp "   Take over the existing relay? (yes/no) [no]: " A </dev/tty || true
    [[ ${A:-no} == yes ]] || { echo "   Stopped. Nothing changed."; exit 1; }
  fi
fi

# ─────────────────────────────────────────────────── Vorbedingung: DNS
if [[ -n ${BITDM_DNS_CHECKED:-} ]]; then
  echo "== DNS already checked by the installer =="
else
echo "== Checking DNS =="
ZIEL=$(dig +short "$DOMAIN" A @1.1.1.1 | head -1)
MEINE=$(curl -s --max-time 8 https://api.ipify.org || true)
echo "   $DOMAIN -> ${ZIEL:-nothing}   (this server: ${MEINE:-unknown})"
if [[ -z "$ZIEL" ]]; then
    echo "   ERROR: no A record. Create one first, with the GREY cloud."
    exit 1
fi
if [[ "$ZIEL" != "$MEINE" ]]; then
    echo "   WARNING: does not point at this server."
    echo "   If the address starts with 104. or 172.67., the Cloudflare"
    echo "   proxy is ON (orange cloud). It has to be off:"
    echo "   otherwise Cloudflare would see, for every connection, who talks"
    echo "   to whom and when — the very thing this app avoids."
    exit 1
fi

# ─────────────────────────────────────────────── Nutzer und Verzeichnisse
fi

echo "== Service user and directories =="
id "$USER" >/dev/null 2>&1 || useradd --system --no-create-home \
    --home-dir /nonexistent --shell /usr/sbin/nologin \
    --comment "BitDM Relay" "$USER"
install -d -o root  -g root  -m 0755 "$APP"
install -d -o "$USER" -g "$USER" -m 0700 "$STATE"

# libsodium wird von xeddsa gebraucht.
dpkg -l | grep -q "^ii  libsodium23" || apt-get install -y libsodium23

# ─────────────────────────────────────────────────────────── Python
echo "== Python environment =="
# fastapi ab 0.163.2 braucht Python >= 3.11 (Snyk-Luecke SNYK-PYTHON-FASTAPI-
# 23787148, 20.12.2026); Ubuntu 22.04 bringt nur 3.10 mit. Dann holt uv ein
# eigenes Python 3.12 nach $APP/python, nicht unter /root, denn der Dienst
# laeuft mit ProtectHome=yes. Ein altes venv unter 3.11 wird beiseitegelegt.
neu_genug='import sys; sys.exit(0 if sys.version_info >= (3, 11) else 1)'
if [[ -d "$APP/venv" ]] && ! "$APP/venv/bin/python" -c "$neu_genug"; then
    mv "$APP/venv" "$APP/venv-alt-$(date +%Y%m%d%H%M)"
fi
if [[ ! -d "$APP/venv" ]]; then
    if python3 -c "$neu_genug"; then
        python3 -m venv "$APP/venv"
    else
        [[ -d "$APP/uv-werkzeug" ]] || python3 -m venv "$APP/uv-werkzeug"
        # Auch uv und pip werden mit Fassung und SHA-256 festgelegt. Ein
        # ausgetauschtes Paket auf PyPI traefe sonst jede Neueinrichtung, bevor
        # die geprueften Relay-Abhaengigkeiten ueberhaupt gelesen werden.
        "$APP/uv-werkzeug/bin/python" -m pip install --quiet --no-input \
            --disable-pip-version-check --only-binary=:all: --require-hashes \
            -r "$DEPLOY/requirements-bootstrap-uv.txt"
        # Genaue Python-Fassung statt "3.12": uv prueft die von ihm geladene
        # CPython-Ausgabe und die Fassung ist auf jedem Bauserver dieselbe.
        UV_PYTHON_INSTALL_DIR="$APP/python" "$APP/uv-werkzeug/bin/uv" python install 3.12.10
        UV_PYTHON_INSTALL_DIR="$APP/python" "$APP/uv-werkzeug/bin/uv" venv --seed --python 3.12.10 "$APP/venv"
    fi
fi
# pip selbst wird nicht "upgegradet", sondern exakt installiert und ebenso
# gegen SHA-256 geprueft. Der alte Bootstrap-Pip ist nur der Startpunkt.
"$APP/venv/bin/python" -m pip install --quiet --no-input \
    --disable-pip-version-check --only-binary=:all: --require-hashes \
    -r "$DEPLOY/requirements-bootstrap-pip.txt"
"$APP/venv/bin/python" -m pip install --quiet --no-input \
    --disable-pip-version-check --require-hashes -r "$SRC/requirements.txt"

# ────────────────────────────────────────────────────────── systemd
echo "== systemd unit =="
cat > /etc/systemd/system/bitdm-relay.service <<UNIT
[Unit]
Description=BitDM Relay (verschluesselte Nachrichtenweiterleitung)
After=network-online.target
Wants=network-online.target

[Service]
Type=exec
User=$USER
Group=$USER
WorkingDirectory=$SRC
Environment=BITDM_DB=$STATE/relay.db
Environment=PYTHONUNBUFFERED=1
Environment=PYTHONDONTWRITEBYTECODE=1
$PUSH_ENV
# Unter welchem Namen die App diesen Relay erreicht: nur dafuer gilt die
# Anmeldung mit Kontext (Audit KR-2, siehe ANMELDUNG_WS_PRAEFIX). Mit
# Onion-Dienst dessen Adresse mit Komma anhaengen.
Environment=BITDM_RELAY_NAMEN=$DOMAIN
# Hoechstens so viele angemeldete Verbindungen; darueber weist der Relay den
# Neuen hoeflich ab, statt am Speicherdeckel fuer alle zu sterben. Gehoert zu
# MemoryMax weiter unten, nie einzeln aendern.
Environment=BITDM_WS_MAX=$WS_MAX

# NUR 127.0.0.1. Niemals 0.0.0.0 — das war am 12.07.2026 auf dieser Maschine
# die Einbruchsursache. Erreichbar ist der Dienst ausschliesslich ueber nginx.
#
# --no-access-log ist entschieden, nicht vergessen: das Zugriffsprotokoll von
# uvicorn schriebe zu jeder Anfrage die IP des Nutzers mit Zeitstempel.
#
# --forwarded-allow-ips: X-Forwarded-For wird nur von nginx auf demselben
# Rechner geglaubt. Sonst koennte jeder seine Herkunft faelschen und die
# Ratenbegrenzung aushebeln.
#
# --ws-max-size: uvicorns Vorgabe sind 16 MiB je WebSocket-Rahmen, und
# client_max_body_size von nginx gilt dafuer NICHT — nach dem Upgrade ist
# nginx ein reiner Tunnel. Ein einziger 16-MiB-Rahmen kostete den Dienst
# gemessen 579 MiB Arbeitsspeicher und 2,1 s blockierten Event-Loop; bei
# MemoryMax=512M wurde er vom cgroup-OOM erschlagen und riss alle
# Verbindungen mit.
# 256 KiB sind grosszuegig: der groesste echte Rahmen ist eine Nachricht mit
# 64 KiB Chiffretext, base64-kodiert also rund 87 KiB. Registrierungen gehen
# ueber HTTP, nicht hierueber.
#
# --ws-per-message-deflate false: KEINE KOMPRESSION auf der WebSocket. Mit ihr
# ist eine echte Quittung (bekannte Adresse, verdichtet sich) kleiner als die
# eines Tarnrahmens (56 zufaellige Zeichen), und wer mitliest, trennt beide an
# der Groesse (QA-Bericht vom 18.11.2026, T3-COVER). Die App bietet seit
# 22.11.2026 keine Kompression mehr an; Browser tun es immer, deshalb muss der
# Relay ablehnen.
ExecStart=$APP/venv/bin/uvicorn relay_server:app \\
    --host 127.0.0.1 --port $PORT \\
    --no-access-log --log-level warning \\
    --proxy-headers --forwarded-allow-ips 127.0.0.1 \\
    --ws-max-size 262144 \\
    --ws-per-message-deflate false \\
    --timeout-keep-alive 75

Restart=on-failure
RestartSec=5s

# ══════ Haertung ══════
# Die wichtigste Zeile ist IPAddressDeny=any weiter unten.
NoNewPrivileges=yes
CapabilityBoundingSet=
AmbientCapabilities=
PrivateUsers=yes

ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=$STATE
PrivateTmp=yes
PrivateDevices=yes
ProtectProc=invisible
ProcSubset=pid

ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectKernelLogs=yes
ProtectControlGroups=yes
ProtectClock=yes
ProtectHostname=yes
RestrictNamespaces=yes
RestrictRealtime=yes
RestrictSUIDSGID=yes
LockPersonality=yes
RemoveIPC=yes

SystemCallArchitectures=native
SystemCallFilter=@system-service
SystemCallFilter=~@privileged @resources @obsolete @debug @mount @swap @reboot @module @raw-io @cpu-emulation

RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX

# HIER. Der Relay ruft niemanden AUSSERHALB DIESER MASCHINE an — kein Update,
# kein Webhook, keine Telemetrie. Wer ihn uebernimmt, sitzt in einem Raum ohne
# Tuer nach draussen: kein Nachladen, kein Miner-Pool, kein Abfliessen.
#
# Die einzige ausgehende Verbindung ist der UnifiedPush-Anstoss, und der
# verlaesst den Rechner nicht: er geht ueber 127.0.0.1 an den Push-Server, der
# hier ohnehin laeuft (BITDM_PUSH_TARGET oben). Deshalb steht hier NICHT die
# oeffentliche IP von push.bitdm.net — die waere eine echte Tuer, und sie
# oeffnete nicht einen Pfad, sondern alle Ports dieser IP; auf derselben
# Maschine haengen zwanzig Domains.
IPAddressDeny=any
IPAddressAllow=localhost

MemoryMax=${SPEICHER_MIB}M
TasksMax=64
# Jede WebSocket ist ein Dateideskriptor. 4096 reichten fuer die Nutzer, aber
# nicht fuer eine Flut im Vorraum (bis BITDM_WS_PREAUTH_MAX = 1000) PLUS die
# angemeldeten Verbindungen PLUS SQLite und Loopback — am Deckel scheiterte
# dann accept() fuer alle, statt dass der Relay selbst ordentlich abweist.
LimitNOFILE=$DATEIEN
LimitCORE=0
UMask=0077

[Install]
WantedBy=multi-user.target
UNIT

# ──────────────────────────────────────────────────────────── nginx
echo "== nginx =="
# WIE VIELE VERBINDUNGEN NGINX SELBST HAELT. Debian und Ubuntu liefern 768 je
# Arbeitsprozess, und jede WebSocket zaehlt doppelt (zur App und zum Relay): bei
# rund 380 verbundenen Apps je Prozess war Schluss, nginx wies alles Weitere ab,
# auch die anderen Seiten auf derselben Maschine, und der Relay stand unbenutzt
# daneben. 16384 je Prozess tragen WS_MAX auch dann, wenn nur einer laeuft; das
# kostet je Prozess rund 7 MiB. nginx.conf gehoert allen Seiten hier, deshalb
# mit Rueckweg: gefaellt sie nginx danach nicht, kommt die alte zurueck.
NGINX_CONF=/etc/nginx/nginx.conf
VORHER=$(mktemp)
cp -p "$NGINX_CONF" "$VORHER"
hebe_an "$NGINX_CONF" worker_connections   "$DATEIEN"         in
hebe_an "$NGINX_CONF" worker_rlimit_nofile "$((DATEIEN * 2))" vor
if nginx -t; then
    # Nur wenn sich etwas geaendert hat: sonst laege nach dem zweiten Lauf die
    # schon angehobene Fassung als "alte" daneben.
    cmp -s "$VORHER" "$NGINX_CONF" || cp -p "$VORHER" "$NGINX_CONF.vor-bitdm"
else
    cp -p "$VORHER" "$NGINX_CONF"
    echo "[!] nginx.conf nicht geaendert: worker_connections und" \
         "worker_rlimit_nofile bitte von Hand auf $DATEIEN bzw. $((DATEIEN * 2)) setzen" >&2
fi
rm -f "$VORHER"

cat > /etc/nginx/conf.d/bitdm-relay-limits.conf <<'LIM'
# Absichtlich WEIT. Die eigentliche Verteidigung sitzt im Relay und greift je
# ZIELADRESSE statt je Herkunft — das wirkt auch, wenn der Angreifer die IP
# wechselt. Ein enges Limit hier wuerde stattdessen ganze Mobilfunknetze
# aussperren (Carrier-Grade-NAT) und die elegante Loesung des Relays aushebeln,
# der bei einem Drain-Versuch das Bundle OHNE Einmalschluessel liefert statt
# abzuweisen. Gemessen: bei 20 r/s fielen 8 von 40 echten Anfragen durch.
#
# IPv6 JE /64 (seit 25.09.2026). Ein Anschluss bekommt mindestens ein /64, und
# jede Adresse darin ist frei waehlbar — je voller Adresse gezaehlt war das Limit
# fuer IPv6 praktisch abgeschaltet. Die map schneidet die ersten vier Gruppen
# heraus; steht ein "::" schon in den ersten vier, sind die fehlenden Gruppen
# (fast immer) Nullen. Der seltene Fall, dass "::" dort nur EINE Gruppe
# verschluckt, legt zwei /64 zusammen — das trifft hoechstens den, der so
# adressiert, und ist nie grosszuegiger als vorher. IPv4 bleibt je Adresse.
map $remote_addr $bitdm_limit_key {
    "~*^([0-9a-f]{1,4}:[0-9a-f]{1,4}:[0-9a-f]{1,4}:[0-9a-f]{1,4}):"  $1;
    "~*^([0-9a-f]{1,4}:[0-9a-f]{1,4}:[0-9a-f]{1,4})::"               $1:0;
    "~*^([0-9a-f]{1,4}:[0-9a-f]{1,4})::"                             $1:0:0;
    "~*^([0-9a-f]{1,4})::"                                           $1:0:0:0;
    default $binary_remote_addr;
}
# NEUE ZONENNAMEN (…64), nicht die alten mit neuem Schluessel: nginx verweigert
# beim reload eine bestehende Zone, deren Schluessel sich geaendert hat
# ("uses the ... key while previously it used ..."), und `nginx -t` merkt das
# NICHT vorher — der reload scheitert dann erst im laufenden Betrieb.
limit_req_zone  $bitdm_limit_key zone=bitdm_relay_req64:10m rate=100r/s;
limit_conn_zone $bitdm_limit_key zone=bitdm_relay_conn64:10m;
limit_req_status  429;
limit_conn_status 429;
LIM

cat > /etc/nginx/snippets/bitdm-relay-proxy.conf <<'SNIP'
# X-Forwarded-For wird ERSETZT, nicht ergaenzt. Mit
# $proxy_add_x_forwarded_for koennte ein Client selbst eine Kopfzeile
# mitschicken und der Ratenbegrenzung eine fremde Herkunft vorspielen.
proxy_set_header Host              $host;
proxy_set_header X-Forwarded-For   $remote_addr;
proxy_set_header X-Forwarded-Proto $scheme;
proxy_set_header X-Real-IP         $remote_addr;
# LEEREN, nicht weglassen: der Relay nimmt fuer Anfragen mit
# "X-BitDM-Onion: 1" die Bremse je IP heraus (Onion-Weg, siehe
# deploy/onion/). Ohne diese Zeile reichte nginx eine vom Client mitgeschickte
# Kopfzeile unveraendert durch. Der Relay prueft zusaetzlich die Herkunft —
# das hier ist die erste der beiden Sicherungen.
proxy_set_header X-BitDM-Onion     "";
# Dasselbe fuer die Tor-Circuit-Kennung (seit 14.10.2026). Der Relay liest sie
# nur auf dem Onion-Weg; leer ist sie trotzdem, aus demselben Grund.
proxy_set_header X-BitDM-Kreis     "";
proxy_http_version 1.1;
proxy_read_timeout 30s;
proxy_connect_timeout 5s;
SNIP

# Schritt 1: nur HTTP, damit certbot pruefen kann.
cat > /etc/nginx/sites-available/$DOMAIN <<CONF
server {
    listen 80;
    listen [::]:80;
    server_name $DOMAIN;
    location /.well-known/acme-challenge/ { root /var/www/acme; }
    location / { return 301 https://$DOMAIN\$request_uri; }
}
CONF
ln -sfn /etc/nginx/sites-available/$DOMAIN /etc/nginx/sites-enabled/$DOMAIN
nginx -t && systemctl reload nginx

if [[ ! -d /etc/letsencrypt/live/$DOMAIN ]]; then
    certbot certonly --webroot -w /var/www/acme -d "$DOMAIN" \
        --non-interactive --agree-tos --email "$EMAIL" --no-eff-email
fi

# Schritt 2: die richtige Konfiguration.
cat > /etc/nginx/sites-available/$DOMAIN <<CONF
# $DOMAIN — Weiterleitung verschluesselter Umschlaege.
# Der Dienst dahinter lauscht nur auf 127.0.0.1:$PORT.
#
# GRAUE WOLKE IN CLOUDFLARE — sonst saehe Cloudflare zu jeder Verbindung, wer
# wann mit wem spricht.

server {
    listen 80;
    listen [::]:80;
    server_name $DOMAIN;
    location /.well-known/acme-challenge/ { root /var/www/acme; }
    location / { return 301 https://$DOMAIN\$request_uri; }
}

server {
    # 'listen ... http2' statt 'http2 on' — letzteres gibt es erst ab
    # nginx 1.25, hier laeuft 1.18.
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name $DOMAIN;

    ssl_certificate     /etc/letsencrypt/live/$DOMAIN/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/$DOMAIN/privkey.pem;
    include /etc/letsencrypt/options-ssl-nginx.conf;
    ssl_dhparam /etc/letsencrypt/ssl-dhparams.pem;

    # KEIN Zugriffsprotokoll. Der Pfad /prekey/<adresse> enthaelt die Adresse
    # des GESPRAECHSPARTNERS — ein Protokoll waere eine fortlaufende Liste,
    # wer wann mit wem Kontakt aufgenommen hat.
    access_log off;
    # crit und nicht warn (seit 25.09.2026). Auf Stufe "error" schreibt nginx
    # bei jedem Fehler des Upstreams (502/504) und bei jeder Abweisung durch
    # limit_req die Client-IP UND die Anfragezeile mit — bei /prekey/<adresse>
    # also genau die Liste "wer fragte wann nach wem", die access_log off
    # verhindern soll. Zum Fehlersuchen voruebergehend auf warn stellen und
    # danach das Protokoll loeschen.
    error_log  /var/log/nginx/$DOMAIN.error.log crit;

    server_tokens off;
    client_max_body_size 256k;
    client_body_timeout  20s;
    client_header_timeout 20s;
    limit_conn bitdm_relay_conn64 128;

    # Fehler als JSON. Der Client erwartet ueberall JSON und stolperte sonst
    # ueber eine HTML-Seite. "code" und "retry_after" heissen wie beim Relay
    # (Absage in relay_server.py), damit die App nginx' Bremse genauso erklaert.
    # Im Rumpf und nicht als Kopfzeile: ein add_header in einer location
    # loescht alle, die der server-Block setzt.
    # "@" OHNE Backslash, siehe @relay_weg darunter: bis 22.12.2026 stand er
    # hier, und die App bekam statt dieser Antwort nginx' eigene Seite.
    error_page 429 = @zu_schnell;
    location @zu_schnell {
        default_type application/json;
        return 429 '{"detail":"zu viele Anfragen","code":"gebremst","retry_after":5}';
    }
    # nginx' EIGENE 502/504 (Relay steht oder antwortet nicht) ebenfalls als
    # JSON. Eine 503 des Relays selbst (Speicherdach) geht unveraendert durch —
    # error_page greift ohne proxy_intercept_errors nur fuer nginx' eigene.
    # "@" OHNE Backslash: in diesem Heredoc (<<CONF, ungequotet) bleibt ein
    # Backslash vor "@" stehen, und nginx liest "\@..." als gewoehnlichen Pfad
    # statt als benannte location.
    error_page 502 504 = @relay_weg;
    location @relay_weg {
        default_type application/json;
        return 503 '{"detail":"Relay voruebergehend nicht erreichbar"}';
    }

    add_header X-Content-Type-Options "nosniff"     always;
    add_header Referrer-Policy        "no-referrer" always;
    add_header X-Frame-Options        "DENY"        always;
    # HSTS wie auf relay.bitdm.net (dort seit 25.09.2026). Die App spricht
    # ohnehin nur https/wss; das hier haelt auch einen Browser davon ab, sich
    # einmal per http umleiten zu lassen. Fehlte bis 14.10.2026 in dieser
    # Vorlage (Pruefung vom 14.10.2026, N5). KEIN add_header in den locations
    # darunter — ein einziges dort loescht alle hier oben.
    add_header Strict-Transport-Security "max-age=31536000" always;

    location = /ws {
        limit_req zone=bitdm_relay_req64 burst=100 nodelay;
        proxy_pass http://127.0.0.1:$PORT;
        proxy_http_version 1.1;
        proxy_set_header Upgrade    \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host       \$host;
        proxy_set_header X-Forwarded-For   \$remote_addr;
        proxy_set_header X-Forwarded-Proto \$scheme;
        # Diese location bindet den Schnipsel nicht ein — also auch hier leeren.
        proxy_set_header X-BitDM-Onion     "";
        proxy_set_header X-BitDM-Kreis     "";
        # Eine ruhende Verbindung darf nicht nach 60 s abgeraeumt werden —
        # staendiges Neuverbinden kostet auf einem Telefon Akku.
        proxy_read_timeout  1h;
        proxy_send_timeout  1h;
        proxy_buffering     off;
    }

    location = /register/challenge { limit_req zone=bitdm_relay_req64 burst=100 nodelay; proxy_pass http://127.0.0.1:$PORT; include /etc/nginx/snippets/bitdm-relay-proxy.conf; }
    location = /register           { limit_req zone=bitdm_relay_req64 burst=100 nodelay; proxy_pass http://127.0.0.1:$PORT; include /etc/nginx/snippets/bitdm-relay-proxy.conf; }
    location ^~ /prekey/           { limit_req zone=bitdm_relay_req64 burst=200 nodelay; proxy_pass http://127.0.0.1:$PORT; include /etc/nginx/snippets/bitdm-relay-proxy.conf; }
    # Seit 2.0.0: Geraeteliste, Beitritt und Beitritte. Ohne diese Zeile bekam
    # jede 2.0.0-App hier 404 und konnte ihre Geraeteliste nicht anlegen
    # (auf relay.bitdm.net am 18.10.2026 vor der Freigabe bemerkt).
    location ^~ /geraeteliste      { limit_req zone=bitdm_relay_req64 burst=100 nodelay; proxy_pass http://127.0.0.1:$PORT; include /etc/nginx/snippets/bitdm-relay-proxy.conf; }

    # /health verraet Nutzerzahl und wie viele gerade online sind. Auch das
    # ist eine Angabe, die niemanden ausser dem Betreiber etwas angeht.
    location = /health {
        allow 127.0.0.1; allow ::1; deny all;
        proxy_pass http://127.0.0.1:$PORT;
        include /etc/nginx/snippets/bitdm-relay-proxy.conf;
    }

    location / { return 404; }
}
CONF

# ─────────────────────────────── nginx nach Zertifikatserneuerung neu laden
# Ohne diesen Hook liefert nginx nach jeder Erneuerung weiter das ALTE
# Zertifikat aus — fuer alle Domains des Servers.
cat > /etc/letsencrypt/renewal-hooks/deploy/reload-nginx.sh <<'HOOK'
#!/bin/sh
set -eu
if ! nginx -t >/dev/null 2>&1; then
    echo "nginx configuration is broken — NOT reloading" >&2
    exit 1
fi
systemctl reload nginx
HOOK
chmod 0755 /etc/letsencrypt/renewal-hooks/deploy/reload-nginx.sh

cat > /etc/logrotate.d/bitdm-relay <<ROT
/var/log/nginx/$DOMAIN.error.log {
    weekly
    rotate 4
    missingok
    notifempty
    compress
    delaycompress
    create 0640 www-data adm
    sharedscripts
    postrotate
        [ -f /run/nginx.pid ] && kill -USR1 "\$(cat /run/nginx.pid)"
    endscript
}
ROT

# ─────────────────────────────────────────────── Backup: bewusst auslassen
if [[ -f /etc/vps-backup/excludes.txt ]] && ! grep -q "$STATE" /etc/vps-backup/excludes.txt; then
    cat >> /etc/vps-backup/excludes.txt <<EXC

# BitDM-Relay: BEWUSST nicht sichern. Er loescht Umschlaege nach 14 Tagen
# selbst; eine Sicherung wuerde genau das aufbewahren, was er vergessen soll —
# wer wann mit wem Kontakt hatte. Er ist als wegwerfbar entworfen.
$STATE
EXC
fi

# ────────────────────────────────────────────────────────── starten
systemctl daemon-reload
systemctl enable --now bitdm-relay
nginx -t && systemctl reload nginx
sleep 3

# ────────────────────────────────────────────────────────── pruefen
echo
echo "════════════════ Acceptance ════════════════"
p() { printf "%-38s " "$1"; }
p "service running";           systemctl is-active bitdm-relay
p "starts after reboot";     systemctl is-enabled bitdm-relay
p "listens on loopback only";       ss -tlnH "( sport = :$PORT )" | grep -q "127.0.0.1:$PORT" && echo yes || echo NO
p "connections: relay / nginx worker"; echo "$WS_MAX / $(sed -nE 's/^[^#]*worker_connections[[:space:]]+([0-9]+).*/\1/p' "$NGINX_CONF" | head -n1)"
p "unprivileged user"; ps -o user= -p "$(systemctl show -p MainPID --value bitdm-relay)"
p "no port opened";       ufw status 2>/dev/null | grep -q "$PORT" && echo "NO!" || echo yes
p "hardening score";           systemd-analyze security bitdm-relay 2>/dev/null | tail -1 | grep -oE "[0-9.]+ [A-Z]+"
p "/health blocked";        curl -s -o /dev/null -w "%{http_code}\n" --max-time 8 "https://$DOMAIN/health"
p "unknown path";        curl -s -o /dev/null -w "%{http_code}\n" --max-time 8 "https://$DOMAIN/admin"
p "push target";            echo "${PUSH_TARGET:-NOT SET (push will not arrive)}"
echo
echo "Full test (through nginx, TLS and WebSocket):"
echo "  cd $SRC && BITDM_TEST_BASE=https://$DOMAIN $APP/venv/bin/python test_relay.py"
echo
echo "Push now reports itself when it fails to arrive. This line must stay"
echo "EMPTY in normal operation:"
echo "  journalctl -u bitdm-relay --since -24h | grep 'Anstoss geht nicht raus'"
