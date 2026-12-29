# Relay auf einem Server betreiben

Stand: 25.07.2026, laeuft auf `relay.bitdm.net`.

`install-relay.sh` richtet alles ein und laesst sich gefahrlos wiederholen.
Diese Datei erklaert, WARUM es so eingerichtet ist — die Entscheidungen sind
wichtiger als die Befehle.

## Die eine Zeile, auf die es ankommt

```
IPAddressDeny=any
IPAddressAllow=localhost
```

Der Relay ist ein reiner Server. Nach draussen ruft er niemanden an: kein
Update, kein Webhook, keine Telemetrie. Genau eine ausgehende Verbindung gibt
es, und die verlaesst diese Maschine nicht — der UnifiedPush-Anstoss geht ueber
127.0.0.1 an den Push-Server, der hier ohnehin laeuft. Alles andere bleibt
verboten.

Wer diesen Dienst uebernimmt, sitzt damit in einem Raum ohne Tuer nach
draussen — er kann keinen Schadcode nachladen, keinen Miner-Pool erreichen und
nichts abfliessen lassen. Am 12.07.2026 wurde auf genau dieser Maschine ein
Dienst gekapert und lud einen Kryptominer nach. Mit dieser Zeile waere daraus
nichts geworden.

Browser-Push (ab Werk aus) aendert daran nichts: hinaus geht dann ein eigener
Dienst ohne Datenbank, siehe [`../docs/WEB-PUSH.md`](../docs/WEB-PUSH.md).

Der naheliegende andere Weg waere gewesen, die oeffentliche IP von
`push.bitdm.net` freizugeben. Sie zeigt auf genau diesen Rechner — es waere
also eine echte Tuer nach draussen gewesen, um ins Nachbarzimmer zu kommen,
und sie haette nicht einen Pfad geoeffnet, sondern alle Ports dieser IP.

Nachpruefbar:

```bash
systemd-run --property=User=bitdm-relay \
  --property=IPAddressDeny=any --property=IPAddressAllow=localhost \
  --pipe --wait /usr/bin/curl -s --max-time 5 https://api.ipify.org
# muss fehlschlagen

# Und der Anstoss geht trotzdem raus — auf dieser Maschine, ueber das
# Loopback. Diese Zeile muss LEER bleiben:
journalctl -u bitdm-relay --since -24h | grep 'Anstoss geht nicht raus'
```

Das Ziel des Anstosses steht in der Unit, nicht im Quelltext:
`Environment=BITDM_PUSH_TARGET=http://127.0.0.1:<port>`. `install-relay.sh`
setzt die Zeile nur, wenn beim Aufruf `BITDM_PUSH_TARGET=...` mitgegeben wird —
den Loopback-Port des Push-Servers muss man nachsehen (`ss -tlnp | grep -i
ntfy`), nicht raten. Ohne die Zeile bleibt der Anstoss aus; still tut er es
seit dem 26.07.2026 nicht mehr.

## Was NICHT protokolliert wird, und warum

`access_log off` im vHost und `--no-access-log` bei uvicorn. Beides ist
entschieden, nicht vergessen.

Der Pfad `/prekey/<adresse>` enthaelt die Adresse des **Gespraechspartners**.
Ein Zugriffsprotokoll waere damit eine fortlaufende Liste, wer wann mit wem
Kontakt aufgenommen hat — bei einem Messenger, dessen ganzer Zweck das
Vermeiden solcher Aufzeichnungen ist. Ende-zu-Ende-Verschluesselung schuetzt
den Inhalt, nicht die Tatsache des Kontakts.

Das Fehlerprotokoll steht seit 25.09.2026 auf **`crit`** statt `warn`. Auf
Stufe `error` schreibt nginx bei jedem Fehler des Upstreams (502/504, z. B.
waehrend eines Neustarts) und bei jeder Abweisung durch `limit_req` die
Client-IP **und** die Anfragezeile mit — bei `/prekey/<adresse>` also genau
die Liste "wer fragte wann nach wem", die `access_log off` verhindern soll.
Zum Fehlersuchen voruebergehend auf `warn` stellen und das Protokoll danach
loeschen. nginx' eigene 502/504 gehen als JSON an den Client
(`{"detail":"Relay voruebergehend nicht erreichbar"}`, Status 503).

## Graue Wolke in Cloudflare — nicht verhandelbar

`relay.bitdm.net` muss in Cloudflare **nur DNS** sein, kein Proxy.

Mit oranger Wolke saehe Cloudflare zu jeder Verbindung, wer wann online ist und
mit wem er spricht. Diese Angabe an einen Dritten zu geben waere ein
Selbstwiderspruch zur ganzen App. `bitdm.net` (die Website) darf orange
bleiben — dort gibt es nichts zu verraten.

Pruefen:

```bash
dig +short relay.bitdm.net A    # muss die Server-IP sein, nicht 104.x/172.67.x
```

## Warum die nginx-Ratenbegrenzung so weit ist

Der erste Anlauf stand bei 20 Anfragen je Sekunde. Ein Testlauf gegen die echte
Instanz zeigte: 8 von 40 Anfragen wurden mit 503 abgewiesen. Falsch, aus zwei
Gruenden.

**Es hebelt die bessere Logik im Relay aus.** Bei einem Versuch, den Vorrat an
Einmalschluesseln leerzuraeumen, weist der Relay nicht ab — er liefert das
Bundle *ohne* Einmalschluessel. Ein echter Kontakt kann weiterhin eine Sitzung
aufbauen, der Angriff laeuft ins Leere. Ein hartes nginx-Limit davor macht
daraus wieder einen Totalausfall.

**Es trifft die Falschen.** Mobilfunkanbieter setzen Carrier-Grade-NAT ein:
hinter einer IP haengen tausende Kunden. Eine enge Grenze je IP sperrt im
Zweifel ein ganzes Mobilfunknetz aus, und die Betroffenen sehen nur, dass "die
App nicht geht".

