# Web-Fassung unter bitdm.net/app/

Stand 25.09.2026 (1.8.0). Abgeschrieben vom laufenden Server, damit die
Einstellungen nicht nur dort liegen.

## Bauen

    cd app
    flutter build web --release --base-href /app/ --no-web-resources-cdn
    bash tool/schrift/web_schriften.sh build/web/fontfallback
    tar -C build/web -czf ../releases/bitdm-web-1.8.0.tar.gz .

`--no-web-resources-cdn` ist Pflicht: ohne lädt Flutter CanvasKit von
gstatic.com, und die CSP unten verbietet das (zu Recht).

`web_schriften.sh` legt die Schriften dazu, die nicht im Repo liegen
(Chinesisch, Japanisch, Koreanisch, seltene; 18 MB, geprüft gegen
`fontfallback/SHA256SUMS`). Ohne diesen Schritt bleiben solche Nachrichten
Kästchen. Das Archiv wird dadurch rund 38 statt 20 MB groß; der Browser lädt
davon nur, was gerade gebraucht wird (`app/web/fontfallback/README.md`).

### Seit 2.0.0: libsignal als WASM

Der Build-Hook des Pakets `libsignal` legt beim Web-Bau `app/web/pkg/` an
(`libsignal_frb.js`, `libsignal_frb_bg.wasm`, `.wasm-version` = Crate-Fassung
7.0.0) und Flutter kopiert sie nach `build/web/pkg/`. Der Ordner steht in
`.gitignore`. Die Prüfsumme, gegen die der Hook prüft, liegt im selben
GitHub-Release wie die Dateien; das fängt kaputte Downloads ab, aber kein
ausgetauschtes Release. Darum vor dem Packen gegen diese Werte prüfen
(Paket libsignal 8.0.0, Dateien aus dem Release `libsignal_frb-7.0.0`,
Archiv `libsignal_frb-7.0.0-wasm32.tar.gz`, gemessen am 16.10.2026):

    cd app/build/web/pkg
    echo "432f8028350acfef8ef5cdfa76d8b0e2c9bf5f82012bcf74d5662819764bb645  libsignal_frb.js" | sha256sum -c
    echo "5f3d15e5fe3aeb76c5b233d407520212343d6c966637b1a660394f87d1b70d8c  libsignal_frb_bg.wasm" | sha256sum -c

Ändern sich die Werte ohne Fassungswechsel im `pubspec.yaml`, nicht ausliefern.

`web/libsignal_ohne_eval.js` muss mit ausgeliefert werden. Ohne das Skript
bräuchte flutter_rust_bridge `'unsafe-eval'` in der CSP und bleibt sonst beim
Anlegen der Identität stehen (Begründung im Skript,
`test/web/libsignal_ohne_eval_test.dart` wacht darüber).

`web/lade.js` gehört ebenso dazu: Fortschritt, der Satz nach 20 Sekunden und
„Noch einmal“ auf dem Ladebildschirm. Die CSP erlaubt kein Skript im Dokument,
deshalb eine eigene Datei. Fehlt sie, startet die App trotzdem, aber bei
abgerissener Leitung läuft der Balken endlos. `web/favicon-neu.png` ist das
Symbol des Tabs mit Punkt, solange Nachrichten ungelesen sind.

`web/feld_fokus.js` gehört auch dazu: Mit Vorlesehilfe behält das Schreibfeld
damit beim Tipp auf „Senden“ die Schreibmarke. Fehlt sie, geht dort oft nur die
erste Nachricht hinaus.

`web/zurueck.js` ebenso: Ohne sie verlässt der Zurück-Knopf in Firefox BitDM,
statt eine Seite zurückzugehen.

`web/passwortmanager.js` ebenso: „Im Passwortmanager speichern“ und „Aus dem
Passwortmanager holen“. Sie hält den Browser auch davon ab, die 12 Wörter in
andere Passwortfelder der App zu füllen oder mit dem App-Passwort zu
überschreiben. **Diese Web-App erst ausliefern, wenn die Webseite dazu passt**,
siehe „Eine Adresse für Webseite und App“.

### Eine Adresse für Webseite und App

