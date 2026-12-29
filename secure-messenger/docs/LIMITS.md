[Deutsch](LIMITS.de.md) · [Back to the README](../../README.md)

# What BitDM protects, and its limits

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
  [`docs/AUDIT.md`](AUDIT.md).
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
  ([specification](MEHRGERAETE.md), §9; signing out:
  [`docs/GERAETEABMELDUNG.md`](GERAETEABMELDUNG.md)).
- **A signed-out device can come back for a while if the server loses
  everything.** If it has no data left at all, your devices restore their list by
  themselves. If the first one to connect is a device you had signed out and that
  doesn't know it yet, it is back in the list until one of your devices or a
  contact with a newer state connects. So after such an outage, open a device you
  kept ([rules](GERAETEABMELDUNG.md), §13, German).
- **An entry in your password manager stays when you delete BitDM.** That also goes
  for the panic word and the remote wipe. It is called "BitDM" with the first and
  last characters of your ID, and whoever opens it has your whole identity. There
  are two windows BitDM cannot close when it deletes: the browser's own "Save
  password?" question if it is open at that moment, and on Android a window of the
  password manager itself if you have left BitDM in the meantime. Both then still
  show that BitDM was here. Saving has been tried with KeePassDX on virtual Android
  devices, in Firefox and in Chromium, not on real phones and not with Safari,
  Google, Bitwarden or 1Password.
- **With your own server you only reach people on the same server.** Servers do not
  forward to each other, and each identity is tied to exactly one. Messages to
  others wait. BitDM still downloads new versions from bitdm.net but only learns
  about them from its server: if yours does not announce them, check bitdm.net
  yourself. Switching has been tried between two servers on one machine, not yet
  with a public server, your own push server or real Tor
  ([more](EIGENER-SERVER.md), German).
- **The web build runs at <https://bitdm.net/app/>, but limited.** Identity,
  app password, unlock after reload, restore from the 12 words, and text
  messages, photos and files between two browsers work (tested headless against a local relay).
  The database sits encrypted in IndexedDB (SQLite3MultipleCiphers as WASM).
  Without an app password the identity lives in memory only and is gone on
  reload. On purpose, because the browser's key store would keep the key right
  next to the data. No voice messages, nearby or screenshot protection; push only
  if the operator turns it on ([browser push](WEB-PUSH.md)). The relay itself sends no CORS headers; nginx in front of
  relay.bitdm.net allows exactly the origin `https://bitdm.net`, so a web build
  hosted anywhere else cannot register there.
- **Linux has only been tested in a container** (Debian 13 under Xvfb), including
  chats over a local relay. Not tested: a real desktop (Wayland, GPU drivers),
  notifications there, and other distributions.
- **The Windows binaries are unsigned**, installer and zip alike.
- **Groups are limited:** up to 20 members, fan-out over one-to-one sessions
  (no sender keys; reasoning in `docs/FUNKTIONSVERGLEICH.md`). As long as one
  member is still on 1.9.x, every group message stays pending, and the group
  chat does not say who has to update.
- **Not in Google Play or the official F-Droid catalogue.** Our own F-Droid
  repository on bitdm.net serves the same APK.
