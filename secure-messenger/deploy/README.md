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
| `BITDM_WS_PREAUTH_MAX` | 1000 | gleichzeitig nicht angemeldete WebSockets; darueber Close 1013 |
| `BITDM_WS_MAX` | 7500 | gleichzeitig angemeldete WebSockets; darueber bekommt nur der Neue eine Absage (`code: ueberlastet`, Close 1013). **Gehoert zu `MemoryMax`**, rund 15 je MiB |
| `BITDM_FRAME_BURST` / `BITDM_FRAME_REFILL` | 1000 / 50 pro s | Rahmen je Verbindung, jede Art; darueber Close 4429 |
| `BITDM_LIVE_BURST` / `BITDM_LIVE_REFILL` | 600 / 20 pro s | Live-Durchreichen an alte Clients (ohne Empfangsnachweis), je Absender |
| `BITDM_BLOB_MAX` | 33 MiB | groesstes Stueck je Marke — **muss zu `bitdm-blob` passen** |
| `BITDM_BLOB_QUOTA` | 25 GiB | Marken je Adresse und Tag |
| `BITDM_BLOB_QUOTA_TOTAL` | 200 GiB | **seit 23.10.2026 im Lager** (`bitdm-blob`): geschriebene Bytes je Tag; der Relay liest es nicht mehr (Audit SV-2) |
| `BITDM_NEUE_ADRESSEN` | 100 | **neue** Adressen je Herkunft und Tag (IPv6 je /48); Erneuern und weitere Geraete zaehlen nicht (Audit SV-3) |
| `BITDM_NEUE_ADRESSEN_ONION` | 500 | neue Adressen je Tag ueber den Onion-Dienst, fuer alle Tor-Nutzer zusammen |
| `BITDM_NIE_VERBUNDEN_TTL` | 48 h | eine Adresse, die sich nach dem Registrieren nie per `/ws` angemeldet hat, wird danach geraeumt (sonst `BITDM_GERAET_TTL`, 30 Tage) |
| `BITDM_GERAETELISTE_TTL` | 1 Jahr | so lange bleibt die Geraeteliste einer Adresse, die kein Geraet mehr hat; hat sich nie eines angemeldet, gilt `BITDM_NIE_VERBUNDEN_TTL` |
| `BITDM_PUSH_PARALLEL` | 200 | Geraete, die gleichzeitig angestossen werden; je Geraet hoechstens ein Anstoss unterwegs plus einer fuer alles, was waehrenddessen kam (Audit SV-7). Darueber entfaellt der Anstoss, die Nachricht bleibt in der Warteschlange |
| `BITDM_RELAY_NAMEN` | leer | Namen, unter denen die App diesen Relay erreicht, durch Kommas getrennt (z. B. `relay.bitdm.net,<onion>.onion`). Nur dafuer nimmt der Relay die Anmeldung mit Kontext an (Audit KR-2); leer = nur die alte Form. `install-relay.sh` traegt die Domain ein, die Onion-Adresse von Hand anhaengen. **Ohne Port** (`relay.bitdm.net`, nicht `relay.bitdm.net:443`): ungueltige Eintraege werden beim Start abgelehnt und mit `[!]` im Journal gemeldet, die angenommenen Namen stehen dort mit `[i] Relay-Namen` |
| `BITDM_ANMELDUNG_PFLICHT` | aus | genau `1`: die alte Anmeldeform ohne Kontext (Apps bis 2.0.0) wird abgewiesen. **Erst einschalten, wenn keine solche App mehr unterwegs ist** |
| `BITDM_SPERRLISTE` | `/var/lib/bitdm-relay/sperrliste.txt` | Datei mit gesperrten Adressen (eine je Zeile, `#` fuer Kommentare), wird ohne Neustart neu gelesen; fehlt sie, ist niemand gesperrt. Siehe „Adressen sperren“ |

**Die Deckel der Warteschlange weisen ab, sie loeschen nichts** (seit
22.12.2026). Vorher fiel am Deckel die aelteste wartende Nachricht: der Absender
hatte sein `ack`, und niemand erfuhr davon. Jetzt bekommt die NEUE Nachricht
"Warteschlange voll", bleibt in der App als "wird gesendet" stehen und geht
spaeter von selbst noch einmal hinaus. Damit ein Fremder ein Geraet nicht
zustellen kann, darf ein Einzelner umso weniger liegen haben, je voller das
Geraet oder die Tabelle ist (`TOPF_STUFEN`): bis zur Haelfte seinen vollen
Deckel, bis drei Viertel ein Zehntel, darueber ein Hundertstel.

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
