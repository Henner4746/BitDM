[Deutsch](BUILDING.de.md) · [Back to the README](../../README.md)

# Building BitDM and running a relay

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
([`fdroid/libsignal-quellbau.sh`](../fdroid/libsignal-quellbau.sh),
details in [`docs/LIBSIGNAL-UMSTIEG.md`](LIBSIGNAL-UMSTIEG.md)).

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
& "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" /DVersion=3.0.0 windows\bitdm.iss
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

In the app you set it under **Settings → Connection → Server**, or right in the
first step of the setup. BitDM checks the address before it switches. What
happens to contacts, groups and waiting messages, and how to get back:
[`docs/EIGENER-SERVER.md`](EIGENER-SERVER.md) (German).

You only need to build the app yourself if it should come with your server from
the start, for the web app for example:
`--dart-define=BITDM_RELAY=https://relay.example.org`, plus `BITDM_LAGER` and
`BITDM_RELAY_ONION` if needed.

Attachments need a second, separate blob store. Set up the relay and forget
the store and attachments fail. “Check” in the app tells you beforehand. See
[`docs/ZWISCHENLAGER.md`](ZWISCHENLAGER.md).

## Layout

```
secure-messenger/
  app/lib/               the Flutter app
    oberflaeche/           the interface
    texte/                 all texts, German and English
    core/crypto/           libsignal sessions, identity, address encoding, BIP39
    core/nah/              nearby: beacons, BLE radio, chunking, route choice
    core/anhang/           attachments: chunk crypto, recipe, blob store client
    core/store/            encrypted local database
    core/update/           the updater
  app/test/              about 5,100 tests for app, crypto and nearby
  app/android/…/kotlin/  BLE, keystore, foreground service
  app/windows/ linux/ macos/ web/   one shell per system
  server/                relay and blob store in Python, with about 330 tests
  deploy/                relay installer, web app, website builder
  docs/                  operations, specifications, measurements
  website/               bitdm.net
```

`core/nah/` is where the interesting problem lives. Android hands **each role
its own random BLE address**: advertising, a second advertiser, and an
outgoing GATT connection are three different addresses as far as the peer is
concerned. Two separate bugs in this project had that single root cause.

## License

**AGPL-3.0** ([LICENSE](../../LICENSE)).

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
