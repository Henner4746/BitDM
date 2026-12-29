[English](LIMITS.md) · [Zurück zur README](../../README.de.md)

# Was BitDM schützt und wo die Grenzen sind

## Was es schützt und was nicht

Hier genau zu sein zählt mehr, als stark zu klingen.

**Geschützt**

- Der Inhalt von Nachrichten, gegen jeden einschließlich des Relay-Betreibers: Ende zu Ende, mit Vorwärtssicherheit
- Das Unterschieben eines falschen Schlüssels durch einen Server: Die Adresse *ist* der Schlüssel
- Das Zuordnen von Verkehr im Nahbereich: wechselnde Leuchtfeuer statt Kennungen
- Der Inhalt von Anhängen gegenüber dem Zwischenlager: Es hält Chiffrat und sieht nie einen Schlüssel

**Nicht geschützt**

- **Wer wann mit wem redet.** Ein Relay kann keine Inhalte lesen, sieht aber
  notwendigerweise, welche Adressen wann eine Verbindung aufbauen und wie viel
  sie senden. Ein eigener Relay löscht diese Spur nicht. Er ändert, wer sie
  hält: du statt uns, und dein Hoster sieht die Verbindungen weiterhin. Am
  Relay vorbei führt nur der Schalter
  **Nur in der Nähe**: er öffnet überhaupt keine Relay-Verbindung (keine
  Registrierung, kein Abfragen, kein Push-Endpunkt, kein Zwischenlager). Seine
  Grenze gehört zum Entwurf: er verbietet den Server, er baut keinen zweiten
  Weg. Schalte ihn ohne Bluetooth ein, und Nachrichten bleiben in der
  Warteschlange stehen. Er ersetzt auch den Flugmodus nicht; er spricht nur
  für BitDM.
- **Ein übernommenes Gerät.** Die Schlüssel liegen im Android-Schlüsselspeicher;
  Root oder eine bösartige Tastatur hebeln jeden Messenger aus, diesen
  eingeschlossen.
- **Die Tatsache, dass du BitDM benutzt.** BLE-Aussendungen sind sichtbar als
  *irgendein* Gerät, das sendet, und TLS zu einem Relay ist sichtbar als eine
  Verbindung.
- **Deine Anwesenheit in einem Raum, im Nahbereich.** Das Leuchtfeuer schützt
  deine Identität, nicht die Tatsache, dass ein Gerät sendet. Android wechselt
  die Bluetooth-Adresse von selbst, aber wer lange genug im selben Raum steht,
  kann Geräte trotzdem auseinanderhalten.
- **Alles, was eine gerichtliche Anordnung an den Betreiber des Relays
  herausholen würde:** welche Adressen sich wann verbunden und wie viel sie
  gesendet haben. Betreibst du den Relay selbst, geht die Anordnung an dich
  oder deinen Hoster.

Der Nahbereich hat **keine Anwesenheitsanzeige,** und zwar absichtlich: der
Teil, der weiß, wer in Reichweite ist, gibt das nicht an die Oberfläche weiter,
und eine Nachricht zeigt, wie sie gereist ist, nie wer in der Nähe war. Was es
gibt, ist ein **Schalter je Kontakt**: Du kannst für eine bestimmte Person
unsichtbar werden. Aus heißt, dass an diesen Kontakt kein Leuchtfeuer geht *und*
von ihm keines erwartet wird; beide Richtungen zusammen, weil die andere
Regelung dich ihn nicht mehr finden ließe, ihm aber weiterhin zeigte, wo du
bist. Nachrichten an diesen Kontakt nehmen dann immer den Relay.

## Bekannte Lücken

- **Den größten Teil dieses Codes hat eine KI geschrieben.** BitDM ist von
  einer Person zusammen mit Claude (Anthropic) gebaut worden, und die KI hat
  den überwiegenden Teil des Codes geschrieben, auch die kryptografischen
  Teile. Jede Entwurfsentscheidung ist bewusst getroffen und begründet, die
  Tests sind umfangreich, und die bisherigen Prüfungen waren gründlich, aber
  es waren Prüfungen *durch dieselbe KI, die den Code geschrieben hat*, und
  die kann beim Prüfen dieselben blinden Flecken haben wie beim Schreiben. Das
  gehört zum Risiko, nicht in eine Fußnote.
- **Keine unabhängige Prüfung.** Niemand außerhalb dieses Projekts hat die
  Kryptografie, das Protokoll oder die Umsetzung durchgesehen. Eine eigene
  Prüfung am 25.09.2026 fand und behob rund 80 Befunde (CHANGELOG 1.8.1), ein
  KI-gestütztes Sicherheitsaudit am 16.10.2026 weitere 63, davon zwei schwere
  in der Dart-Portierung von libsignal (mit 2.0.0 ersetzt, siehe unten). Der Weg zu einer
  externen Prüfung steht in [`docs/AUDIT.md`](AUDIT.md).
