# Entwurf: Benachrichtigungen und Anhänge in der Web-App

Stand: 24.12.2026. **Nur ein Entwurf, nichts davon ist gebaut.** Anlass: die
Web-App auf dem Home-Bildschirm ist der einzige dauerhafte Weg auf das iPhone
ohne Bezahlkonto.

## Was heute da ist, was fehlt

| | Stand |
|---|---|
| Symbol, Name, Vollbild (`web/manifest.json`, `web/index.html`) | da, mit zwei Kleinigkeiten, siehe 4 |
| Daten bleiben erhalten | Dauerspeicher wird angefragt, Safaris 7-Tage-Löschung trifft Apps auf dem Home-Bildschirm nicht. Eine Garantie gibt Apple nicht |
| Schlüssel über den Neustart | nur mit App-Passwort (`main.dart`, `basis:`) |
| Meldung, solange der Tab offen ist | da |
| **Meldung bei geschlossener App** | fehlt, siehe 1 |
| **Anhänge und Fotos** | fehlen, siehe 2 |
| **Start ohne Netz** | fehlt, siehe 3 |

## 1. Benachrichtigungen bei geschlossener App

Web-Push geht auf dem iPhone ab iOS 16.4 für Apps auf dem Home-Bildschirm und
[braucht kein Entwicklerprogramm](https://developer.apple.com/documentation/usernotifications/sending-web-push-notifications-in-web-apps-and-browsers).

**Ablauf.** Die Web-App meldet sich beim Browser an und bekommt eine Adresse bei
Apple (bei Firefox Mozilla, bei Chrome Google). Sie gibt sie dem Relay über die
bestehende Verbindung, wie die Android-App ihren Anstoß-Endpunkt. Wartet etwas,
schickt BitDM dorthin einen **leeren** Anstoß, das Gerät zeigt „Neue Nachricht“.
Kein Absender, kein Inhalt, keine Zahl.

**Drei Grenzen, die Apple setzt:** Jeder Anstoß muss sichtbar werden, stilles
Nachladen gibt es nicht. Entschlüsseln kann BitDM dabei nichts, der Schlüssel
liegt hinter dem App-Passwort. Und die Anmeldung verschwindet manchmal von selbst;
sie gehört bei jedem Öffnen geprüft.

### Was zu bauen wäre

| Teil | Was | Größe |
|---|---|---|
| Web-App | ein Service Worker mit zwei Aufgaben: Meldung zeigen, beim Antippen öffnen. Anmelden, abmelden, Schalter mit ehrlichem Text | klein |
| Relay | `push_endpunkt_gueltig` nimmt nur `push.bitdm.net`. Dazu kommt eine feste Liste: `*.push.apple.com`, Mozilla, Google. Je Gerät merken, welche Art es ist | klein |
| **Neuer Botendienst** | siehe unten | mittel |
| Betrieb | VAPID-Schlüsselpaar erzeugen und verwahren, zweite systemd-Einheit, Überwachung | klein |

**Warum ein eigener Botendienst.** Der Relay darf nicht ins Internet hinaus
(`IPAddressDeny=any`), und das ist nach dem Einbruch vom 12.07.2026 Absicht. Das
bleibt so. Ein kleiner zweiter Dienst mit eigenem Benutzer nimmt über den
Loopback eine geprüfte Adresse an, unterschreibt mit dem VAPID-Schlüssel und
schickt den leeren Anstoß hinaus. Er sieht keine Nachrichten, keine BitDM-IDs und
hat keine Datenbank. Der Weg dorthin ist mit `BITDM_PUSH_TARGET` schon angelegt.

### Was Apple dabei sieht

* **Dass** ein bestimmtes Gerät von bitdm.net angestoßen wird, **wann** und **wie
  oft**. Damit weiß Apple, dass jemand BitDM benutzt, und sein Empfangsrhythmus
  liegt dort.
* **Nicht:** wer schreibt, was, die BitDM-ID, wie viele Nachrichten.
* **Die Adresse führt zu einem Apple-Konto.** Laut
  [US-Senator Wyden](https://www.wyden.senate.gov/news/press-releases/wyden-seeks-answers-from-justice-department-on-alleged-surveillance-of-apple-and-google-mobile-push-notifications)
  haben Behörden solche Daten bei Apple und Google schon abgefragt (Dezember
  2023). Wer eine BitDM-ID und den Relay hätte, käme über diese Adresse zu einem
  Namen. **Diesen Weg gibt es bei BitDM heute nicht.**

Bei Android vermeidet BitDM genau das mit UnifiedPush über einen eigenen Server.
Auf dem iPhone gibt es diese Wahl nicht: Apple oder gar nicht.

**Deshalb, falls es kommt:**

1. **Ab Werk aus**, mit einem Satz davor, der Apple beim Namen nennt.
2. Leerer Anstoß, nie mehr.
3. Höchstens einer in fünf Minuten und nur, wenn nicht schon einer unbeantwortet
   ist. Das verwischt den Rhythmus.
4. Der Relay löscht die Adresse beim Abschalten, bei „Alles löschen“ und wenn
   Apple sie für ungültig erklärt (Antwort 410).
5. Die Datenschutzseite nennt Apple, Google und Mozilla als Empfänger.

## 2. Anhänge und Fotos im Browser

Der ganze Weg ist auf Dateien gebaut (`dart:io` in `core/anhang/`: Versand,
Empfang, Ablage, Zwischenlager-Client). Im Browser gibt es keine.

* **Quelle und Ziel hinter eine Schnittstelle ziehen:** „lies Stück n“, „schreibe
  Stück n“. Nativ bleibt es bei Dateien, im Browser liest es aus der gewählten
  Datei und schreibt in den Browserspeicher (OPFS). Das ist der größte Teil und
  berührt alle Plattformen.
* **Zwischenlager:** `dateien.bitdm.net` muss Aufrufe von `bitdm.net` erlauben
  (CORS), und die CSP der Web-App braucht die Adresse in `connect-src`.
* **Verschlüsseln:** heute reines Dart; im Browser wäre die eingebaute
  WebCrypto-Schnittstelle viel schneller. Dieselben Testvektoren müssen passen.
* **Metadaten entfernen** (`metadaten.dart`) arbeitet schon auf Bytes und geht so.
* **Grenze:** für den Anfang 50 MB. Safari gibt Web-Apps begrenzt Speicher und
  räumt ihn unter Druck auf.
* **Am Server wird nichts lesbar**, es ist derselbe verschlüsselte Weg.

## 3. Start ohne Netz

Der Service Worker aus Punkt 1 kann die App-Dateien behalten (`main.dart.js`
allein hat 5,8 MB). Heute
fragt der Browser jedes Mal nach (`no-cache`), ohne Netz bleibt die Seite leer.
Haken: Updates müssen dann sicher ankommen, sonst läuft jemand monatelang mit
einer alten Fassung. Erst nach Punkt 1 angehen.

## 4. Zwei Kleinigkeiten an der Startseite

* `apple-touch-icon` zeigt auf `icons/Icon-192.png`, und das hat durchsichtige
  Ecken. Besser ein deckendes Bild mit 180 Punkten, wie es die Webseite schon hat
  (`website/bilder/icon-180.png`).
* Dem `viewport` fehlt `viewport-fit=cover`. Ohne es nutzt die Seite den Rand
  neben der Kameraaussparung nicht. Nur zusammen mit einem Test auf dem iPhone
  ändern: danach müssen die Abstände stimmen.

Nichts davon ist auf einem iPhone ausprobiert.

## Reihenfolge

1. Schnittstelle für Anhänge (Punkt 2, erster Absatz), ohne sichtbare Änderung.
2. Anhänge im Browser.
3. Henrik entscheidet, ob Apple als Empfänger von Anstößen vertretbar ist. Erst
   dann Botendienst und Service Worker.

**Zu entscheiden:** Web-Push überhaupt anbieten? Nur für iPhone oder für alle
Browser? Wie grob darf der Rhythmus sein, fünf Minuten oder weniger?