`bitdm.net/` und `bitdm.net/app/` sind für den Browser dieselbe Seite. Ein
fremdes Skript auf irgendeiner Seite der Domain käme an den Speicher der App
und an den Eintrag im Passwortmanager, denn Chrome und Firefox füllen ein
Passwortfeld dort ohne Rückfrage aus. Deshalb trägt jede Seite der Webseite
den Fingerabdruck ihrer eigenen Skripte, und jedes andere bleibt stehen:

    python deploy/webseite_skripte.py website            # nach jeder Änderung an einem Skript
    python deploy/webseite_skripte.py --pruefe website

Das gilt auch für `website/experimentell/`, das nicht im Repo liegt: auf dem
Server nachsehen, bevor diese Web-App ausgeliefert wird. Danach von außen:

    curl -s https://bitdm.net/ | grep -c "script-src 'sha256"      # 1

Was das nicht verhindert: Wer die Dateien auf dem Server oder bei Cloudflare
austauschen kann, tauscht auch die App aus. Dagegen hülfe nur eine eigene
Adresse für die App, und die ist nicht gebaut.

In der Konsole steht danach „Buffers cannot be shared due to missing
cross-origin headers“. Das ist gewollt: COOP/COEP bräuchte nur der
Worker-Pool von flutter_rust_bridge, und den baut libsignal nicht ein.
Durchstich am 16.10.2026: zwei Web-Clients mit dieser CSP gegen einen lokalen
Relay mit Kyber-Pflicht, Anfrage, Annahme, Nachricht und Antwort.

## Ausliefern

    cd /opt/bitdm/secure-messenger/website
    curl -fsSLO https://github.com/Henner4746/BitDM/releases/download/v1.8.0/bitdm-web-1.8.0.tar.gz
    echo "eefb8e6a61edb4a1294d7c4e9dcce027f9804b35a2c35461d55372523397c7d0  bitdm-web-1.8.0.tar.gz" | sha256sum -c
    rm -rf app.neu && mkdir app.neu && tar -C app.neu -xzf bitdm-web-1.8.0.tar.gz
    (cd app.neu/fontfallback && sha256sum -c --quiet SHA256SUMS)   # muss still bleiben, sonst nicht weiter
    rm -rf app.alt && { [ -d app ] && mv app app.alt; true; } && mv app.neu app

`website/app/` steht in `.gitignore` — der Bau gehört nicht ins Repo.

## nginx: bitdm.net

Achtung: `/etc/nginx/sites-enabled/bitdm.net` ist auf dem Server eine
**Datei**, kein Verweis auf sites-available. Dort wird bearbeitet.

Die Seite selbst verbietet jedes Skript aus einer Datei; die App ist eines.
Darum ein eigener Block mit eigenen Kopfzeilen (ein `add_header` im Block
löscht alle der Serverebene, deshalb stehen die übrigen hier noch einmal):

```nginx
location ^~ /app/ {
    add_header X-Frame-Options        "DENY"        always;
    add_header X-Content-Type-Options "nosniff"     always;
    add_header Referrer-Policy        "no-referrer" always;
    add_header Permissions-Policy     "geolocation=(), microphone=(), camera=(), interest-cohort=()" always;
    add_header Content-Security-Policy "default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self' data:; connect-src 'self' https://relay.bitdm.net wss://relay.bitdm.net https://dateien.bitdm.net; worker-src 'self' blob:; manifest-src 'self'; base-uri 'self'; form-action 'none'; frame-ancestors 'none'" always;
    # nginx 1.18 kennt .wasm noch nicht; ein types-Block ersetzt die ganze Liste,
    # darum stehen hier alle Arten, die ein Flutter-Webbau enthaelt.
    types { application/wasm wasm; application/javascript js mjs; text/html html; application/json json; image/png png; image/svg+xml svg; image/x-icon ico; text/css css; font/ttf ttf; font/otf otf; font/woff2 woff2; application/octet-stream bin frag symbols; }
    # Flutter-Dateien tragen keinen Inhalts-Hash im Namen: ohne no-cache
    # hielt Cloudflare sie 4 h und mischte nach einem Update alt und neu.
    # no-cache heisst "jedes Mal nachfragen" — meist ein 304.
    add_header Cache-Control "no-cache" always;
    try_files $uri $uri/ /app/index.html;
}

# Schriften zum Nachladen (Emoji, andere Alphabete). Fassung und Kennung
# stehen im Pfad, der Inhalt aendert sich nie: ein Jahr behalten, sonst fragt
# jede Sitzung jede Datei neu nach.
# FEHLT EINE DATEI, KEINE 404: danach fragt Flutter sofort wieder, etwa
# dreimal je Sekunde und Tab, solange das Zeichen zu sehen ist (gemessen
# 22.12.2026). Mit der index.html fragt es einmal und gibt auf. Deren
# Kopfzeilen kommen aus dem Block /app/, also ohne das Jahr.
location ^~ /app/fontfallback/ {
    add_header X-Content-Type-Options "nosniff" always;
    add_header Cache-Control "public, max-age=31536000, immutable";
    types { font/woff2 woff2; }
    default_type text/plain;
    try_files $uri /app/index.html;
}
```