Die eigentliche Verteidigung sitzt im Relay und greift je **Zieladresse** statt
je Herkunft — das wirkt auch, wenn der Angreifer die IP wechselt. nginx ist nur
noch ein grobes Netz gegen rohe Fluten.

**IPv6 zaehlt je /64** (seit 25.09.2026), in nginx (`map $remote_addr
$bitdm_limit_key`) wie im Relay (`limit_schluessel`). Ein Anschluss bekommt
mindestens ein /64, und jede Adresse darin ist frei waehlbar — je voller
Adresse gezaehlt war jedes Limit fuer IPv6 praktisch abgeschaltet. Die Zonen
heissen deshalb jetzt `bitdm_relay_req64`/`bitdm_relay_conn64`: nginx
verweigert beim reload eine bestehende Zone mit geaendertem Schluessel, und
`nginx -t` merkt das nicht vorher. Nur die Plaetze fuer Challenge-Nonces
zaehlen im Relay seit 23.10.2026 je **/48** (`nonce_herkunft`, Audit SV-5):
sonst brachte ein einziger Heimanschluss die 16 Herkuenfte zusammen, die das
Nonce eines Opfers verdraengen.

**Ueber Tor gibt es keine Bremse je IP** — dort kommen alle von 127.0.0.1, und
eine Bremse je IP waere eine einzige fuer alle Tor-Nutzer. Stattdessen:
Grenzen in tor und im Onion-vHost, siehe `onion/README.md`. Der Onion-vHost
kennzeichnet seine Anfragen mit `X-BitDM-Onion: 1`; dieser vHost setzt die
Kopfzeile ausdruecklich leer.

## Grenzen im Relay (Umgebungsvariablen)

Alle mit Vorgabe; ueberschreiben per `Environment=` in der Unit
(`systemctl edit bitdm-relay`). Die Begruendungen stehen am jeweiligen Wert in
`relay_server.py`.

