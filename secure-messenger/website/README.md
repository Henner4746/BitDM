# BitDM — Website

Statische Seiten, **live unter https://bitdm.net**. Keine Build-Schritte, keine
Abhängigkeiten, keine Fremdanfragen zur Laufzeit.

```
website/
├─ index.html      Startseite
├─ vs.html         BitDM neben anderen Messengern (Vergleich)
├─ docs.html       Server selbst betreiben
├─ privacy.html    Datenschutzerklärung + Impressum   ← Play-Pflicht
├─ terms.html      Nutzungsregeln, Meldeweg, Sperre am Relay   ← winget 2.12
├─ add.html        Ziel der Einladungslinks bitdm.net/add#<ID> (noindex, nicht in der Sitemap)
├─ 404.html        „Seite nicht gefunden“ (noindex, nicht in der Sitemap; braucht eine Zeile in nginx)
├─ what-bitdm-is-good-for.html              wofür BitDM gut ist und wofür nicht
├─ messenger-without-phone-number.html      Ratgeber: ohne Telefonnummer
├─ messaging-without-internet-bluetooth.html Ratgeber: ohne Internet, per Bluetooth
├─ anonymous-messenger-without-account.html Ratgeber: anonym, ohne Konto
├─ llms.txt        maschinenlesbare Kurzfassung für KI-Werkzeuge
├─ robots.txt      alles lesbar ausser /app/
├─ sitemap.xml     alle Seiten oben außer add.html und 404.html, + llms.txt, je mit .html
├─ 1e0f…5274.txt   IndexNow-Schlüssel (öffentlich mit Absicht, siehe unten)
├─ favicon.ico     Seitenzeichen 16/32/48 px, favicon.svg dasselbe als Vektor
├─ bilder/bitdm-zeichen.svg  das volle Zeichen als Vektor (app/tool/symbol)
├─ bilder/app/     Bildschirmfotos der App (siehe unten), nicht von Hand ändern
├─ bilder/         App-Icon, dazu vorschau-de.png und vorschau-en.png (1200 × 630, Vorschaubild für geteilte Links)
├─ fonts/          Doto + Chivo Mono (SIL OFL, lokal eingebettet): die Seiten laden .woff2, die .ttf sind die Quelle
└─ README.md
```

## Startseite und Themenseiten werden gebaut (seit 27.12.2026)

`index.html` und die Themenseiten (ein Thema je Seite) baut `python deploy/webseite_bauen.py`.
Texte und Prüfwerte stehen in `deploy/webseite/inhalt.py`, das Aussehen in `deploy/webseite/stil.css`.
Das Ergebnis wird mit eingecheckt, der Server liefert nur fertige Dateien. **Bei jeder neuen Version**
`V` und `WERTE` in `inhalt.py` nachziehen und neu bauen.

Vergleich, Server, Datenschutz, Nutzungsregeln, SideStore-Anleitung und die Ratgeber kommen aus
`deploy/webseite/alt/`. **Texte dort ändern, nicht in `website/`.** Von Hand gepflegt bleiben nur `add.html` und `404.html`.

**Google:** Die Startseite soll bei „BitDM“ vorn stehen. „BitDM“ bleibt darum in Überschrift, Titel und
Beschreibung, bestehende Adressen bleiben gültig, und die alten Sprünge (`/#faq` und so weiter) führen
auf die neuen Seiten.

## Warum sie so aussieht, wie sie aussieht

Die Gestaltung erbt die Nocturne-Welt aus App und Prototyp und tritt als
**Frontplatte eines Signalgeräts** auf — Anzeigen, eingebrannte Beschriftungen,
Statusleuchten. Der Richtungsvertrag steht im Kopfkommentar von `index.html`,
die durchgehenden Systemregeln in `../DESIGN.md`.

