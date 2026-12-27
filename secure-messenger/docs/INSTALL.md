[Deutsch](INSTALL.de.md) · [Back to the README](../../README.md)

# Installing BitDM

## Get it

### Android

[`bitdm-3.0.0.apk`](https://bitdm.net/bitdm-3.0.0.apk) (61 MB). On your phone:

1. Your browser says “File might be harmful”. Tap “Download anyway”.
2. Tap “Open” once the file is there.
3. If your browser may not install apps yet, tap “Settings” and turn on “Allow
   from this source”. On some phones the switch has a slightly different name.
4. Tap “Install”. If the question doesn't appear by itself, go back one step.
   If Play Protect speaks up after that, tap “More details”, then “Install
   anyway”.

Android asks this for **every** app from outside the Play Store. The question
says nothing about this file. These two values do, and they are not the same
kind of thing:

| What | Value |
|---|---|
| **This file** (sha256 of the APK) | `69dee2337876ea01791a5f4da9db0ba3cd65fd5399d5b78fa2f6297fcc08e169` |
| **Signing key** (certificate fingerprint) | `e325b01c08a1a679b6aac20ac9ae3ee255591b46b37dd92717f97085acc22063` |

```bash
sha256sum bitdm-3.0.0.apk
apksigner verify --print-certs bitdm-3.0.0.apk
```

The first value covers only this file. The second covers every future
version: Android accepts an update only if it carries the same signing key.
**If that second value ever changes, it is no longer the same app.**

Requires **Android 9 or newer.** Nearby mode needs **Android 12**; below that
the app refuses it with a plain reason instead of asking for the location
permission a BLE scan would otherwise require.

**Automatic updates:** the easiest way is the free app
[F-Droid](https://f-droid.org) with our own repository (address, fingerprint
and QR code on [bitdm.net](https://bitdm.net/#download)); it serves the same APK.
[Obtainium](https://github.com/ImranR98/Obtainium) works too: it fetches every new version straight from the GitHub releases, the same file as
above, checked by Android against the same signing key.
[Add BitDM to Obtainium](https://apps.obtainium.imranr.dev/redirect?r=obtainium://app/%7B%22id%22%3A%22com.bitdm.bitdm%22%2C%22url%22%3A%22https%3A%2F%2Fgithub.com%2FHenner4746%2FBitDM%22%2C%22author%22%3A%22Henner4746%22%2C%22name%22%3A%22BitDM%22%7D) (the link goes through Obtainium's own
redirect page, because GitHub strips `obtainium://` links; on
[bitdm.net](https://bitdm.net) the link opens Obtainium directly).

**With neither,** BitDM can download the next version itself from 3.0.0 on, when
you tap a button and agree. It only accepts what is signed with the same key, and
Android asks once more afterwards. On Windows and Linux it downloads by itself and
offers a restart. How it works:
[`lib/core/update`](../app/lib/core/update/update_ablauf.dart).

BitDM is in neither official catalogue, F-Droid's or Google Play's. The APK is still built
reproducibly with F-Droid's own tooling (`fdroid build`, workflow
`.github/workflows/android-fdroid.yml`); F-Droid's test build of 1.9.1 came out
bit-identical to it.

### Windows

Installer [`bitdm-windows-setup-3.0.0.exe`](https://bitdm.net/bitdm-windows-setup-3.0.0.exe)
(16,542,124 bytes) or [`bitdm-windows-3.0.0.zip`](https://bitdm.net/bitdm-windows-3.0.0.zip)
(20,244,838 bytes, unpack and run `bitdm.exe`). Both are also attached to the
[GitHub release](https://github.com/Henner4746/BitDM/releases/tag/v3.0.0).
Since 2.1.0 the `Windows` workflow builds both on a GitHub runner, and each
carries a provenance attestation (`gh attestation verify <file> -R Henner4746/BitDM`).

| What | Value |
|---|---|
| **Installer** (sha256) | `12ef18fb93d84588192f4310e44f0a1c501957dac80b72fda6943560c628ffcc` |
| **Zip** (sha256) | `f2a1b0f8a9b3514b66bb8ff9b42d49c11d7c3d0fc1541d2e4288d9a808c3b289` |

SmartScreen will warn about it, and that cannot be fixed here: Windows code
signing needs an Authenticode certificate from a commercial CA, and the Android
key is no substitute. The answer is the same one as for Play Protect: publish
the hash, so the warning becomes something you can check rather than something
you have to believe.

**Read [Known gaps](LIMITS.md#known-gaps) first if you already use BitDM on a phone.**
A second install joins your identity as another device. It needs your 12 words
and a code from the phone (Settings › Identity & devices › Devices › Add
device). It sees everything new from then on, but no old history, and the phone stays
signed in until you sign it out.

The installer comes from
[`app/windows/bitdm.iss`](../app/windows/bitdm.iss). It installs
into `%LOCALAPPDATA%` without asking for admin rights and adds no autostart
entry. It does not register `bitdm://` for invite links yet; paste the ID
instead. Since 2.2.0, BitDM creates
`HKCU\Software\Classes\AppUserModelId\BitDM.Messenger` and an entry under
`…\PushNotifications\Backup\BitDM.Messenger` for notifications on first
start. Uninstalling removes both and asks whether your messages and your
identity should go too; if you don't choose, they stay. The id `BitDM.Messenger` and its GUID
must never change, or Windows loses track of the notifications.

### Linux

[`bitdm-linux-x64-3.0.0.tar.gz`](https://github.com/Henner4746/BitDM/releases/download/v3.0.0/bitdm-linux-x64-3.0.0.tar.gz)
(18,076,814 bytes) from the
[GitHub release](https://github.com/Henner4746/BitDM/releases/tag/v3.0.0), built
by [`.github/workflows/linux.yml`](../../.github/workflows/linux.yml) on Ubuntu 22.04
from the tagged source.

| What | Value |
|---|---|
| **tar.gz** (sha256) | `4ae3cdea534656bdde7e02393220972de37aed3eeda487074c8eb7b94b5fbd6b` |

The release also carries a build attestation:
`gh attestation verify bitdm-linux-x64-3.0.0.tar.gz -R Henner4746/BitDM`
checks that the file came out of that workflow for the tag `v3.0.0`.

Unpack it into a folder of its own and run `./bitdm` there; step by step, with the menu entry:
[`docs/LINUX.md`](LINUX.md). It needs GTK 3, libsecret and an unlocked keyring
behind it (GNOME Keyring or another Secret Service). Without one, BitDM shows a
message with "Try again" instead of an empty window; nothing is deleted or
created.

**Tested in a Debian 13 container under Xvfb, not on a real desktop:** start, identity,
app password, lock and restart, and chats between two instances over a local relay. A
real desktop (Wayland, graphics drivers), notifications and other distributions have not
been tried yet.

### Mac

[`BitDM-3.0.0-mac.dmg`](https://github.com/Henner4746/BitDM/releases/download/v3.0.0/BitDM-3.0.0-mac.dmg)
(34,016,434 bytes) from the
[GitHub release](https://github.com/Henner4746/BitDM/releases/tag/v3.0.0), for
macOS 12 or newer, Apple silicon and Intel.

| What | Value |
|---|---|
| **dmg** (sha256) | `e3ccced05e89c27c1946e646fcd4069ebe7da63d10911a28872d6c7870798963` |

BitDM is currently not notarized by Apple, so macOS shows a security warning the first
time. Compare the hash, then:

1. Open the file and drag BitDM into the Applications folder.
2. Open BitDM there. In the warning, click "Done", not "Move to Trash".
3. Open System Settings › Privacy & Security. BitDM is at the bottom, with an
   "Open Anyway" button. Click it and confirm with your Mac password.

Bluetooth and security keys don't work on the Mac. The "Liquid Glass" theme
needs macOS 26 or newer. What has been tested and what hasn't:
[`docs/APPLE.md`](APPLE.md) (German).

### iPhone

The easiest way is the browser: open <https://bitdm.net/app/> in Safari and add
it to the Home Screen before you set it up.

There is also a **test version via SideStore, for tinkerers only**:
<https://bitdm.net/iphone/>. It takes several steps and a refresh every 7 days,
and messages only arrive while BitDM is open on the screen. It has only been
tested in the simulator, not on a real iPhone, and at the moment signing in to
SideStore often fails.

### Web

<https://bitdm.net/app/>: the same app compiled for the browser, served
without any third-party CDN. See the limits under [Known gaps](LIMITS.md#known-gaps).

### Coming from 1.9.x?

Versions from 2.0.0 on don't work together with 1.9.x, so both sides have to
update. Until then your messages wait, the chat says why, and they go out by
themselves afterwards. Your address, chats and contacts stay. If you use
several devices, each further one joins once with a code.
