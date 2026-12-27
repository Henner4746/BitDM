[English](INSTALL.md) · [Zurück zur README](../../README.de.md)

# BitDM installieren

## Holen

### Android

[`bitdm-3.0.0.apk`](https://bitdm.net/bitdm-3.0.0.apk) (61 MB). Auf dem Handy:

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
| **Diese Datei** (sha256 des APK) | `69dee2337876ea01791a5f4da9db0ba3cd65fd5399d5b78fa2f6297fcc08e169` |
| **Signierschlüssel** (Zertifikatsabdruck) | `e325b01c08a1a679b6aac20ac9ae3ee255591b46b37dd92717f97085acc22063` |

```bash
sha256sum bitdm-3.0.0.apk
apksigner verify --print-certs bitdm-3.0.0.apk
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
[`lib/core/update`](../app/lib/core/update/update_ablauf.dart).

In den offiziellen Katalogen von F-Droid und Google Play steht BitDM nicht.
Gebaut wird die APK trotzdem reproduzierbar mit F-Droids eigenen Werkzeugen
(`fdroid build`, Workflow `.github/workflows/android-fdroid.yml`); F-Droids
Testbau von 1.9.1 war bitgleich mit der APK oben.

### Windows

Installer [`bitdm-windows-setup-3.0.0.exe`](https://bitdm.net/bitdm-windows-setup-3.0.0.exe)
(16.542.124 Byte) oder [`bitdm-windows-3.0.0.zip`](https://bitdm.net/bitdm-windows-3.0.0.zip)
(20.244.838 Byte, auspacken und `bitdm.exe` starten). Beide hängen auch am
[GitHub-Release](https://github.com/Henner4746/BitDM/releases/tag/v3.0.0).
Seit 2.1.0 baut beide der Workflow `Windows` auf einem GitHub-Runner, und jede
trägt eine Herkunftsbeglaubigung (`gh attestation verify <datei> -R Henner4746/BitDM`).

| Was | Wert |
|---|---|
| **Installer** (sha256) | `12ef18fb93d84588192f4310e44f0a1c501957dac80b72fda6943560c628ffcc` |
| **Zip** (sha256) | `f2a1b0f8a9b3514b66bb8ff9b42d49c11d7c3d0fc1541d2e4288d9a808c3b289` |

SmartScreen wird davor warnen, und daran ist hier nichts zu ändern: das
Signieren von Windows-Programmen braucht ein Authenticode-Zertifikat von einer
kommerziellen CA, und der Android-Schlüssel ersetzt das nicht. Die Antwort ist
dieselbe wie bei Play Protect: die Prüfsumme veröffentlichen, damit aus der
Warnung etwas wird, das du nachprüfen kannst, statt etwas, das du glauben
musst.

**Lies zuerst [Bekannte Lücken](LIMITS.de.md#bekannte-lücken), wenn du BitDM schon auf
einem Telefon benutzt.** Eine zweite Installation schließt sich deiner
Identität als weiteres Gerät an. Sie braucht deine 12 Wörter und einen Code
vom Telefon (Einstellungen › Identität & Geräte › Geräte › Gerät hinzufügen).
Sie sieht ab dann alles Neue, aber keinen alten Verlauf, und das Telefon bleibt
angemeldet, bis du es abmeldest.

Der Installer entsteht aus
[`app/windows/bitdm.iss`](../app/windows/bitdm.iss). Er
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

[`bitdm-linux-x64-3.0.0.tar.gz`](https://github.com/Henner4746/BitDM/releases/download/v3.0.0/bitdm-linux-x64-3.0.0.tar.gz)
(18.076.814 Byte) vom
[GitHub-Release](https://github.com/Henner4746/BitDM/releases/tag/v3.0.0),
gebaut von [`.github/workflows/linux.yml`](../../.github/workflows/linux.yml) auf
Ubuntu 22.04 aus dem markierten Quellcode.

| Was | Wert |
|---|---|
| **tar.gz** (sha256) | `4ae3cdea534656bdde7e02393220972de37aed3eeda487074c8eb7b94b5fbd6b` |

Am Release hängt außerdem ein Herkunftsnachweis:
`gh attestation verify bitdm-linux-x64-3.0.0.tar.gz -R Henner4746/BitDM`
prüft, dass die Datei aus genau diesem Workflow für das Tag `v3.0.0` stammt.

In einen eigenen Ordner entpacken und dort `./bitdm` starten; Schritt für Schritt, auch mit Menüeintrag:
[`docs/LINUX.md`](LINUX.md). Gebraucht werden GTK 3, libsecret und
dahinter ein entsperrter Schlüsselbund (GNOME Keyring oder ein anderer Secret
Service). Fehlt er, zeigt BitDM eine Meldung mit „Erneut versuchen“ statt eines
leeren Fensters; gelöscht oder neu angelegt wird dabei nichts.

**Getestet in einem Debian-13-Container unter Xvfb, nicht auf einem echten Desktop:**
Start, Identität, App-Passwort, Sperre und Neustart, dazu Unterhaltungen zwischen zwei
Instanzen über einen lokalen Relay. Ein echter Desktop (Wayland, Grafiktreiber),
Benachrichtigungen und andere Distributionen sind noch nicht ausprobiert.

### Mac

[`BitDM-3.0.0-mac.dmg`](https://github.com/Henner4746/BitDM/releases/download/v3.0.0/BitDM-3.0.0-mac.dmg)
(34.016.434 Bytes) aus dem
[GitHub-Release](https://github.com/Henner4746/BitDM/releases/tag/v3.0.0), ab
macOS 12, für Apple-Chip und Intel.

| Was | Wert |
|---|---|
| **dmg** (sha256) | `e3ccced05e89c27c1946e646fcd4069ebe7da63d10911a28872d6c7870798963` |

BitDM ist derzeit nicht von Apple notarisiert. Deshalb zeigt macOS beim ersten Öffnen
eine Sicherheitswarnung. Vergleiche den Prüfwert, dann:

1. Öffne die Datei und zieh BitDM in den Ordner „Programme“.
2. Öffne BitDM dort. Klick in der Warnung auf „Fertig“, nicht auf „In den
   Papierkorb legen“.
3. Öffne Systemeinstellungen › Datenschutz & Sicherheit. Ganz unten steht BitDM,
   daneben „Dennoch öffnen“. Klick darauf und bestätige mit deinem Mac-Passwort.

Bluetooth und Sicherheitsschlüssel gehen am Mac nicht. Das Thema „Liquid Glass“
gibt es ab macOS 26. Was geprüft ist und was nicht:
[`docs/APPLE.md`](APPLE.md).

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
CDN ausgeliefert. Die Grenzen stehen unter [Bekannte Lücken](LIMITS.de.md#bekannte-lücken).

### Du kommst von 1.9.x?

Ab 2.0.0 arbeitet BitDM nicht mehr mit 1.9.x zusammen, beide Seiten müssen also
aktualisieren. Bis dahin warten deine Nachrichten, der Chat sagt, warum, und
danach gehen sie von selbst hinaus. Adresse, Chats und Kontakte bleiben. Nutzt
du mehrere Geräte, tritt jedes weitere einmal mit einem Code bei.
