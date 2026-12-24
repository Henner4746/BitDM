# BitDM auf Mac und iPhone

Stand: 24.12.2026. Gebaut mit Flutter 3.44.8, Xcode 27.3 und CocoaPods 1.16.2
auf macOS 27.3.1 (Apple M2 Pro). Ohne Apple-Entwicklerkonto.

**Was wirklich gelaufen ist** (`tools/apple_lauf.sh`, gegen einen Relay auf
demselben Mac, nie den echten):

| Lauf | Fassung | Ergebnis |
|---|---|---|
| Mac ↔ Mac | Debug und Release | Identität, Anfrage, Nachrichten in beide Richtungen, Zustellhaken, Neustart, App-Passwort, „Alles löschen“ |
| iPhone 17 (Simulator, iOS 27.3) ↔ Mac | Debug (anderes kann der Simulator nicht) | dasselbe |

**Was niemand geprüft hat:** ein echtes iPhone, ein Intel-Mac, macOS 12 bis 26,
der echte Relay von diesen beiden Fassungen aus, Kamera, Anhänge und Fotos von
Hand, Benachrichtigungen am Mac, „Dennoch öffnen“ beim ersten Start (auf dem
Testrechner ist Gatekeeper abgeschaltet).

---

## Benutzen am Mac

macOS 12 oder neuer, Apple-Chip und Intel. `BitDM-<fassung>-mac.dmg` öffnen,
BitDM in „Programme“ ziehen. Beim ersten Start warnt macOS; der Weg daran vorbei
(Systemeinstellungen → Datenschutz & Sicherheit → „Dennoch öffnen“) steht in der
Textdatei im DMG (`app/apple/ZUERST-LESEN.txt`).

* **Daten:** `~/Library/Containers/com.bitdm.bitdm/Data/Library/Application
  Support/com.bitdm.bitdm/`, die Datenbank verschlüsselt wie überall.
* **Schlüssel:** im Anmelde-Schlüsselbund, Eintrag „BitDM“. Mit App-Passwort
  wandert er in das Fach hinter dem Passwort.
* **Nach jeder neuen Fassung fragt macOS einmal** nach dem Schlüsselbund. Ohne
  Entwicklerkonto erkennt es ein Programm nur an seinem genauen Inhalt. „Immer
  erlauben“ genügt. Abhilfe ohne Bezahlen wäre ein selbst erzeugtes Zertifikat,
  das bei jeder Fassung dasselbe bleibt; den Schlüssel dazu müsste Henrik
  verwahren wie den von Android.
* **Ganz entfernen:** erst in BitDM alles löschen (das räumt den Schlüsselbund
  auf), dann die App in den Papierkorb.

### Liquid Glass

Einstellungen → Erscheinungsbild, ab Werk aus, nur ab macOS 26. Seitenleiste,
Kopf- und Eingabezeile lassen durch, was hinter dem Fenster liegt; der Chat bleibt
deckend. Es ist Apples echtes Material (`macos/Runner/GlasKanal.swift`), Flutter
stanzt nur die Fenster dafür (`lib/oberflaeche/glas_flaeche.dart`). „Transparenz
reduzieren“ und „Kontrast erhöhen“ gehen vor. Bilder: `tools/apple_glas.sh`.

## Was auf Apple-Geräten fehlt

| | Mac | iPhone | Warum |
|---|---|---|---|
| Nachrichten bei geschlossener App | nein | nein | iOS hält eine verdeckte App nach Sekunden an. Wecken ginge nur mit Apples Push, und der braucht das Bezahlkonto |
| Benachrichtigungen | solange BitDM offen ist, auch verkleinert | keine | wie oben. BitDM fragt auf dem iPhone deshalb gar nicht erst nach der Erlaubnis |
| In der Nähe (Bluetooth) | nein | nein | iOS darf das Leuchtfeuer von BitDM nicht senden: Dienstdaten sind dort nicht erlaubt |
| Screenshot-Schutz | ab macOS 27.3 | nein | auf 27.3.1 gemessen: Das Fenster bleibt in Bild- und Videoaufnahmen anderer Programme leer. Die Aufnahme des ganzen Schirms ist nicht geprüft. Darunter verspricht BitDM nichts, das steht dann in den Einstellungen. iOS hat keinen; dort verdeckt BitDM sich in der App-Übersicht |
| Fingerabdruck, Gesicht, Sicherheitsschlüssel | nein | nein | nicht gebaut; es bleibt das App-Passwort. NFC bräuchte das Bezahlkonto |
| Sprachnachrichten | nein | nein | nicht gebaut; empfangene öffnen sich als Datei |
| QR-Code scannen, Foto aufnehmen | nein, dafür „QR-Bild öffnen“ | ja | das Kamera-Paket kennt den Mac nicht |
| Tor | wie unter Linux | ungeprüft | braucht einen SOCKS-Proxy auf dem Gerät. Antwortet keiner, verbindet sich BitDM nicht |

Alles davon steht in der App, wo man es sucht (`lib/texte/n_apple.dart`), statt
als Schalter, der nichts tut.

