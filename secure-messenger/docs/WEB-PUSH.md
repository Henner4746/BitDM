# Meldungen bei geschlossener Web-App (Browser-Push)

Stand: 25.12.2026. **Ab Werk aus.** Auf bitdm.net bietet der Relay es ab der Fassung
nach 2.3.1 an; einschalten muss es jeder Nutzer selbst. Es ist der einzige
Weg in BitDM, auf dem ein fremder Dienst erfährt, dass ein Gerät Nachrichten
bekommt.

Meldungen bei **offener** Web-App (Tab im Hintergrund, Fenster verdeckt) brauchen
nichts davon. Die macht der Browser selbst, ganz ohne fremden Dienst.

## Wie es geht

1. Der Nutzer schaltet unter Einstellungen › Meldungen & Empfang „Melden, wenn
   BitDM geschlossen ist“ ein. Der Text davor nennt den Dienst beim Namen: Apple (Safari, jedes iPhone),
   Google (Chrome und Verwandte) oder Mozilla (Firefox).
2. Der Browser meldet sich dort an und bekommt eine Adresse. BitDM gibt sie dem
   Relay über die bestehende Verbindung.
3. Wartet eine Nachricht und das Gerät ist nicht verbunden oder quittiert sie 20
   Sekunden lang nicht (weggelegtes Telefon, die Seite ist eingefroren), bittet der Relay
   `server/push_bote.py` um einen Anstoß. Der Bote schickt einen **leeren** Aufruf
   an die Adresse.
4. Der Service Worker (`app/web/melder.js`) zeigt „Vielleicht wartet eine neue
   Nachricht.“ Mehr weiß er nicht: Der Schlüssel liegt hinter dem App-Passwort.

In Edge gibt es den Schalter nicht: Der geht über Microsoft, und das wäre ein
vierter Empfänger.

Ohne App-Passwort gibt es den Schalter nicht. Dort ist die Identität nach dem
Schließen weg, und eine Meldung führte ins Leere.

**In der Ruhezeit** kommt der Hinweis trotzdem, aber ohne Ton (Chrome ab 43,
Firefox ab 132, Safari ab 16.6). Ganz weglassen geht nicht: Safari entzieht die
Anmeldung, wenn ein Anstoß unsichtbar bleibt, und Chrome zeigt dann einen eigenen
Satz. Angeheftete Chats kommen dabei nicht durch, denn der Anstoß sagt nicht, von wem
er ist. Den Relay die Ruhezeit beachten zu lassen, kam nicht in Frage: Dann wüsste er,
wann jemand schläft. Sprache und Ruhezeit liegen dafür unverschlüsselt im Browser,
solange der Push an ist.

## Was Apple, Google oder Mozilla dabei sehen

* **Dass** ein bestimmtes Gerät von bitdm.net angestoßen wird, **wann** und **wie
  oft**.