Der zweite Block ist im Dezember 2026 dazugekommen (vorher gab es im Browser keine
Emoji). Ohne ihn geht es auch, dann aber mit einer Nachfrage je
Datei und Sitzung. Nachprüfen, mit einer Datei, die erst `web_schriften.sh`
dazugelegt hat (im Ordner `website`):

    p=$(grep -m1 -o 'notosanskr/.*' app/fontfallback/SHA256SUMS)
    curl -sI https://bitdm.net/app/fontfallback/$p                  # font/woff2, immutable
    curl -sI https://bitdm.net/app/fontfallback/gibtesnicht.woff2   # text/html, no-cache

Kommt schon beim ersten `text/html`, darf nginx die Datei nicht lesen.

Das `no-cache` kam erst nach dem ersten Ausliefern dazu (25.09.2026). Was
Cloudflare vorher schon zwischengespeichert hatte, bleibt bis zum Ablauf dort
(bis 4 h) — oder man leert den Cache im Cloudflare-Dashboard.

Ohne den types-Block kommt `sqlite3mc.wasm` als `application/octet-stream`,
und `WebAssembly.instantiateStreaming` verweigert es.

## Dateien im Browser (seit Dezember 2026)

Fotos und Dateien liegen im Zwischenlager auf einer **anderen Adresse** als die
Web-App. Zwei Dinge müssen das erlauben, sonst geht im Browser kein Anhang:

1. **Die CSP** oben: `https://dateien.bitdm.net` in `connect-src`.
2. **Das Zwischenlager** (CORS), in nginx für `dateien.bitdm.net`
   (`../README.md`, Zwischenlager, Schritt 5). Erlaubt wird nur die eigene
   Web-App, keine andere Seite.

Vor den `server`-Block:

```nginx
map $http_origin $bitdm_web { default ""; "https://bitdm.net" $http_origin; }
```

In den `server`-Block, zu `access_log`. Ist die Herkunft fremd, bleibt die erste
Zeile leer, und nginx schickt sie gar nicht:

```nginx
    add_header Access-Control-Allow-Origin  $bitdm_web always;
    add_header Access-Control-Allow-Methods "GET, PUT, DELETE" always;
    add_header Access-Control-Allow-Headers "X-Bitdm-Size, X-Bitdm-Expires, X-Bitdm-Token, Content-Type, Range" always;
    add_header Access-Control-Max-Age       600 always;
    add_header Vary                         Origin always;
```

**Dieselben fünf Zeilen noch einmal in den `location`-Block von `/blob/`.** Er hat
eigene `add_header` (`Content-Disposition` und zwei weitere), und damit gelten die der
Serverebene dort nicht mehr. Ohne das geht im Browser Senden, aber kein Holen.

Und als erste Zeile in **jeden** der drei `location`-Blöcke (`ablegen`,
`wegwerfen`, `blob`). Der Browser fragt damit vor dem Hochladen, ob er darf:

```nginx
        if ($request_method = OPTIONS) { return 204; }
```