| Variable | Vorgabe | Was |
|---|---|---|
| `BITDM_QUEUE_MAX` / `BITDM_QUEUE_BYTES` | 10 000 / 64 MiB | wartende Nachrichten je Zielgeraet, alle fremden Absender zusammen |
| `BITDM_QUEUE_MAX_OWN` / `BITDM_QUEUE_BYTES_OWN` | 5000 / 64 MiB | Kopien der eigenen Nachrichten je eigenem Zweitgeraet, eigener Topf |
| `BITDM_QUEUE_MAX_PAIR` / `BITDM_QUEUE_BYTES_PAIR` | 1000 / 16 MiB | je Absender **je Zielgeraet** |
| `BITDM_QUEUE_MAX_SENDER` / `BITDM_QUEUE_BYTES_SENDER` | 10 000 / 128 MiB | je Absender insgesamt, davon hoechstens drei Viertel Kopien an eigene Geraete |
| `BITDM_QUEUE_MAX_TOTAL` / `BITDM_QUEUE_BYTES_TOTAL` | 500 000 / 2 GiB | ganze Tabelle. **An die Platte des Relays anpassen** |
| `BITDM_NONCE_SLOTS` | 8 | offene Challenge-Nonces je (Adresse, Geraet) |
| `BITDM_MEM_ENTRIES_MAX` | 200 000 | Dach fuer Nonces und Eimer im Arbeitsspeicher; darueber 503 |
| `BITDM_MEM_PRUNE_AT` | 50 000 | ab dieser Groesse wird zusaetzlich (max. 1x/s) aufgeraeumt; sonst alle 60 s |
| `BITDM_WS_AUTH_TIMEOUT` | 10 | Sekunden fuer die Antwort auf die Challenge (frueher 30) |
| `BITDM_WS_PREAUTH_MAX` | 1000 | gleichzeitig nicht angemeldete WebSockets; darueber HTTP 403 statt eines Upgrades |
| `BITDM_WS_MAX` | 7500 | gleichzeitig angemeldete WebSockets; darueber bekommt nur der Neue eine Absage (`code: ueberlastet`, Close 1013). **Gehoert zu `MemoryMax`**, rund 15 je MiB |
| `BITDM_FRAME_BURST` / `BITDM_FRAME_REFILL` | 1000 / 50 pro s | Rahmen je Verbindung, jede Art; darueber Close 4429 |
| `BITDM_LIVE_BURST` / `BITDM_LIVE_REFILL` | 600 / 20 pro s | Live-Durchreichen an alte Clients (ohne Empfangsnachweis), je Absender |
| `BITDM_BLOB_MAX` | 33 MiB | groesstes Stueck je Marke — **muss zu `bitdm-blob` passen** |
| `BITDM_BLOB_QUOTA` | 25 GiB | Marken je Adresse und Tag |
| `BITDM_BLOB_QUOTA_TOTAL` | 200 GiB | **seit 23.10.2026 im Lager** (`bitdm-blob`): geschriebene Bytes je Tag; der Relay liest es nicht mehr (Audit SV-2) |
| `BITDM_NEUE_ADRESSEN` | 100 | **neue** Adressen je Herkunft und Tag (IPv6 je /48); Erneuern und weitere Geraete zaehlen nicht (Audit SV-3) |
| `BITDM_NEUE_ADRESSEN_ONION` | 500 | neue Adressen je Tag ueber den Onion-Dienst, fuer alle Tor-Nutzer zusammen |
| `BITDM_NEUE_LISTEN` / `BITDM_NEUE_LISTEN_ONION` | 100 / 500 | neue Geraetelisten je Herkunft (IPv6 je /48) und Tag; getrennt von neuen Adressen, weil die App beides nacheinander anlegt |
| `BITDM_NIE_VERBUNDEN_TTL` | 48 h | eine Adresse, die sich nach dem Registrieren nie per `/ws` angemeldet hat, wird danach geraeumt (sonst `BITDM_GERAET_TTL`, 30 Tage) |
| `BITDM_GERAETELISTE_TTL` | 1 Jahr | so lange bleibt die Geraeteliste einer Adresse, die kein Geraet mehr hat; hat sich nie eines angemeldet, gilt `BITDM_NIE_VERBUNDEN_TTL` |
| `BITDM_PUSH_PARALLEL` | 200 | Geraete, die gleichzeitig angestossen werden; je Geraet hoechstens ein Anstoss unterwegs plus einer fuer alles, was waehrenddessen kam (Audit SV-7). Darueber entfaellt der Anstoss, die Nachricht bleibt in der Warteschlange |
| `BITDM_PUSH_HOSTS` | leer | Eigener UnifiedPush-Server (ntfy), durch Kommas getrennt. Der Relay nimmt dann nur Endpunkte dort an und sagt es der App, die ihn als Server einstellen will. Leer: `push.bitdm.net` wird angenommen, aber nicht angesagt. Damit der Anstoss hinausgeht, gehoert `BITDM_PUSH_TARGET` dazu |
| `BITDM_WEBPUSH_TARGET` / `BITDM_WEBPUSH_KEY` | leer | Browser-Push: wo `push_bote.py` lauscht, und der oeffentliche Schluessel. Nur mit beiden an, siehe `docs/WEB-PUSH.md` |
| `BITDM_WEBPUSH_QUITTUNG` | 20 | so viele Sekunden darf ein verbundener Browser eine Nachricht unquittiert lassen, bevor er als eingefroren gilt und angestossen wird |
| `BITDM_WEBPUSH_PAUSE` / `BITDM_WEBPUSH_UNBEANTWORTET` | 300 / 21600 | Sekunden zwischen zwei Anstoessen an einen Browser; das zweite, solange der letzte unbeantwortet ist |
| `BITDM_RELAY_NAMEN` | leer | Namen, unter denen die App diesen Relay erreicht, durch Kommas getrennt (z. B. `relay.bitdm.net,<onion>.onion`). Nur dafuer nimmt der Relay die Anmeldung mit Kontext an (Audit KR-2); leer = nur die alte Form. `install-relay.sh` traegt die Domain ein, die Onion-Adresse von Hand anhaengen. **Ohne Port** (`relay.bitdm.net`, nicht `relay.bitdm.net:443`): ungueltige Eintraege werden beim Start abgelehnt und mit `[!]` im Journal gemeldet, die angenommenen Namen stehen dort mit `[i] Relay-Namen` |
| `BITDM_ANMELDUNG_PFLICHT` | aus | genau `1`: die alte Anmeldeform ohne Kontext (Apps bis 2.0.0) wird abgewiesen. **Erst einschalten, wenn keine solche App mehr unterwegs ist** |
| `BITDM_SPERRLISTE` | `/var/lib/bitdm-relay/sperrliste.txt` | Datei mit gesperrten Adressen (eine je Zeile, `#` fuer Kommentare), wird ohne Neustart neu gelesen; fehlt sie, ist niemand gesperrt. Siehe „Adressen sperren“ |
| `BITDM_QUEUE_LIVE_ANTEIL` | 0.25 | Anteil des Gesamttopfs, der fuer die Zustellung an verbundene Empfaenger mit Empfangsnachweis frei bleibt; 0 stellt den frueheren Betrieb wieder her |
| `BITDM_WS_PREAUTH_PER_ORIGIN` | 50 | Vorraumplaetze je Herkunft (IPv4, IPv6-/48, Tor-Circuit); ein Wert in Hoehe von `BITDM_WS_PREAUTH_MAX` hebt die zusaetzliche Grenze praktisch auf |
| `BITDM_WS_DELIVERY_TIMEOUT` / `BITDM_WS_DELIVERY_TIMEOUT_BG` / `BITDM_WS_CLOSE_TIMEOUT` | 2.0 / 10.0 / 2.0 | hoechste Wartezeit beim Zustellen, beim Zustellen im Hintergrund (niemand wartet darauf) und beim Close-Handschlag, danach wird die Gegenstelle abgebrochen |
| `BITDM_BEITRITT_ZEITFENSTER` | 86400 | zulaessiger Abstand der signierten Beitrittszeit von der Serveruhr in Sekunden; wiederholen laesst sich eine Anfrage auch darin nicht |

**Die Deckel der Warteschlange weisen ab, sie loeschen nichts** (seit
22.12.2026). Vorher fiel am Deckel die aelteste wartende Nachricht: der Absender
hatte sein `ack`, und niemand erfuhr davon. Jetzt bekommt die NEUE Nachricht
"Warteschlange voll", bleibt in der App als "wird gesendet" stehen und geht
spaeter von selbst noch einmal hinaus. Damit ein Fremder ein Geraet nicht
zustellen kann, darf ein Einzelner umso weniger liegen haben, je voller das
Geraet oder die Tabelle ist (`TOPF_STUFEN`): bis zur Haelfte seinen vollen
Deckel, bis drei Viertel ein Zehntel, darueber ein Hundertstel.

25 % des Gesamttopfs bleiben fuer die Zustellung an gerade
verbundene Geraete mit Empfangsnachweis frei. Offline-Post kann ihn nicht
belegen, damit eine gefuellte Platte den laufenden Nachrichtenverkehr nicht
mehr mit "Warteschlange voll" abwuergt. Die uebrigen Deckel gelten
unveraendert. Wer absichtlich seinen eigenen Paar-Deckel fuellt, kann weiter
am Unterschied zwischen `ack` (Empfaenger gerade verbunden) und
"Warteschlange voll" (abwesend) erkennen, ob ein Geraet online ist. Das ist
die Kehrseite eines verlaesslichen `ack` und kein Fehler der Sperre.

**Wie viele Verbindungen gehen** (gemessen am 22.12.2026). Vier Zahlen muessen
zusammenpassen, die kleinste gewinnt:

| Wo | Zahl | Am Deckel |
|---|---|---|
| Relay | `BITDM_WS_MAX` 7500 | der Neue bekommt eine Absage mit Wartezeit, sonst merkt es niemand |
| Unit | `MemoryMax` 512M | rund 50 KB je Verbindung; bei etwa 10 000 beendet das System den Relay, nach fuenf Sekunden startet er, alle kommen zurueck, von vorn |
| Unit | `LimitNOFILE` 16384 | `accept()` scheitert fuer alle |
| nginx | `worker_connections` 16384 je Prozess, `worker_rlimit_nofile` 32768 | jede WebSocket zaehlt doppelt; die 768 aus dem Paket waren nach rund 380 Apps je Prozess voll, auch fuer die anderen Seiten |

`install-relay.sh` setzt alle vier. Mehr Speicher heisst mehr Verbindungen:
`BITDM_SPEICHER_MIB=1024 ./install-relay.sh …` rechnet alles um. `nginx.conf`
wird nur angehoben, nie gesenkt; die alte liegt daneben als
`nginx.conf.vor-bitdm`.

**Absagen tragen einen Code** (seit 22.12.2026), im JSON neben `detail`, dazu
`retry_after` in Sekunden, wo es eine Wartezeit gibt: `gebremst` (429),
`neue_adressen` (429), `gesperrt` (423), `geraete_voll` (507), `relay_voll`
(503), `ueberlastet` (503, bei `/ws` im `auth_result`). Der volle Relay
antwortete bis dahin 507, und jede App bis 2.2.0 zeigte darauf „zu viele
Geraete“.

## Adressen sperren (Meldungen, winget 2.12)

Gemeldete Adressen (Meldungen kommen per Mail an kontakt@bitdm.net, siehe
`website/terms.html`) sperrt der Betreiber von Hand in einer Datei:
`/var/lib/bitdm-relay/sperrliste.txt`, anderer Ort per `BITDM_SPERRLISTE`.

- **Format:** eine Adresse je Zeile. `#` leitet einen Kommentar ein, auch
  hinter der Adresse (z. B. Datum und Meldungsnummer). Gross- und
  Kleinschreibung, Leerzeichen und Bindestriche sind egal, die Pruefsumme muss
  stimmen. Es zaehlt die reine Adresse: ein Einladungslink
  (`bitdm.net/add#…`) wird als ungueltige Zeile gemeldet. Die Meldung aus der
  App nennt die ID in Vierergruppen mit `-`, das geht so.
- **Ohne Neustart:** Sobald die Datei gespeichert ist, gilt sie (der Relay
  merkt Inode, mtime und Groesse). Zur Kontrolle:
  `journalctl -u bitdm-relay` zeigt `[i] Sperrliste …: N Adressen gesperrt`
  und bei Tippfehlern `[!] … keine gueltige Adresse in Zeile …`.
- **Rechte:** `/var/lib/bitdm-relay` gehoert `bitdm-relay` (0700). Die Datei
  muss fuer den Dienst lesbar sein, z. B.
  `install -m 0640 -o root -g bitdm-relay /dev/null /var/lib/bitdm-relay/sperrliste.txt`.
  Ist sie nicht lesbar oder groesser als 4 MiB, bleibt die zuletzt gelesene
  Liste in Kraft, und im Journal steht ein `[!]`. Ein falsches Recht hebt
  also keine Sperre still auf.

**Wirkung:** Eine gesperrte Adresse kann sich nicht mehr anmelden
(`/register`: HTTP 423, `/ws`: Schluss 4423, Text „Adresse auf diesem Relay
gesperrt“), auch nicht in einer schon offenen Verbindung: die endet beim
naechsten Rahmen. Beide Pruefungen laufen erst nach dem Besitznachweis; wer nur
die Adresse kennt, bekommt wie bisher 403/4403 und erfaehrt nichts von der
Sperre. Nachrichten an die Adresse stellt der Relay nicht zu und speichert sie
auch nicht. Der Absender bekommt dabei dieselbe Antwort wie bei einem
Empfaenger, der gerade nicht verbunden ist (ein `ack`, mit derselben Bremse),
erfaehrt also nicht, dass die Adresse gesperrt ist. Bis 21.12.2026 kam hier ein
eigener Fehlertext, an dem jeder mit einer eigenen Adresse eine Sperre
erkennen konnte. Was waehrend der Sperre an die Adresse ging, ist verloren und
kommt auch nach dem Aufheben nicht nach. Wartende Post von ihr wird nicht
zugestellt, aber auch nicht geloescht: nimmt man die Adresse wieder heraus,
kommt sie innerhalb der 14 Tage doch an.

**Was die Sperre NICHT kann:** Sie gilt nur auf diesem Relay und nur fuer
diese Adresse. Eine neue Adresse kostet nichts, und Inhalte kann der Relay
nicht lesen. Nicht gesperrt sind `GET /prekey/<Adresse>`, die Geraeteliste und
Zwischenlager-Marken, die vor der Sperre ausgestellt wurden (bis 12 h gueltig).
Die App bis 2.2.0 wertet 423/4423 nicht aus: sie zeigt „keine Verbindung“ und
versucht es mit wachsendem Abstand weiter. Neuere sagen, dass die Adresse auf
diesem Relay gesperrt ist, und versuchen es nicht mehr von selbst.

**Protokoll:** Ins Journal kommen nur die Anzahl der Adressen und die Nummern
ungueltiger Zeilen, nie Adressen. Wer abgewiesen wurde und wann, wird nicht
festgehalten. Ob eine Adresse gesperrt ist, erfaehrt nur, wer ihren Schluessel
hat.

**Sicherung:** `/var/lib/bitdm-relay` steht in `/etc/vps-backup/excludes.txt`
(siehe unten), die Sperrliste dort wird also NICHT gesichert. Wer sie behalten
will, legt sie z. B. nach `/etc/bitdm/sperrliste.txt` und setzt per
`systemctl edit bitdm-relay` die Zeile
`Environment=BITDM_SPERRLISTE=/etc/bitdm/sperrliste.txt` (unter
`ProtectSystem=strict` ist `/etc` lesbar).