- **Die Dart-Anbindung an libsignal hat einen einzigen Betreuer.** Seit 2.0.0
  kommt die Kryptografie aus Signals eigener libsignal (Rust). In Dart kommt
  sie über das Paket `libsignal` 8.0.0 an (flutter_rust_bridge, AGPL-3.0).
  Das Paket ist jung, ungeprüft und wird von einer Person gepflegt. BitDM pinnt
  die genaue Fassung. Die veröffentlichte Android-APK baut die Rust-Bibliothek
  aus der Quelle; Windows-, Linux- und Web-Fassung nehmen weiter die vorgebaute
  Bibliothek, die das Paket herunterlädt und nur gegen eine Prüfsummendatei aus
  demselben GitHub-Release prüft. Bis 1.9.x nutzte BitDM eine Nachbildung in
  reinem Dart (`libsignal_protocol_dart`), in der das Audit vom 16.10.2026 zwei
  schwere Fehler in der Zustandsverwaltung fand. Deshalb wurde sie ersetzt.
- **Post-Quanten-Sitzungsaufbau (PQXDH), noch kein Post-Quanten-Ratchet.**
  Jede neue Sitzung nutzt Kyber-1024 (PQXDH). Ob der 2025 von Signal ergänzte
  Post-Quanten-Ratchet (SPQR) über diese Anbindung aktiv ist, ist noch nicht
  nachgeprüft.
- **Der Nahbereich verrät, dass jemand mit BitDM in der Nähe ist.** Die
  Bluetooth-Werbung trägt feste Dienstkennungen; der Inhalt ist verschlüsselt,
  die Anwesenheit sieht jeder Scanner. Wechselnde Kennungen müssen erst auf
  echten Telefonen erprobt werden.
- **Die Fernlöschung wirkt nur bei entsperrter, verbundener App.** Ein
  gesperrtes Telefon hat den Datenbankschlüssel nicht im Speicher und kann die
  Anfragen nicht lesen; das ist die Sperre, die ihre Arbeit tut, und heißt: ein
  beschlagnahmtes, gesperrtes Telefon wird nicht aus der Ferne gelöscht.
- **Windows installiert je Benutzer** (ohne Adminrechte); jedes Programm unter
  demselben Benutzer könnte die Dateien ändern, und ohne Signatur prüft danach
  niemand ihre Unversehrtheit.
- **Nahbereich zwischen zwei Telefonen** ist einmal Telefon→Telefon gemessen
  (29.07.2026) und Telefon↔PC in beide Richtungen (26.09.2026; der PC mit dem
  echten Kern und einer Windows-Bluetooth-Brücke). Zwei aktuelle Telefone
  gegeneinander sind seit 1.8.x nicht neu gemessen, und der nach 2.3.1 neu
  gebaute Funk lief bisher nur in Tests und zwischen Emulatoren. Aktualisiert
  beide Telefone: Versionen bis 2.3.1 und neuere sehen sich über Bluetooth nicht.
- **Geräte lassen sich abmelden, aber wer die 12 Wörter kennt, kann
  übernehmen.** Eine zweite Installation mit denselben 12 Wörtern *schließt
  sich der Adresse an*, sie übernimmt sie nicht: der Relay führt bis zu fünf
  Geräte je Adresse (`BITDM_GERAETE_MAX`), jedes mit eigenem Schlüsselbündel.
  Seit 2.0.0 führt jede Identität eine signierte Geräteliste. Kontakte prüfen
  die Liste selbst und verschlüsseln nur an Geräte darin, egal was ein Relay
  behauptet. Ein neues Gerät braucht die 12 Wörter und einen Code von einem
  Gerät, das schon in der Liste steht (Einstellungen › Identität &
  Geräte › Geräte › Gerät hinzufügen). Ein verlorenes Gerät meldest du dort ab; hast
  du kein anderes Gerät mehr, wählst du auf dem neuen „Alle anderen Geräte
  abmelden“. Das abgemeldete Gerät bekommt nichts mehr, kommt nicht wieder
  hinein und vergisst die 12 Wörter, sobald es sich wieder verbindet; seine
  Unterhaltungen bleiben verschlüsselt darauf. **Die Grenze:** Wer die 12
  Wörter kennt, kann dasselbe tun, alle deine Geräte abmelden und die Adresse
  übernehmen. War ein Telefon entsperrt, als es gestohlen wurde, oder liegen
  die Wörter nicht sicher, hilft nur eine neue Identität, deren Adresse du
  deinen Kontakten gibst. Abmelden braucht einen Relay ab 2.0.0; an einem
  älteren läuft die App ohne Geräteliste, und abmelden geht dort nicht. Ein
  neues Gerät sieht keinen alten Verlauf; Lese- und Zustellhaken werden
  zwischen den Geräten nicht abgeglichen
  ([Festlegung](MEHRGERAETE.md), §9; Abmelden:
  [`docs/GERAETEABMELDUNG.md`](GERAETEABMELDUNG.md)).
