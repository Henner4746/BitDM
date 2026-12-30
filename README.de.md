[English](README.md)

# BitDM

**Ein verschlüsselter Messenger ohne Telefonnummer, Registrierung und Werbung.**

Beim ersten Start erzeugt BitDM einen Schlüssel auf deinem Gerät. Deine Adresse *ist*
dieser Schlüssel. Es gibt also kein Konto und nichts zu registrieren.
[bitdm.net](https://bitdm.net/)

<a href="https://bitdm.net/screenshots.html"><img src="secure-messenger/website/bilder/app/chatliste-de.webp" width="150" alt="BitDM-Bildschirmfoto: Alle Chats"></a>
<a href="https://bitdm.net/screenshots.html"><img src="secure-messenger/website/bilder/app/chat-de.webp" width="150" alt="BitDM-Bildschirmfoto: Eine Unterhaltung"></a>
<a href="https://bitdm.net/screenshots.html"><img src="secure-messenger/website/bilder/app/umfrage-de.webp" width="150" alt="BitDM-Bildschirmfoto: Eine Umfrage"></a>
<a href="https://bitdm.net/screenshots.html"><img src="secure-messenger/website/bilder/app/ohne-internet-de.webp" width="150" alt="BitDM-Bildschirmfoto: Direkt über Bluetooth"></a>
<a href="https://bitdm.net/screenshots.html"><img src="secure-messenger/website/bilder/app/thema-glas-hell-de.webp" width="150" alt="BitDM-Bildschirmfoto: Glas, hell"></a>

[Mehr Bilder](https://bitdm.net/screenshots.html). Namen und Chats sind erfunden.

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_3.0-6f62a8.svg)](LICENSE)
![Version](https://img.shields.io/badge/version-3.1.0-6f62a8)

## Herunterladen

| System | Version 3.1.0 | Gut zu wissen |
|---|---|---|
| **Android 9+** | [APK](https://bitdm.net/bitdm-3.1.0.apk) | auch über unser eigenes [F-Droid-Verzeichnis](secure-messenger/docs/INSTALL.de.md#android) |
| **Windows** | `winget install BitDM.BitDM` · [Installer](https://bitdm.net/bitdm-windows-setup-3.1.0.exe) · [Zip](https://bitdm.net/bitdm-windows-3.1.0.zip) | der Installer ist nicht für Windows signiert, deshalb erscheint ein Hinweis |
| **Mac, ab macOS 12** | [dmg](https://github.com/Henner4746/BitDM/releases/download/v3.1.0/BitDM-3.1.0-mac.dmg) | nicht von Apple notarisiert, deshalb erscheint eine Warnung |
| **Linux** | [tar.gz](https://github.com/Henner4746/BitDM/releases/download/v3.1.0/bitdm-linux-x64-3.1.0.tar.gz) | bisher nur im Container getestet |
| **iPhone** | [in Safari](https://bitdm.net/install-iphone.html) | läuft vom Home-Bildschirm |
| **Browser** | [bitdm.net/app](https://bitdm.net/app/) | ohne Installation |

Unter Windows geht es am einfachsten mit winget. Füg das in PowerShell ein. Die Datei kommt
von GitHub, winget vergleicht den Prüfwert, und der Hinweis erscheint normalerweise nicht:

```powershell
winget install BitDM.BitDM
```

[Schritt für Schritt, mit Prüfwerten](secure-messenger/docs/INSTALL.de.md)

## Was es kann

- **Chats und Gruppen** bis 20 Leute, mit Antworten, Reaktionen, Umfragen und selbstlöschenden Nachrichten
- **Dateien bis 5 GB**, auf deinem Gerät verschlüsselt
- **Schreiben ohne Internet:** zwei Android-Handys in der Nähe nehmen Bluetooth
- **Bis zu fünf Geräte** mit derselben Adresse
- **Zwölf Wörter** bringen deine Adresse auf ein neues Gerät
- **App-Sperre und Panik-Wort:** beim Entsperren eingetippt, löscht es die BitDM-Daten auf diesem Gerät
- **Eigener Server**, wenn du willst

## Wie es dich schützt

Nachrichten sind Ende-zu-Ende verschlüsselt, mit
[libsignal](https://github.com/signalapp/libsignal), der offenen Bibliothek von Signal.
Weil deine Adresse dein Schlüssel ist, kann dir kein Server einen falschen unterschieben.
Der Server kann Nachrichten nicht lesen. Er sieht aber, welche Adressen sich wann und
wie viel schreiben.

[Wie es funktioniert](secure-messenger/docs/HOW-IT-WORKS.de.md) ·
[Grenzen und Stand der Prüfung](secure-messenger/docs/LIMITS.de.md) ·
[Sicherheitslücke melden](SECURITY.md)

## Für Entwickler

```bash
cd secure-messenger/app
flutter build apk --release
flutter test
```

[Selbst bauen und eigenen Relay betreiben](secure-messenger/docs/BUILDING.de.md) ·
[Änderungen](CHANGELOG.md) · [Alle Dokumente](secure-messenger/docs)

## Lizenz

[AGPL-3.0](LICENSE). Wer den Server ändert und für andere betreibt, muss ihnen den Quellcode anbieten.
