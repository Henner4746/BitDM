# BitDM auf Linux

Stand: 22.12.2026. Die Abschnitte zum Bauen sind vom 30.07.2026, gemessen mit
Flutter 3.44.8 (`bin/cache/flutter.version.json`).

---

## BitDM benutzen: herunterladen, pruefen, starten

Fuer Rechner mit x86-64 und glibc, also jede uebliche Distribution ab etwa 2022
(gebaut auf Ubuntu 22.04). Bauen musst du nichts.

**1. Herunterladen.** Vom
[Release auf GitHub](https://github.com/Henner4746/BitDM/releases/latest) die
Datei `bitdm-linux-x64-<fassung>.tar.gz` und daneben `….tar.gz.sha256`, beide in
denselben Ordner.

**2. Pruefen.** Dort im Terminal:

```bash
sha256sum -c bitdm-linux-x64-*.tar.gz.sha256
```

`OK` heisst: die Datei ist vollstaendig. Wer auch wissen will, woher sie kommt,
nimmt GitHubs Programm `gh`:
`gh attestation verify bitdm-linux-x64-<fassung>.tar.gz -R Henner4746/BitDM`.

**3. Entpacken**, zum Beispiel nach `~/bitdm`:

```bash
mkdir -p ~/bitdm
tar -xzf bitdm-linux-x64-*.tar.gz -C ~/bitdm --strip-components=1
```

Einfach „Hier entpacken“ geht ab der Fassung nach 2.2.0 auch, dann liegt alles in
einem Ordner `bitdm`. Bei 2.2.0 und aelter landen die Dateien dabei lose im
Ordner; der Befehl oben passt fuer beide.

**4. Starten.**

```bash
~/bitdm/bitdm
```

Meldet es `error while loading shared libraries`, fehlt GTK 3 oder libsecret:
`sudo apt install libgtk-3-0 libsecret-1-0` (Debian, Ubuntu; auf neuen
Ausgaben heisst das erste Paket `libgtk-3-0t64`), `sudo dnf install gtk3
libsecret` (Fedora), `sudo pacman -S gtk3 libsecret` (Arch).

**5. Schluesselbund.** BitDM legt den Schluessel zu deinen Nachrichten in den
Schluesselbund deines Desktops. Unter GNOME und KDE gibt es ihn schon, und er
geht beim Anmelden auf. Ist er zu oder fehlt er, sagt BitDM das und bietet
„Erneut versuchen“ an; geloescht wird dabei nichts. Auf einem schlanken
Fenstermanager hilft `gnome-keyring`. Meldet sich dein Rechner ohne Passwort an,
bleibt der Schluesselbund zu, bis du ihn einmal von Hand oeffnest.

Loeschst du alles, waehrend er zu ist, sind Nachrichten und Dateien trotzdem
sofort weg. Der Eintrag im Schluesselbund folgt, sobald er offen ist und BitDM
laeuft. Pruefen laesst sich das mit `app/tools/linux_loeschen_lauf.sh`.

**6. Menueeintrag** (ab der Fassung nach 2.2.0):

```bash
~/bitdm/menu-entry.sh            # eintragen
~/bitdm/menu-entry.sh --remove   # wieder austragen
```

Ohne `sudo`. Danach steht BitDM mit Symbol im Anwendungsmenue, und
Einladungslinks (`bitdm://add/…`) oeffnen BitDM. Verschiebst du den Ordner,
starte das Skript noch einmal.

**Neue Fassung (ab 3.0.0):** BitDM laedt sie von selbst und sagt, wenn sie bereit
ist; „Neu starten“ tauscht den Ordner aus. Abschalten: Einstellungen › Ueber
BitDM. Das geht nur, wenn der Ordner dir gehoert, sonst niemand hineinschreiben
darf und nur das darin liegt, was BitDM mitbringt. Hast du etwas Eigenes
hineingelegt, auch in `data` oder `lib`, oder gehoert er root, sagt BitDM nur,
dass es eine neue gibt. Auf Dateisystemen ohne `RENAME_EXCHANGE` (etwa NFS)
klappt der Tausch nicht. BitDM sagt das dann, und alles bleibt, wie es war.

**Teilt ihr euch einen Rechner,** muss BitDM bei den anderen Konten zu sein, wenn
es denselben Ordner benutzt. Sonst klappt das Update nicht, und die alte Fassung
laeuft weiter.

**Von Hand:** BitDM beenden, `~/bitdm` loeschen und neu entpacken. Deine
Nachrichten liegen woanders, in `~/.local/share/com.bitdm.bitdm/`.

**Ausnahme:** Hast du BitDM 2.2.0 oder aelter nach `~/.local/share/bitdm`
entpackt, liegen deine Nachrichten in genau diesem Ordner (du erkennst es an der
Datei `bitdm.db`). Dann nichts loeschen, sondern die neue Fassung darueber
entpacken.

**Ganz entfernen:** erst in BitDM unter Einstellungen „Panik-Modus“ (das raeumt
auch den Schluesselbund auf), dann den Menueeintrag austragen und
`~/bitdm` und `~/.local/share/com.bitdm.bitdm` loeschen.

---

## Wie das Update funktioniert

Die alte Fassung packt das gepruefte Paket daneben aus und ruft daraus
`bitdm --tausche <ordner>`. Die neue sieht nach, ob sie hier laeuft, wartet, bis
die alte weg ist, und wechselt beide Ordner in einem Schritt
(`linux/runner/update_tausch.cc`, dort steht der ganze Ablauf). Meldet sie sich
danach nicht, bevor sie die Datenbank oeffnet, kommt die alte zurueck.

* `bitdm --startprobe` sagt mit 0, ob hier alles laedt.
* Was in den Ordner gehoert, steht in `update_tausch.cc` (`kMitgebracht`,
  `kInData`). Tiefer als `data` und `lib` sieht BitDM nicht nach: was jemand nach
  `data/flutter_assets` legt, ist nach dem Update weg.
* Der ganze Weg mit zwei echten Bauten und allen boesen Faellen:
  `tools/windows_pruefung.py --nur-update <bauten> <ergebnis>`. Zuletzt gruen am
  26.12.2026 in einem Container mit Ubuntu 24.04 unter Xvfb (40 Pruefungen).
* **Nicht geprueft:** ein echter Desktop und andere Distributionen.

---

## Zuerst: welches der zwei Dinge willst du?

Es gibt zwei ganz verschiedene Sachen, die beide „BitDM auf Linux" heissen
koennten. Wer das falsche liest, richtet einen Server ein und hat danach keine
App, oder umgekehrt.

**1. Die App auf einem Linux-Rechner laufen lassen.** Ein Flutter-Desktop-Bau
gegen GTK 3. Darum geht dieses Dokument, und um sonst nichts.

**2. Den Relay auf einem Linux-Server betreiben.** Das ist schon beschrieben und
wird hier nicht wiederholt:

* `deploy/README.md` — warum der Dienst so eingerichtet ist, wie er ist
  (`IPAddressDeny=any`, kein root, nur 127.0.0.1)
* `deploy/install-relay.sh` und `website/install.sh` — die Einrichtung selbst,
  wiederholbar
* `https://bitdm.net/docs` — dieselbe Sache fuer Leute, die nicht ins Repo sehen
* `docs/EIGENER-SERVER.md` — was passiert, wenn die App auf einen eigenen Server
  zeigen soll

Der Relay braucht die App nicht und die App braucht keinen eigenen Relay. Die
Voreinstellung ist `relay.bitdm.net` — die Konstante `relayBasis` in
`app/lib/main.dart`.

> **Zu den Belegen in diesem Text:** wo eine Datei stabil ist, steht die
> Zeilennummer dabei. Fuer `app/lib/main.dart` steht sie **nicht** dabei, und
> zwar aus einem gemessenen Grund: die Datei ist waehrend des Schreibens dieses
> Dokuments von 5.078 auf 5.108 Zeilen gewachsen. Eine Nummer, die in einer
> Stunde falsch ist, ist schlechter als der Name der Sache. Gesucht wird also
> nach dem Bezeichner.

---

## Nachtrag 17.10.2026: der erste echte Lauf

* **Es gibt ein Paket.** Seit 25.09.2026 baut `.github/workflows/linux.yml` auf
  Ubuntu 22.04 bei jedem Versions-Tag und haengt das Bundle als
  `bitdm-linux-x64-<fassung>.tar.gz` mit `.sha256` und Herkunftsnachweis an den
  Release. Fuer 1.9.1: 14.036.216 Byte, sha256
  `2b64b92968f0953afff186abd9c6ba682919370efd6db51f417117216c5d0227`;
  `gh attestation verify … -R Henner4746/BitDM` bestaetigt
  `linux.yml@refs/tags/v1.9.1`.
* **Es ist gestartet worden** — in einem Debian-13-Container unter Xvfb, also
  **nicht auf einem echten Desktop.** Genau dieses Archiv, mit entsperrtem
  GNOME Keyring: Start, Identitaet, App-Passwort, gesperrt nach Neustart,
  falsches Passwort abgewiesen, richtiges oeffnet, eine Notiz an mich
  uebersteht den Neustart. relay.bitdm.net war dabei absichtlich gesperrt;
  Nachrichten hat 1.9.1 unter Linux also noch nicht verschickt. Ein Linux-Bau
  eines neueren Entwicklungsstands hat zwischen zwei Instanzen ueber einen
  lokalen Relay Nachrichten in beide Richtungen ausgetauscht.
* **Selbst gebaut** im selben Container (Flutter 3.44.8): `flutter build linux
  --release` lief in 41 s durch. Installiert waren `clang cmake ninja-build
  pkg-config libgtk-3-dev libsecret-1-dev libjsoncpp-dev liblzma-dev
  libstdc++-14-dev`, also die Liste aus `linux.yml`, nur mit der
  `libstdc++`-Fassung von Debian 13 statt `-12-dev`. Ob `liblzma-dev`
  und `libstdc++-*-dev` noetig sind, zeigt das nicht — sie waren von Anfang an
  da (Punkt 2 unten bleibt offen).
* **Der Schluesselbund (Punkt 6 unten) ist jetzt beantwortet:** Ist der
  Secret-Service da, aber gesperrt (gemessen: gnome-keyring ohne entsperrten
  Schluesselbund, ohne Abfragedialog), bleibt das Fenster leer, ohne Meldung.
  Im Protokoll steht `libsecret_error: KeyringLocked` und eine unbehandelte
  `StorageException` aus `DeviceSecretStore.read`. Mit entsperrtem GNOME
  Keyring laeuft alles oben Genannte. **Seit 2.0.0 behoben:** statt des leeren
  Fensters kommt eine Meldung mit „Erneut versuchen“
  (`AppState.schluesselspeicherZu`).
* **sqlite3mc:** Der Abschnitt weiter unten beschreibt den Download einer
  fertigen `libsqlite3mc.so`. Seit 25.09.2026 uebersetzt der Hook stattdessen
  die Amalgamation aus `app/third_party/sqlite3mc/` (siehe `pubspec.yaml`). Im
  Bundle liegt sie als `lib/libsqlite3.so` (2.243.800 Byte in 1.9.1). Die
  Datenbank `~/.local/share/com.bitdm.bitdm/bitdm.db` beginnt nicht mit
  `SQLite format 3`, ist also verschluesselt.
* **Bestaetigt wie beschrieben:** Fenster 1280x720 (inzwischen nur, wenn der
  Bildschirm so viel hergibt), Kennung
  `com.bitdm.bitdm`, Datenordner `~/.local/share/com.bitdm.bitdm/`, als
  Sperrfaktor nur das App-Passwort, kein Scan-Knopf beim Hinzufuegen.
  Einfuegen einer Adresse aus der Zwischenablage funktioniert.
* **`libdartjni.so`** liegt im Bundle (der Runner hat ein JDK) und verweist auf
  `libjvm.so`, die auf einem Desktop meist fehlt. Geladen wird sie nicht; die
  App startet trotzdem.
* **Nicht geprueft:** ein echter Desktop (X11 mit Fenstermanager, Wayland,
  Grafiktreiber), Benachrichtigungen, Anhaenge, andere Distributionen.

## Zu den aelteren Abschnitten

Der Text ab hier stammt in weiten Teilen vom 30.07.2026. Damals war noch nie ein
Linux-Bau gelaufen, und ein Paket gab es nicht; er ist aus dem Bau**system**
gelesen. Seit dem 25.09.2026 baut GitHub das Paket bei jedem Release, die
Werkzeugliste unten hat sich dabei bestaetigt. Wo etwas ueberholt ist, steht es
dabei.

---

## Was der Bau wirklich braucht

Nicht abgeschrieben. Jede Zeile kommt aus einer Datei, die beim Bauen gelesen
wird, und die Datei steht dabei.

### Was Flutter selbst verlangt

Aus `C:\flutter\packages\flutter_tools\lib\src\linux\linux_doctor.dart` — das
ist derselbe Code, der `flutter doctor` seinen Linux-Abschnitt fuellt:

| Programm | Mindestfassung |
|---|---|
| `clang++` | 3.4.0 |
| `cmake` | 3.10.0 |
| `ninja` | 1.8.0 |
| `pkg-config` | 0.29.0 |

Dazu drei Bibliotheken, die `flutter doctor` ueber `pkg-config --exists`
abfragt:

    gtk+-3.0    glib-2.0    gio-2.0

Fehlt eine davon, sagt Flutter woertlich: *„GTK 3.0 development libraries are
required for Linux development."*

`eglinfo` wird ebenfalls gesucht, aber nur als **Hinweis**, nicht als Fehler —
Flutter liest daraus Treiber- und Renderer-Angaben fuer die Diagnose. Ohne
`eglinfo` baut und laeuft die App trotzdem.

Zwei Dinge, die man oft noch erwartet, sind **nicht** noetig:

* Kein `flutter config --enable-linux-desktop`. In `features.dart:146` steht
  `Feature.fullyEnabled` — Linux-Desktop ist seit Langem der Normalzustand.
* Kein Schalter fuer Native Assets. `features.dart:197-204` traegt fuer den
  stabilen Kanal `enabledByDefault: true`. Das ist wichtig, weil sqlite3mc
  genau darueber kommt (siehe unten).

### Was dieses Projekt zusaetzlich verlangt

`app/linux/CMakeLists.txt:54-55` fordert `PkgConfig` und `gtk+-3.0` — das deckt
sich mit oben. Interessant sind die Plugins, die der Bau mitzieht.
`app/linux/flutter/generated_plugins.cmake` listet fuenf:

    flutter_secure_storage_linux   screen_retriever_linux
    url_launcher_linux             webcrypto
    window_manager

und `jni` als FFI-Plugin. Deren `linux/CMakeLists.txt` nachgelesen:

* **`flutter_secure_storage_linux` 3.0.1** fordert
  `pkg_check_modules(LIBSECRET REQUIRED IMPORTED_TARGET libsecret-1>=0.18.4)`.
  Das ist die **eine** Systembibliothek, die ueber GTK hinausgeht. Ohne sie
  bricht CMake ab, bevor ueberhaupt uebersetzt wird. Und sie ist nicht
  verzichtbar: dort liegt die Entropie, aus der die gesamte Identitaet entsteht
  (`app/lib/core/secret_store.dart`).
* **`webcrypto` 0.6.0** uebersetzt **BoringSSL mit** — `enable_language(ASM)`
  und eine ganze Quellenliste aus `third_party/boringssl/sources.cmake`. Es
  braucht also einen Assembler; der kommt mit `binutils`, das auf jeder
  Distribution ohnehin unter dem Uebersetzer liegt. `webcrypto` steht **nicht**
  in `pubspec.yaml` — es kommt transitiv ueber
  `unifiedpush → unifiedpush_linux → webpush_encryption → webcrypto`. Der
  Kommentar in `pubspec.yaml`, wonach webcrypto „wieder entfernt" wurde, meint
  die *direkte* Abhaengigkeit; im Bau ist es trotzdem drin.
* **`url_launcher_linux`, `screen_retriever_linux`, `window_manager`** linken
  nur gegen `flutter` und `PkgConfig::GTK`. Nichts Neues.

Die Kette ist es wert, aufgeschrieben zu werden, weil sie ueberrascht: von den
fuenf Plugins kommen **drei** auch ueber etwas herein, das BitDM auf Linux gar
nicht benutzt. `unifiedpush_linux` 1.0.0 haengt an `window_manager` und an
`webpush_encryption`, dieses an `webcrypto`, und `window_manager` bringt
`screen_retriever` mit. `window_manager` steht inzwischen auch selbst in
`pubspec.yaml`: BitDM fragt es unter Linux, ob das Fenster den Fokus hat
(`app/lib/core/fenster_fokus.dart`). Wer UnifiedPush einmal herausnimmt, muss es
also behalten. Ein Push-Weg, der auf Linux abgeschaltet ist, zieht auf
diese Weise BoringSSL in den Bau. Das ist kein Fehler, aber es erklaert die
Bauzeit und den Assembler in der Liste oben.
* **`jni` 1.0.0** ruft in `src/CMakeLists.txt:20` `find_package(JNI COMPONENTS JVM)`
  **ohne** `REQUIRED`, wenn es als Flutter-Plugin gebaut wird. Ein JDK ist auf
  Linux also *nicht* Pflicht — ohne JDK wird `libjni.so` schlicht nicht
  gebaut, und BitDM ruft es auf Linux auch nirgends auf. Es steckt nur drin,
  weil `path_provider_android` es mitbringt.

Ausserdem, ausserhalb von CMake: **`git`**, weil das Flutter-SDK selbst ein
Git-Arbeitsverzeichnis ist und beim ersten Aufruf hineinsieht, und ein
Netzzugang, weil der Bau die SQLite-Bibliothek herunterlaedt.

---

## Paketnamen je Distribution

Die Namen unterscheiden sich mehr, als man beim Lesen der Bibliotheksnamen
vermuten wuerde: dieselbe GTK-Entwicklungsfassung heisst `libgtk-3-dev`,
`gtk3-devel` und `gtk3`. Deshalb hier je Distribution und nicht als eine
Liste mit Fussnoten.

**Was in jeder Zeile fehlt und absichtlich fehlt:** `glib-2.0` und `gio-2.0`
bekommen keinen eigenen Eintrag. Sie sind Teil von GLib, und das
GTK-3-Entwicklungspaket haengt auf jeder dieser Distributionen daran — wer GTK
hat, hat sie.

### Debian, Ubuntu, Mint, Pop!\_OS und alles mit `apt`

```bash
sudo apt install clang cmake ninja-build pkg-config \
                 libgtk-3-dev libsecret-1-dev \
                 git curl ca-certificates
```

Zur Laufzeit zusaetzlich ein Schluesselbund-Dienst (Begruendung weiter unten;
auf einem GNOME- oder KDE-Arbeitsplatz ist er schon da):

```bash
sudo apt install gnome-keyring
```

Fuer die Treiberangaben in `flutter doctor` nennt Flutter selbst
`apt install mesa-utils`. **Unsicher:** auf neueren Debian- und
Ubuntu-Ausgaben ist `eglinfo` aus `mesa-utils` nach `mesa-utils-bin`
umgezogen. Welches deine Ausgabe hat, sagt `apt-file search bin/eglinfo`. Es
ist ohnehin nur ein Hinweis, kein Fehler.

**Nicht belegt:** die Flutter-Dokumentation nennt fuer Debian ausserdem
`liblzma-dev` und `libstdc++-12-dev`. Beide tauchen in der ganzen lokalen
SDK-Kopie nirgends auf — `grep -rli liblzma /c/flutter` findet **null**
Treffer, und der Doctor prueft sie nicht. Ich kann nicht belegen, wofuer sie
gebraucht werden, also stehen sie nicht in der Zeile oben. Wenn der Bau nach
`lzma.h` oder einem fehlenden `libstdc++` verlangt, sind das die beiden
Pakete — dann bitte hier ergaenzen, mit der Fehlermeldung als Beleg.

### Fedora, RHEL, CentOS Stream, Rocky, Alma — `dnf`

```bash
sudo dnf install clang cmake ninja-build pkgconf-pkg-config \
                 gtk3-devel libsecret-devel \
                 git curl ca-certificates
```

Zur Laufzeit: `sudo dnf install gnome-keyring`.

**Zu `pkgconf-pkg-config`:** Fedora hat `pkg-config` durch `pkgconf` ersetzt;
`pkgconf-pkg-config` ist das Paket, das den Aufruf `pkg-config` bereitstellt,
und `pkgconfig` loest ueber `Provides` darauf auf. Beides fuehrt zum Ziel, der
ausgeschriebene Name ist der verlaesslichere.

**Unsicher:** wo `eglinfo` auf Fedora liegt. Es steckte historisch in
`mesa-demos`, und dieses Paket ist zeitweise aus den Fedora-Quellen
verschwunden. Ich habe keinen belastbaren aktuellen Namen — und weil es nur den
Diagnose-Hinweis betrifft, wird hier nicht geraten. `dnf provides '*/eglinfo'`
sagt es dir.

### Arch, Manjaro, EndeavourOS — `pacman`

```bash
sudo pacman -S --needed clang cmake ninja pkgconf \
                        gtk3 libsecret \
                        git curl ca-certificates
```

Zur Laufzeit: `sudo pacman -S gnome-keyring`.

Arch trennt Kopfdateien nicht in eigene Pakete — `gtk3` und `libsecret`
**sind** die Entwicklungsfassung. Wer hier nach `gtk3-devel` sucht, findet
nichts und schliesst daraus das Falsche.

`pkgconf` ist der heutige Paketname; `pkg-config` ist ein `Provides` darauf.

**Unsicher:** ob es ein Flutter-SDK-Paket in den offiziellen Quellen gibt oder
nur im AUR. Ich habe es nicht nachgesehen. Es ist auch nicht noetig, das zu
klaeren: das SDK von Hand auspacken und in den Pfad legen funktioniert
unabhaengig davon und ist der Weg, den die Flutter-Dokumentation selbst
beschreibt.

### openSUSE Leap und Tumbleweed — `zypper`

```bash
sudo zypper install clang cmake ninja pkgconf-pkg-config \
                    gtk3-devel libsecret-devel \
                    git curl ca-certificates
```

Zur Laufzeit: `sudo zypper install gnome-keyring`.

**Unsicher:** ob das Git-Paket auf deiner Ausgabe `git` oder `git-core` heisst
— openSUSE hat beides gefuehrt, wobei `git` das Sammelpaket ist. Wenn `git`
nicht aufloest, nimm `git-core`.

Der Rest ist belegt: openSUSE benutzt dieselben `-devel`-Endungen wie Fedora
und hat pkgconf ebenfalls als `pkgconf-pkg-config`.

### Alpine — `apk`

**Hier ist eine echte Luecke, und sie liegt nicht bei den Paketnamen.**

Alpine benutzt musl als C-Bibliothek. Das Flutter-SDK bringt fertige
Binaerdateien mit, die gegen glibc gebaut sind — der Dart-Uebersetzer, das
`gen_snapshot`-Werkzeug und `libflutter_linux_gtk.so`. Flutter nennt musl
nirgends als unterstuetzte Umgebung, und `gcompat` reicht fuer das Dart-SDK
erfahrungsgemaess nicht. **Ausprobiert hat es noch niemand.**

Die Paketnamen waeren — **und keiner davon ist hier belegt**:
`clang`, `cmake`, `samurai` (liefert `ninja`; auf neueren Ausgaben gibt es auch
`ninja-build`), `pkgconf`, `gtk+3.0-dev`, `libsecret-dev`, `git`, `curl`,
`ca-certificates`. Bei `gtk+3.0-dev` und `libsecret-dev` bin ich mir recht
sicher, bei `samurai` gegen `ninja-build` nicht. Als Befehlszeile zum Abschreiben
steht das absichtlich nicht da.

**Empfehlung, statt eine Zeile hinzuschreiben, die keiner nachlaufen kann:**
auf Alpine ein glibc-System im Container bauen (Debian- oder
Fedora-Abbild, `podman run` genuegt) und nur das fertige Bundle
herausholen. Es ist ohnehin gegen glibc gelinkt und wuerde auf dem Alpine-Wirt
dieselbe Frage aufwerfen.

### Distributionen, die hier fehlen

Void, Gentoo, NixOS, Guix, Slackware, Solus. Keine Zeile fuer sie, weil ich
keine belegen kann. Fuer NixOS und Guix waere es ausserdem keine Paketliste,
sondern eine Ausdrucksdatei — das ist ein eigener Text und kein Nachtrag.

---

## Bauen

```bash
git clone <repo>
cd secure-messenger/app

flutter doctor -v          # der Abschnitt "Linux toolchain" muss gruen sein
flutter pub get
flutter build linux --release
```

Das Ergebnis landet in

    build/linux/<arch>/release/bundle/

`<arch>` ist `x64`, `arm64` oder `riscv64` — nachgelesen in
`flutter_tools/lib/src/build_info.dart:979-985`, wo der Pfad aus
`targetPlatform.simpleName` zusammengesetzt wird. Ohne Angabe ist es die
Architektur des Rechners, auf dem gebaut wird.

Starten:

```bash
./build/linux/x64/release/bundle/bitdm
```

`bitdm` ist der Name, weil `linux/CMakeLists.txt:7` `BINARY_NAME "bitdm"`
setzt. Das Verzeichnis ist verschiebbar: `CMAKE_INSTALL_RPATH` steht auf
`$ORIGIN/lib` (Zeile 17), die Bibliotheken werden also relativ zur ausfuehrbaren
Datei gefunden und nicht ueber einen festen Pfad.

Die Anwendungskennung ist `com.bitdm.bitdm` (`linux/CMakeLists.txt`). **Sie darf
sich nie aendern:** aus ihr entsteht der Datenordner. Unter GNOME setzt der
Runner eine GTK-Header-Bar, unter anderen Fenstermanagern auf X11 eine
gewoehnliche Titelleiste (`my_application.cc`, aus der Flutter-Vorlage).

**Das Fenster** (seit 22.12.2026, `linux/runner/fenster.cc`): Titel „BitDM“,
Symbol aus `data/bitdm.png`, nie kleiner als 360x480. Beim ersten Start 1280x720
oder 92 % des Arbeitsbereichs, wenn der kleiner ist. Groesse, Ort und „gross“
merkt es sich in `~/.local/share/com.bitdm.bitdm/fenster.ini`; den Ort nur unter
X11, unter Wayland erfaehrt ein Programm ihn nicht.

**Ein BitDM je Benutzer** (seit 22.12.2026). Der Runner meldet sich mit der
Kennung am Sitzungsbus an (`G_APPLICATION_HANDLES_COMMAND_LINE` statt
`NON_UNIQUE`). Ein zweiter Start gibt seine Startargumente an den ersten weiter,
der holt sein Fenster nach vorn, und der zweite endet. Greift das nicht (kein
Sitzungsbus), haelt eine Sperrdatei den zweiten an:
`bitdm.db.sperre` neben der Datenbank (`lib/core/store/instanz_sperre.dart`). Er
sagt dann „BitDM laeuft schon“ und fasst nichts an.

Wohin die Daten kommen: `~/.local/share/com.bitdm.bitdm/`. Das ist
`$XDG_DATA_HOME` plus der GTK-Anwendungskennung, die `path_provider_linux`
2.2.2 zur Laufzeit ueber `g_application_get_application_id` aus
`libgio-2.0.so.0` liest (`lib/src/get_application_id_real.dart`). Dort liegt
die verschluesselte Datenbank. Gibt es den Ordner noch nicht, nimmt
`path_provider_linux` allerdings `~/.local/share/bitdm`, falls der da ist — also
den Programmordner von jemandem, der dorthin entpackt hat. Deshalb legt der
Runner den richtigen Ordner an, bevor Dart fragt, ausser im anderen liegen schon
Daten (`linux/runner/datenordner.cc`).

**Menueeintrag und Symbol** liegen in `app/linux/paket/` und kommen beim Bauen ins
Bundle: `com.bitdm.bitdm.desktop` (mit `Exec=bitdm %u`, also so, wie eine
Distribution sie braeuchte), `data/bitdm.png`, `README.txt` und `menu-entry.sh`.
Das Skript schreibt die Datei mit dem wirklichen Pfad nach
`~/.local/share/applications/`.

**Einladungslinks** (`bitdm://add/<ID>`): die `.desktop`-Datei meldet das Schema
an (`MimeType=x-scheme-handler/bitdm;`). Beim ersten Start liest die App den
Link aus den Startargumenten (`main(List<String> args)`), bei offener App kommt
er vom zweiten Start ueber den Kanal `bitdm/einladung`
(`linux/runner/einladung_kanal.cc`). Er fuellt nur „Kontakt hinzufuegen“ vor;
gesendet wird erst auf Knopfdruck.

---

## Die verschluesselte Datenbank: woher sqlite3mc auf Linux kommt

> Stand 30.07.2026, in einem Punkt ueberholt: Seit dem 25.09.2026 laedt der Hook
> nichts mehr herunter, er uebersetzt `app/third_party/sqlite3mc/`. Die Datei im
> Bundle heisst `lib/libsqlite3.so`.

BitDM benutzt nicht das SQLite des Systems, sondern
**SQLite3MultipleCiphers** — dasselbe SQLite, ergaenzt um Verschluesselung der
ganzen Datei. Mit gewoehnlichem SQLite waere `PRAGMA key` still wirkungslos und
die Datenbank laege im Klartext auf der Platte. Gewaehlt wird das in
`app/pubspec.yaml`:

```yaml
hooks:
  user_defines:
    sqlite3:
      source: sqlite3mc
```

Was daraus auf Linux folgt, gelesen in
`sqlite3-3.5.0/hook/build.dart` und `lib/src/hook/`:

Der Bau-Hook **laedt eine fertige Bibliothek herunter**, er uebersetzt sie
nicht. Fuer x86-64 ist das

    https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-3.5.0/libsqlite3mc.x64.linux.so

und die Datei wird gegen den SHA-256-Wert geprueft, der in
`lib/src/hook/asset_hashes.dart:51` steht:

    e2c0a7ad08a29cc8c1621f641fd3025e81ae30300e8c1f8deb650c9da836f6e3

Weicht sie ab, bricht der Bau ab. Das ist die gleiche Lage wie auf Android und
Windows und in `pubspec.yaml` als offener Punkt fuer F-Droid vermerkt.

Danach legt Flutter die Datei als Native Asset unter
`build/native_assets/linux/` ab, und `linux/CMakeLists.txt:110-113` kopiert
dieses Verzeichnis ins Bundle nach `lib/`. Auf diesem Rechner nachgesehen: der
Windows-Zweig hat dort `build/native_assets/windows/sqlite3mc.dll` mit
**2.129.920 Byte**. Auf Linux ist der zu erwartende Name `libsqlite3mc.so` —
**nachgemessen ist er nicht**, weil noch kein Linux-Bau gelaufen ist. Auf der
Dart-Seite ist nichts zu tun: `app/lib/core/store/sqlite_zugang_native.dart`
verlaesst sich darauf, dass `ffi.sqlite3` beim ersten Zugriff selbst nachlaedt.

**Welche Architekturen gehen** (aus `lib/src/hook/assets.dart:186-192`):
`x64`, `arm64`, `arm`, `riscv64`.

**Was ausdruecklich nicht geht:** 32-Bit-x86. `assets.dart:88-95` schliesst
`linux` + `ia32` + `sqlite3mc` aus, mit der Begruendung, dass sich sqlite3mc
fuer i686 nicht bauen laesst. Auf einem 32-Bit-x86-Linux gibt es BitDM also
nicht — nicht, weil es niemand versucht hat, sondern weil die
Verschluesselungsschicht dort nicht existiert.

Es braucht dafuer **keinen** zusaetzlichen Schalter am Bau-Befehl: Native
Assets sind auf dem stabilen Kanal standardmaessig an
(`features.dart:197-204`). Es braucht aber **Netzzugang beim ersten Bau**. Der
Hook laedt nicht jedes Mal: `description.dart:207-219` sieht erst nach, ob die
Datei im geteilten Ausgabeverzeichnis schon liegt und ob ihr Hash stimmt, und
laedt nur sonst. Ein Bau ganz ohne Netz waere darueber machbar — wie genau, ist
hier nicht erprobt und sollte niemand aus diesem Absatz ableiten.

---

## Was BitDM auf Linux nicht kann, und warum

Das ist **keine Unfertigkeit**. In `app/lib/main.dart` gibt es genau zwei
Plattformweichen, und eine von ihnen ist dafuer da:

```dart
static bool get _nurAufAndroid =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
```

Dahinter steht alles, was vollstaendig in Kotlin liegt.
`android/app/src/main/kotlin/com/bitdm/bitdm/` hat acht Dateien; auf Linux
existiert keine Gegenseite dazu, und ein Aufruf ohne Gegenseite endet in einer
`MissingPluginException`. Die Weiche verbirgt die Bedienelemente lieber, als
Knoepfe zu zeigen, die mit einem Fehler antworten.

Der Grund fuer die Weiche steht als Datum im Code, im Kommentar ueber
`_faktorGehtHier`: am 30.07.2026 bot der erste Windows-Bau vier Sperrfaktoren
an, von denen drei nicht funktionieren konnten — und einer sagte „the PIN,
pattern or password of this phone" auf einem PC.

Die zweite Weiche, `_imFenster`, zaehlt Windows, Linux, macOS und das Web
zusammen und regelt nur die Optik: Fensterbreite statt Telefonbreite,
Strg+Eingabe zum Senden, Tastaturfokus. Linux ist dort gleichberechtigt dabei.

### Der Nahbereich — gar nicht

Der ganze Nahbereich haengt an `bitdm/nahfunk` und
`bitdm/nahfunk_ereignisse` (`lib/core/nah/funk.dart:166` und `168`), und die
Gegenseite ist `NahfunkKanal.kt`. Bluetooth-Werben, Bluetooth-Lauschen,
Uebertragung ueber Wi-Fi Direct — nichts davon hat auf Linux eine Umsetzung in
diesem Projekt. Details zum Verfahren: `docs/NAHBEREICH.md`.

Nachbaubar waere es auf Linux im Prinzip (BlueZ ueber D-Bus kann werben und
lauschen), aber es waere eine zweite Umsetzung desselben Protokolls und keine
Konfigurationsfrage.

### Drei der vier Sperrfaktoren — nur das App-Passwort bleibt

Die Faktoren sind `['bio', 'devpin', 'hw', 'pw']` — die Konstante
`zugriffsZeilen` in `main.dart` —, und sichtbar bleibt:

```dart
bool _faktorGehtHier(String k) => k == 'pw' || _nurAufAndroid;
```

* **`bio`** (Biometrie) und **`devpin`** (Geraetesperre) kommen aus
  `bitdm/schluesselfach` → `SchluesselfachKanal.kt`. Das ist der
  Android-Keystore mit hardwaregebundenen Schluesseln. Ein Fingerabdruckleser
  am Linux-Rechner ist etwas anderes als ein Schluessel, den ein Secure
  Element nur nach Biometrie freigibt — deshalb ist das keine Portierung
  weniger Zeilen.
* **`hw`** (Sicherheitsschluessel) braucht `bitdm/usb_hid` →
  `UsbHidKanal.kt` und NFC ueber `nfc_manager` 4.2.1, das nur Android und iOS
  umsetzt.
* **`pw`** (App-Passwort) ist reines Dart und laeuft ueberall — auf Linux ist es
  der einzige Faktor.

### Push — die Weiche verbirgt es, aber nicht so einfach wie erwartet

Hier ist eine Angabe zu korrigieren, die man leicht abschreibt.
„UnifiedPush ist Android" ist **nicht ganz richtig**: `pubspec.lock` enthaelt
`unifiedpush_linux` 1.0.0, und das Paket hat eine Linux-Umsetzung. Was gemessen
stimmt, ist Folgendes:

* `unifiedpush` 6.2.0 nennt in seiner eigenen `pubspec.yaml` unter
  `platforms:` nur `android: default_package: unifiedpush_android`. Fuer Linux
  ist nichts festgeschrieben.
* `unifiedpush_linux` 1.0.0 meldet sich mit `implements: unifiedpush` und
  `platforms: linux: dartPluginClass: UnifiedPushLinux` — also ohne native
  Registrierung. Passend dazu steht es **nicht** in
  `app/linux/flutter/generated_plugin_registrant.cc`; die fuenf, die dort
  stehen, sind oben aufgezaehlt.
* Die Push-Oberflaeche in BitDM steht hinter `_nurAufAndroid` und ist auf Linux
  gar nicht zu sehen.

Praktisch heisst das: **BitDM benutzt Push auf Linux nicht**, und keine Zeile
davon ist auf Linux erprobt. Ob `unifiedpush_linux` grundsaetzlich tragen
wuerde, ist eine offene Frage und keine beantwortete. Fuer den Desktop ist sie
auch weniger dringend als auf dem Telefon: der Anstoss existiert, damit die App
nicht dauernd lauschen muss und damit der Akku haelt (`lib/core/push.dart`).
Ein Rechner mit offenem Fenster hat dieses Problem nicht.

### Empfang im Hintergrund — nein

`bitdm/empfang` (`lib/core/empfang.dart:92`) ist ein
Android-Vordergrunddienst mit dauerhafter Benachrichtigung
(`EmpfangsDienst.kt`). Auf Linux gibt es das nicht. Die App empfaengt, solange
sie offen ist, und sonst nicht. Die Wahl "Im Hintergrund empfangen" steht am
Rechner deshalb seit 22.12.2026 nicht mehr in den Einstellungen.

Mit App-Passwort empfaengt sie verkleinert nur, bis die Sperrfrist um ist: der
Relay verlangt eine Unterschrift mit dem Identitaetsschluessel, und der ist nach
dem Sperren nicht mehr im Speicher. Die Frist beginnt am Rechner bei fuenf
Minuten statt bei "sofort" (`AppState.sperrfristVorgabeAmRechner`).

### Benachrichtigungen — ja, seit dem Erstnutzer-Paket (Dezember 2026)

Bis 2.1.0 gab `lib/core/benachrichtigungen.dart` beim `initialize()` nur
`AndroidInitializationSettings` mit. Der Aufruf landete im `catch`, `_bereit`
blieb `false`, und die App lief ohne Benachrichtigungen. Jetzt richtet sie
zusaetzlich `LinuxInitializationSettings` ein; die Meldung geht ueber
`flutter_local_notifications_linux` (reines Dart) per D-Bus an den
Benachrichtigungsdienst des Desktops.

- **Gleicher neutraler Text wie auf Android:** Titel „BitDM“, nur „Neue
  Nachricht“ bzw. „N neue Nachrichten“. Kein Absender, kein Inhalt, keine
  Knoepfe.
- **Wann:** sobald das BitDM-Fenster den Fokus verliert (`inactive` gilt am PC
  als Fokusverlust, `AppState.fensterFokus`), nicht erst nach dem Verkleinern.
  Ausnahme: Unter Openbox kam die Meldung erst beim Verkleinern (Nachttest
  22.12.2026).
  Eine Nachricht in der offenen Unterhaltung gilt erst als gelesen
  (Lesebestaetigung), wenn das Fenster den Fokus wieder hat.
- **Ein Klick holt das Fenster nach vorn** (seit 22.12.2026, Kanal
  `bitdm/fenster`, `nachVorn` in `linux/runner/fenster.cc`) und oeffnet den
  richtigen Chat (`home/meldung_ziel.dart`). Unter Wayland entscheidet das der
  Desktop; GNOME zeigt dann „BitDM ist bereit“.
- **Auch bei einer neuen Kontaktanfrage und einer Zusage** (seit 22.12.2026),
  ebenso neutral.
- **Sperrbildschirm:** Linux kennt kein „auf dem Sperrbildschirm verbergen“ je
  Meldung wie Android. Ob sie dort erscheint, entscheidet der Desktop; der
  Text verraet nur, dass etwas da ist.
- Die Warnung vor einer Fernloeschung ist `critical` und laeuft nicht ab.
- **Ungeprueft auf einem echten Desktop.** Belegt ist der Dart-Teil
  (`test/core/pc_benachrichtigungen_test.dart`,
  `test/core/pc_fenster_fokus_test.dart`). Erst nach einer Pruefung auf einem
  echten Rechner darf der Satz zu den Benachrichtigungen in der Linux-Karte
  der Webseite entfallen (Wortlaut je Fassung: `website/README.md`).

### Anhaenge — aussuchen und oeffnen ja (seit 2.0.0)

**Bis 1.9.x** lief die Dateiauswahl nur ueber `bitdm/dateien` →
`DateiKanal.kt`. Auf Linux antwortete der Kanal mit `MissingPluginException`,
die Dart-Seite gab still `null` zurueck, und „Datei anhaengen" tat auf Druck
nichts — der Menuepunkt stand trotzdem da. Ebenso „Sicherung einspielen", und
„Oeffnen" bei einem empfangenen Anhang meldete faelschlich, keine App koenne
die Datei oeffnen. Unter Windows genauso.

**Seit 2.0.0** gibt es den Kanal auch im Startprogramm:
`linux/runner/datei_kanal.cc`, eingehaengt in `my_application.cc` (Windows:
`windows/runner/datei_kanal.cpp`). Damit ist dieser Kanal die Ausnahme zur
Regel oben — er hat auf Linux eine Gegenseite.

- **Aussuchen** — `GtkFileChooserNative`: in einer Sandbox (Flatpak, Snap)
  ueber das Portal, sonst der Dialog von GTK. Gewaehlt wird die
  Originaldatei, kopiert wird nichts. Ein Dateiname, der kein UTF-8 ist, wird
  abgelehnt — `dart:io` koennte ihn ohnehin nicht oeffnen.
- **Oeffnen** — `gtk_show_uri_on_window`, also das Standardprogramm des
  Desktops. HTML, SVG, Skripte gehen stattdessen an das Programm fuer
  `text/plain`, wie unter Android (`Dateien.aktiverInhalt`, dieselbe Liste wie
  `AKTIVE_ENDUNGEN` in `DateiKanal.kt`): im Browser liefen Skripte und luden
  von fremden Servern nach. Die entschluesselte Kopie hat kein
  Ausfuehrungsrecht.
- **Speichern unter** — beantwortet der Kanal nicht. `Dateien.speichere` legt
  die Datei dann in den Download-Ordner (XDG) und sagt, wohin.

Im **Browser** gibt es den Kanal nicht. Dort waehlt und speichert der Browser
selbst (`lib/core/browser/dateien_zugang_web.dart`). Belegt durch `test/oberflaeche/anhang_knopf_test.dart` (Weiche
je Plattform) und `integration_test/datei_kanal_test.dart` (echter Dialog,
von aussen bedient).

Die **Verschluesselung** der Anhaenge laeuft dagegen weiter:
`lib/core/anhang/native_krypto.dart` benutzt `bitdm/krypto`, wenn es da ist,
und rechnet sonst in Dart — bitgleich, nur langsamer. `NativeStueckKrypto.imRueckfall`
sagt offen, dass der langsame Weg genommen wird, und erscheint im
Verbindungstest. Wie langsam es auf Linux ist, ist **nicht gemessen**. Die
vorhandenen Zahlen sagen darueber nichts — sie stehen im Kommentar zu
`webcrypto` in `pubspec.yaml` (12 MB/s auf dem Entwicklungsrechner unter
Windows; 8,0 MB/s verschluesseln und 5,3 MB/s entschluesseln auf einem Galaxy
S25 Ultra, gemessen mit `integration_test/anhang_tempo_test.dart`).

### QR-Code — zeigen ja, scannen nein

Den eigenen Code zeichnet `lib/core/qr_bild.dart` in reinem Dart ueber `zxing2`
— das laeuft auf Linux. Das **Einlesen** braucht die Kamera, und `camera`
0.12.0+2 hat in `pubspec.lock` nur `camera_android_camerax`,
`camera_avfoundation` und `camera_web` — keine Linux-Umsetzung. Der
Scan-Knopf steht deshalb hinter `_nurAufAndroid` (`if (_nurAufAndroid)
smallBtn(t('scan'), _scanneQr)` im Kontaktbildschirm).
Adressen werden auf Linux getippt oder eingefuegt; sie sind 56 Zeichen lang und
tragen eine 3-Byte-Pruefsumme, ein Tippfehler faellt also auf.

Seit dem Erstnutzer-Paket (Dezember 2026) gibt es dafuer zwei Wege ohne
Kamera: **„QR-Bild oeffnen“** liest einen QR-Code aus einem Bild (PNG oder JPG
bis 20 MB, etwa ein Bildschirmfoto vom Telefon des anderen;
`lib/core/qr_aus_bild.dart`, Engine-Decoder plus `zxing2`), und
**„Einfuegen“** erkennt neben der rohen ID auch Einladungslinks
(`https://bitdm.net/add#…`, `bitdm://add/…`) und ganze Einladungstexte
(`lib/core/id_finden.dart`). Ein Bild aus der Zwischenablage geht nicht:
Flutters Clipboard kennt nur Text.

### Screenshot-Sperre — gibt es nicht, und BitDM sagt es

Weder X11 noch Wayland lassen ein Fenster sich selbst aus Aufnahmen
herausnehmen. Der Kanal `bitdm/fenster` kennt auf Linux nur `nachVorn`;
`Fenster.screenshotSperre` gibt `false` zurueck. In den Einstellungen steht
deshalb kein Schalter, sondern der Satz, dass es das hier nicht gibt (bis
22.12.2026 stand dort ein Schalter auf „an“).

---

## Was zur Laufzeit da sein muss, nicht nur zum Bauen

**Ein Schluesselbund-Dienst.** `flutter_secure_storage` spricht auf Linux ueber
libsecret mit einem Dienst, der `org.freedesktop.secrets` anbietet — in der
Regel `gnome-keyring-daemon`, alternativ KWallet oder KeePassXC mit
eingeschaltetem Secret-Service. Auf einem GNOME- oder KDE-Arbeitsplatz laeuft
er ohnehin. **Auf einem nackten Fenstermanager, in einem Container oder ueber
SSH mit X-Weiterleitung laeuft er nicht**, und dann findet BitDM die Entropie
nicht, aus der die Identitaet entsteht. libsecret selbst installiert zu haben,
genuegt dafuer nicht — die Bibliothek ist der Anrufer, nicht die Gegenseite.
Ist der Schluesselbund zu oder fehlt er, zeigt BitDM seit 2.0.0 eine Meldung mit
„Erneut versuchen“.

**`ca-certificates`.** Die Verbindung zu `relay.bitdm.net` und zu
`dateien.bitdm.net` laeuft ueber TLS, und `dart:io` prueft dabei gegen den
Wurzelspeicher des Systems. Auf einem Arbeitsplatz-System ist er da; in einem
minimalen Container oft nicht, und dann scheitert jede Verbindung mit einem
Zertifikatsfehler, der wie ein Netzproblem aussieht.

**OpenGL beziehungsweise EGL.** Flutter zeichnet auf Linux ueber GL. Eine
Mesa-Installation mit funktionierendem Treiber ist Voraussetzung; unter
`llvmpipe` ohne Grafikbeschleunigung zeichnet es, aber langsam.

---

## Was in diesem Dokument fehlt

Damit der naechste nicht dasselbe zweimal herausfindet:

1. ~~Es ist kein Linux-Bau gelaufen.~~ Erledigt, siehe „Nachtrag
   17.10.2026“ oben. Offen bleibt der Lauf auf einem echten Desktop.
2. **`liblzma-dev` und `libstdc++-*-dev`** sind unbelegt. Siehe den
   Debian-Abschnitt.
3. **Wo `eglinfo` liegt**, ist auf Debian-Neufassungen und auf Fedora unklar.
   Betrifft nur die Diagnose.
4. **Alpine und musl** sind vermutlich aussichtslos, aber nicht widerlegt.
5. **Void, Gentoo, NixOS, Guix, Slackware, Solus** haben keine Zeile.
6. ~~Der Schluesselbund.~~ Erledigt: gesperrt oder gar nicht da ergibt eine
   Meldung statt eines leeren Fensters.
7. **Nur ein Archiv, kein `.deb`, kein AppImage, kein Flatpak.** Wer das bauen
   will, faengt bei den Installationsregeln in `linux/CMakeLists.txt` an: das
   Bundle ist verschiebbar, Menueeintrag und Symbol liegen in `linux/paket/`.

Und zwei Punkte, die nicht in diesem Dokument fehlen, sondern in der App:

* ~~`benachrichtigungen.dart` uebergibt keine `LinuxInitializationSettings`.~~
  Erledigt im Erstnutzer-Paket (Dezember 2026), siehe „Benachrichtigungen“
  oben; offen ist nur die Pruefung auf einem echten Desktop.
* Ob `unifiedpush_linux` 1.0.0 ueberhaupt traegt, ist ungeprueft. Solange es
  ungeprueft ist, gehoert Push auf Linux hinter die Weiche, wo es heute steht.
