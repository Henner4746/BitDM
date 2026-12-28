# Eigener Server

BitDM bringt seinen Server mit (`relay.bitdm.net`). Seit der Fassung nach 3.0
lässt sich in der App ein anderer einstellen: **Einstellungen → Verbindung →
Server**, oder schon im ersten Schritt des Einstiegs. Selbst bauen muss man die
App dafür nicht mehr.

## Wozu

> Der Server kann die Nachrichten **nicht** lesen, der mitgelieferte auch
> nicht. Was sich mit einem eigenen ändert: Niemand sonst sieht mehr, wer wann
> mit wem schreibt.

Verkehr, nicht Inhalt. Wer „eigener Server“ als „jetzt erst richtig
verschlüsselt“ liest, entscheidet auf falscher Grundlage.

**Alle, die einander schreiben, brauchen denselben Server.** Eine Identität
hängt an genau einem, und zwischen Servern leitet niemand weiter.

## Einen aufsetzen

1. Rechner mit fester Adresse, ein Name darauf (`relay.beispiel.de`), dann
   `install.sh` (siehe [BUILDING.de.md](BUILDING.de.md#eigenen-relay-betreiben)).
2. **Das Zwischenlager** für Fotos und Dateien
   ([`../deploy/README.md`](../deploy/README.md)). Die App sucht es unter
   `dateien.beispiel.de`, wenn der Server `relay.beispiel.de` heißt, sonst unter
   demselben Namen. Ein eigenes Feld dafür gibt es nicht. Fehlt es, sagt das die
   Prüfung in der App.
3. **Neue Fassungen ansagen** (freiwillig): `BITDM_NEUESTE_FASSUNG=3.1.0`. Ob es
   eine neue Fassung gibt, erfährt die App nur beim Anmelden von ihrem Server.
   Geladen und geprüft wird immer von bitdm.net, mit unserer Unterschrift.
4. **Push** (freiwillig, nur Android): `BITDM_PUSH_HOSTS=push.beispiel.de`, ein
   eigener ntfy-Server. Ohne sieht BitDM selbst nach neuen Nachrichten.
5. **Tor** (freiwillig): `../deploy/onion/`. Der Onion-Name gehört dann mit in
   `BITDM_RELAY_NAMEN`.

Als QR-Code zum Scannen genügt die Adresse: `qrencode https://relay.beispiel.de`.

## Umstellen

Adresse eintippen oder scannen, **Prüfen**, **Umschalten**, bestätigen.

- Ein Link, ein QR-Code oder eine Nachricht stellt nie um. Ein gescannter Code
  füllt nur das Feld.
- Erlaubt sind `https://name[:port]` mit gültigem Zertifikat und `.onion` über
  Tor. Ein Zertifikatsfehler lässt sich nicht wegklicken. `http://` geht nur in
  Entwicklungsbauten (`flutter run`, `flutter test`) und nur ins eigene Netz.
- Mit App-Sperre fragt BitDM vor dem Umschalten nach ihr.
- Läuft gerade ein Upload, ein Download, eine Sicherung oder das Koppeln eines
  Geräts, geht es erst danach.

| | Danach |
|---|---|
| ID, zwölf Wörter, Chats, Kontakte, Gruppen | bleiben |
| Kontakt ist noch nicht dort | „Noch nicht an deinem Server“. Nachrichten warten auf der Uhr und gehen von selbst hinaus |
| Gruppe, ein Teil ist noch nicht dort | geht an die anderen; wer fehlt, bekommt sie nachgereicht, höchstens 14 Tage |
| Was am alten Server noch ankommt | hebt er 14 Tage auf; beim Zurückschalten ist es da |
| „Gesendet“, noch ohne Bestätigung | bleibt „gesendet“; „nicht angekommen“ behauptet BitDM dafür nicht |
| Empfangene Dateien, noch nicht geladen | liegen auf dem alten Server. BitDM sagt vorher, wie viele, und lädt sie nach dem Zurückschalten |
| Eigene Dateien, noch nicht hinaus | „nicht gesendet“, mit „Noch einmal senden“ |
| Geplante Nachrichten | gehen zu ihrer Zeit über den neuen |
| Weitere eigene Geräte | jedes einzeln umstellen, **zuerst eines, das schon dabei ist**. Einen neuen Code braucht es nicht. Geräte erst hinzufügen oder abmelden, wenn alle umgestellt sind |

**Zurück** geht jederzeit an derselben Stelle, auch wenn der eigene Server tot ist.

**Einladen:** „Einladung mit meinem Server teilen“ schreibt die Adresse in den
Text. Der Link darin bleibt der gewöhnliche; so liest ihn jede Fassung.

**Im Browser** gibt es keine Wahl: Die Web-App redet nur mit dem Server, der sie
ausliefert (Regeln des Browsers). Wer einen eigenen hat, liefert sie dort aus,
gebaut mit `--dart-define=BITDM_RELAY=…` (`../deploy/webapp/`).

## Was bei wem liegt

- Die Wahl steht in der verschlüsselten Datenbank (`meta`, `server_eigen`), nicht
  in den Einstellungen. Damit geht sie nicht in die Sicherung und nicht an andere
  eigene Geräte: beides stellte sonst ungefragt um. Im Klartext steht sie
  nirgends, auch nicht im kopierten Ergebnis des Verbindungstests.
- Panik-Wort, Fernlöschung und „Alles löschen“ setzen auch den Server zurück.
  Meldet ein anderes Gerät dieses ab, gilt für eine neue Identität ebenfalls der
  mitgelieferte; mit den alten zwölf Wörtern kommt die alte Wahl zurück.
- **Beim alten meldet sich BitDM nicht ab.** Er kennt die ID weiter, bis er das
  Gerät nach 30 Tagen ohne Besuch vergisst. Abmelden löschte dort sofort, was
  gerade noch hereinkommt. Nur die Push-Adresse nimmt BitDM zurück.
- „Alles löschen“ sagt nur dem Server Bescheid, der gerade gilt.

## Für Entwickler

| Datei | Was |
|---|---|
| `app/lib/core/net/eigener_server.dart` | was eine Adresse ist, Lager und Namen des mitgelieferten |
| `app/lib/core/net/server_pruefung.dart` | „Prüfen“: ohne Anmeldung und ohne die eigene ID |
| `app/lib/core/serverwechsel.dart` | umstellen, und was dabei wo liegen bleibt |
| `app/lib/server_seite.dart` | die Oberfläche, `ServerKnopf` für den Einstieg |
| `server/relay_server.py` | `server_auskunft()` in der Antwort auf `/register/challenge` |

Woran die App einen Server erkennt, muss gleich bleiben (`test_relay.py`,
`test_die_challenge_sagt_was_der_server_kann`): die 32-Byte-Aufgabe, der Satz
„keine Geraeteliste“ bei `GET /geraeteliste/<unbekannt>` und „Marke ungueltig“
beim Lager. `SERVER_FASSUNG` und `APP_MINDESTENS` steigen nur, wenn eine Seite
etwas voraussetzt, das die andere noch nicht kann; das Gegenstück in der App ist
`appServerFassung`.

Tests: `test/core/eigener_server_test.dart`, `test/net/server_pruefung_test.dart`,
`test/net/serverwechsel_test.dart` (zwei echte Server),
`test/oberflaeche/server_seite_test.dart`.

### Was beim ersten Versuch schiefging (26.07.2026)

Die Einstellung gab es schon einmal, sie wurde wieder entfernt. Was davon gilt:

- **Der Vermerk „ich bin angemeldet“ galt für alle Server zugleich.** Die App
  meldete sich beim neuen nicht an und sagte nichts. Seitdem steht daneben, wo
  (`relay_angemeldet_bei`, `test/core/relay_wechsel_test.dart`).
- **Wer erst in den Einstellungen umstellt, hat sich beim mitgelieferten schon
  angemeldet.** Deshalb gibt es die Wahl auch im Einstieg.
- **Das Feld braucht einen Namen für die Vorlesehilfe, und die Tastatur darf den
  Knopf nicht verdecken.** Das Fenster rollt deshalb als Ganzes.

Zwei Emulatoren gegen einen Relay auf dem eigenen Rechner:
`tools/durchstich_zwei_geraete.ps1`, `server/tools/testaufbau.py`. Dort fragt
Android bei der ersten Kontaktanfrage nach der Erlaubnis für Benachrichtigungen,
und der Dialog verdeckt die App: vorher `pm grant … POST_NOTIFICATIONS`.
