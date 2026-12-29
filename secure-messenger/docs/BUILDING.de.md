[English](BUILDING.md) · [Zurück zur README](../../README.de.md)

# BitDM bauen und selbst betreiben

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
([`fdroid/libsignal-quellbau.sh`](../fdroid/libsignal-quellbau.sh),
Einzelheiten in [`docs/LIBSIGNAL-UMSTIEG.md`](LIBSIGNAL-UMSTIEG.md)).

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
& "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" /DVersion=3.1.0 windows\bitdm.iss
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

In der App stellst du ihn unter **Einstellungen → Verbindung → Server** ein, oder
schon im ersten Schritt des Einstiegs. BitDM prüft die Adresse, bevor es
umschaltet. Was dabei mit Kontakten, Gruppen und wartenden Nachrichten passiert
und wie man zurückkommt: [`docs/EIGENER-SERVER.md`](EIGENER-SERVER.md).

Selbst bauen brauchst du die App nur, wenn sie von vornherein deinen Server
mitbringen soll, etwa für die Web-App:
`--dart-define=BITDM_RELAY=https://relay.beispiel.de`, dazu bei Bedarf
`BITDM_LAGER` und `BITDM_RELAY_ONION`.

Anhänge brauchen ein zweites, getrenntes Zwischenlager. Richte den Relay ein
und vergiss das Lager, dann scheitern Anhänge. „Prüfen“ in der App sagt es dir
vorher. Siehe
[`docs/ZWISCHENLAGER.md`](ZWISCHENLAGER.md).

## Aufbau

```
secure-messenger/
  app/lib/               die Flutter-App
    oberflaeche/           die Oberfläche
    texte/                 alle Texte, deutsch und englisch
    core/crypto/           libsignal-Sitzungen, Identität, Adresskodierung, BIP39
    core/nah/              Nahbereich: Leuchtfeuer, BLE-Funk, Zerlegen, Wegwahl
    core/anhang/           Anhänge: Stückkrypto, Rezept, Zwischenlager-Anbindung
    core/store/            verschlüsselte lokale Datenbank
    core/update/           der Updater
  app/test/              rund 5.100 Tests für App, Krypto und Nahbereich
  app/android/…/kotlin/  BLE, Schlüsselspeicher, Vordergrunddienst
  app/windows/ linux/ macos/ web/   eine Hülle je System
  server/                Relay und Zwischenlager in Python, mit rund 330 Tests
  deploy/                Relay-Installation, Web-App, Bau der Webseite
  docs/                  Betrieb, Spezifikationen, Messungen
  website/               bitdm.net
```

In `core/nah/` steckt das interessante Problem. Android gibt **jeder Rolle eine
eigene Zufalls-BLE-Adresse**: Eine Aussendung, eine zweite Aussendung und eine
ausgehende GATT-Verbindung sind für die Gegenseite drei verschiedene Adressen.
Zwei getrennte Fehler in diesem Projekt hatten genau diese eine Ursache.

## Lizenz

**AGPL-3.0** ([LICENSE](../../LICENSE)).

Absichtlich nicht die GPL. Die GPL greift beim *Verbreiten* eines Programms.
Wer den Relay verändert und ihn nur betreibt, verbreitet nichts und müsste die
Änderung nie veröffentlichen. Und der Relay ist genau der Teil, der sieht, wer
wann online ist. Die AGPL schließt diese Lücke, und das hält "betreib es selbst"
durchsetzbar.

Bei Software, deren ganze Behauptung darin besteht, dass du dem Betreiber nicht
vertrauen musst, ist Lesbarkeit ein Teil davon, diese Behauptung überprüfbar zu
machen.