## Das Zwischenlager für Anhänge

Anhaenge laufen nicht ueber den Relay. Bilder, Dateien und Sprachnachrichten
liegen verschluesselt in einem zweiten Dienst, dem Zwischenlager. `install.sh`
und `install-relay.sh` richten ihn **nicht** ein. Fehlt er, kommen Textnachrichten
an, aber kein Anhang. „Prüfen“ in der App (Einstellungen, Verbindung, Server) sagt
es vorher.

Diese Anleitung gilt fuer einen eigenen Server. Sie legt das Lager auf dieselbe
Maschine wie den Relay und nimmt dessen Python und dessen Quelltext, dann reicht
spaeter ein `git pull` fuer beide. Bei `bitdm.net` steht das Lager auf einem
eigenen Rechner; Grenzen und Begruendungen: `../docs/ZWISCHENLAGER.md`.

**Der Name.** Die App leitet ihn vom Relay ab: aus `relay.example.org` wird
`dateien.example.org`. Heisst der Relay nicht `relay.…`, sucht sie das Lager unter
demselben Namen; dann gehoeren die drei Pfade unten in dessen `server`-Block. Wer
ganz anders heissen will, baut die App mit
`--dart-define=BITDM_LAGER=https://<name>`. Auch hier gilt die graue Wolke:
der Name zeigt direkt auf die Maschine.

**1. Nutzer, Ordner, gemeinsames Geheimnis.** Der Relay unterschreibt damit die
Erlaubnis zum Hochladen, das Lager prueft sie. Beide brauchen denselben Wert:

```bash
useradd --system --no-create-home --home-dir /nonexistent \
  --shell /usr/sbin/nologin --comment "BitDM Zwischenlager" bitdmblob
install -d -o bitdmblob -g bitdmblob -m 0750 /srv/storage/bitdm-blobs
usermod -aG bitdmblob www-data        # nginx liefert die Dateien selbst aus

install -d -m 0711 /etc/bitdm         # nicht 0700: Sperrliste und Waechter liegen auch hier
umask 077
openssl rand -base64 48 | tr -d '\n' > /etc/bitdm/blob.secret
printf 'BITDM_BLOB_SECRET=%s\n' "$(cat /etc/bitdm/blob.secret)" > /etc/bitdm/blob.env
umask 022
```

`blob.env` lesen die Dienste (systemd oeffnet sie als root), `blob.secret`
braucht nur das Pruefskript unten.

**2. Der Dienst**, `/etc/systemd/system/bitdm-blob.service`:

```ini
[Unit]
Description=BitDM Zwischenlager (verschluesselte Anhaenge)
After=network-online.target
Wants=network-online.target

[Service]
Type=exec
User=bitdmblob
Group=bitdmblob
WorkingDirectory=/opt/bitdm/secure-messenger/server
EnvironmentFile=/etc/bitdm/blob.env
Environment=BITDM_BLOB_DIR=/srv/storage/bitdm-blobs
Environment=PYTHONDONTWRITEBYTECODE=1
# Unter so viel freiem Platz wird nichts mehr angenommen. Die Vorgabe sind
# 50 GiB; auf einer kleinen Platte wiese das Lager sonst JEDEN Anhang ab (507).
Environment=BITDM_BLOB_MIN_FREE=5368709120
# EIN Prozess: verbrauchte Marken und Reservierungen stehen im Arbeitsspeicher.
ExecStart=/opt/bitdm-relay/venv/bin/uvicorn blob_server:app \
    --host 127.0.0.1 --port 8081 --no-access-log --log-level warning
Restart=on-failure
RestartSec=5s
# Jeder laufende Upload haelt einen Socket und eine Nebendatei. Ohne diese
# Zeile galt systemds weiche Vorgabe 1024; rund 500 offene PUTs reichten dann
# fuer "too many open files". Die App laedt nur wenige Stuecke gleichzeitig.
LimitNOFILE=16384

NoNewPrivileges=yes
CapabilityBoundingSet=
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=/srv/storage/bitdm-blobs
PrivateTmp=yes
PrivateDevices=yes
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
IPAddressDeny=any
IPAddressAllow=localhost

[Install]
WantedBy=multi-user.target
```

**3. Das Aufraeumen.** Der Dienst loescht nichts nach Zeit. Ohne diesen Timer
bleiben Anhaenge fuer immer liegen, statt nach 14 Tagen zu verschwinden.
`/etc/systemd/system/bitdm-blob-kehr.service`:

```ini
[Unit]
Description=BitDM Zwischenlager aufraeumen (aelter als 14 Tage)

[Service]
Type=oneshot
User=bitdmblob
Group=bitdmblob
Environment=BITDM_BLOB_DIR=/srv/storage/bitdm-blobs
ExecStart=/opt/bitdm-relay/venv/bin/python /opt/bitdm/secure-messenger/server/blob_kehrmaschine.py
```

und `/etc/systemd/system/bitdm-blob-kehr.timer`:

```ini
[Unit]
Description=BitDM Zwischenlager taeglich aufraeumen

[Timer]
OnCalendar=*-*-* 04:17:00
RandomizedDelaySec=30min
Persistent=true

[Install]
WantedBy=timers.target
```

**4. Dem Relay Bescheid sagen**, mit `systemctl edit bitdm-relay`:

```ini
[Service]
EnvironmentFile=/etc/bitdm/blob.env
Environment=BITDM_BLOB_BASE=https://dateien.example.org
```

```bash
systemctl daemon-reload
systemctl enable --now bitdm-blob bitdm-blob-kehr.timer
systemctl restart bitdm-relay
curl -s http://127.0.0.1:8081/health        # {"ok":true,...}
```

