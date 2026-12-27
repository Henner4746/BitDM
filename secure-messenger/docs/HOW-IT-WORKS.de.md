[English](HOW-IT-WORKS.md) · [Zurück zur README](../../README.de.md)

# Wie BitDM funktioniert

## Die Adresse

```
tayn-bret-xl2d-i6f6-i5h4-cleu-salt-5mr3-ed3a-m3yo-bafm-qwqf-wdwo-rd2p
└─ base32( pubkey[32] ‖ sha256(pubkey)[:3] ): 35 Byte, genau 56 Zeichen
```

Drei Prüfsummen-Bytes statt zwei, und der Grund ist eine Zeile wert: 35 Byte
gehen glatt in base32 auf, es gibt also nie ein `=` abzuschneiden und wieder
anzuhängen. Der Nebeneffekt sind 24 statt 16 Bit Vertipper-Erkennung.

## Wie eine Nachricht reist

Es gibt drei Wege, und welchen eine Nachricht nimmt, entscheidet genau eine
Stelle: `app/lib/core/nah/wegwahl.dart`. Nie zwei Wege für dieselbe Nachricht:
das wären zwei Verschlüsselungen eines Textes und zwei Schlüsselketten
nebeneinander im Double Ratchet.

```mermaid
flowchart TD
    M["Alice schickt"] --> T{"Text oder Anhang?"}

    T -->|Text| P{"Schalter<br/>Nur in der Nähe?"}
    P -->|"an: nie einen Server anfassen"| BLE["Bluetooth LE<br/>kein WLAN, keine mobilen Daten,<br/>kein Rechenzentrum"]
    P -->|aus| RCH{"Relay erreichbar?"}
    RCH -->|ja| RLY["Relay<br/>verschlüsselter Umschlag über TLS"]
    RCH -->|"nein, Nähe an"| BLE
    RCH -->|"nein, Nähe aus"| WAIT["Bleibt in der Warteschlange.<br/>Wartend, nicht gescheitert."]

    T -->|Anhang| SPLIT["In Stücke von 32 MiB zerlegt,<br/>je Stück ein eigener AES-GCM-Zufallsschlüssel"]
    SPLIT --> BLOB["Zwischenlager<br/>sieht Chiffrat, Größe, Zeit"]
    SPLIT --> RCP["Rezept mit den Schlüsseln:<br/>eine gewöhnliche Signal-Nachricht"]
    RCP --> RLY

    RLY --> BOB["Bob"]
    BLE --> BOB
    BLOB --> BOB
```

Das Zerlegen von Anhängen ist keine Vorsicht um ihrer selbst willen. AES-GCM
ist gebrochen und nicht bloß geschwächt, sobald ein Schlüssel zweimal auf
dieselbe Nonce trifft; ein frischer Zufallsschlüssel je Stück beseitigt den
Zähler, der sonst jeden Abbruch und jede Fortsetzung überleben müsste. Die
Stücknummer reist in den authentifizierten Daten mit, ein Lager, das Stück 3
gegen Stück 5 tauscht, erzeugt also einen Entschlüsselungsfehler statt einer
stillschweigend falschen Datei.

## Drei Dinge, die wirklich anders sind

**1 · Die Adresse ist der Schlüssel.** Keine Anmeldung, keine Abfrage, kein
Vertrauen in ein Verzeichnis. Einen Kontakt prüfst du, indem du 56 Zeichen
vergleichst, nicht indem du darauf vertraust, dass ein Server eine
Telefonnummer zu einem Schlüssel zugeordnet hat.

**2 · Es geht auch ganz ohne Server.** Zwei Telefone, die nebeneinanderliegen,
tauschen Nachrichten über Bluetooth LE aus. Auf zwei Geräten mit abgeschalteten
mobilen Daten gemessen: **325 Byte in 1,35 Sekunden**, die eine Messung auf
dieser Seite, für die es kein Protokoll im Repository gibt. Die Funkstrecke
darunter wurde auf denselben zwei Telefonen getrennt gemessen und ist
aufgeschrieben: **120 ms bis der andere gefunden ist, 700 Byte in 202 ms** über
GATT, und an keiner Stelle ein Systemdialog
([`docs/NAHBEREICH.md`](NAHBEREICH.md)). Alle diese Zahlen
stammen von älteren Versionen; der Funk ist nach 2.3.1 neu gebaut und auf zwei
echten Telefonen noch nicht nachgemessen.

Um sich zu finden, ohne auszuposaunen, wer sie sind, senden die Geräte
**Leuchtfeuer** statt Adressen: sechs Byte je Kontakt, gerechnet aus dem
gemeinsamen Geheimnis und dem laufenden 15-Minuten-Fenster.

```
Leuchtfeuer = HMAC-SHA256( gemeinsames_Geheimnis, "bitdm-nearby-v1" ‖ Sender-Pubkey ‖ be64(Fenster) )[:6]
gemeinsames_Geheimnis = X25519( eigener privater Identitätsschlüssel, sein öffentlicher )
```

