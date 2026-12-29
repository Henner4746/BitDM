[English](INSTALL.md) · [Zurück zur README](../../README.de.md)

# BitDM installieren

## Holen

### Android

[`bitdm-3.1.0.apk`](https://bitdm.net/bitdm-3.1.0.apk) (63 MB). Auf dem Handy:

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
| **Diese Datei** (sha256 des APK) | `da37e0e603387f759053c0c6ddb2910fca70954acf2ce35c463ab54ff83d1b3e` |
| **Signierschlüssel** (Zertifikatsabdruck) | `e325b01c08a1a679b6aac20ac9ae3ee255591b46b37dd92717f97085acc22063` |

```bash
sha256sum bitdm-3.1.0.apk
apksigner verify --print-certs bitdm-3.1.0.apk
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

Installer [`bitdm-windows-setup-3.1.0.exe`](https://bitdm.net/bitdm-windows-setup-3.1.0.exe)
(16.841.057 Byte) oder [`bitdm-windows-3.1.0.zip`](https://bitdm.net/bitdm-windows-3.1.0.zip)
(20.676.177 Byte, auspacken und `bitdm.exe` starten). Beide hängen auch am
[GitHub-Release](https://github.com/Henner4746/BitDM/releases/tag/v3.1.0).
Seit 2.1.0 baut beide der Workflow `Windows` auf einem GitHub-Runner, und jede
trägt eine Herkunftsbeglaubigung (`gh attestation verify <datei> -R Henner4746/BitDM`).

| Was | Wert |
|---|---|
| **Installer** (sha256) | `95b95aea12920773eef73cb812fb98b917f8e2090ecfb28633b86a86b8677d99` |
| **Zip** (sha256) | `12668af623e775e71987bae66241445ee5916ca167f3b648d49640e04fc42e98` |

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

[`bitdm-linux-x64-3.1.0.tar.gz`](https://github.com/Henner4746/BitDM/releases/download/v3.1.0/bitdm-linux-x64-3.1.0.tar.gz)
(18.509.253 Byte) vom
[GitHub-Release](https://github.com/Henner4746/BitDM/releases/tag/v3.1.0),
gebaut von [`.github/workflows/linux.yml`](../../.github/workflows/linux.yml) auf
Ubuntu 22.04 aus dem markierten Quellcode.

| Was | Wert |
|---|---|
| **tar.gz** (sha256) | `6c3b052afd67a1197e4176fd297609cdc2c202be1c4c753960d28afa00976f3b` |

Am Release hängt außerdem ein Herkunftsnachweis:
`gh attestation verify bitdm-linux-x64-3.1.0.tar.gz -R Henner4746/BitDM`
prüft, dass die Datei aus genau diesem Workflow für das Tag `v3.1.0` stammt.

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

[`BitDM-3.1.0-mac.dmg`](https://github.com/Henner4746/BitDM/releases/download/v3.1.0/BitDM-3.1.0-mac.dmg)
(35.766.949 Bytes) aus dem
[GitHub-Release](https://github.com/Henner4746/BitDM/releases/tag/v3.1.0), ab
macOS 12, für Apple-Chip und Intel.

| Was | Wert |
|---|---|
| **dmg** (sha256) | `e9e81288bd7ffb1bad3a744530751b73afa7aa2722b9c814229a91cba90b2772` |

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
