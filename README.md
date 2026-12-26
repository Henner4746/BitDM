This page in [German](README.de.md).

# BitDM

**An encrypted messenger with no phone number, no username, and no account.
Your address *is* your public key.**

**Download 2.3.1:**
[Android](https://bitdm.net/bitdm-2.3.1.apk) ·
[Windows](https://bitdm.net/bitdm-windows-setup-2.3.1.exe) ·
[Linux](https://github.com/Henner4746/BitDM/releases/download/v2.3.1/bitdm-linux-x64-2.3.1.tar.gz) ·
[Mac](https://github.com/Henner4746/BitDM/releases/download/vX.Y.Z/BitDM-X.Y.Z-mac.dmg) ·
[in the browser](https://bitdm.net/app/) ·
[help with installing](https://bitdm.net/#download)

<img src="secure-messenger/website/bilder/vorschau-en.png" width="720" alt="BitDM: a chat with Mara, and the line: a messenger without a phone number">

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_3.0-6f62a8.svg)](LICENSE)
![Version](https://img.shields.io/badge/version-2.3.1-6f62a8)
![Platform](https://img.shields.io/badge/platform-Android_9%2B_%7C_Windows_%7C_Linux_%7C_macOS_12%2B_%7C_Web-6f62a8)

| Platform | State |
|---|---|
| **Android 9+** | released, signed APK |
| **Windows x64** | released, unsigned installer and zip |
| **Linux** | released, tar.gz; tested in a container under Xvfb, not yet on a real desktop |
| **Mac, macOS 12+** | [dmg](#mac), not checked by Apple |
| **iPhone** | best in the browser; [test version via SideStore](https://bitdm.net/iphone/), not tried on a real iPhone |
| **Web** | runs at [bitdm.net/app](https://bitdm.net/app/), limited |

Most messengers ask for your number first. BitDM asks for nothing. On first
launch it generates a key pair; the 56-character address it shows you is the
public half of it.

That has a consequence which is easy to miss and hard to overstate:
**no server can hand you the wrong key.** To do that it would have to change
the address, and you already have the address. There is no directory to
poison, because there is no directory.

```
tayn-bret-xl2d-i6f6-i5h4-cleu-salt-5mr3-ed3a-m3yo-bafm-qwqf-wdwo-rd2p
└─ base32( pubkey[32] ‖ sha256(pubkey)[:3] ): 35 bytes, exactly 56 characters
```

Three checksum bytes rather than two, for a reason worth one line: 35 bytes
divide evenly into base32, so there is never a `=` to strip and re-append. The
side effect is 24 bits of typo detection instead of 16.

---

## How a message travels

There are three paths, and which one a message takes is decided in exactly one
place: `app/lib/core/nah/wegwahl.dart`. Never two paths for the same message:
that would be two encryptions of one text, and two key chains side by side in
the Double Ratchet.

```mermaid
flowchart TD
    M["Alice sends"] --> T{"Text or attachment?"}

    T -->|text| P{"Nearby-only<br/>switch on?"}
    P -->|"yes: never touch a server"| BLE["Bluetooth LE<br/>no Wi-Fi, no mobile data,<br/>no data centre"]
    P -->|no| RCH{"Relay reachable?"}
    RCH -->|yes| RLY["Relay<br/>encrypted envelope over TLS"]
    RCH -->|"no, nearby enabled"| BLE
    RCH -->|"no, nearby off"| WAIT["Stays queued.<br/>Queued, not failed."]

    T -->|attachment| SPLIT["Split into 32 MiB chunks,<br/>one random AES-GCM key each"]
    SPLIT --> BLOB["Blob store<br/>sees ciphertext, size, time"]
    SPLIT --> RCP["Recipe holding the keys:<br/>an ordinary Signal message"]
    RCP --> RLY

    RLY --> BOB["Bob"]
    BLE --> BOB
    BLOB --> BOB
```

The attachment split is not caution for its own sake. AES-GCM is broken, not
merely weakened, the moment one key meets one nonce twice; a fresh random key
per chunk removes the counter that would otherwise have to survive every
resume and abort. The chunk number travels in the authenticated data, so a
store that swaps chunk 3 for chunk 5 produces a decryption failure instead of a
quietly wrong file.

---

## Three things that are actually different

**1 · The address is the key.** No registration, no lookup, no trust in a
directory. You verify a contact by comparing 56 characters, not by trusting
that a server matched a phone number to a key.

**2 · It works with no server at all.** Two phones next to each other exchange
messages over Bluetooth LE. Measured on two devices with mobile data switched
off: **325 bytes in 1.35 seconds**, the one measurement on this page for which
no log exists in the repository. The radio underneath was measured separately on
the same two phones and is written down: **120 ms to find the peer, 700 bytes in
202 ms** over GATT, and no system dialog at any point
([`docs/NAHBEREICH.md`](secure-messenger/docs/NAHBEREICH.md)). All of these come
from older versions; the radio part has been rebuilt after 2.3.1 and not yet
measured again on two real phones.

To find each other without broadcasting who they are, devices emit **beacons**
instead of addresses: six bytes per contact, derived from the shared secret and
the current 15-minute window.

```
beacon = HMAC-SHA256( shared_secret, "bitdm-nearby-v1" ‖ sender_pubkey ‖ be64(window) )[:6]
shared_secret = X25519( own_private_identity, their_public_identity )
```

Hold the secret and you recognise your contact. Don't, and you see six bytes of
noise that change every quarter hour. The sender's own key is inside the input,
so what Alice emits is not what Bob emits; a recorded beacon cannot be replayed
to impersonate the other side. Three windows are checked when scanning, not
one, because two phones never share a clock and a device that vanishes for a
minute every quarter hour arrives at the user as "it works sometimes".

**3 · You can run the whole thing yourself.** The relay is one Python file and
a systemd unit. One command sets it up:

```bash
curl -fsSL https://bitdm.net/install.sh | sudo bash
```

Piping an unread script into a shell is a question of trust, and the right
answer to it is suspicion. Download it, read it, then run it. Or see every
step first without changing anything:

```bash
curl -fsSL https://bitdm.net/install.sh | sudo bash -s -- --dry-run
```

---

## Status

| Component | State | How that was established |
|---|---|---|
| Signal protocol, PQXDH + Double Ratchet | working (from 2.0.0) | **Signal's official libsignal** (Rust, version 0.105) through the Dart binding [`libsignal`](https://pub.dev/packages/libsignal) 8.0.0. Session setup is **PQXDH with Kyber-1024**; a session without Kyber is impossible. Up to 1.9.x BitDM used `libsignal_protocol_dart`, an unaudited pure-Dart port; see [`docs/LIBSIGNAL-UMSTIEG.md`](secure-messenger/docs/LIBSIGNAL-UMSTIEG.md) |
| Messages over the relay | working | end-to-end over the live relay |
| Nearby transport, no network | **proven one direction** | 325 B / 1.35 s between two devices, both offline (the one figure here with no log in the repository); independently witnessed by an ESP32 rig acting as a foreign device |
| Nearby, second direction | **working** | 26.09.2026: a Galaxy S25 Ultra in *nearby-only* mode sent Signal-encrypted messages on its own to a PC running the real BitDM core over Bluetooth 5.4; the PC decrypted, replied over Bluetooth, and delivery and read receipts came back the same way (`app/test_manuell/pc_kontakt_test.dart`, `tools/pc_kontakt/`) |
| Nearby, rebuilt radio part (after 2.3.1) | **not yet on real phones** | every packet between two contacts is sealed, and a device has to answer a challenge before it counts as in range. Checked in tests; the radio code and the challenge also ran between two Android 16 emulators. **Versions up to 2.3.1 and newer ones do not see each other over Bluetooth**; messages then take the relay or wait ([`docs/NAHBEREICH.md`](secure-messenger/docs/NAHBEREICH.md)) |
| Passing messages on through other people's phones | **not yet on real phones** | Android only, off by default, the app asks once. Checked in tests and between Android emulators; it only helps if people with BitDM are on the way ([`docs/WEITERREICHEN.md`](secure-messenger/docs/WEITERREICHEN.md)) |
| Nearby-only switch | working | the app opens no relay connection at all; `test/core/nur_nahbereich_test.dart`, `test/nah/schalter_test.dart`, `test/nah/schalter_echt_test.dart` |
| Attachments | working | separate encrypted blob store, never through the relay |
| Update over an existing install | working | 1.5.0+11 → 1.5.1+12, identity and contacts survived |
| Recovery on a new device | working | 12 BIP39 words restore identity and address, not contacts or message history; those only come back from the encrypted backup. Since 2.0.0 the new device also needs a code from a device that is still signed in; if none is left, it signs out all the others |
| Desktop client | runs, as an additional device | the Windows binary joins with the same 12 words as another device of the same address and sees everything new from then on, but no old history. Since 2.0.0 a device already signed in has to confirm it with a code (see [Known gaps](#known-gaps)) |
| Signing out a device | working (from 2.0.0) | signed device list per identity, checked by the relay and by every contact. Relay: section "Geraeteabmeldung" in `server/test_relay.py`; app against the real relay: `test/net/geraeteabmeldung_test.dart`; contacts against a lying relay: `test/net/geraeteliste_stufe2_test.dart`; see [`docs/GERAETEABMELDUNG.md`](secure-messenger/docs/GERAETEABMELDUNG.md) |
| Independent security audit | **none** | n/a |

The nearby proof used an **ESP32 as the counterpart on purpose.** Two BitDM
phones talking to each other only prove that the same code agrees with itself.
A foreign device that knows nothing but the wire format is a real witness.

Along the way that rig also measured something the specs do not make obvious:
**Bluetooth 4.2 cannot receive extended advertising.** Both sides need BLE 5.0.

### Platforms

| Platform | State | Nearby over BLE | Push wake-up | Lock factors offered |
|---|---|---|---|---|
| **Android 9+** | released, signed APK | Android 12+ | UnifiedPush | app password, fingerprint, device PIN, hardware key |
| **Windows x64** | released, unsigned installer and zip | no | no (the connection stays open instead) | app password |
| **Linux** | released, tar.gz; tested in a container under Xvfb, not yet on a real desktop | no | no | app password |
| **Mac, macOS 12+** | released, dmg, not checked by Apple; tested on one Mac with Apple silicon and macOS 27, but not yet recording, camera or Touch ID there | no | no (the connection stays open instead) | app password, Touch ID |
| **Web** | runs at [bitdm.net/app](https://bitdm.net/app/), limited | no | no | app password |

Nearby, push and three of the four lock factors sit behind an Android platform
channel written in Kotlin. On the desktop they are not shown at all rather than
shown and broken: the first Windows build offered four factors of which three
could not work, and one of them said "the PIN, pattern or password of this
phone" on a PC.

Attachments went the other way, and only in 2.0.0. Until 1.9.x "Attach file"
was visible on the PC and did nothing: the file picker was Android-only, and
the call failed silently. Since 2.0.0 the Windows and Linux runners carry the
same channel (`windows/runner/datei_kanal.cpp`, `linux/runner/datei_kanal.cc`),
so choosing, sending and opening files works there too. In the web build the
entry is greyed out and says why.


**Features beyond the core:** replies, reactions, edits, delete for everyone,
polls, groups (up to 20), voice messages (Android, not tried on
Mac yet), scheduled and pinned messages, note to self, typing indicator, search, encrypted backup, panic
password. Where each comes from, what is deliberately missing and the known
limits: [`docs/FUNKTIONSVERGLEICH.md`](secure-messenger/docs/FUNKTIONSVERGLEICH.md)
(German).

**New in 2.3.1:** small fixes to connection, lock screen and forms.

**New in 2.3.0** (details in [`CHANGELOG.md`](CHANGELOG.md), German): messages
no longer get lost when someone is offline for a long time, Android keeps
receiving after you close the app, a forgotten password can be replaced with
your 12 words without losing messages, chats scroll back to the first message,
photos show right in the chat, invite QR codes any phone camera can read, new
devices arrive with your groups and contact names, and the browser version
works in one tab at a time. Everything was tried on virtual Android devices, in
the browser and on Linux; not yet on a real iPhone or Mac, and not with
TalkBack on a real phone.

---

## Get it

### Android

[`bitdm-2.3.1.apk`](https://bitdm.net/bitdm-2.3.1.apk) (57 MB). On your phone:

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
| **This file** (sha256 of the APK) | `e9d9664775d49a99805bf4c3367f23553430fc870e7d42036dc8f0d6f326ec00` |
| **Signing key** (certificate fingerprint) | `e325b01c08a1a679b6aac20ac9ae3ee255591b46b37dd92717f97085acc22063` |

```bash
sha256sum bitdm-2.3.1.apk
apksigner verify --print-certs bitdm-2.3.1.apk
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
[`lib/core/update`](secure-messenger/app/lib/core/update/update_ablauf.dart).

BitDM is in neither official catalogue, F-Droid's or Google Play's. The APK is still built
reproducibly with F-Droid's own tooling (`fdroid build`, workflow
`.github/workflows/android-fdroid.yml`); F-Droid's test build of 1.9.1 came out
bit-identical to it.

### Windows

Installer [`bitdm-windows-setup-2.3.1.exe`](https://bitdm.net/bitdm-windows-setup-2.3.1.exe)
(15,722,507 bytes) or [`bitdm-windows-2.3.1.zip`](https://bitdm.net/bitdm-windows-2.3.1.zip)
(19,154,754 bytes, unpack and run `bitdm.exe`). Both are also attached to the
[GitHub release](https://github.com/Henner4746/BitDM/releases/tag/v2.3.1).
Since 2.1.0 the `Windows` workflow builds both on a GitHub runner, and each
carries a provenance attestation (`gh attestation verify <file> -R Henner4746/BitDM`).

| What | Value |
|---|---|
| **Installer** (sha256) | `fa629603b300430ab1bb4f5446eaa9b1887163f3d3ac01da072caab5c87e3281` |
| **Zip** (sha256) | `04e33bfb8c258e65a986bf96a17ada36580a04719de7a6c97e0ee6805839a7c3` |

SmartScreen will warn about it, and that cannot be fixed here: Windows code
signing needs an Authenticode certificate from a commercial CA, and the Android
key is no substitute. The answer is the same one as for Play Protect: publish
the hash, so the warning becomes something you can check rather than something
you have to believe.

**Read [Known gaps](#known-gaps) first if you already use BitDM on a phone.**
A second install joins your identity as another device. It needs your 12 words
and a code from the phone (Settings › Identity & devices › Devices › Add
device). It sees everything new from then on, but no old history, and the phone stays
signed in until you sign it out.

The installer comes from
[`app/windows/bitdm.iss`](secure-messenger/app/windows/bitdm.iss). It installs
into `%LOCALAPPDATA%` without asking for admin rights and adds no autostart
entry. It does not register `bitdm://` for invite links yet; paste the ID
instead. Since 2.2.0, BitDM creates
`HKCU\Software\Classes\AppUserModelId\BitDM.Messenger` and an entry under
`…\PushNotifications\Backup\BitDM.Messenger` for notifications on first
start. Uninstalling removes both and asks whether your messages and your
identity should go too; if you don't choose, they stay. The id `BitDM.Messenger` and its GUID
must never change, or Windows loses track of the notifications.

### Linux

[`bitdm-linux-x64-2.3.1.tar.gz`](https://github.com/Henner4746/BitDM/releases/download/v2.3.1/bitdm-linux-x64-2.3.1.tar.gz)
(16,984,746 bytes) from the
[GitHub release](https://github.com/Henner4746/BitDM/releases/tag/v2.3.1), built
by [`.github/workflows/linux.yml`](.github/workflows/linux.yml) on Ubuntu 22.04
from the tagged source.

| What | Value |
|---|---|
| **tar.gz** (sha256) | `69a256afd534187775ce44a2a36dafdb9923b63b4801f4d24772c84d680e754f` |

The release also carries a build attestation:
`gh attestation verify bitdm-linux-x64-2.3.1.tar.gz -R Henner4746/BitDM`
checks that the file came out of that workflow for the tag `v2.3.1`.

Unpack it into a folder of its own and run `./bitdm` there; step by step, with the menu entry:
[`docs/LINUX.md`](secure-messenger/docs/LINUX.md). It needs GTK 3, libsecret and an unlocked keyring
behind it (GNOME Keyring or another Secret Service). Without one, 2.0.0 shows a
message with "Try again" instead of an empty window; nothing is deleted or
created.

**Tested on 17.10.2026, in a Debian 13 container under Xvfb, not on a real
desktop.** The 1.9.1 archive, with an unlocked GNOME Keyring: it
starts, creates an identity, sets an app password, comes back locked after a
restart, rejects a wrong password, opens with the right one and still shows a
note to self written before the restart. The test kept it away from
relay.bitdm.net, so 1.9.1 has not yet sent a message on Linux. Two Linux
instances of a newer development build did exchange messages over a local
relay: contact request, accept, both directions, and again after a locked
restart.

### Mac

[`BitDM-X.Y.Z-mac.dmg`](https://github.com/Henner4746/BitDM/releases/download/vX.Y.Z/BitDM-X.Y.Z-mac.dmg)
(MAC_BYTES bytes) from the
[GitHub release](https://github.com/Henner4746/BitDM/releases/tag/vX.Y.Z), for
macOS 12 or newer, Apple silicon and Intel.

| What | Value |
|---|---|
| **dmg** (sha256) | `MAC_SHA256` |

**macOS shows a warning the first time.** Apple has not checked the package: it
only checks software from developers who pay 99 dollars a year, and BitDM
doesn't. Compare the hash, then:

1. Open the file and drag BitDM into the Applications folder.
2. Open BitDM there. In the warning, click "Done", not "Move to Trash".
3. Open System Settings › Privacy & Security. BitDM is at the bottom, with an
   "Open Anyway" button. Click it and confirm with your Mac password.

Bluetooth and security keys don't work on the Mac. The "Liquid Glass" theme
needs macOS 26 or newer. What has been tested and what hasn't:
[`docs/APPLE.md`](secure-messenger/docs/APPLE.md) (German).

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
without any third-party CDN. See the limits under [Known gaps](#known-gaps).

### Coming from 1.9.x?

Versions from 2.0.0 on don't work together with 1.9.x, so both sides have to
update. Until then your messages wait, the chat says why, and they go out by
themselves afterwards. Your address, chats and contacts stay. If you use
several devices, each further one joins once with a code.

---

## What it protects, and what it does not

Being specific here matters more than sounding strong.

**Protected**

- Message content, against anyone including the relay operator: end-to-end, forward-secret
- Key substitution by a server: the address *is* the key
- Traffic correlation in nearby mode: rotating beacons, not identifiers
- Attachment content against the blob store: it holds ciphertext and never sees a key

**Not protected**

- **Who talks to whom, and when.** A relay cannot read content, but it
  necessarily sees which addresses connect when and how much they send.
  Running your own relay does not remove that record. It changes who holds it:
  you instead of us, and your hosting provider still sees the connections. The
  one way around the relay is the **nearby-only** switch, which opens no relay
  connection at all: no registration, no polling, no push endpoint, no blob
  store. Its limit is part of the design: it forbids the server, it does not
  build a second path. Turn it on without Bluetooth and messages stay queued.
  It is also not a substitute for airplane mode; it speaks for BitDM only.
- **A compromised device.** Keys live in the Android keystore; root or a
  malicious keyboard defeats any messenger, including this one.
- **The fact that you use BitDM.** BLE advertising is visible as *some* device
  advertising, and TLS to a relay is visible as a connection.
- **Your presence in a room, in nearby mode.** The beacon protects your
  identity, not the fact that a device is transmitting. Android rotates the
  Bluetooth address by itself, but someone standing in the same room long
  enough can still tell devices apart.
- **Anything a court order to the relay operator would reveal:** which
  addresses connected when, and how much they sent. Run the relay yourself and
  that order goes to you or your hosting provider instead.

Nearby mode has **no presence display,** deliberately: the component that knows
who is in range does not pass that on to the interface, and a message shows how
it travelled, never who was around. What does exist is a **per-contact switch**:
you can go invisible to one person in particular. Off means no beacon is sent
to that contact *and* none is expected from them; both directions together,
because the other arrangement would stop you finding them while still showing
them where you are. Messages to that contact then always take the relay.

---

## Build it yourself

The point of an open messenger is that you do not have to take the binary on
faith.

```bash
cd secure-messenger/app
flutter build apk --release        # → build/app/outputs/flutter-apk/app-release.apk
flutter build windows --release    # → build/windows/x64/runner/Release/
```

Needs Flutter with Dart SDK ^3.12.2 and JDK 17. Your APK will not match the
published hash byte for byte: it will be signed with *your* key, not ours. A
differing hash is normal here.

Since 2.0.0 the build also needs Signal's libsignal. On your own machine the
build hook of the `libsignal` package downloads the prebuilt library from that
package's GitHub release. The published APK compiles it from source instead
([`fdroid/libsignal-quellbau.sh`](secure-messenger/fdroid/libsignal-quellbau.sh),
details in [`docs/LIBSIGNAL-UMSTIEG.md`](secure-messenger/docs/LIBSIGNAL-UMSTIEG.md)).

The Windows output is a directory, not a single file. `bitdm.exe` is 90 KiB and
useless alone: `sqlite3mc.dll` is the encrypted database, `libsignal_frb.dll`
(since 2.0.0) and `webcrypto.dll` the crypto, and the actual Dart code lives in
`data/app.so`. Ship the whole folder.
It also holds Microsoft's C++ runtime (`msvcp140.dll`, `vcruntime140.dll`,
`vcruntime140_1.dll`), copied from your Visual Studio's redist folder by
`windows/CMakeLists.txt`. A fresh Windows does not have it, and without it
`bitdm.exe` does not start at all (0xC0000135).
For an installer instead of a zip:

```powershell
& "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" /DVersion=2.3.1 windows\bitdm.iss
```

Tests:

```bash
cd secure-messenger/app && flutter test      # app + crypto + nearby
cd secure-messenger && py -m pytest server/test_relay.py server/test_blob.py -q   # relay + blob store
```

How many tests each side has is listed once, under [Layout](#layout).

Some app tests start a real relay and blob store in Python: `py -3` on
Windows, `python3` elsewhere. Without fastapi and uvicorn there, they fail with
"Relay startete nicht". Point them at a venv built from
`server/requirements.txt` and `server/requirements-test.txt` with `BITDM_PYTHON=/path/to/venv/bin/python flutter test`.
Widget tests that go through onboarding call `woerterNotiert(tester)` from
`test/support/woerter_probe_hilfe.dart` (it answers the word check) instead of
tapping "I WROTE THEM DOWN"; do not use "Later" there, or the reminder shows up
on the next start.

The relay tests do not just check that delivery works. They check the attacks:
registration without proof of possession, wrong signatures, overwriting someone
else's bundle, prekey drain, oversized envelopes, double delivery.

<details>
<summary><strong>Two traps when building the Android APK on Windows</strong>: a locked <code>build/</code> directory, and a rewritten <code>GeneratedPluginRegistrant.java</code></summary>

Each one is worth three failed attempts if you hit it cold.

- `Unable to delete directory … mergeReleaseAssets`: a Gradle daemon is
  holding files. Fix: `cd android && ./gradlew --stop`, then delete `build/`.
  **Do not** kill processes wholesale; `adb` dies with them and takes a
  connected phone with it.
- `Package dev.flutter.plugins.integration_test does not exist`: a previous
  device test rewrote `GeneratedPluginRegistrant.java`. Only `flutter clean`
  helps; `flutter pub get` regenerates the same file.

</details>

---

## Run your own relay

A relay carries encrypted envelopes between devices that cannot reach each
other directly. It cannot read them.

```bash
curl -fsSL https://bitdm.net/install.sh | sudo bash
```

Debian or Ubuntu. It asks for a domain and an email, checks that the domain
actually resolves to the machine, installs what is missing, and sets up the
certificate, nginx and the service. No config file to touch. Running it again
is safe, and it refuses to take over an existing relay without asking.

It installs **one fixed release**, not whatever is on `main` right now: the
script names a tag and a commit (`REF`, `REF_COMMIT`) and fetches exactly that
commit; git checks while fetching that the content matches it. Whether
bitdm.net serves the same file as the repository can be compared over two
separate routes:

```bash
curl -fsSL https://bitdm.net/install.sh | sha256sum
curl -fsSL https://raw.githubusercontent.com/Henner4746/BitDM/main/secure-messenger/website/install.sh | sha256sum
```

> [!NOTE]
> **Everyone involved needs the same relay.** There is no federation between
> instances. Two people on different relays cannot message each other.

Attachments need a second, separate blob store. Set up the relay and forget
the store and attachments fail with an error that looks like a network
problem. See [`docs/ZWISCHENLAGER.md`](secure-messenger/docs/ZWISCHENLAGER.md).

---

## Layout

```
secure-messenger/
  app/lib/               Flutter app: 113 files, 44,040 lines Dart
    main.dart              218 of them: start, BitApp, relay targets
    oberflaeche/home.dart  731: Home with all its state, lifecycle and lock clean-up
    oberflaeche/home/      21 parts of Home, 86 to 605 lines each: lock, access,
                           emergency, identity, chats, settings, nearby …
    core/crypto/           libsignal sessions, identity, address encoding, BIP39
    core/nah/              nearby: beacons, BLE radio, chunking, route choice
    core/anhang/           attachments: chunk crypto, recipe, blob store client
    core/store/            encrypted local database
  app/test/              144 files, 36,334 lines: 1,517 tests (18.10.2026)
  app/integration_test/  3 files, 791 lines on real systems: attachment throughput,
                         Windows platform, file dialog
  app/android/…/kotlin/  9 files, 3,062 lines: BLE, keystore, foreground service
                         (plus 2 test files)
  app/windows/           CMake, runner, and bitdm.iss for the installer
  app/linux/             runner; the release tar.gz comes from .github/workflows/linux.yml
  app/web/               shell for bitdm.net/app, built as in deploy/webapp/README.md
  app/tool/symbol/       the BitDM mark (f1.py) and the script that writes every icon
  app/tool/*.py          checks for the main.dart split: pure move, name collisions
  server/                Python relay + blob store, 5,106 lines; tests 5,568 lines,
                         206 tests (18.10.2026)
  docs/                  operations, threat notes, measurements
  website/               bitdm.net
LICENSE                  AGPL-3.0
PLAN.md                  design log, older than the code in places
```

`core/nah/` is where the interesting problem lives. Android hands **each role
its own random BLE address**: advertising, a second advertiser, and an
outgoing GATT connection are three different addresses as far as the peer is
concerned. Two separate bugs in this project had that single root cause.

---

## Known gaps

- **Most of this code was written by an AI.** BitDM was built by one person
  working with Claude (Anthropic), and the AI wrote the large majority of the
  code, including the cryptographic plumbing. Every design decision was made
  deliberately and is documented, the test suite is extensive, and the reviews
  so far were thorough, but they were reviews *by the same AI that wrote the
  code*, which can share its own blind spots. Treat that as part of the risk,
  not as a footnote.
- **No independent audit.** Nobody outside this project has reviewed the
  cryptography, the protocol, or the implementation. An internal review on
  25.09.2026 found and fixed ~80 issues (CHANGELOG 1.8.1), and an AI-run
  security audit on 16.10.2026 found 63 more, two of them high severity in the
  Dart port of libsignal (gone with 2.0.0, see below). The way to an external audit is in
  [`docs/AUDIT.md`](secure-messenger/docs/AUDIT.md).
- **The Dart binding to libsignal has a single maintainer.** Since 2.0.0 the
  cryptography is Signal's own libsignal (Rust). It reaches Dart through the
  package `libsignal` 8.0.0 (flutter_rust_bridge, AGPL-3.0), which is young,
  unaudited and maintained by one person. BitDM pins the exact version. The
  published Android APK compiles the Rust library from source; the Windows,
  Linux and web builds still use the prebuilt library that the package
  downloads, checked only against a checksum file from the same GitHub
  release. Up to 1.9.x BitDM used a pure-Dart port (`libsignal_protocol_dart`)
  in which the audit of 16.10.2026 found two high-severity state-handling
  bugs. That is why it was replaced.
- **Post-quantum session setup (PQXDH), not yet a post-quantum ratchet.**
  Every new session uses Kyber-1024 (PQXDH). Whether the post-quantum ratchet
  Signal added in 2025 (SPQR) is active through this binding is not verified
  yet.
- **Nearby mode reveals that a BitDM user is near.** The Bluetooth adverts carry
  fixed service identifiers; the content is encrypted, but presence is visible
  to any scanner. Rotating identifiers need testing on real phones first.
- **Remote wipe only acts on an unlocked, connected app.** A locked phone has no
  database key in memory and cannot read the requests; that is the lock doing
  its job, and it means a seized, locked phone is not wiped remotely.
- **Windows installs per user** (no admin rights), so any program running as
  the same user could modify the files; together with the missing signature
  there is no integrity check after installation.
- **Nearby between two phones** has been measured phone→phone once (29.07.2026)
  and phone↔PC in both directions (26.09.2026, the PC running the real core with
  a Windows Bluetooth bridge). Two current phones against each other have not
  been re-measured since 1.8.x, and the radio part rebuilt after 2.3.1 has only
  run in tests and between emulators. Update both phones: versions up to 2.3.1
  and newer ones do not see each other over Bluetooth.
- **Devices can be signed out, but whoever knows the 12 words can take
  over.** A second install with the same 12 words *joins the address* rather
  than taking it over: the relay keeps up to five devices per address
  (`BITDM_GERAETE_MAX`), each with its own key bundle. Since 2.0.0 every
  identity keeps a signed device list. Contacts check the list themselves and
  encrypt only to the devices on it, whatever a relay claims.
  A new device needs the 12 words plus a code from a device already on the list
  (Settings › Identity & devices › Devices › Add device). A lost device is
  signed out there; with no other device left, choose "Sign out all other devices" on the
  new one. The signed-out device receives nothing more, cannot sign back in,
  and forgets the 12 words as soon as it connects again; its chats stay on it,
  encrypted. **The limit:** anyone who knows the 12 words can do the same, sign
  out all your devices and take over the address. If a phone was stolen
  unlocked or the words are not safe, only a new identity whose address you
  give to your contacts helps. Signing out needs a relay from 2.0.0 on; against
  an older relay the app runs without a device list, and nothing can be signed
  out. A new device sees no old history; read and delivery ticks are not
  synchronised between devices
  ([specification](secure-messenger/docs/MEHRGERAETE.md), §9; signing out:
  [`docs/GERAETEABMELDUNG.md`](secure-messenger/docs/GERAETEABMELDUNG.md)).
- **The web build runs at <https://bitdm.net/app/>, but limited.** Identity,
  app password, unlock after reload, restore from the 12 words, and text
  messages, photos and files between two browsers work (tested headless against a local relay).
  The database sits encrypted in IndexedDB (SQLite3MultipleCiphers as WASM).
  Without an app password the identity lives in memory only and is gone on
  reload. On purpose, because the browser's key store would keep the key right
  next to the data. No voice messages, nearby or screenshot protection; push only
  if the operator turns it on ([browser push](secure-messenger/docs/WEB-PUSH.md)). The relay itself sends no CORS headers; nginx in front of
  relay.bitdm.net allows exactly the origin `https://bitdm.net`, so a web build
  hosted anywhere else cannot register there.
- **Linux has only been tested in a container.** Debian 13 under Xvfb
  (17.10.2026): start, identity, app password and lock work; a development
  build also sent and received messages over a local relay. The file dialog
  for attachments passed its test under Xvfb too. Not tested: a real desktop
  (Wayland, GPU drivers), other distributions, and a released build against
  relay.bitdm.net. Since 2.2.0 the app sets up notifications on Linux, but that
  is only checked in tests, not on a real desktop.
- **The Windows binaries are unsigned**, installer and zip alike.
- **Groups are limited:** up to 20 members, fan-out over one-to-one sessions
  (no sender keys; reasoning in `docs/FUNKTIONSVERGLEICH.md`). As long as one
  member is still on 1.9.x, every group message stays pending, and the group
  chat does not say who has to update.
- **Not in Google Play or the official F-Droid catalogue.** Our own F-Droid
  repository on bitdm.net serves the same APK.

---

## License

**AGPL-3.0** ([LICENSE](LICENSE)).

Bundled fonts and icons keep their own licenses, next to the files in
`secure-messenger/app/assets/fonts/`: Doto, Chivo Mono, Noto Sans Symbols 2, Noto
Sans Math, Noto Sans JP, Inter and Geist Mono under the SIL Open Font License 1.1,
Phosphor Icons under the MIT License.

Not GPL, deliberately. The GPL triggers on *distributing* a program. Someone
who modifies the relay and merely operates it distributes nothing and would
never have to publish the change. And the relay is precisely the component
that sees who is online when. The AGPL closes that gap, which is what keeps
"run it yourself" enforceable.

For a piece of software whose entire claim is that you do not have to trust the
operator, readability is part of what makes that claim checkable.