Wer das Geheimnis hat, erkennt seinen Kontakt. Wer es nicht hat, sieht sechs
Byte Rauschen, die sich jede Viertelstunde ändern. Der eigene Schlüssel des
Senders steckt in der Eingabe, Alice sendet also etwas anderes aus als Bob; ein
mitgeschnittenes Leuchtfeuer lässt sich nicht abspielen, um die Gegenseite zu
spielen. Beim Suchen werden drei Fenster geprüft und nicht eines, weil zwei
Telefone niemals dieselbe Uhr haben und ein Gerät, das jede Viertelstunde für
eine Minute verschwindet, beim Nutzer als "geht manchmal nicht" ankommt.

**3 · Du kannst das Ganze selbst betreiben.** Der Relay ist eine einzige
Python-Datei und eine systemd-Unit. Ein Befehl richtet ihn ein:

```bash
curl -fsSL https://bitdm.net/install.sh | sudo bash
```

Ein ungelesenes Skript in eine Shell zu pipen ist eine Vertrauensfrage, und die
richtige Antwort darauf ist Misstrauen. Lade es herunter, lies es, führe es dann
aus. Oder sieh dir erst jeden Schritt an, ohne dass etwas verändert wird:

```bash
curl -fsSL https://bitdm.net/install.sh | sudo bash -s -- --dry-run
```

## Stand

