Diese Seite auf [Englisch](README.md).

# BitDM

**Ein verschlüsselter Messenger ohne Telefonnummer, ohne Benutzernamen, ohne
Konto. Deine Adresse *ist* dein öffentlicher Schlüssel.**

**2.3.1 herunterladen:**
[Android](https://bitdm.net/bitdm-2.3.1.apk) ·
[Windows](https://bitdm.net/bitdm-windows-setup-2.3.1.exe) ·
[Linux](https://github.com/Henner4746/BitDM/releases/download/v2.3.1/bitdm-linux-x64-2.3.1.tar.gz) ·
[Mac](https://github.com/Henner4746/BitDM/releases/download/vX.Y.Z/BitDM-X.Y.Z-mac.dmg) ·
[im Browser](https://bitdm.net/app/) ·
[Hilfe beim Installieren](https://bitdm.net/#download)

<img src="secure-messenger/website/bilder/vorschau-de.png" width="720" alt="BitDM: ein Chat mit Mara, daneben der Satz: Messenger ohne Telefonnummer">

[![Lizenz: AGPL v3](https://img.shields.io/badge/License-AGPL_3.0-6f62a8.svg)](LICENSE)
![Version](https://img.shields.io/badge/version-2.3.1-6f62a8)
![Plattform](https://img.shields.io/badge/platform-Android_9%2B_%7C_Windows_%7C_Linux_%7C_macOS_12%2B_%7C_Web-6f62a8)

| Plattform | Zustand |
|---|---|
| **Android 9+** | veröffentlicht, signiertes APK |
| **Windows x64** | veröffentlicht, unsignierter Installer und Zip |
| **Linux** | veröffentlicht, tar.gz; im Container unter Xvfb getestet, noch nicht auf einem echten Desktop |
| **Mac, ab macOS 12** | [dmg](#mac), nicht von Apple geprüft |
| **iPhone** | am besten im Browser; [Testfassung über SideStore](https://bitdm.net/iphone/), auf keinem echten iPhone ausprobiert |
| **Web** | läuft unter [bitdm.net/app](https://bitdm.net/app/), eingeschränkt |

Die meisten Messenger fragen zuerst nach deiner Nummer. BitDM fragt nach gar
nichts. Beim ersten Start erzeugt es ein Schlüsselpaar; die 56 Zeichen, die es
dir zeigt, sind der öffentliche Teil davon.

Das hat eine Folge, die man leicht überliest und kaum überschätzen kann:
**kein Server kann dir den falschen Schlüssel unterschieben.** Er müsste dafür
die Adresse ändern, und die Adresse hast du bereits. Es gibt kein Verzeichnis,
das man vergiften könnte, weil es kein Verzeichnis gibt.

```
tayn-bret-xl2d-i6f6-i5h4-cleu-salt-5mr3-ed3a-m3yo-bafm-qwqf-wdwo-rd2p
└─ base32( pubkey[32] ‖ sha256(pubkey)[:3] ): 35 Byte, genau 56 Zeichen
```

Drei Prüfsummen-Bytes statt zwei, und der Grund ist eine Zeile wert: 35 Byte
gehen glatt in base32 auf, es gibt also nie ein `=` abzuschneiden und wieder
anzuhängen. Der Nebeneffekt sind 24 statt 16 Bit Vertipper-Erkennung.

---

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

---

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
([`docs/NAHBEREICH.md`](secure-messenger/docs/NAHBEREICH.md)). Alle diese Zahlen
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

---

## Stand

| Baustein | Zustand | Wie das festgestellt wurde |
|---|---|---|
| Signal-Protokoll, PQXDH + Double Ratchet | läuft (ab 2.0.0) | **Signals offizielle libsignal** (Rust, Fassung 0.105) über die Dart-Anbindung [`libsignal`](https://pub.dev/packages/libsignal) 8.0.0. Der Sitzungsaufbau ist **PQXDH mit Kyber-1024**; eine Sitzung ohne Kyber ist unmöglich. Bis 1.9.x nutzte BitDM `libsignal_protocol_dart`, eine ungeprüfte Nachbildung in reinem Dart; siehe [`docs/LIBSIGNAL-UMSTIEG.md`](secure-messenger/docs/LIBSIGNAL-UMSTIEG.md) |
| Nachrichten über den Relay | läuft | Ende zu Ende über den laufenden Relay |
| Nahbereich, ohne Netz | **in einer Richtung bewiesen** | 325 B / 1,35 s zwischen zwei Geräten, beide offline (die eine Angabe hier ohne Protokoll im Repository); unabhängig bezeugt von einem ESP32-Aufbau als fremdem Gerät |
| Nahbereich, zweite Richtung | **funktioniert** | 26.09.2026: ein Galaxy S25 Ultra im Modus *nur in der Nähe* schickte von sich aus Signal-verschlüsselte Nachrichten per Bluetooth 5.4 an einen PC mit dem echten BitDM-Kern; der PC entschlüsselte, antwortete per Bluetooth, Zustell- und Lesebestätigungen kamen ebenso zurück (`app/test_manuell/pc_kontakt_test.dart`, `tools/pc_kontakt/`) |
| Nahbereich, neu gebauter Funk (nach 2.3.1) | **noch nicht auf echten Telefonen** | jedes Paket zwischen zwei Kontakten ist versiegelt, und ein Gerät gilt erst als in Reichweite, wenn es eine Prüffrage beantwortet hat. Geprüft in Tests; Funk und Prüffrage liefen auch zwischen zwei Emulatoren mit Android 16. **Versionen bis 2.3.1 und neuere sehen sich über Bluetooth nicht**; Nachrichten nehmen dann den Relay oder warten ([`docs/NAHBEREICH.md`](secure-messenger/docs/NAHBEREICH.md)) |
| Weiterreichen über fremde Handys | **noch nicht auf echten Telefonen** | nur Android, ab Werk aus, die App fragt einmal. Geprüft in Tests und zwischen Android-Emulatoren; es hilft nur, wenn unterwegs Leute mit BitDM da sind ([`docs/WEITERREICHEN.md`](secure-messenger/docs/WEITERREICHEN.md)) |
| Schalter "Nur in der Nähe" | läuft | die App öffnet überhaupt keine Relay-Verbindung; `test/core/nur_nahbereich_test.dart`, `test/nah/schalter_test.dart`, `test/nah/schalter_echt_test.dart` |
| Anhänge | läuft | eigenes verschlüsseltes Zwischenlager, nie über den Relay |
| Aktualisierung über eine bestehende Installation | läuft | 1.5.0+11 → 1.5.1+12, Identität und Kontakte blieben erhalten |
| Wiederherstellung auf einem neuen Gerät | läuft | 12 BIP39-Wörter holen Identität und Adresse zurück, nicht Kontakte und Verlauf; die kommen nur aus der verschlüsselten Sicherung. Seit 2.0.0 braucht das neue Gerät zusätzlich einen Code von einem Gerät, das noch angemeldet ist; gibt es keins mehr, meldet es alle anderen ab |
| Desktop-Programm | läuft, als weiteres Gerät | die Windows-Datei schließt sich mit denselben 12 Wörtern als weiteres Gerät derselben Adresse an und sieht ab dann alles Neue, aber keinen alten Verlauf. Seit 2.0.0 muss ein schon angemeldetes Gerät das mit einem Code bestätigen (siehe [Bekannte Lücken](#bekannte-lücken)) |
| Gerät abmelden | läuft (ab 2.0.0) | signierte Geräteliste je Identität, geprüft vom Relay und von jedem Kontakt. Relay: Abschnitt „Geraeteabmeldung“ in `server/test_relay.py`; App gegen den echten Relay: `test/net/geraeteabmeldung_test.dart`; Kontakte gegen einen lügenden Relay: `test/net/geraeteliste_stufe2_test.dart`; siehe [`docs/GERAETEABMELDUNG.md`](secure-messenger/docs/GERAETEABMELDUNG.md) |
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
dort also auch. In der Web-Fassung ist der Menüpunkt ausgegraut und sagt,
warum.


**Funktionen neben dem Kern:** Antworten, Reaktionen, Bearbeiten, Für alle
löschen, Umfragen, Gruppen (bis 20), Sprachnachrichten (Android, am Mac noch nicht
ausprobiert), geplante und angeheftete Nachrichten, Notiz an mich, Tipp-Anzeige, Suche, verschlüsselte
Sicherung, Panik-Passwort. Was davon woher kommt, was bewusst fehlt und welche
Grenzen es gibt: [`docs/FUNKTIONSVERGLEICH.md`](secure-messenger/docs/FUNKTIONSVERGLEICH.md).

**Neu in 2.3.1:** kleine Nachbesserungen an Verbindung, Sperre und Eingaben.

**Neu in 2.3.0** (Einzelheiten in [`CHANGELOG.md`](CHANGELOG.md)): Nachrichten
gehen nicht mehr verloren, wenn jemand lange offline ist, Android empfängt
weiter, wenn du die App schließt, ein vergessenes Passwort ersetzt du mit den
12 Wörtern und behältst die Nachrichten, Chats reichen bis zur ersten
Nachricht, Fotos stehen direkt im Chat, den Einladungs-QR-Code liest jede
Handykamera, neue Geräte bekommen Gruppen und Namen der Kontakte mit, und die
Browser-Fassung arbeitet immer nur in einem Tab. Durchprobiert ist alles auf
virtuellen Android-Geräten, im Browser und unter Linux; noch nicht auf einem
echten iPhone oder Mac und nicht mit TalkBack auf einem echten Handy.

---

## Holen

### Android

[`bitdm-2.3.1.apk`](https://bitdm.net/bitdm-2.3.1.apk) (57 MB). Auf dem Handy:

1. Dein Browser sagt „Die Datei könnte schädlich sein“. Tippe auf „Trotzdem
   herunterladen“.
2. Tippe auf „Öffnen“, sobald die Datei da ist.
3. Darf dein Browser noch keine Apps installieren, tippe auf „Einstellungen“
   und schalte „Dieser Quelle vertrauen“ ein. Auf manchen Handys heißt der
   Schalter etwas anders.
4. Tippe auf „Installieren“. Kommt die Frage nicht von selbst, geh einen
   Schritt zurück. Meldet sich danach Play Protect, tippe auf „Weitere Details“
   und dann auf „Trotzdem installieren“.

Android fragt das bei **jeder** App, die nicht aus dem Play Store kommt. Über
diese Datei sagt die Frage nichts. Diese zwei Werte sagen etwas, und sie sind
nicht dasselbe:

| Was | Wert |
|---|---|
| **Diese Datei** (sha256 des APK) | `e9d9664775d49a99805bf4c3367f23553430fc870e7d42036dc8f0d6f326ec00` |
| **Signierschlüssel** (Zertifikatsabdruck) | `e325b01c08a1a679b6aac20ac9ae3ee255591b46b37dd92717f97085acc22063` |

```bash
sha256sum bitdm-2.3.1.apk
apksigner verify --print-certs bitdm-2.3.1.apk
```

Der erste Wert deckt nur diese eine Datei. Der zweite deckt jede künftige
Fassung: Android nimmt eine Aktualisierung nur an, wenn sie denselben
Signierschlüssel trägt. **Wenn dieser zweite Wert sich jemals ändert, ist es
nicht mehr dieselbe App.**

Braucht **Android 9 oder neuer.** Der Nahbereich braucht **Android 12**;
darunter verweigert die App ihn mit einem klaren Grund, statt nach der
Standortberechtigung zu fragen, die eine BLE-Suche dort sonst verlangt.

**Updates von selbst:** am einfachsten über die kostenlose App
[F-Droid](https://f-droid.org) mit unserem eigenen Verzeichnis (Adresse,
Fingerabdruck und QR-Code auf [bitdm.net](https://bitdm.net/#download)); es
liefert dieselbe APK. Auch [Obtainium](https://github.com/ImranR98/Obtainium) geht: Es holt
jede neue Fassung direkt aus den GitHub-Releases, dieselbe Datei wie oben, von
Android gegen denselben Signierschlüssel geprüft.
[BitDM in Obtainium hinzufügen](https://apps.obtainium.imranr.dev/redirect?r=obtainium://app/%7B%22id%22%3A%22com.bitdm.bitdm%22%2C%22url%22%3A%22https%3A%2F%2Fgithub.com%2FHenner4746%2FBitDM%22%2C%22author%22%3A%22Henner4746%22%2C%22name%22%3A%22BitDM%22%7D) (der Link geht über Obtainiums
eigene Weiterleitungsseite, weil GitHub `obtainium://`-Links entfernt; auf
[bitdm.net](https://bitdm.net) öffnet der Verweis Obtainium direkt).

**Ohne beides** kann BitDM ab 3.0.0 die nächste Fassung selbst laden, auf einen
Tipp und nach einer Rückfrage. Es nimmt nur, was mit demselben Schlüssel
unterschrieben ist, und Android fragt danach noch einmal. Unter Windows und Linux
lädt es von selbst und bietet den Neustart an. Der Weg dahinter:
[`lib/core/update`](secure-messenger/app/lib/core/update/update_ablauf.dart).

In den offiziellen Katalogen von F-Droid und Google Play steht BitDM nicht.
Gebaut wird die APK trotzdem reproduzierbar mit F-Droids eigenen Werkzeugen
(`fdroid build`, Workflow `.github/workflows/android-fdroid.yml`); F-Droids
Testbau von 1.9.1 war bitgleich mit der APK oben.

### Windows

Installer [`bitdm-windows-setup-2.3.1.exe`](https://bitdm.net/bitdm-windows-setup-2.3.1.exe)
(15.722.507 Byte) oder [`bitdm-windows-2.3.1.zip`](https://bitdm.net/bitdm-windows-2.3.1.zip)
(19.154.754 Byte, auspacken und `bitdm.exe` starten). Beide hängen auch am
[GitHub-Release](https://github.com/Henner4746/BitDM/releases/tag/v2.3.1).
Seit 2.1.0 baut beide der Workflow `Windows` auf einem GitHub-Runner, und jede
trägt eine Herkunftsbeglaubigung (`gh attestation verify <datei> -R Henner4746/BitDM`).

| Was | Wert |
|---|---|
| **Installer** (sha256) | `fa629603b300430ab1bb4f5446eaa9b1887163f3d3ac01da072caab5c87e3281` |
| **Zip** (sha256) | `04e33bfb8c258e65a986bf96a17ada36580a04719de7a6c97e0ee6805839a7c3` |

SmartScreen wird davor warnen, und daran ist hier nichts zu ändern: das
Signieren von Windows-Programmen braucht ein Authenticode-Zertifikat von einer
kommerziellen CA, und der Android-Schlüssel ersetzt das nicht. Die Antwort ist
dieselbe wie bei Play Protect: die Prüfsumme veröffentlichen, damit aus der
Warnung etwas wird, das du nachprüfen kannst, statt etwas, das du glauben
musst.

**Lies zuerst [Bekannte Lücken](#bekannte-lücken), wenn du BitDM schon auf
einem Telefon benutzt.** Eine zweite Installation schließt sich deiner
Identität als weiteres Gerät an. Sie braucht deine 12 Wörter und einen Code
vom Telefon (Einstellungen › Identität & Geräte › Geräte › Gerät hinzufügen).
Sie sieht ab dann alles Neue, aber keinen alten Verlauf, und das Telefon bleibt
angemeldet, bis du es abmeldest.

Der Installer entsteht aus
[`app/windows/bitdm.iss`](secure-messenger/app/windows/bitdm.iss). Er
installiert nach `%LOCALAPPDATA%`, ohne Administratorrechte zu verlangen, und
legt keinen Autostart-Eintrag an. `bitdm://` für Einladungslinks meldet er
noch nicht an; füg stattdessen die ID ein. Seit
2.2.0 legt BitDM beim ersten Start für die Benachrichtigungen
`HKCU\Software\Classes\AppUserModelId\BitDM.Messenger` und einen Eintrag
unter `…\PushNotifications\Backup\BitDM.Messenger` an. Beim Deinstallieren
entfernt der Installer beide wieder und fragt, ob auch deine Nachrichten und
deine Identität weg sollen; ohne Antwort bleiben sie. Die Kennung
`BitDM.Messenger` und ihre GUID dürfen sich nie ändern, sonst verliert Windows
die Zuordnung der Meldungen.

### Linux

[`bitdm-linux-x64-2.3.1.tar.gz`](https://github.com/Henner4746/BitDM/releases/download/v2.3.1/bitdm-linux-x64-2.3.1.tar.gz)
(16.984.746 Byte) vom
[GitHub-Release](https://github.com/Henner4746/BitDM/releases/tag/v2.3.1),
gebaut von [`.github/workflows/linux.yml`](.github/workflows/linux.yml) auf
Ubuntu 22.04 aus dem markierten Quellcode.

| Was | Wert |
|---|---|
| **tar.gz** (sha256) | `69a256afd534187775ce44a2a36dafdb9923b63b4801f4d24772c84d680e754f` |

Am Release hängt außerdem ein Herkunftsnachweis:
`gh attestation verify bitdm-linux-x64-2.3.1.tar.gz -R Henner4746/BitDM`
prüft, dass die Datei aus genau diesem Workflow für das Tag `v2.3.1` stammt.

In einen eigenen Ordner entpacken und dort `./bitdm` starten; Schritt für Schritt, auch mit Menüeintrag:
[`docs/LINUX.md`](secure-messenger/docs/LINUX.md). Gebraucht werden GTK 3, libsecret und
dahinter ein entsperrter Schlüsselbund (GNOME Keyring oder ein anderer Secret
Service). Fehlt er, zeigt 2.0.0 eine Meldung mit „Erneut versuchen“ statt eines
leeren Fensters; gelöscht oder neu angelegt wird dabei nichts.

**Getestet am 17.10.2026, in einem Debian-13-Container unter Xvfb, nicht auf
einem echten Desktop.** Das Archiv von 1.9.1, mit entsperrtem
GNOME Keyring: Es startet, legt eine Identität an, setzt ein App-Passwort,
kommt nach einem Neustart gesperrt hoch, weist ein falsches Passwort ab, öffnet
mit dem richtigen und zeigt eine vor dem Neustart geschriebene Notiz an mich
weiter an. Der Test hielt es von relay.bitdm.net fern; eine Nachricht hat 1.9.1
unter Linux also noch nicht verschickt. Zwei Linux-Instanzen eines neueren
Entwicklungsstands haben über einen lokalen Relay Nachrichten ausgetauscht:
Kontaktanfrage, Annahme, beide Richtungen und noch einmal nach einem gesperrten
Neustart.

### Mac

[`BitDM-X.Y.Z-mac.dmg`](https://github.com/Henner4746/BitDM/releases/download/vX.Y.Z/BitDM-X.Y.Z-mac.dmg)
(MAC_BYTES Bytes) aus dem
[GitHub-Release](https://github.com/Henner4746/BitDM/releases/tag/vX.Y.Z), ab
macOS 12, für Apple-Chip und Intel.

| Was | Wert |
|---|---|
| **dmg** (sha256) | `MAC_SHA256` |

**Beim ersten Öffnen warnt macOS.** Das Paket ist nicht von Apple geprüft: Apple
prüft nur Programme von Entwicklern, die dafür 99 Dollar im Jahr zahlen, und das
tut BitDM nicht. Vergleiche den Prüfwert, dann:

1. Öffne die Datei und zieh BitDM in den Ordner „Programme“.
2. Öffne BitDM dort. Klick in der Warnung auf „Fertig“, nicht auf „In den
   Papierkorb legen“.
3. Öffne Systemeinstellungen › Datenschutz & Sicherheit. Ganz unten steht BitDM,
   daneben „Dennoch öffnen“. Klick darauf und bestätige mit deinem Mac-Passwort.

Bluetooth und Sicherheitsschlüssel gehen am Mac nicht. Das Thema „Liquid Glass“
gibt es ab macOS 26. Was geprüft ist und was nicht:
[`docs/APPLE.md`](secure-messenger/docs/APPLE.md).

### iPhone

Am einfachsten ist der Browser: <https://bitdm.net/app/> in Safari öffnen und
auf den Home-Bildschirm legen, bevor du es einrichtest.

Dazu gibt es eine **Testfassung über SideStore, nur für Leute, die gern
basteln**: <https://bitdm.net/iphone/>. Sie braucht mehrere Schritte und muss
alle 7 Tage erneuert werden, und Nachrichten kommen nur an, solange BitDM offen
auf dem Bildschirm ist. Geprüft ist sie nur im Simulator, auf keinem echten
iPhone, und bei SideStore scheitert zurzeit oft schon die Anmeldung.

### Web

<https://bitdm.net/app/>: dieselbe App für den Browser übersetzt, ohne fremdes
CDN ausgeliefert. Die Grenzen stehen unter [Bekannte Lücken](#bekannte-lücken).

### Du kommst von 1.9.x?

Ab 2.0.0 arbeitet BitDM nicht mehr mit 1.9.x zusammen, beide Seiten müssen also
aktualisieren. Bis dahin warten deine Nachrichten, der Chat sagt, warum, und
danach gehen sie von selbst hinaus. Adresse, Chats und Kontakte bleiben. Nutzt
du mehrere Geräte, tritt jedes weitere einmal mit einem Code bei.

---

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

---

## Selbst bauen

Der Sinn eines offenen Messengers ist, dass du das fertige Programm nicht
glauben musst.

```bash
cd secure-messenger/app
flutter build apk --release        # → build/app/outputs/flutter-apk/app-release.apk
flutter build windows --release    # → build/windows/x64/runner/Release/
```

Braucht Flutter mit Dart-SDK ^3.12.2 und JDK 17. Dein APK wird nicht Byte für
Byte zur veröffentlichten Prüfsumme passen: Es ist mit *deinem* Schlüssel
signiert, nicht mit unserem. Eine abweichende Prüfsumme ist hier normal.

Seit 2.0.0 braucht der Bau außerdem Signals libsignal. Am eigenen Rechner lädt
der Build-Hook des Pakets `libsignal` die vorgebaute Bibliothek aus dem
GitHub-Release dieses Pakets. Die veröffentlichte APK baut sie stattdessen aus
der Quelle
([`fdroid/libsignal-quellbau.sh`](secure-messenger/fdroid/libsignal-quellbau.sh),
Einzelheiten in [`docs/LIBSIGNAL-UMSTIEG.md`](secure-messenger/docs/LIBSIGNAL-UMSTIEG.md)).

Die Windows-Ausgabe ist ein Verzeichnis und keine einzelne Datei. `bitdm.exe`
ist 90 KiB groß und allein nutzlos: `sqlite3mc.dll` ist die verschlüsselte
Datenbank, `libsignal_frb.dll` (seit 2.0.0) und `webcrypto.dll` die
Kryptografie, und der eigentliche Dart-Code liegt in `data/app.so`. Gib den ganzen Ordner weiter.
Dazu gehört Microsofts C++-Laufzeit (`msvcp140.dll`, `vcruntime140.dll`,
`vcruntime140_1.dll`), die `windows/CMakeLists.txt` aus dem Redist-Ordner deines
Visual Studio dazulegt. Ein frisches Windows hat sie nicht, und ohne sie startet
`bitdm.exe` gar nicht (0xC0000135). Für ein
Installationsprogramm statt eines Zip:

```powershell
& "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" /DVersion=2.3.1 windows\bitdm.iss
```

Tests:

```bash
cd secure-messenger/app && flutter test      # App + Krypto + Nahbereich
cd secure-messenger && py -m pytest server/test_relay.py server/test_blob.py -q   # Relay + Zwischenlager
```

Wie viele Tests jede Seite hat, steht an einer Stelle: unter [Aufbau](#aufbau).

Ein Teil der App-Tests startet einen echten Relay und das Zwischenlager in
Python: unter Windows mit `py -3`, sonst mit `python3`. Fehlen dort fastapi
und uvicorn, scheitern diese Tests mit „Relay startete nicht“. Ein venv mit
`server/requirements.txt` und `server/requirements-test.txt` gibt man mit
`BITDM_PYTHON=/pfad/zum/venv/bin/python flutter test` vor. Widget-Tests, die
durch den Einstieg gehen, rufen `woerterNotiert(tester)` aus
`test/support/woerter_probe_hilfe.dart` (beantwortet die Wörter-Kontrolle),
statt „I WROTE THEM DOWN“ anzutippen; „Later“ dort nicht benutzen, sonst kommt
beim nächsten Start die Erinnerung.

Die Relay-Tests prüfen nicht bloß, dass die Zustellung funktioniert. Sie prüfen
die Angriffe: Registrierung ohne Besitznachweis, falsche Signaturen,
Überschreiben eines fremden Schlüsselbündels, Leerräumen der Prekeys,
übergroße Umschläge, doppelte Zustellung.

<details>
<summary><strong>Zwei Fallen beim Bauen des Android-APK unter Windows</strong>: ein blockiertes <code>build/</code>-Verzeichnis und eine überschriebene <code>GeneratedPluginRegistrant.java</code></summary>

Jede ist drei fehlgeschlagene Versuche wert, wenn man kalt hineinläuft.

- `Unable to delete directory … mergeReleaseAssets`: Ein Gradle-Daemon hält
  Dateien fest. Abhilfe: `cd android && ./gradlew --stop`, dann `build/`
  löschen. **Nicht** wahllos Prozesse abschießen; `adb` stirbt mit ihnen und
  nimmt ein angeschlossenes Telefon mit.
- `Package dev.flutter.plugins.integration_test does not exist`: Ein früherer
  Gerätetest hat `GeneratedPluginRegistrant.java` umgeschrieben. Nur
  `flutter clean` hilft; `flutter pub get` erzeugt dieselbe Datei erneut.

</details>

---

## Eigenen Relay betreiben

Ein Relay trägt verschlüsselte Umschläge zwischen Geräten hin und her, die
einander nicht direkt erreichen. Lesen kann er sie nicht.

```bash
curl -fsSL https://bitdm.net/install.sh | sudo bash
```

Debian oder Ubuntu. Das Skript fragt nach einer Domain und einer E-Mail-Adresse,
prüft, ob die Domain wirklich auf die Maschine zeigt, installiert was fehlt und
richtet Zertifikat, nginx und den Dienst ein. Keine Konfigurationsdatei, die man
anfassen muss. Ein zweiter Lauf ist gefahrlos, und einen bestehenden Relay
übernimmt es nicht, ohne zu fragen.

Eingerichtet wird **ein festes Release**, nicht der jeweils neueste Stand von
`main`: das Skript nennt Tag und Commit (`REF`, `REF_COMMIT`) und holt genau
diesen Commit; git prüft beim Holen, dass der Inhalt dazu passt. Ob bitdm.net
dieselbe Datei ausliefert wie das Repository, lässt sich über zwei getrennte
Wege vergleichen:

```bash
curl -fsSL https://bitdm.net/install.sh | sha256sum
curl -fsSL https://raw.githubusercontent.com/Henner4746/BitDM/main/secure-messenger/website/install.sh | sha256sum
```

> [!NOTE]
> **Alle Beteiligten brauchen denselben Relay.** Es gibt keine Föderation
> zwischen Instanzen. Zwei Leute an verschiedenen Relays können sich nicht
> schreiben.

Anhänge brauchen ein zweites, getrenntes Zwischenlager. Richte den Relay ein
und vergiss das Lager, dann scheitern Anhänge mit einem Fehler, der wie ein
Netzproblem aussieht. Siehe
[`docs/ZWISCHENLAGER.md`](secure-messenger/docs/ZWISCHENLAGER.md).

---

## Aufbau

```
secure-messenger/
  app/lib/               Flutter-App: 113 Dateien, 44.040 Zeilen Dart
    main.dart              218 davon: Start, BitApp, Relay-Ziele
    oberflaeche/home.dart  731: Home mit allem Zustand, Lebenszyklus, Aufräumen beim Sperren
    oberflaeche/home/      21 Teile von Home, je 86 bis 605 Zeilen: Sperre, Zugriff,
                           Notfall, Identität, Chats, Einstellungen, Nahbereich …
    core/crypto/           libsignal-Sitzungen, Identität, Adresskodierung, BIP39
    core/nah/              Nahbereich: Leuchtfeuer, BLE-Funk, Zerlegen, Wegwahl
    core/anhang/           Anhänge: Stückkrypto, Rezept, Zwischenlager-Anbindung
    core/store/            verschlüsselte lokale Datenbank
  app/test/              144 Dateien, 36.334 Zeilen: 1.517 Tests (18.10.2026)
  app/integration_test/  3 Dateien, 791 Zeilen auf echten Systemen: Anhang-Durchsatz,
                         Windows-Plattform, Dateidialog
  app/android/…/kotlin/  9 Dateien, 3.062 Zeilen: BLE, Schlüsselspeicher,
                         Vordergrunddienst (plus 2 Testdateien)
  app/windows/           CMake, Runner und bitdm.iss für das Installationsprogramm
  app/linux/             Runner; das Release-tar.gz baut .github/workflows/linux.yml
  app/web/               Hülle für bitdm.net/app, gebaut wie in deploy/webapp/README.md
  app/tool/symbol/       3 Python-Skripte, die das App-Symbol rendern und verteilen
  app/tool/*.py          Prüfungen für die Aufteilung von main.dart: reine Verschiebung, Namen
  server/                Python-Relay + Zwischenlager, 5.106 Zeilen; Tests 5.568 Zeilen,
                         206 Tests (18.10.2026)
  docs/                  Betrieb, Bedrohungsnotizen, Messungen
  website/               bitdm.net
LICENSE                  AGPL-3.0
PLAN.md                  Entwurfsprotokoll, stellenweise älter als der Code
```

In `core/nah/` steckt das interessante Problem. Android gibt **jeder Rolle eine
eigene Zufalls-BLE-Adresse**: Eine Aussendung, eine zweite Aussendung und eine
ausgehende GATT-Verbindung sind für die Gegenseite drei verschiedene Adressen.
Zwei getrennte Fehler in diesem Projekt hatten genau diese eine Ursache.

---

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
  externen Prüfung steht in [`docs/AUDIT.md`](secure-messenger/docs/AUDIT.md).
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
  ([Festlegung](secure-messenger/docs/MEHRGERAETE.md), §9; Abmelden:
  [`docs/GERAETEABMELDUNG.md`](secure-messenger/docs/GERAETEABMELDUNG.md)).
- **Der Web-Build läuft unter <https://bitdm.net/app/>, aber eingeschränkt.**
  Identität, App-Passwort, Entsperren nach dem Neuladen, Wiederherstellen aus
  den 12 Wörtern, Textnachrichten, Fotos und Dateien zwischen zwei Browsern
  gehen (headless gegen einen lokalen Relay geprüft). Die Datenbank liegt verschlüsselt in
  IndexedDB (SQLite3MultipleCiphers als WASM). Ohne App-Passwort liegt die
  Identität nur im Arbeitsspeicher und ist beim Neuladen weg. Mit Absicht,
  weil der Schlüsselspeicher des Browsers den Schlüssel direkt neben die Daten
  legen würde. Keine Sprachnachrichten, kein Nahfunk, Push nur, wenn der Betreiber ihn
  einschaltet ([Browser-Push](secure-messenger/docs/WEB-PUSH.md)),
  kein Screenshot-Schutz. Der Relay selbst schickt keine CORS-Kopfzeilen; das
  nginx vor relay.bitdm.net erlaubt genau die Herkunft `https://bitdm.net`, eine
  Web-Fassung auf einem anderen Host kann sich dort also nicht anmelden.
- **Linux ist nur im Container getestet.** Debian 13 unter Xvfb (17.10.2026):
  Start, Identität, App-Passwort und Sperre funktionieren; ein
  Entwicklungsstand hat außerdem über einen lokalen Relay Nachrichten gesendet
  und empfangen. Der Dateidialog für Anhänge hat seinen Test unter Xvfb
  ebenfalls bestanden. Nicht getestet: ein echter Desktop (Wayland,
  Grafiktreiber), andere Distributionen und eine veröffentlichte Fassung gegen
  relay.bitdm.net. Benachrichtigungen richtet die App unter Linux seit 2.2.0
  ein; geprüft ist das aber nur im Test, nicht auf einem echten Desktop.
- **Die Windows-Dateien sind unsigniert**, Installer wie Zip.
- **Gruppen mit Grenzen:** bis 20 Mitglieder, Verteilung über Einzelsitzungen
  (keine Sender Keys; Begründung in `docs/FUNKTIONSVERGLEICH.md`). Solange ein
  Mitglied noch 1.9.x hat, bleibt jede Gruppennachricht wartend, und der
  Gruppenchat sagt nicht, wer aktualisieren muss.
- **Nicht in Google Play und nicht im offiziellen F-Droid-Katalog.** Das eigene
  F-Droid-Verzeichnis auf bitdm.net liefert dieselbe APK.

---

## Lizenz

**AGPL-3.0** ([LICENSE](LICENSE)).

Absichtlich nicht die GPL. Die GPL greift beim *Verbreiten* eines Programms.
Wer den Relay verändert und ihn nur betreibt, verbreitet nichts und müsste die
Änderung nie veröffentlichen. Und der Relay ist genau der Teil, der sieht, wer
wann online ist. Die AGPL schließt diese Lücke, und das hält "betreib es selbst"
durchsetzbar.

Bei Software, deren ganze Behauptung darin besteht, dass du dem Betreiber nicht
vertrauen musst, ist Lesbarkeit ein Teil davon, diese Behauptung überprüfbar zu
machen.