* **Die IP-Adresse des Geräts.** Der Browser hält selbst eine Verbindung dorthin.
* **Nicht:** wer schreibt, was, die BitDM-ID oder wie viele Nachrichten warten.
* **Die Adresse führt bei Apple und Google meist zu einem Konto.** Laut
  [US-Senator Wyden](https://www.wyden.senate.gov/news/press-releases/wyden-seeks-answers-from-justice-department-on-alleged-surveillance-of-apple-and-google-mobile-push-notifications)
  haben Behörden solche Daten schon abgefragt (Dezember 2023). Wer eine BitDM-ID
  **und** den Relay hätte, käme über diese Adresse zu einem Namen. Ohne
  Browser-Push gibt es diesen Weg nicht.

Auf Android vermeidet BitDM das mit UnifiedPush über einen eigenen Server. Im
Browser und auf dem iPhone gibt es diese Wahl nicht.

**Was dagegen eingebaut ist:**

| | |
|---|---|
| Doppelt aus | Der Relay bietet es nur an, wenn der Betreiber es einrichtet. Dann muss es jeder Nutzer selbst einschalten |
| Leerer Anstoß | kein Absender, kein Text, keine Anzahl |
| Verwischter Rhythmus | höchstens einer in 5 Minuten. Ist der letzte unbeantwortet, kommt erst nach 6 Stunden wieder einer |
| Adresse geht weg | beim Abschalten; ohne Netz bei der nächsten Verbindung. Bei „Alles löschen“ meldet sich der Browser beim Push-Dienst ab, und der Knopf in den Einstellungen löscht das Gerät auch gleich beim Relay. Nach dem Panik-Passwort und der Fernlöschung meldet sich BitDM mit Absicht nicht beim Relay: Dort fällt die Adresse beim nächsten Anstoß (der Dienst antwortet 404 oder 410), spätestens nach 30 Tagen |
| Nichts im Protokoll | weder der Relay noch der Bote schreiben die Adresse auf |
| Der Relay bleibt eingesperrt | er darf weiter nicht ins Internet (`IPAddressDeny=any`). Hinaus geht nur der Bote, und der kennt weder BitDM-IDs noch Nachrichten und hat keine Datenbank |

## Einschalten

Auf dem Rechner, auf dem der Relay läuft. Vorher muss die Datenschutzseite es
nennen (siehe unten).

**1. Umgebung.** Eine eigene, der Relay braucht `cryptography` nicht:

```bash
/opt/bitdm-relay/venv/bin/python -m venv /opt/bitdm-relay/venv-bote
/opt/bitdm-relay/venv-bote/bin/pip install --require-hashes \
    -r /opt/bitdm/secure-messenger/server/requirements-bote.txt
```

**2. Schlüsselpaar.** Der Befehl gibt nur den öffentlichen Teil aus. Die Datei
sichern: Ist sie weg, müssen sich alle Browser neu anmelden.

```bash
install -d -m 0700 /etc/bitdm
/opt/bitdm-relay/venv-bote/bin/python \
    /opt/bitdm/secure-messenger/server/push_bote.py schluessel /etc/bitdm/webpush.pem
# BITDM_WEBPUSH_KEY=B...
```

**3. Der Bote.** Port 8092 muss frei sein (`ss -tlnp | grep 8092`):

```bash
cp /opt/bitdm/secure-messenger/deploy/webapp/bitdm-push-bote.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now bitdm-push-bote
curl -s -X POST -d '{"endpunkt":"https://example.org/x"}' http://127.0.0.1:8092/stoss
# {"detail":"Adresse ungueltig"}
```

**4. Dem Relay Bescheid sagen**, mit `systemctl edit bitdm-relay`. Der Schlüssel ist
die Ausgabe aus Schritt 2:

```ini
[Service]
Environment=BITDM_WEBPUSH_TARGET=http://127.0.0.1:8092
Environment=BITDM_WEBPUSH_KEY=B...
```

```bash
systemctl restart bitdm-relay
```

Fehlt eine der beiden Zeilen, bleibt es aus, und die Web-App zeigt den Schalter
nicht.

**Wieder ausschalten:** die zwei Zeilen heraus, Relay neu starten,
`systemctl disable --now bitdm-push-bote`. Danach geht kein Anstoß mehr hinaus, und
der Relay löscht beim Start alle Browser-Adressen.

**Vor dem Rückweg auf einen Relay ohne Browser-Push** erst so ausschalten und den
Relay einmal starten. Sonst hält der alte die Adressen für seine eigenen und stößt
damit den Push-Server für Android an. Von Hand geht es auch, bei gestopptem Relay:

```bash
sqlite3 /var/lib/bitdm-relay/relay.db "UPDATE identities SET push_endpoint=NULL
  WHERE push_endpoint NOT LIKE 'https://push.bitdm.net/%';"
```

**Nachsehen**, ob etwas klemmt: `journalctl -u bitdm-relay | grep 'Browser-Push'`.

## Datenschutzseite

Der Text steht in `website/privacy.html` (Abschnitt „Push“ und „Weitergabe an
Dritte“). Ändert sich hier etwas daran, was die Dienste sehen oder wann eine Adresse
gelöscht wird, gehört es dort mit hinein. Wer einen eigenen Server betreibt, braucht
einen solchen Text auf seiner Seite, bevor er es einschaltet.

## Was geprüft ist und was nicht

`app/tools/web_zwei_browser.py` lässt zwei echte Browser gegen einen Test-Relay
laufen, `server/tools/push_bote_probe.py` den Boten allein.

* **Firefox über den echten Dienst von Mozilla** (`BITDM_ECHT=1`): einschalten, BitDM
  schließen, Nachricht schicken, die Meldung kommt.
* **Chrome mit nachgemachtem Push-Dienst:** genau ein Anstoß, leer und gültig
  unterschrieben, Meldung in der Sprache von BitDM, Antippen öffnet die App.
* **Die Unit** unter systemd 257 und unter systemd 249 mit Kernel 5.15 (Ubuntu 22.04).
  Mozilla, Google und Apple antworten dem Boten.
* **Nicht erprobt:** eine Meldung über Google oder Apple bis auf ein Gerät.
* **Nicht auf einem iPhone erprobt.** Apple verlangt dort die Web-App auf dem
  Home-Bildschirm (ab iOS 16.4). BitDM sagt das am Schalter.

## Was der Web-App sonst noch fehlt

* **Start ohne Netz.** Die Seite bleibt ohne Verbindung leer. Ein Service Worker
  könnte die App-Dateien behalten; dann müssen Updates aber sicher ankommen, sonst
  läuft jemand monatelang mit einer alten Fassung.
* **Symbol auf dem iPhone:** `apple-touch-icon` zeigt auf ein Bild mit durchsichtigen
  Ecken. Besser das deckende von der Webseite (`website/bilder/icon-180.png`).
* **Rand neben der Kamera:** Dem `viewport` fehlt `viewport-fit=cover`. Nur zusammen mit
  einem Test auf dem iPhone ändern.