Wird das Geheimnis spaeter getauscht, muessen **beide** Dienste neu starten.
Sonst scheitert jeder Upload mit 403, und sonst faellt nichts auf.

**5. nginx.** Das Zertifikat holt man wie beim Relay
(`certbot certonly --webroot -w /var/www/acme -d dateien.example.org`), dafuer
muss der erste `server`-Block unten schon stehen:

Dazu gehoert im `http`-Zusammenhang (etwa in einer eigenen Datei unter
`/etc/nginx/conf.d/`) eine Zone fuer offene Uploads. Die 64 je Quelladresse
liegen weit ueber dem Bedarf der App und begrenzen zugleich die Zahl der
gleichzeitig gehaltenen Sockets und Reservierungen:

```nginx
limit_conn_zone $binary_remote_addr zone=bitdm_blob_upload:10m;
```

```nginx
server {
    listen 80;
    listen [::]:80;
    server_name dateien.example.org;
    # Auch hier: sonst steht jede Umleitung mit voller IP-Adresse im allgemeinen Protokoll.
    access_log off;
    error_log  /var/log/nginx/dateien.error.log crit;
    location /.well-known/acme-challenge/ { root /var/www/acme; }
    location / { return 301 https://$host$request_uri; }
}

server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name dateien.example.org;
    ssl_certificate     /etc/letsencrypt/live/dateien.example.org/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/dateien.example.org/privkey.pem;

    # Kein Protokoll: darin staende, wer wann welchen Anhang holt. Und Fehler erst ab "crit":
    # darunter schreibt nginx fuer jede Datei, die es nicht mehr gibt, eine Zeile mit IP-Adresse.
    access_log off;
    error_log  /var/log/nginx/dateien.error.log crit;

    # Hochladen: nur mit Marke vom Relay. Ein Stueck hat hoechstens 33 MiB.
    location ~ "^/ablegen/[a-z2-7]{52}$" {
        client_max_body_size    34m;
        # Sonst schreibt nginx erst alles auf seine eigene Platte.
        proxy_request_buffering off;
        # Offene Uploads je Quelladresse; 429 kommt erst nach dem Proxy-Limit.
        limit_conn bitdm_blob_upload 64;
        limit_conn_status 429;
        proxy_http_version      1.1;
        proxy_read_timeout      300s;
        proxy_pass http://127.0.0.1:8081;
    }
    location ~ "^/wegwerfen/[a-z2-7]{52}$" {
        proxy_pass http://127.0.0.1:8081;
    }

    # Herunterladen: nginx direkt von der Platte, kann Fortsetzen von sich aus.
    location ~ "^/blob/([a-z2-7]{52})$" {
        default_type application/octet-stream;
        alias /srv/storage/bitdm-blobs/$1;
        # MIT EIGENEN KOPFZEILEN gelten die der Serverebene hier nicht mehr, auch die
        # fuer die Web-App nicht (webapp/README.md, "Dateien im Browser").
        add_header Content-Disposition    "attachment" always;
        add_header Cache-Control          "no-store"   always;
        add_header X-Content-Type-Options "nosniff"    always;
    }

    # Alles andere, auch /health: gibt es hier nicht.
    location / { return 404; }
}
```

**6. Pruefen.** `../server/abnahme_zwischenlager.sh` legt ab, holt, loescht und
probiert, was nicht gehen darf. In der Zeile `BASIS=` vorher den eigenen Namen
eintragen. Fuer die ganze Kette mit dem Relay gibt es
`../server/durchstich_zwischenlager.py`, dort steht der Name in `RELAY`.

## Neue Fassungen für BitDM selbst (seit 3.0.0)

Nur für dateien.bitdm.net. Wer BitDM mit einem eigenen Relay baut, dessen
Updater ist aus: er tauschte sein Programm sonst gegen unseres.

Die App holt `https://dateien.bitdm.net/update/<fassung>/liste` und danach das
Paket daneben. Was sie davon glaubt, entscheidet eine Unterschrift, die auf
Henriks Rechner entsteht (`../tools/update_liste/ListeUnterschreiben.java`).
**Dieser Server kann BitDM also nichts unterschieben**, nur etwas zurückhalten.

In den `server`-Block von dateien.bitdm.net, vor `location /`:

```nginx
    # Neue Fassungen: eine unterschriebene Liste und die Pakete dazu.
    location ~ "^/update/([0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4})/([A-Za-z0-9._-]{1,80})$" {
        limit_except GET { deny all; }
        default_type application/octet-stream;
        alias /srv/bitdm-update/$1/$2;
        add_header Cache-Control          "no-store" always;
        add_header X-Content-Type-Options "nosniff"  always;
    }
```

```bash
install -d -o root -g root -m 0755 /srv/bitdm-update
nginx -t && systemctl reload nginx
```

* **Der Ordner gehört root** und liegt nicht bei den Anhängen: die Kehrmaschine
  räumte ihn dort nach 14 Tagen leer.
* **Reihenfolge:** erst Pakete und `liste` hochladen, dann mit
  `app/tool/update_liste_pruefen.dart <fassung>` prüfen, dann die Fassung ansagen
  (`BITDM_NEUESTE_FASSUNG` am Relay). Umgekehrt findet jede App nichts und zeigt
  nur den Hinweis.
* **Eine Fassung ist schlecht:** die Ansage zurücknehmen oder auf eine höhere
  setzen und den Relay neu starten. Ab der nächsten Anmeldung lädt und
  installiert sie niemand mehr, auch wo sie schon bereitlag. Zurück auf eine
  ältere geht es nie.
* **Die Liste läuft nach 180 Tagen ab.** Dann sehen alle nur den Hinweis. Ist die
  Fassung noch die neueste: `--verlaengern` und neu hochladen.

## Die Webseite

Statische Dateien aus `../website`, dazu ein vHost mit eigenen
Sicherheitskopfzeilen. Er steht in `../website/README.md`. Drei Dinge haengen an
nginx und nicht an den Dateien:

```nginx
# Eigene Seite statt der nackten Meldung von nginx. "internal": wer
# /404.html selbst aufruft, bekommt dieselbe Seite, aber mit Status 404.
error_page 404 /404.html;
location = /404.html { internal; }

# Die Seite laedt die Schriften seit 22.12.2026 als WOFF2.
location ~* \.(ttf|woff2)$ { expires 1y; }

# Notizen fuer Entwickler und Testseiten liegen im selben Ordner, gehoeren
# aber nicht ins Netz.
location ~* \.md$          { return 404; }
location ^~ /_test-        { return 404; }
```

- Der Block mit `ttf` ersetzt den alten, der nur `\.ttf$` kannte.
- **Kein `add_header` in diese Bloecke.** Es loescht alle Kopfzeilen, die vom
  `server`-Block kommen, auch die CSP.
- `404.html` benutzt nur Pfade mit `/` am Anfang, weil sie unter jeder Adresse
  erscheint, auch unter `/ordner/x`.
- Aendert sich eine Schrift, braucht sie einen neuen Dateinamen: der Browser
  behaelt die alte sonst bis zu einem Jahr.

```bash
nginx -t && systemctl reload nginx
curl -s -o /dev/null -w '%{http_code}\n' https://bitdm.net/gibt-es-nicht    # 404
curl -s https://bitdm.net/gibt-es-nicht | grep -c 'data-lang'               # nicht 0
curl -sI https://bitdm.net/gibt-es-nicht | grep -i content-security-policy  # muss da sein
curl -s -o /dev/null -w '%{http_code}\n' https://bitdm.net/README.md        # 404
```

## Das Backup laesst den Relay bewusst aus

`/var/lib/bitdm-relay` steht in `/etc/vps-backup/excludes.txt`.

Der Relay loescht Umschlaege nach 14 Tagen selbst. Eine Sicherung wuerde genau
das aufbewahren, was er nach seiner eigenen Regel vergessen soll: wer wann mit
wem Kontakt hatte. Die Umschlaege sind zwar verschluesselt, aber Absender,
Empfaenger und Zeitstempel stehen im Klartext daneben.

Geht die Datei verloren, melden sich die Clients beim naechsten Verbinden neu
an; nur noch nicht zugestellte Nachrichten sind weg. Der Relay ist als
wegwerfbar entworfen.

## Fallstricke dieses Servers

- **nginx 1.18**: `http2 on;` gibt es erst ab 1.25. Hier gilt die alte
  Schreibweise `listen 443 ssl http2;`. Das ist schon einmal fehlgeschlagen.
- **`add_header` in einem `location`-Block loescht alle geerbten Header.**
  Entweder komplett wiederholen oder gar nicht im location-Block setzen.
- **certbot lud nginx nicht neu.** Vor dem 25.07.2026 gab es keinen
  Deploy-Hook — nach jeder Erneuerung haette nginx weiter das alte Zertifikat
  ausgeliefert, fuer *alle* 20 Domains. `reload-nginx.sh` behebt das.

## Pruefen, ob alles steht

```bash
# gegen die echte Instanz, ueber nginx, TLS und WebSocket
cd /opt/bitdm/secure-messenger/server
BITDM_TEST_BASE=https://relay.bitdm.net /opt/bitdm-relay/venv/bin/python test_relay.py
```

Ein Lauf gegen `127.0.0.1` laesst die halbe Kette aus. Genau dort sitzen die
Fehler, die man beim Deployen macht.

```bash
systemd-analyze security bitdm-relay        # Stand 25.07.2026: 0.9 SAFE
curl -o /dev/null -w '%{http_code}\n' https://relay.bitdm.net/health   # 403
ss -tlnp '( sport = :8465 )'                # nur 127.0.0.1
ufw status | grep 8465                      # muss LEER sein
```

## Aktualisieren

```bash
cd /opt/bitdm && git pull
systemctl restart bitdm-relay
```

### IndexNow-Hook nach einem Pull

Der Hook in `git-hooks/post-merge` meldet geänderte Webseiten. Er gehört als
**root-eigene Kopie nach `/usr/local/sbin`**, nicht als Verweis in den
Arbeitsbaum: Git startet einen Hook als der Nutzer, der `git pull` ausführt
(also root), und ein Verweis auf eine versionierte Datei würde nach dem Pull
schon deren neue Fassung als root starten. Die Kopie startet `indexnow.py`
außerdem nur als unprivilegierten Nutzer:

```bash
useradd --system --no-create-home --shell /usr/sbin/nologin bitdm-waechter
install -o root -g root -m 0755 \
  /opt/bitdm/secure-messenger/deploy/git-hooks/post-merge \
  /usr/local/sbin/bitdm-post-merge
ln -sfn /usr/local/sbin/bitdm-post-merge /opt/bitdm/.git/hooks/post-merge
```

Ändert sich der Hook im Repository, wird die Kopie nach der Prüfung von Hand
mit `install` erneuert. Der Hook kann dann nur noch als `bitdm-waechter`
laufen; Schreibzugriff auf `main` bei GitHub ist damit kein Weg mehr zu root
auf dem Haupt-VPS.

### Aenderung vom 25.09.2026 (Audit) aufspielen — Haupt-VPS

`install-relay.sh` NICHT erneut laufen lassen: es schreibt die Unit neu und
nimmt dabei alles mit, was dort von Hand dazugekommen ist (z. B. das
`EnvironmentFile` mit dem Blob-Geheimnis oder `BITDM_PUSH_TARGET`). Stattdessen
gezielt:

```bash
cd /opt/bitdm && git pull
D=/opt/bitdm/secure-messenger/deploy
V=/etc/nginx/sites-available/relay.bitdm.net
STAMP=$(date +%F-%H%M)
cp -a /etc/nginx/conf.d/bitdm-relay-limits.conf{,.$STAMP}
cp -a /etc/nginx/snippets/bitdm-relay-proxy.conf{,.$STAMP}
cp -a "$V" "$V.$STAMP"
cp -a /etc/nginx/sites-available/relay-onion{,.$STAMP}

# 1. Zonen (IPv6 je /64, neue Namen) und Proxy-Schnipsel (leert X-BitDM-Onion)
#    direkt aus install-relay.sh ziehen:
sed -n "/<<'LIM'\$/,/^LIM\$/p"   $D/install-relay.sh | sed '1d;$d' > /etc/nginx/conf.d/bitdm-relay-limits.conf
sed -n "/<<'SNIP'\$/,/^SNIP\$/p" $D/install-relay.sh | sed '1d;$d' > /etc/nginx/snippets/bitdm-relay-proxy.conf

# 2. Den bestehenden vHost nachziehen (neue Zonennamen, error_log crit,
#    X-BitDM-Onion in /ws leeren, JSON fuer 502/504):
sed -i \
 -e 's/zone=bitdm_relay_req burst=/zone=bitdm_relay_req64 burst=/g' \
 -e 's/limit_conn bitdm_relay_conn 128;/limit_conn bitdm_relay_conn64 128;/' \
 -e 's#\(error_log  */var/log/nginx/[^ ]*\.error\.log\) warn;#\1 crit;#' \
 -e '/location = \/ws {/,/}/ s/^\( *\)proxy_set_header X-Forwarded-Proto \$scheme;$/&\n\1proxy_set_header X-BitDM-Onion     "";/' \
 -e '/return 429 .{"detail":"zu viele Anfragen"}.;/{n;s/^    }$/    }\n    error_page 502 504 = @relay_weg;\n    location @relay_weg {\n        default_type application\/json;\n        return 503 '"'"'{"detail":"Relay voruebergehend nicht erreichbar"}'"'"';\n    }/}' \
 "$V"
grep -n 'bitdm_relay_req64\|bitdm_relay_conn64\|crit;\|X-BitDM-Onion\|relay_weg' "$V"   # 4x req64, 1x conn64, crit, Onion, relay_weg

# 3. Onion-vHost und tor: siehe onion/README.md, "Aufspielen der Aenderung".
cp $D/onion/relay-onion.nginx /etc/nginx/sites-available/relay-onion

# 4. Mehr Dateideskriptoren fuer den Relay, ohne die Unit neu zu schreiben:
mkdir -p /etc/systemd/system/bitdm-relay.service.d
printf '[Service]\nLimitNOFILE=16384\n' > /etc/systemd/system/bitdm-relay.service.d/nofile.conf
systemctl daemon-reload

# 5. Stand ein BITDM_BLOB_MAX von frueher in der Unit, gilt die neue
#    Stueckgrenze (33 MiB) nicht — dann entfernen (auch auf dem Storage-VPS):
systemctl cat bitdm-relay | grep -n BITDM_BLOB_MAX

nginx -t && systemctl reload nginx
systemctl restart bitdm-relay     # legt beim Start die neuen Indizes an
journalctl -u bitdm-relay -n 20 --no-pager
curl -s -o /dev/null -w '%{http_code}\n' https://relay.bitdm.net/health   # 403
```

**Datenbank:** keine Handarbeit. Beim ersten Start legt `init_db` die Indizes
`idx_queue_paar (recipient, recipient_device, sender)`, `idx_queue_absender
(sender)` und `idx_blob_marken_ts (ts)` an und wirft danach den nun
ueberfluessigen `idx_queue_empfaenger` weg — `CREATE INDEX IF NOT EXISTS`,
also bei jedem weiteren Start ein Nichts. Bei einigen tausend Zeilen dauert es
Millisekunden. Zurueck auf die alte Fassung geht ohne Weiteres: sie legt
`idx_queue_empfaenger` beim Start wieder an und stoert sich an den neuen nicht.

Der Dienst laeuft direkt aus dem Git-Verzeichnis, das ihm gehoert **nicht** —
er kann seinen eigenen Code nicht veraendern. Das ist Absicht.

### Aenderung vom 22.11.2026 (WebSocket ohne Kompression) aufspielen

Neue Installationen bekommen `--ws-per-message-deflate false` mit
`install-relay.sh`. Ein bestehender Relay braucht es per Drop-in, ohne die Unit
neu zu schreiben (`install-relay.sh` NICHT erneut laufen lassen). Warum: mit
permessage-deflate ist die Quittung eines echten Rahmens auf der Leitung
kleiner als die eines Tarnrahmens (QA-Bericht vom 18.11.2026, T3-COVER).
Die App bietet ab dieser Fassung keine Kompression mehr an, Browser tun es
aber immer — nur der Relay kann sie dort abstellen.

```bash
# Die bestehende ExecStart-Zeile ansehen und GENAU SO uebernehmen, nur mit
# dem zusaetzlichen Schalter. Ein Drop-in muss ExecStart erst leeren.
systemctl cat bitdm-relay | sed -n '/^ExecStart=/,/[^\]$/p'
systemctl edit bitdm-relay
#   [Service]
#   ExecStart=
#   ExecStart=<die Zeile von oben> --ws-per-message-deflate false
systemctl daemon-reload
systemctl restart bitdm-relay
journalctl -u bitdm-relay -n 20 --no-pager
```

Pruefen (vom eigenen Rechner): die Antwort auf den Handschlag darf keine
`Sec-WebSocket-Extensions`-Zeile mehr enthalten.

```bash
curl -s -i -N --http1.1 -H 'Connection: Upgrade' -H 'Upgrade: websocket' \
  -H 'Sec-WebSocket-Version: 13' -H 'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==' \
  -H 'Sec-WebSocket-Extensions: permessage-deflate' \
  https://relay.bitdm.net/ws --max-time 3 | grep -i '^sec-websocket-extensions' \
  || echo 'keine Kompression'
```