---

## Bauen

```bash
cd secure-messenger/app
flutter pub get --enforce-lockfile
tools/apple_lauf.sh mac        # bauen und zwei Instanzen schreiben lassen
tools/apple_lauf.sh iphone
BITDM_ART=release tools/apple_lauf.sh mac
tools/apple_paket.sh mac       # DMG und ZIP
tools/apple_paket.sh iphone    # unsignierte IPA
```

Nötig: Xcode mit iOS-Simulator (`xcodebuild -downloadPlatform iOS`), Flutter in
der Fassung aus `.github/workflows/ci.yml`, CocoaPods, für die Läufe Python 3.12
mit `server/requirements.txt` (`BITDM_PYTHON`). Rust nicht: libsignal kommt wie
unter Windows und Linux fertig, gegen SHA-256 geprüft.

### Fallen

* **`xcode-select` zeigt auf die CommandLineTools:** `DEVELOPER_DIR` setzen
  reicht für Xcode und Flutter, aber die Bau-Hooks von Dart reichen die Variable
  nicht weiter. Dann fehlt beim iPhone-Bau „SDK iphonesimulator“. Abhilfe:
  `sudo xcode-select -s /Applications/Xcode.app`, oder ein eigenes `xcrun` vorn im
  `PATH`, das `DEVELOPER_DIR` setzt.
* **Mindestsystem:** Xcode 27 baut nur noch ab macOS 12 und iOS 15. Beide
  Podfiles heben die Platzhalter von Flutter darauf an.
* **`flutter create` hebt `pubspec.lock` an.** Danach die alte Datei zurücklegen,
  sonst baut jede Plattform mit anderen Paketen.
* **Zwei Test-Relays gleichzeitig:** ein übrig gebliebener bremst mit seinen
  vollen Zählern den nächsten Lauf aus. `apple_lauf.sh` prüft die Ports vorher.
* **`enterText` tut in Release-Bauten nichts**, der Text muss über
  `userUpdateTextEditingValue` hinein. Und beides geht an der Tastatur vorbei:
  dass echte Tasten ankommen, zeigt es nicht.

## Entscheidungen

* **Pakete:** alle außer `webcrypto` kommen über den Swift Package Manager.
  `webcrypto` (BoringSSL) hängt nur an UnifiedPush für Linux und wird auf Apple
  nie gerufen; ein leerer Platzhalter ersetzt es (`apple/webcrypto_leer`).
* **`flutter_secure_storage_darwin` 0.4.3** statt 0.3.2, per
  `dependency_overrides`. Mit der alten brach „Alles löschen“ am Mac mittendrin
  ab (-34018). Andere Plattformen benutzen das Paket nicht.
* **Anmelde-Schlüsselbund am Mac.** Der neuere („Data Protection“) verlangt ein
  Recht, das Apple nur mit Entwicklerkonto vergibt.
* **Ad hoc signiert, aber mit gehärteter Laufzeit** (`tools/apple_signieren.sh`).
  Gemessen am 24.12.2026: in Xcodes gewöhnlichen Release-Bau ließ sich mit
  `DYLD_INSERT_LIBRARIES` fremder Code laden, in das fertige Paket nicht mehr.
* **Sandkasten:** hinaus ins Netz und ausgewählte Dateien, sonst
  nichts (`macos/Runner/Release.entitlements`).
* **iPhone, Neuinstallation:** iOS löscht den Schlüsselbund nicht mit der App.
  BitDM leert ihn beim ersten Start in einem leeren Ordner, damit das Löschen der
  App dasselbe bedeutet wie unter Android.
* **`bitdm://`** ist auf beiden angemeldet; macOS und iOS reichen den Link immer
  an das laufende BitDM.

## xtool

Geprüft an der Doku vom 23.12.2026 ([README](https://github.com/xtool-org/xtool),
[Installation](https://github.com/xtool-org/xtool/blob/main/Documentation/xtool.docc/Installation-Linux.md)):

* 1.26 baut SwiftPM-Pakete, keine Flutter-Projekte
  ([Issue 28](https://github.com/xtool-org/xtool/issues/28)). 2.0 ist Beta und
  baut Xcode-Projekte, unter Linux aber noch ohne Asset-Kataloge und Storyboards
  ([PR 449](https://github.com/xtool-org/xtool/pull/449)); BitDM hat beides.
* Es braucht Apples `Xcode.xip`, also ein Apple-Konto, und unter Linux gibt es
  keinen Simulator ([Issue 311](https://github.com/xtool-org/xtool/issues/311)).
* **Nützlich bleibt `xtool install`:** es signiert eine fertige IPA mit einem
  kostenlosen Apple-Konto und spielt sie per Kabel auf, auch von Linux aus. Nach
  sieben Tagen läuft sie ab. Die Anmeldung geht über eine private Schnittstelle
  von Apple; das Projekt rät selbst zu einem Zweitkonto.

Den Mac ersetzt es für BitDM heute nicht.
