[Deutsch](HOW-IT-WORKS.de.md) · [Back to the README](../../README.md)

# How BitDM works

## The address

```
tayn-bret-xl2d-i6f6-i5h4-cleu-salt-5mr3-ed3a-m3yo-bafm-qwqf-wdwo-rd2p
└─ base32( pubkey[32] ‖ sha256(pubkey)[:3] ): 35 bytes, exactly 56 characters
```

Three checksum bytes rather than two, for a reason worth one line: 35 bytes
divide evenly into base32, so there is never a `=` to strip and re-append. The
side effect is 24 bits of typo detection instead of 16.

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
([`docs/NAHBEREICH.md`](NAHBEREICH.md)). All of these come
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

## Status

| Component | State | How that was established |
|---|---|---|
| Signal protocol, PQXDH + Double Ratchet | working (from 2.0.0) | **Signal's official libsignal** (Rust, version 0.105) through the Dart binding [`libsignal`](https://pub.dev/packages/libsignal) 8.0.0. Session setup is **PQXDH with Kyber-1024**; a session without Kyber is impossible. Up to 1.9.x BitDM used `libsignal_protocol_dart`, an unaudited pure-Dart port; see [`docs/LIBSIGNAL-UMSTIEG.md`](LIBSIGNAL-UMSTIEG.md) |
| Messages over the relay | working | end-to-end over the live relay |
| Nearby transport, no network | **proven one direction** | 325 B / 1.35 s between two devices, both offline (the one figure here with no log in the repository); independently witnessed by an ESP32 rig acting as a foreign device |
| Nearby, second direction | **working** | 26.09.2026: a Galaxy S25 Ultra in *nearby-only* mode sent Signal-encrypted messages on its own to a PC running the real BitDM core over Bluetooth 5.4; the PC decrypted, replied over Bluetooth, and delivery and read receipts came back the same way (`app/test_manuell/pc_kontakt_test.dart`, `tools/pc_kontakt/`) |
| Nearby, rebuilt radio part (after 2.3.1) | **not yet on real phones** | every packet between two contacts is sealed, and a device has to answer a challenge before it counts as in range. Checked in tests; the radio code and the challenge also ran between two Android 16 emulators. **Versions up to 2.3.1 and newer ones do not see each other over Bluetooth**; messages then take the relay or wait ([`docs/NAHBEREICH.md`](NAHBEREICH.md)) |
| Passing messages on through other people's phones | **not yet on real phones** | Android only, off by default, the app asks once. Checked in tests and between Android emulators; it only helps if people with BitDM are on the way ([`docs/WEITERREICHEN.md`](WEITERREICHEN.md)) |
| Nearby-only switch | working | the app opens no relay connection at all; `test/core/nur_nahbereich_test.dart`, `test/nah/schalter_test.dart`, `test/nah/schalter_echt_test.dart` |
| Attachments | working | separate encrypted blob store, never through the relay |
| Update over an existing install | working | 1.5.0+11 → 1.5.1+12, identity and contacts survived |
| Recovery on a new device | working | 12 BIP39 words restore identity and address, not contacts or message history; those only come back from the encrypted backup. Since 2.0.0 the new device also needs a code from a device that is still signed in; if none is left, it signs out all the others |
| Desktop client | runs, as an additional device | the Windows binary joins with the same 12 words as another device of the same address and sees everything new from then on, but no old history. Since 2.0.0 a device already signed in has to confirm it with a code (see [Known gaps](LIMITS.md#known-gaps)) |
| Signing out a device | working (from 2.0.0) | signed device list per identity, checked by the relay and by every contact. Relay: section "Geraeteabmeldung" in `server/test_relay.py`; app against the real relay: `test/net/geraeteabmeldung_test.dart`; contacts against a lying relay: `test/net/geraeteliste_stufe2_test.dart`; see [`docs/GERAETEABMELDUNG.md`](GERAETEABMELDUNG.md) |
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
so choosing, sending and opening files works there too. In the browser,
photos and files work since 3.0.0.


**Features beyond the core:** replies, reactions, edits, delete for everyone,
polls, groups (up to 20), voice messages (Android, not tried on
Mac yet), scheduled and pinned messages, note to self, typing indicator, search, encrypted backup, panic
password. Where each comes from, what is deliberately missing and the known
limits: [`docs/FUNKTIONSVERGLEICH.md`](FUNKTIONSVERGLEICH.md)
(German).

**New in 3.0.0** (details in [`CHANGELOG.md`](../../CHANGELOG.md), German): BitDM for
the Mac, an updater that downloads the next versions, photos and files in the
browser version, settings sorted into groups with a search, a "Glass" theme, and
a rebuilt Bluetooth part. **Update both
phones:** old and new versions don't see each other over Bluetooth. Tried on
virtual Android devices, in the browser, on Linux and on one Mac. Not tried yet:
the new Bluetooth part on real phones, and recording, camera and Touch ID on the
Mac.
