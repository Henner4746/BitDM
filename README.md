[Deutsch](README.de.md)

# BitDM

**An encrypted messenger without a phone number, sign-up or ads.**

On first start, BitDM creates a key on your device. Your address *is* that key, so
there is no account and nothing to register. [bitdm.net](https://bitdm.net/)

<a href="https://bitdm.net/screenshots.html"><img src="secure-messenger/website/bilder/app/chatliste-en.webp" width="150" alt="BitDM screenshot: All chats"></a>
<a href="https://bitdm.net/screenshots.html"><img src="secure-messenger/website/bilder/app/chat-en.webp" width="150" alt="BitDM screenshot: A conversation"></a>
<a href="https://bitdm.net/screenshots.html"><img src="secure-messenger/website/bilder/app/umfrage-en.webp" width="150" alt="BitDM screenshot: A poll"></a>
<a href="https://bitdm.net/screenshots.html"><img src="secure-messenger/website/bilder/app/ohne-internet-en.webp" width="150" alt="BitDM screenshot: Directly over Bluetooth"></a>
<a href="https://bitdm.net/screenshots.html"><img src="secure-messenger/website/bilder/app/thema-glas-hell-en.webp" width="150" alt="BitDM screenshot: Glass, light"></a>

[More screenshots](https://bitdm.net/screenshots.html). Names and chats are made up.

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_3.0-6f62a8.svg)](LICENSE)
![Version](https://img.shields.io/badge/version-3.1.0-6f62a8)

## Download

| System | Version 3.1.0 | Good to know |
|---|---|---|
| **Android 9+** | [APK](https://bitdm.net/bitdm-3.1.0.apk) | also through our own [F-Droid repository](secure-messenger/docs/INSTALL.md#android) |
| **Windows** | `winget install BitDM.BitDM` · [Installer](https://bitdm.net/bitdm-windows-setup-3.1.0.exe) · [Zip](https://bitdm.net/bitdm-windows-3.1.0.zip) | the installer isn't signed for Windows, so a notice appears |
| **Mac, macOS 12+** | [dmg](https://github.com/Henner4746/BitDM/releases/download/v3.1.0/BitDM-3.1.0-mac.dmg) | not notarized by Apple, so a warning appears |
| **Linux** | [tar.gz](https://github.com/Henner4746/BitDM/releases/download/v3.1.0/bitdm-linux-x64-3.1.0.tar.gz) | only tested in a container so far |
| **iPhone** | [in Safari](https://bitdm.net/install-iphone.html) | runs from the Home Screen |
| **Browser** | [bitdm.net/app](https://bitdm.net/app/) | nothing to install |

On Windows, winget is the easiest way. Paste this into PowerShell. The file comes from
GitHub, winget compares its checksum, and the notice normally doesn't appear:

```powershell
winget install BitDM.BitDM
```

[Step by step, with checksums](secure-messenger/docs/INSTALL.md)

## What it can do

- **Chats and groups** of up to 20 people, with replies, reactions, polls and disappearing messages
- **Files up to 5 GB**, encrypted on your device
- **Messaging without internet:** two Android phones close together use Bluetooth
- **Up to five devices** with the same address
- **Twelve words** bring your address back on a new device
- **App lock and panic word:** typed at unlock, it erases the BitDM data on that device
- **Your own server**, if you like

## How it protects you

Messages are end-to-end encrypted with [libsignal](https://github.com/signalapp/libsignal),
Signal's open library. Because your address is your key, no server can slip you a wrong
one.
The server can't read messages, but it sees which addresses write to each other, when,
and how much.

[How it works](secure-messenger/docs/HOW-IT-WORKS.md) ·
[Limits and review status](secure-messenger/docs/LIMITS.md) ·
[Report a vulnerability](SECURITY.md)

## For developers

```bash
cd secure-messenger/app
flutter build apk --release
flutter test
```

[Build it yourself and run your own relay](secure-messenger/docs/BUILDING.md) ·
[Changelog](CHANGELOG.md) (German) · [All documents](secure-messenger/docs)

## License

[AGPL-3.0](LICENSE). Whoever changes the server and runs it for others must offer them the source code.