**Der erste Bildschirm spricht einfache Sprache** (seit 22.12.2026): was BitDM
ist, wofür es gut ist, wie man anfängt. Fachwörter und Einschränkungen stehen
weiter unten, vor allem unter „Was BitDM nicht kann“ und „Wie sicher ist
BitDM?“. In allen Texten heißt es **ID** (nicht „Adresse“) und **Version**
(nicht „Fassung“).

Eine Regel ist keine Gestaltungslaune, sondern Produktversprechen: **die Seite
lädt nichts von Dritten.** Keine Schriften von Google, keine Skripte, keine
Zählpixel. Ein Datenschutz-Messenger, dessen Website Besucher verfolgt,
widerlegt sich selbst. `performance.getEntriesByType('resource')` liefert auf
beiden Seiten eine leere Liste — das ist nachprüfbar, nicht behauptet.

## Vor dem Livegang zu erledigen

| # | Was | Warum |
|---|---|---|
| 1 | **Anschrift im Impressum ergänzen** (`privacy.html`, Abschnitt „Verantwortlicher") | Google Play verlangt eine vollständige Entwickleridentität. Ohne das wird die App abgelehnt. |
| 2 | **Data-Safety-Formular** in der Play Console ausfüllen, **passend zu dieser Seite** | Play prüft auf Widersprüche zwischen Formular und Datenschutzerklärung. |
| 3 | Play-Link setzen, sobald verfügbar | In `index.html` die Bedienleiste, Slot „Google Play" |
| 4 | APK + SHA-256-Fingerabdruck eintragen | Slot „Direkter Download". Erst wenn mit dem echten Release-Schlüssel signiert. |
| 5 | ~~Serverprotokoll ohne IP-Adressen~~ | ✅ **erledigt** — Format `bitdm_noip`, im Betrieb verifiziert: null IP-Treffer im Protokoll. |

Eine Zusage in der Datenschutzerklärung, die der Server nicht einhält, wäre eine
falsche Angabe gegenüber Google **und** gegenüber den Nutzern. Punkt 5 ist
deshalb bereits umgesetzt und nachgewiesen; die Punkte 1 bis 4 stehen noch aus.

## Skripte in den Seiten

Jede Seite nennt oben in einer eigenen CSP die Fingerabdrücke ihrer Skripte.
**Nach jeder Änderung an einem `<script>`** im Ordner `secure-messenger`:

```bash
python deploy/webseite_skripte.py website
```

Sonst steht das Skript still; `app/test/web/webseite_skripte_test.dart` merkt es
vorher. Warum: `../deploy/webapp/README.md`, „Eine Adresse für Webseite und App“.
Auch `experimentell/` braucht das, vor dem Packen.

## Bei jedem Release nachziehen

- **Dateinamen, Größen und Version** der Downloads stehen in `index.html`
  **und** in `add.html` (je Gerät und unter „Anderes Gerät“). Beide anfassen,
  `app/test/web/einladungsseite_test.dart` vergleicht sie.
- **Linux** lädt seit 22.12.2026 direkt vom GitHub-Release
  (`…/releases/download/v<fassung>/bitdm-linux-x64-<fassung>.tar.gz`): zweimal in
  `index.html`, zweimal in `add.html` und in den READMEs. Der Prüfwert steht in
  der Linux-Karte von `index.html`; aus der geladenen Datei rechnen und mit der
  `.sha256` am Release vergleichen. Erst einspielen, wenn das Paket am Release
  hängt, sonst führt der Knopf ins Leere.
- Der Satz zu den Benachrichtigungen in der Linux-Karte heißt seit 2.2.0:
  „Benachrichtigungen sind dabei, auf einem echten Rechner aber noch nicht
  geprüft.“ Ganz entfallen darf er erst, wenn sie unter Linux auf einem echten Rechner geprüft sind
  (siehe `../docs/LINUX.md`). Nie einen Termin versprechen.
- Die Hilfe-Antworten der App zu Obtainium und F-Droid
  (`app/lib/texte/hilfe.dart`) müssen zu `index.html` passen („In Obtainium
  hinzufügen“, Bereich `#download`).
- Die Schritte beim Installieren (Warnung, „Dieser Quelle vertrauen“,
  „Installieren“) stehen in `index.html`, `add.html` und beiden READMEs.
- Der Anker `#grenzen` („Was BitDM nicht kann“) ist ein Ziel aus der App
  („Mehr erfahren“ im Einstieg und unter Über BitDM) und muss bleiben.
- `privacy.html` beschreibt, was die Server speichern und wie lange. Ändert sich
  am Relay oder am Zwischenlager eine Frist, eine Tabelle oder ein Protokoll,
  gehört die Änderung im selben Zug dorthin.
- Die häufigen Fragen stehen in `index.html` zweimal: sichtbar und als
  JSON-LD im Kopf (englisch). Immer beide ändern.

## Experimentelle Seiten

Ganz unten auf der Startseite (`#experimentell`) stehen andere Gestaltungen
derselben Seite zum Ausprobieren, seit 24.12.2026. Nur auf Deutsch.

- Jede liegt unter `experimentell/<name>/index.html`, mit eigenen Bildern und
  Schriften daneben. Der Ordner steht in `.gitignore` (rund 20 MB) und kommt
  wie `app/` als Paket auf den Server.
- Die Vorschaubilder dafür liegen in `bilder/experimentell/` und sind in git.
- Jede Seite hat `noindex`, zeigt mit `canonical` auf die Startseite und hat
  oben einen Reiter „Experimentell“, der zurückführt. In die Sitemap gehören
  sie nicht.
- Sie laufen unter derselben Content-Security-Policy wie die Startseite: alles
  in einer Datei, nichts von Dritten.
- **Bei jedem Release:** Versionsnummer, Größen und Prüfwerte stehen auch dort.
  Die Downloads zeigen auf die genannte Version auf bitdm.net. Solange die alten
  Dateien liegen bleiben, gehen sie weiter, veralten aber.

## Bilder der App neu erzeugen

`screenshots.html`, die Reihe und die Karten der Startseite, die Bilder der Themenseiten, die README und
die F-Droid-Bilder (`app/fastlane/`) kommen aus einem Lauf. Die App zeichnet sie selbst, auf Deutsch und
Englisch, mit erfundenen Namen und Chats:

```bash
BILD_RECHNER=<ssh-Name> BILD_PFAD=<Ordner von flutter> bash deploy/webseite/bilder_neu.sh   # dort zeichnen
bash deploy/webseite/bilder_neu.sh                                                          # oder hier
python deploy/webseite/vorschau.py                                                              # danach: das Bild für geteilte Links
```

- Motive und Geschichte: `app/test_manuell/galerie_bilder_test.dart` und `galerie_buehne.dart`.
- Unterschriften, Reihenfolge und welche Seite welches Bild zeigt: `deploy/webseite/bilder.py`.
- **Ein neues Thema** braucht je eine Zeile in `_themen` (Test) und unter „Aussehen“ (`bilder.py`).
- Danach jedes Bild ansehen. Das Skript legt dafür `uebersicht-de.png` und `uebersicht-en.png` an.

## Schriften und Vorschaubilder neu erzeugen

Beides entsteht auf dem Bauserver, nicht am PC, und liegt fertig im Repo.

```bash
python3 -m venv venv && venv/bin/pip install fonttools brotli
venv/bin/fonttools ttLib.woff2 compress fonts/ChivoMono.ttf   # ebenso Doto.ttf
```

Eine geänderte Schrift braucht einen neuen Dateinamen, denn die Browser
behalten sie bis zu einem Jahr. Die Vorschaubilder sind Bildschirmfotos einer
kleinen HTML-Seite in 1200 × 630 mit denselben Farben und Schriften. Die
Angaben `og:image`, `og:image:width` und `twitter:card` stehen in jeder Seite;
`add.html` hat bewusst kein `og:url`, damit kein Dienst eine Einladung ohne ihre
ID weitergibt.

## Einladungsseite `/add`

`add.html` liest die ID nur aus `location.hash`; der Teil nach `#` geht nie an
den Server. Gültig sind 56 Zeichen aus a–z und 2–7, Groß- und Kleinschreibung,
Bindestriche und Leerzeichen zählen nicht. Alles ab dem ersten `&` oder `?` in
diesem Teil wird übergangen und nie angezeigt (Platz für spätere Zusätze); die
App hält es genauso (`app/lib/core/einladung.dart`).

**Ein Weg je Gerät** (seit 22.12.2026), erkannt nur an der Browserkennung:

- **Android:** laden, installieren, „Einladung öffnen“ (`bitdm://add/<ID>`, der
  verlässliche Weg in die App, weil Android ab 12 https-Links ohne autoVerify
  im Browser lässt). Ist die Seite 1,5 s nach dem Tippen noch vorn, sagt sie,
  dass BitDM fehlt. Der Download kopiert die Einladung gleich mit, falls jemand
  nicht zur Seite zurückfindet.
- **iPhone und iPad:** „Im Browser starten“ und die vier Schritte zum
  Home-Bildschirm. Die Reihenfolge ist wichtig: vom Home-Bildschirm aus hat
  BitDM einen eigenen Speicher und kennt weder die Identität noch die Einladung
  aus Safari. Deshalb erst kopieren und ablegen, dann einrichten.
- **Mac, Chromebook:** „Im Browser starten“. Am Mac darunter der Weg zum
  Programm auf der Startseite.
- **Windows, Linux:** „Im Browser starten“ zuerst, dort ist die Einladung schon
  ausgefüllt. Darunter der Weg als Programm: laden, „Einladung kopieren“, in
  BitDM einfügen, denn `bitdm://` ist dort noch nicht überall angemeldet.
  Unbekannte Geräte sehen beide Downloads.

Für die Web-App immer `/app/#add=<ID>` verlinken, nie `?add=<ID>`, denn der Teil
nach `#` geht nicht an den Server. Aus demselben Grund hat die Seite keine
Sprungmarken (`href="#…"`), sie würden die ID aus der Adresse werfen. Ein
Inline-Skript, kein externes, nichts wird gesendet. Die Seite hat `noindex` und
steht bewusst nicht in `sitemap.xml`; nginx liefert `/add` über
`try_files $uri.html` aus.

`terms.html` steht in der Sitemap. `deploy/indexnow.py` und der Such-Wächter
lesen die Sitemap, die Seite muss also beim nächsten Einspielen der Website mit
ausgeliefert werden.

## Cloudflare

`bitdm.net` läuft über den Cloudflare-Proxy (orange Wolke). Das hat drei Folgen,
die man kennen muss:

1. **Cloudflare sieht jeden Besucher** — IP, Zeitpunkt, aufgerufene Seite. Das
   ist in der Datenschutzerklärung unter „Weitergabe an Dritte" benannt, samt
   Hinweis auf die USA und die Standardvertragsklauseln. Wird der Proxy
   abgeschaltet, muss dieser Abschnitt wieder raus.
2. **Am Ursprung kommt nur Cloudflare an.** `$remote_addr` ist eine
   Cloudflare-Adresse, nicht die des Besuchers. Die echte stünde in
   `CF-Connecting-IP` — **die stellen wir bewusst nicht wieder her.** Dadurch
   sieht unser Server tatsächlich keine Besucher-IPs, und genau das sagt die
   Erklärung zu.
3. **Der Relay-Server darf NIE über Cloudflare laufen.** Bei der Website sieht
   Cloudflare, wer eine öffentliche Infoseite liest. Beim Relay sähe es, wer
   wann mit wem verbunden ist — also exakt die Metadaten, die das ganze Produkt
   klein zu halten versucht. Für `relay.bitdm.net` gilt: **graue Wolke,
   DNS only.**

Cloudflare steht auf „Full (strict)", erwartet am Ursprung also ein gültiges
Zertifikat. Fehlt der vHost, antwortet die Domain mit **HTTP 526** — kein
Konfigurationsfehler, sondern die korrekte Meldung für „Ursprung noch nicht
eingerichtet".

### Frühere Adresse

Die Seite lag kurzzeitig unter `app.henrik.click`. Diese Domain wurde am
25.07.2026 aufgegeben: DNS-Eintrag gelöscht, nginx-vHost und Let's-Encrypt-
Zertifikat entfernt. Sonst wäre die Zertifikatserneuerung nach ~60 Tagen in
einen Dauerfehler gelaufen, weil certbot die Domain nicht mehr erreicht.

**Falls in der Play Console noch `app.henrik.click` steht: umtragen.** Die
Adresse ist tot, und Play verlangt eine erreichbare, nicht geoblockte URL.

## Deployment auf dem VPS

**Ist bereits ausgerollt.** Die Seite läuft unter https://bitdm.net.
Dieser Abschnitt hält fest, wie — und wo es Fallstricke gab.

### Quelle: git statt Dateikopie

Der Server holt sich den Stand selbst über einen **schreibgeschützten
Deploy-Key**:

```bash
git -C /opt/bitdm pull
```

Mehr ist ein Update nicht. Der private Schlüssel liegt unter
`/root/.ssh/bitdm_deploy` und hat den Server nie verlassen; auf GitHub ist nur
der öffentliche Teil als *read-only* Deploy-Key eingetragen. nginx liefert
direkt aus dem Arbeitsverzeichnis (`root /opt/bitdm/secure-messenger/website`),
es gibt also keine zweite Kopie, die veralten könnte.

### Zwei Fallstricke, die Zeit gekostet haben

**1. `add_header` im `location`-Block löscht die Elternebene.**
Ein `add_header Cache-Control` in `location ~* \.html$` hat sämtliche
Sicherheitsheader der Serverebene entfernt — CSP, X-Frame-Options und den Rest,
und zwar ausgerechnet für die HTML-Seiten. Von außen sah man davon nichts außer
fehlenden Headern. Deshalb steht in den Location-Blöcken jetzt nur `expires`,
das Cache-Control ohne diesen Nebeneffekt setzt.

**2. `http2 on;` gibt es erst ab nginx 1.25.**
Auf dem Server läuft 1.18, dort heißt es `listen 443 ssl http2;`. Der
Konfigurationstest schlägt sonst fehl — nginx läuft dabei mit der alten
Konfiguration weiter, die anderen vHosts sind also nicht betroffen.

### Aktive Konfiguration

`/etc/nginx/sites-available/bitdm.net`:

```nginx
server {
    listen 80;
    listen [::]:80;
    server_name bitdm.net;

    location /.well-known/acme-challenge/ { root /var/www/acme; }
    location / { return 301 https://$host$request_uri; }
}

server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name bitdm.net;

    root /opt/bitdm/secure-messenger/website;
    index index.html;

    ssl_certificate     /etc/letsencrypt/live/bitdm.net/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/bitdm.net/privkey.pem;
    include /etc/letsencrypt/options-ssl-nginx.conf;
    ssl_dhparam /etc/letsencrypt/ssl-dhparams.pem;

    access_log /var/log/nginx/bitdm.net.log bitdm_noip;

    add_header X-Frame-Options        "DENY"        always;
    add_header X-Content-Type-Options "nosniff"     always;
    add_header Referrer-Policy        "no-referrer" always;
    add_header Permissions-Policy     "geolocation=(), microphone=(), camera=(), interest-cohort=()" always;
    add_header Content-Security-Policy "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; font-src 'self'; img-src 'self' data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'" always;

    location / { try_files $uri $uri.html $uri/ =404; }
    # KEIN add_header hier — siehe Fallstrick 1.
    location ~* \.ttf$  { expires 1y; }     # neu: \.(ttf|woff2)$, siehe unten
    location ~* \.html$ { expires 10m; }
    location ~ /\.      { deny all; }
    # NACH der Sperre: sonst lieferte sie jede .txt unter /.well-known/ aus.
    location ~* \.txt$  { charset utf-8; }

    # security.txt (RFC 9116). Die Sperre oben trifft auch /.well-known/;
    # geoeffnet wird genau diese eine Datei.
    location = /.well-known/security.txt {
        alias /opt/bitdm/secure-messenger/website/security.txt;
        charset utf-8;
    }
    # llms.txt ist der Name nach llmstxt.org; manche Pruefer fragen /llm.txt.
    location = /llm.txt {
        alias /opt/bitdm/secure-messenger/website/llms.txt;
        charset utf-8;
    }
}
```

**Beim nächsten Ausrollen dazu** (seit 22.12.2026 gibt es `404.html` und die
WOFF2-Schriften, live ist die Konfiguration oben): die eigene Fehlerseite, ein
Jahr Haltbarkeit auch für `.woff2`, und `*.md` samt `_test-*` nicht mehr
ausliefern. Die fertigen Zeilen und die Prüfbefehle stehen in
`../deploy/README.md`, Abschnitt „Die Webseite“. Ohne sie läuft die Seite
genauso, nur zeigt ein falscher Link weiter die nackte Meldung von nginx.

**Die Textdateien im Wurzelordner** (seit 18.10.2026):

| Datei | Wofür |
|---|---|
| `security.txt` | Meldeweg für Schwachstellen nach RFC 9116, ausgeliefert unter `/.well-known/security.txt`. **Läuft am 01.10.2027 ab**; der Workflow `security-txt.yml` wird 30 Tage vorher rot. Verlängern heißt: `Expires` höchstens ein Jahr nach vorn setzen und ausrollen. |
| `llms.txt` | Kurzfassung für Sprachmodelle (llmstxt.org), auch unter `/llm.txt` |
| `ai.txt` | KI-Training ausdrücklich erlaubt, auch für große Firmen (seit 18.10.2026, vorher verboten); dieselbe Erlaubnis steht als `Content-Signal` in der robots.txt. |
| `humans.txt` | wer dahintersteht, nur mit GitHub-Namen |
| `ads.txt` | Platzhalter nach IAB: keine Werbung, niemand darf Werbeplätze verkaufen |

Bis 18.10.2026 war die robots.txt, die Besucher sahen, länger als die Datei
hier: Cloudflare setzte einen eigenen Block davor (`ai-train=no` und 32
gesperrte KI-Crawler wie GPTBot und ClaudeBot). Eingestellt wird das im
Cloudflare-Dashboard unter Security → Settings → Bot traffic → „Configure AI
bot policies“: Search, Agent und **Training stehen auf Allow**, „Bot Preference
Sync“ ist an und setzt dann nichts mehr davor. Taucht der Block wieder auf, hat
dort jemand „Training“ auf Disallow gestellt.

Der Ausschnitt zeigt die Website; der Block für die Web-App unter `/app/`
steht in `../deploy/webapp/README.md`. Live liegt die Datei unter
`sites-enabled/` als eigene Datei, nicht als Verweis — wer sie ändert, ändert
dort.

**Eine Seite, eine Adresse.** Wegen `$uri.html` liefert nginx jede Seite auch
ohne Endung aus: `/vs` und `/vs.html` sind derselbe Inhalt unter zwei
Adressen. Für Suchmaschinen ist das eine Dublette. Die gültige Form ist die
mit `.html` — so steht sie in der Sitemap, in `og:url`, in `llms.txt` und als
`<link rel="canonical">` im Kopf jeder Seite, und so verlinkt die Startseite.
Die endungslose Form bleibt erreichbar, damit alte Links nicht brechen.

**Das Seitenzeichen liegt als Datei vor, nicht im HTML.** Bis Oktober 2026
stand es als `data:`-Bild im `<link rel="icon">`. Browser zeigen das, Google
aber nicht: für die Suchergebnisse braucht es eine abrufbare Adresse, und
`/favicon.ico` lieferte 404 (so in den Crawling-Statistiken der Search
Console). Jetzt verweist jede Seite auf `/favicon.ico` (48 px, für Google) und
`/favicon.svg`, jeweils mit `?v=2`: Cloudflare haelt beide bis zu 4 Stunden im Zwischenspeicher (`max-age=14400`), und nach dem Wechsel auf das Zeichen F1 (24.10.2026) lieferte es sonst das alte Zeichen aus. Bei einem neuen Zeichen die Zahl hochzaehlen.

`/etc/nginx/conf.d/bitdm-noip-log.conf`:

```nginx
log_format bitdm_noip '[$time_local] "$request" $status $body_bytes_sent';
```

Kein `$remote_addr`, kein `$http_x_forwarded_for`, kein `CF-Connecting-IP`. Was
nicht protokolliert wird, kann weder erbeutet noch herausverlangt werden.
Aufbewahrung 7 Tage über `/etc/logrotate.d/bitdm.net`, passend zur Zusage
in der Datenschutzerklärung.

Zertifikat von Let's Encrypt, Erneuerung über den vorhandenen `certbot.timer`.

## Prüfen nach dem Deployment

```bash
curl -sI https://bitdm.net | head -20
```

Erwartet: `200`, die Sicherheitsheader, und **keine** Weiterleitung auf eine
andere Domain — Google Play verlangt eine direkt erreichbare, nicht geoblockte
URL für die Datenschutzerklärung.

Die Suchmaschinen stößt der Git-Hook nach dem Pull selbst an (siehe
IndexNow). Ohne Hook, oder um alle Seiten neu zu melden:

```bash
python3 /opt/bitdm/secure-messenger/deploy/indexnow.py
```

## IndexNow

bitdm.net stand im Oktober 2026 in keinem Suchindex — die Suche nach „BitDM"
fand das GitHub-Repo und bitdms.net, nie die Seite selbst. IndexNow meldet
geänderte Adressen ohne Konto an Bing, Yandex, Seznam und andere; Bing liefert
die Treffer für die ChatGPT-Suche und Copilot. Google nimmt nicht teil, dafür
braucht es die Search Console (Henriks Konto).

Den Nachweis, dass eine Meldung von uns kommt, liefert die Datei
`<schlüssel>.txt` in diesem Ordner: ihr Inhalt ist ihr eigener Name. Sie
**muss** öffentlich lesbar bleiben, sonst verwirft die Suchmaschine jede
Meldung — kein Geheimnis, nicht in die `.gitignore`, nicht löschen.

`../deploy/indexnow.py` meldet alle Adressen aus `sitemap.xml` (oder nur die
übergebenen), prüft aber vorher, ob die Schlüsseldatei **live** ausgeliefert
wird. Ohne diese Probe antwortet die API trotzdem mit 202 und verwirft die
Meldung später still. Erwartet: `HTTP 200` oder `202`. Nach jedem Deploy, der
Seiteninhalte ändert, einmal laufen lassen; `lastmod` in der Sitemap vorher
mitziehen.

Das Laufenlassen übernimmt `../deploy/git-hooks/post-merge`: nach jedem
`git pull` in `/opt/bitdm` meldet er nur die Seiten, die der Pull geändert hat
(`indexnow.py --seit ORIG_HEAD`). Gemeldet wird, was in der Sitemap steht, dazu
gelöschte `.html`-Seiten; Bilder, Schriften und `_test-*.html` nicht.

**Der Hook wird als Kopie außerhalb des Arbeitsbaums installiert und läuft
unprivilegiert.** Git startet `.git/hooks/post-merge` als root. Ein Verweis auf
eine Datei im Repository würde deshalb nach dem Pull schon die neue Fassung
aus dem Commit ausführen, bevor jemand sie ansehen kann. Einmal auf dem
Haupt-VPS einrichten:

```bash
useradd --system --no-create-home --shell /usr/sbin/nologin bitdm-waechter
install -o root -g root -m 0755 \
  /opt/bitdm/secure-messenger/deploy/git-hooks/post-merge \
  /usr/local/sbin/bitdm-post-merge
ln -sfn /usr/local/sbin/bitdm-post-merge /opt/bitdm/.git/hooks/post-merge
```

Der root-eigene Hook liest den Stand nur aus Git und startet `indexnow.py` über
`runuser -u bitdm-waechter`. Änderungen am Arbeitsbaum können damit nicht mehr
als root laufen. Ändert sich `post-merge` selbst, die Kopie nach dem Prüfen
von Hand mit demselben `install`-Befehl erneuern.

Ein Fehlschlag stört den Pull nicht; der Hook schreibt dann, wie man von Hand
meldet.

**Stand Bing, 23.10.2026:** Die Suche nach „BitDM" findet bitdm.net auf
Platz 1, aber nur die Startseite und mit altem Titel. `vs.html` und die drei
Ratgeberseiten fehlen dort, deshalb taucht BitDM bei allgemeinen Suchen wie
„Messenger ohne Telefonnummer" in Bing, Edge und Copilot nicht auf. IndexNow ist
nur ein Hinweis. Schneller geht es über die Bing Webmaster Tools (Henriks
Konto): dort die Seite per „Aus Google Search Console importieren" übernehmen,
das bestätigt die Domain und reicht die Sitemap ein. Eine Datei oder ein
Meta-Tag auf der Seite ist dafür nicht nötig.

## Sprache

Beide Sprachen liegen im HTML; umgeschaltet wird über ein Attribut auf `<html>`.
Der Text entsteht nicht erst durch ein Skript — wer Englisch liest, hat
Deutsch einen Klick entfernt schon geladen.

**Eine Regel für alle Seiten** (seit 22.12.2026): Wer die Sprache selbst
umgeschaltet hat, bekommt sie überall. Sonst entscheidet der Browser: beginnt
`navigator.language` mit `de`, ist die Seite deutsch, sonst englisch. Gemerkt
wird nur der eigene Klick (`localStorage` `bitdm-lang`), nie die Erkennung.
Vorher galt je Seite etwas anderes; wer von der deutschen Startseite zum
Vergleich ging, stand plötzlich auf einer englischen Seite.

Was ohne Skript gilt, zum Beispiel für Suchmaschinen, steht fest im HTML
(`<html lang>`, Titel, Beschreibung, Vorschaukarte):

- **Startseite, Vergleich, die drei Ratgeber:** englisch. Suchmaschinen und
  KI-Leser ordnen eine Seite nach diesen Angaben einer Sprache zu; mit
  `lang="de"` war der Vergleich für die Suche „BitDM vs Signal" eine deutsche
  Seite. Jeder Ratgeber beantwortet genau eine Suchfrage und hat deshalb einen
  sprechenden englischen Dateinamen. Die Antworten unter „Short answers“
  stehen wörtlich auch im FAQPage-Datenblock im Kopf; wer sie ändert, ändert
  beide. Fakten nur aus dem Repository; was dort fehlt, steht auch hier nicht.
- **`docs.html`, `privacy.html`, `terms.html`, `add.html`, `404.html`:**
  deutsch. Die Datenschutzerklärung ist ein deutscher Rechtstext.

Ein kleines Skript ganz oben im `<head>` setzt die Sprache, bevor etwas
gezeichnet ist, sonst blitzt die andere kurz auf. Der Titel im Reiter wechselt
mit (`<title data-de data-en>`). Eine neue Seite übernimmt beide Skripte
(oben im Kopf und unten vor `</body>`) unverändert von einer Unterseite.

Beim Ändern von Texten **immer beide Sprachfassungen anfassen**. Ein `.de`-Block
ohne passenden `.en`-Block erscheint sonst je nach Umschaltung als Lücke.