- **Ein abgemeldetes Gerät kann vorübergehend zurückkehren, wenn der Server
  alles verliert.** Hat er gar keine Daten mehr, stellen deine Geräte ihre Liste
  von selbst wieder her. Meldet sich dabei zuerst ein Gerät, das du abgemeldet
  hattest und das davon noch nichts weiß, steht es wieder in der Liste, bis sich
  eines deiner Geräte oder ein Kontakt mit einem neueren Stand meldet. Öffne nach
  so einem Ausfall also ein Gerät, das du behalten hast
  ([Regeln](GERAETEABMELDUNG.md), §13).
- **Ein Eintrag im Passwortmanager bleibt, wenn du BitDM löschst.** Das gilt auch
  für das Panik-Wort und die Fernlöschung. Er heißt „BitDM“ mit Anfang und Ende
  deiner ID, und wer ihn öffnet, hat deine ganze Identität. Zwei Fenster kann
  BitDM beim Löschen nicht schließen: die Frage des Browsers „Passwort
  speichern?“, wenn sie gerade offen ist, und auf Android ein eigenes Fenster des
  Passwortmanagers, wenn du BitDM inzwischen weggelegt hast. Beide zeigen dann
  weiter, dass es hier BitDM gab. Ausprobiert ist das Speichern mit KeePassDX auf
  virtuellen Android-Geräten, in Firefox und in Chromium, nicht auf echten Handys
  und nicht mit Safari, Google, Bitwarden oder 1Password.
- **Mit einem eigenen Server erreichst du nur Leute am selben Server.** Zwischen
  Servern leitet niemand weiter, und jede Identität hängt an genau einem.
  Nachrichten an andere warten. Neue Fassungen lädt BitDM weiter von bitdm.net,
  erfährt von ihnen aber nur über seinen Server: Sagt der sie nicht an, sieh
  selbst auf bitdm.net nach. Ausprobiert ist das Umschalten zwischen zwei Servern
  auf einem Rechner, noch nicht mit einem öffentlichen Server, einem eigenen
  Push-Server oder echtem Tor ([mehr dazu](EIGENER-SERVER.md)).
- **Der Web-Build läuft unter <https://bitdm.net/app/>, aber eingeschränkt.**
  Identität, App-Passwort, Entsperren nach dem Neuladen, Wiederherstellen aus
  den 12 Wörtern, Textnachrichten, Fotos und Dateien zwischen zwei Browsern
  gehen (headless gegen einen lokalen Relay geprüft). Die Datenbank liegt verschlüsselt in
  IndexedDB (SQLite3MultipleCiphers als WASM). Ohne App-Passwort liegt die
  Identität nur im Arbeitsspeicher und ist beim Neuladen weg. Mit Absicht,
  weil der Schlüsselspeicher des Browsers den Schlüssel direkt neben die Daten
  legen würde. Keine Sprachnachrichten, kein Nahfunk, Push nur, wenn der Betreiber ihn
  einschaltet ([Browser-Push](WEB-PUSH.md)),
  kein Screenshot-Schutz. Der Relay selbst schickt keine CORS-Kopfzeilen; das
  nginx vor relay.bitdm.net erlaubt genau die Herkunft `https://bitdm.net`, eine
  Web-Fassung auf einem anderen Host kann sich dort also nicht anmelden.
- **Linux ist nur im Container getestet** (Debian 13 unter Xvfb), auch
  Unterhaltungen über einen lokalen Relay. Nicht getestet: ein echter Desktop
  (Wayland, Grafiktreiber), Benachrichtigungen dort und andere Distributionen.
- **Die Windows-Dateien sind unsigniert**, Installer wie Zip.
- **Gruppen mit Grenzen:** bis 20 Mitglieder, Verteilung über Einzelsitzungen
  (keine Sender Keys; Begründung in `docs/FUNKTIONSVERGLEICH.md`). Solange ein
  Mitglied noch 1.9.x hat, bleibt jede Gruppennachricht wartend, und der
  Gruppenchat sagt nicht, wer aktualisieren muss.
- **Nicht in Google Play und nicht im offiziellen F-Droid-Katalog.** Das eigene
  F-Droid-Verzeichnis auf bitdm.net liefert dieselbe APK.