In die anderen beiden `location`-Blöcke gehört kein `add_header`: dort löschte es alle
Zeilen von oben. Nachprüfen, die Vorabfrage **und** den Abruf selbst:

    K=$(printf 'a%.0s' {1..52})
    curl -si -X OPTIONS -H 'Origin: https://bitdm.net' https://dateien.bitdm.net/ablegen/$K | grep -i access-control
    curl -si -H 'Origin: https://bitdm.net' https://dateien.bitdm.net/blob/$K | grep -i allow-origin       # muss da sein, auch bei 404
    curl -si -H 'Origin: https://example.org' https://dateien.bitdm.net/blob/$K | grep -ci allow-origin    # 0

**Reihenfolge:** erst nginx am Zwischenlager, dann die neue Web-App. Andersherum
scheitert jeder Anhang. Die alte Web-App stört beides nicht.

`app/tools/web_zwei_browser.py` baut genau diese Zeilen in einen Test-nginx ein und
lässt zwei Browser sich Fotos und Dateien schicken.

`web/melder.js` gehört mit ausgeliefert: der Service Worker für Meldungen. Fehlt
er, gibt es im Browser keine. Er braucht `worker-src 'self'` (steht oben).
Meldungen bei geschlossener App sind etwas anderes und ab Werk aus:
[`../../docs/WEB-PUSH.md`](../../docs/WEB-PUSH.md).

**Die CSP erlaubt keine Inline-Skripte** (`script-src 'self'`, ohne
`'unsafe-inline'`). Deshalb kommt der Ladebildschirm in `app/web/index.html`
(seit Dezember 2026, BitDM-Farben `#0b0c12`) **ohne Skript** aus, nur mit
HTML und CSS; Inline-Stile erlaubt `style-src 'unsafe-inline'`. Wer dort
später etwas mit Skript ergänzt, muss es als eigene Datei ausliefern, sonst
blockiert der Browser es still. Der Hinweis „Zum Home-Bildschirm hinzufügen“
für Safari auf dem iPhone merkt sich das Schließen nur in `localStorage`,
nichts geht übers Netz. Einladungslinks erreichen die Web-App als
`/app/#add=<ID>` (auch `?add=<ID>` und `#/?add=<ID>`); der Teil nach `#` geht
nicht an den Server.

**Es arbeitet immer nur ein Tab.** Ein zweiter zeigt „BitDM ist schon in einem
anderen Tab offen“ mit „Hier benutzen“ und lädt bis dahin weder Datenbank noch
Verbindung (`app/lib/core/browser/tab_waechter.dart`). Dafür stehen in
`localStorage` höchstens `bitdm-tab` (nur ohne Web Locks: Zufallszahl und
Uhrzeit) und `bitdm-tab-nur-hier` (ob es ein App-Passwort gibt). Beim Prüfen mit
zwei Clients deshalb zwei Browserprofile nehmen, nicht zwei Tabs.

## nginx: relay.bitdm.net (CORS)

`relay_server.py` schickt keine CORS-Kopfzeilen und soll es auch nicht: die
Freigabe gilt genau einer Herkunft und steht darum im nginx davor, auf
Serverebene des 443-Blocks:

```nginx
set $bitdm_cors "";
if ($http_origin = "https://bitdm.net") { set $bitdm_cors "https://bitdm.net"; }
add_header Access-Control-Allow-Origin  $bitdm_cors always;
add_header Access-Control-Allow-Methods "GET, POST, OPTIONS" always;
add_header Access-Control-Allow-Headers "Content-Type" always;
add_header Vary Origin always;
```

und in den REST-Orten die Vorabfrage beantworten, bevor sie den Relay
erreicht:

```nginx
location = /register/challenge { if ($request_method = OPTIONS) { return 204; } ... }
location = /register           { if ($request_method = OPTIONS) { return 204; } ... }
location ^~ /prekey/           { if ($request_method = OPTIONS) { return 204; } ... }
location ^~ /geraeteliste      { if ($request_method = OPTIONS) { return 204; } ... }
```

Bei leerem `$bitdm_cors` lässt nginx die Kopfzeile ganz weg — eine fremde
Herkunft bekommt also keine. Nachgeprüft:

    curl -si -X OPTIONS -H "Origin: https://bitdm.net" https://relay.bitdm.net/register | grep -i "^HTTP\|allow-origin"
    curl -si -X OPTIONS -H "Origin: https://example.com" https://relay.bitdm.net/register | grep -ci allow-origin   # 0