| Baustein | Zustand | Wie das festgestellt wurde |
|---|---|---|
| Signal-Protokoll, PQXDH + Double Ratchet | läuft (ab 2.0.0) | **Signals offizielle libsignal** (Rust, Fassung 0.105) über die Dart-Anbindung [`libsignal`](https://pub.dev/packages/libsignal) 8.0.0. Der Sitzungsaufbau ist **PQXDH mit Kyber-1024**; eine Sitzung ohne Kyber ist unmöglich. Bis 1.9.x nutzte BitDM `libsignal_protocol_dart`, eine ungeprüfte Nachbildung in reinem Dart; siehe [`docs/LIBSIGNAL-UMSTIEG.md`](LIBSIGNAL-UMSTIEG.md) |
| Nachrichten über den Relay | läuft | Ende zu Ende über den laufenden Relay |
| Nahbereich, ohne Netz | **in einer Richtung bewiesen** | 325 B / 1,35 s zwischen zwei Geräten, beide offline (die eine Angabe hier ohne Protokoll im Repository); unabhängig bezeugt von einem ESP32-Aufbau als fremdem Gerät |
| Nahbereich, zweite Richtung | **funktioniert** | 26.09.2026: ein Galaxy S25 Ultra im Modus *nur in der Nähe* schickte von sich aus Signal-verschlüsselte Nachrichten per Bluetooth 5.4 an einen PC mit dem echten BitDM-Kern; der PC entschlüsselte, antwortete per Bluetooth, Zustell- und Lesebestätigungen kamen ebenso zurück (`app/test_manuell/pc_kontakt_test.dart`, `tools/pc_kontakt/`) |
| Nahbereich, neu gebauter Funk (nach 2.3.1) | **noch nicht auf echten Telefonen** | jedes Paket zwischen zwei Kontakten ist versiegelt, und ein Gerät gilt erst als in Reichweite, wenn es eine Prüffrage beantwortet hat. Geprüft in Tests; Funk und Prüffrage liefen auch zwischen zwei Emulatoren mit Android 16. **Versionen bis 2.3.1 und neuere sehen sich über Bluetooth nicht**; Nachrichten nehmen dann den Relay oder warten ([`docs/NAHBEREICH.md`](NAHBEREICH.md)) |
| Weiterreichen über fremde Handys | **noch nicht auf echten Telefonen** | nur Android, ab Werk aus, die App fragt einmal. Geprüft in Tests und zwischen Android-Emulatoren; es hilft nur, wenn unterwegs Leute mit BitDM da sind ([`docs/WEITERREICHEN.md`](WEITERREICHEN.md)) |
| Schalter "Nur in der Nähe" | läuft | die App öffnet überhaupt keine Relay-Verbindung; `test/core/nur_nahbereich_test.dart`, `test/nah/schalter_test.dart`, `test/nah/schalter_echt_test.dart` |
| Anhänge | läuft | eigenes verschlüsseltes Zwischenlager, nie über den Relay |
| Aktualisierung über eine bestehende Installation | läuft | 1.5.0+11 → 1.5.1+12, Identität und Kontakte blieben erhalten |
| Wiederherstellung auf einem neuen Gerät | läuft | 12 BIP39-Wörter holen Identität und Adresse zurück, nicht Kontakte und Verlauf; die kommen nur aus der verschlüsselten Sicherung. Seit 2.0.0 braucht das neue Gerät zusätzlich einen Code von einem Gerät, das noch angemeldet ist; gibt es keins mehr, meldet es alle anderen ab |
| Desktop-Programm | läuft, als weiteres Gerät | die Windows-Datei schließt sich mit denselben 12 Wörtern als weiteres Gerät derselben Adresse an und sieht ab dann alles Neue, aber keinen alten Verlauf. Seit 2.0.0 muss ein schon angemeldetes Gerät das mit einem Code bestätigen (siehe [Bekannte Lücken](LIMITS.de.md#bekannte-lücken)) |
| Gerät abmelden | läuft (ab 2.0.0) | signierte Geräteliste je Identität, geprüft vom Relay und von jedem Kontakt. Relay: Abschnitt „Geraeteabmeldung“ in `server/test_relay.py`; App gegen den echten Relay: `test/net/geraeteabmeldung_test.dart`; Kontakte gegen einen lügenden Relay: `test/net/geraeteliste_stufe2_test.dart`; siehe [`docs/GERAETEABMELDUNG.md`](GERAETEABMELDUNG.md) |
| Unabhängige Sicherheitsprüfung | **keine** | entfällt |

Für den Nahbereichs-Beweis stand **absichtlich ein ESP32 auf der Gegenseite.**
Zwei BitDM-Telefone, die miteinander reden, beweisen nur, dass derselbe Code
sich mit sich selbst einig ist. Ein fremdes Gerät, das nichts kennt als das
Format auf der Leitung, ist ein echter Zeuge.

Nebenbei hat dieser Aufbau etwas gemessen, was die Spezifikationen nicht
deutlich machen: **Bluetooth 4.2 kann erweitertes Advertising nicht empfangen.**
Beide Seiten brauchen BLE 5.0.

### Plattformen

| Plattform | Zustand | Nahbereich über BLE | Aufwecken per Push | Angebotene Sperrfaktoren |
|---|---|---|---|---|
| **Android 9+** | veröffentlicht, signiertes APK | Android 12+ | UnifiedPush | App-Passwort, Fingerabdruck, Geräte-PIN, Hardware-Schlüssel |
| **Windows x64** | veröffentlicht, unsignierter Installer und Zip | nein | nein (die Verbindung bleibt stattdessen offen) | App-Passwort |
| **Linux** | veröffentlicht, tar.gz; im Container unter Xvfb getestet, noch nicht auf einem echten Desktop | nein | nein | App-Passwort |
| **Mac, ab macOS 12** | veröffentlicht, dmg, nicht von Apple geprüft; getestet auf einem Mac mit Apple-Chip und macOS 27, dort noch ohne Aufnahme, Kamera und Touch ID | nein | nein (die Verbindung bleibt stattdessen offen) | App-Passwort, Touch ID |
| **Web** | läuft unter [bitdm.net/app](https://bitdm.net/app/), eingeschränkt | nein | nein | App-Passwort |

Nahbereich, Push und drei der vier Sperrfaktoren liegen hinter einem
Android-Plattformkanal, geschrieben in Kotlin. Auf dem Desktop werden sie gar
nicht angezeigt, statt angezeigt und kaputt zu sein: der erste Windows-Build bot
vier Faktoren an, von denen drei nicht funktionieren konnten, und einer davon
sprach auf einem PC von "der PIN, dem Muster oder dem Passwort dieses
Telefons".

Bei den Anhängen ging es andersherum, und erst mit 2.0.0. Bis 1.9.x stand
„Datei anhängen“ am PC da und tat nichts: die Dateiauswahl gab es nur unter
Android, und der Aufruf scheiterte still. Seit 2.0.0 tragen die Startprogramme
für Windows und Linux denselben Kanal (`windows/runner/datei_kanal.cpp`,
`linux/runner/datei_kanal.cc`); Dateien aussuchen, schicken und öffnen geht
dort also auch. Im Browser gehen Fotos und
Dateien seit 3.0.0.


**Funktionen neben dem Kern:** Antworten, Reaktionen, Bearbeiten, Für alle
löschen, Umfragen, Gruppen (bis 20), Sprachnachrichten (Android, am Mac noch nicht
ausprobiert), geplante und angeheftete Nachrichten, Notiz an mich, Tipp-Anzeige, Suche, verschlüsselte
Sicherung, Panik-Passwort. Was davon woher kommt, was bewusst fehlt und welche
Grenzen es gibt: [`docs/FUNKTIONSVERGLEICH.md`](FUNKTIONSVERGLEICH.md).

**Neu in 3.0.0** (Einzelheiten in [`CHANGELOG.md`](../../CHANGELOG.md)): BitDM für den
Mac, ein Updater, der die nächsten Fassungen lädt, Fotos und Dateien in der
Browser-Fassung, Einstellungen in Gruppen mit Suche, das Thema „Glas“ und ein
neu gebauter Funk für Bluetooth. **Aktualisiert
beide Handys:** Alte und neue Fassungen sehen sich über Bluetooth nicht.
Durchprobiert auf virtuellen Android-Geräten, im Browser, unter Linux und auf
einem Mac. Noch nicht ausprobiert: der neue Funk auf echten Handys, dazu
Aufnahme, Kamera und Touch ID am Mac.
