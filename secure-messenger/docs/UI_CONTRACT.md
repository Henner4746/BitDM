# UI CONTRACT — lifecycle, streams, threading

How the UI uses `MessengerCore`, so that `RealMessengerCore` behaves the way the
UI expects. The UI touches **nothing else** in `lib/core/`.

> Lives here since 2026-07-25. The copy in `bitdm-core-kit/` is the original
> handoff version and is out of date — see PLAN.md §6.

## 1. Startup / call order

> **Changed 2026-07-25.** `initialize()` no longer creates an identity, and it
> returns `bool` instead of the address. Recovery phrases made the old behaviour
> wrong: the user must first choose between a new identity and restoring one.
> Creating something silently would leave a user who wanted to restore already
> holding a *different* identity. See PLAN.md §2.

```dart
final MessengerCore core = RealMessengerCore(); // or FakeMessengerCore()

// a) open storage and load an identity IF one exists — creates nothing
final hasIdentity = await core.initialize();

if (!hasIdentity) {
  // ---- onboarding: the user picks one of the two ----

  // (1) new identity — show the 12 words, make them write them down
  final phrase = await core.createIdentity();

  // (2) or restore — validate live, then hand the words over
  //     if (core.isValidRecoveryPhrase(words)) await core.restoreIdentity(words);
}

// b) SUBSCRIBE before connecting (streams are broadcast, no replay on listen)
core.incomingMessages.listen(_onIncoming);
core.messageStatusUpdates.listen(_onStatus);
core.connectionStateChanges.listen(_onConn);
core.contactEvents.listen(_onContactEvent);

// c) open the server link (never throws on network failure)
await core.connect();
```

Read the link state synchronously any time via `core.connectionState`, and the
own address via `core.myId` (throws before an identity exists).

### Recovery phrase — what the UI must convey
- **12 words**, shown **once** on creation. There is no copy anywhere else: no
  server, no backup, no reset link. Losing them loses the identity for good.
- Settings offers "show my recovery phrase" via `getRecoveryPhrase()` — put
  device authentication in front of it.
- Restoring brings back the identity, and with it the ability to be reached. It
  does **not** bring back message history, and it does not bring back running
  sessions — those rebuild themselves on the next message.
- Restoring on a second device supersedes the first ("last restore wins").
- Never log or screenshot the phrase. It *is* the account.

## 2. Sending a message
```dart
final msg = await core.sendMessage(contactId, text); // returns status == sending
_appendToChat(msg);
// later, _onStatus fires: sent -> delivered -> read   (or -> failed)
```

## 3. Receiving
- `incomingMessages` pushes already-DECRYPTED `Message`s. Append to the open
  chat; badge if the chat isn't on screen. The core also persisted it, so
  `getMessages()` returns it after an app restart.

## 4. Connection indicator
- `connectionStateChanges` → map `ConnectionState`
  (`connecting` / `online` / `disconnected` / `error`) to the status icon.

## 5. Contacts / requests
- Add: `await core.addContact(address)` → contact is `outgoingPending`.
  Peer acceptance later arrives as `ContactEvent(requestAccepted)`.
- Incoming request arrives as `ContactEvent(incomingRequest)` → UI shows the
  pending card → `acceptRequest(id)` / `declineRequest(id)`.
- Validate the paste field with `core.isValidAddress(text)` before enabling "Add".
- Addresses are **56 characters**, displayed in **14 groups of 4**.

## 6. Read receipts
- When the user opens a chat, the UI calls `await core.markRead(contactId)`.
- The read status of MY sent messages comes back via `messageStatusUpdates`
  (`MessageStatus.read`).

## 7. Verification (Safety Number)
- UI opens the verify screen → `final sn = await core.getSafetyNumber(contactId)`.
- Display `sn.groups` (**12 groups of 5 digits**) and render `sn.qrPayload` as a QR.
- After the user compares in person → `await core.setVerified(contactId, true)`.
  `Contact.verified` reflects the result.
- **Since Dec 2026:** the QR has the fixed format
  `bitdm-pruef:1:<base64 own public key>:<base64 peer public key>`
  (`SafetyNumber.pruefQr`, `istPruefQr`, `passtZuQr`). The match compares the
  keys themselves, crosswise; one's own mirror image (a screenshot, one's own
  second device) deliberately does not match. Nothing secret is in it.
- There is **no "safety number changed" warning**, and the UI must not invent
  one: the address *is* the key, so a contact's number can never change. A
  different key is a different address, i.e. a new, unverified contact.
  `verified` stays on this device; the peer is not told.

## 8. Blocking (added 2026-12-20, winget policy 2.12)
- `blockiere(address)` removes contact, history, attachments and outbox on
  this device **without** a decline (that is "decline and block"). The
  Signal session stays, so shared groups keep working. Own address and invalid
  addresses are rejected. `hebeBlockierungAuf(address)` undoes it,
  `getBlockierte()` lists `BlockierteAdresse`.
- Effect, only on this device: envelopes from a blocked address are dropped
  before decryption, before the device list, without storing anything. No
  request, no `incomingMessages` or `contactEvents` event, no notification and
  no receipt to the sender. Only the own relay gets its acknowledgement so the
  row disappears there. Neither the relay, the peer nor the own other devices
  learn about it.
- Shared group: the member stays a member. Group state (name, members, leave),
  device lists and group receipts are still accepted; their new group
  messages, reactions, votes and pins are dropped. Own group messages still go
  to them.
- `addContact(address)` lifts a block — otherwise the acceptance of one's own
  request would be dropped silently.
- The list is a `meta` entry (`blockiert`) in the encrypted database and is
  **not** in the backup.

## 9. Nicknames, group hints, members who left (added Dec 2026)
- `setzeSpitzname(contactId, name)` writes `contacts.display_name` only:
  nothing goes to the outbox, the mirror or the near-field link. Groups and
  unknown ids throw `UnknownContactException`; `null` or empty deletes.
  `Spitzname.bereinigt` trims, strips control and direction characters and
  cuts to 40 code points. The UI shows `kontaktTitel(id)` with the short ID
  next to it; mentions and notifications stay without names.
- `getGruppenHinweise(groupId)` returns the grey lines (`GruppenHinweis`,
  `GruppenHinweisArt`: added, left, removed, renamed, "no longer in the
  group"). They are derived on this device by comparing group states; the
  protocol is unchanged. Stored in `meta` (`gruppen_hinweise:<id>`), at most
  200 per group, following the chat's expiry, not in the backup.
- `getAusgetretene()` maps group id → addresses that left on their own
  (`meta` `gruppen_ausgetreten`, never on the wire). Only the admin's list is
  reliably complete, so only the admin sees it.
- `sendMessage(..., weitergeleitet: true)` and `sendeAnhang(...,
  weitergeleitet: true)` set the payload field `w` = 1 ("forwarded"), without
  sender, id or time of the original. What may be forwarded is decided in one
  place, `lib/core/weiterleitung.dart`.

## 10. Shutdown
- `await core.dispose()` — closes every stream; the instance is unusable after.

## Threading / isolates
- The core runs on the **main isolate**. All `Future`s complete and all `Stream`
  events are delivered on the **main isolate** — the UI updates state directly in
  listeners, no marshalling needed.
- Heavy crypto MAY be offloaded to background isolates internally, but the public
  surface stays main-isolate and non-blocking (it is all async already).
- All streams are **broadcast** (multiple listeners; past events are not replayed
  to late listeners).

## Quick reference — who returns what
| method                             | returns                       |
|------------------------------------|-------------------------------|
| `initialize()`                     | `Future<bool>` (identity exists?) |
| `hasIdentity` / `isInitialized`    | `bool` (sync)                 |
| `createIdentity()`                 | `Future<List<String>>` (12 words) |
| `restoreIdentity(words)`           | `Future<String>` (myId)       |
| `isValidRecoveryPhrase(words)`     | `bool` (sync, offline)        |
| `getRecoveryPhrase()`              | `Future<List<String>>`        |
| `myId`                             | `String` (sync)               |
| `isValidAddress(a)`                | `bool` (sync, offline)        |
| `connect()` / `disconnect()`       | `Future<void>`                |
| `connectionState`                  | `ConnectionState` (sync)      |
| `connectionStateChanges`           | `Stream<ConnectionState>`     |
| `getContacts()`                    | `Future<List<Contact>>`       |
| `addContact(a,{displayName})`      | `Future<Contact>`             |
| `acceptRequest/declineRequest/removeContact` | `Future<void>`      |
| `contactEvents`                    | `Stream<ContactEvent>`        |
| `getMessages(id,{limit,before})`   | `Future<List<Message>>`       |
| `sendMessage(id,text)`             | `Future<Message>`             |
| `incomingMessages`                 | `Stream<Message>`             |
| `messageStatusUpdates`             | `Stream<MessageStatusUpdate>` |
| `markRead(id)`                     | `Future<void>`                |
| `getSafetyNumber(id)`              | `Future<SafetyNumber>`        |
| `setVerified(id,bool)`             | `Future<void>`                |
| `blockiere(a)` / `hebeBlockierungAuf(a)` | `Future<void>`          |
| `getBlockierte()`                  | `Future<List<BlockierteAdresse>>` |
| `setzeSpitzname(id,name?)`         | `Future<void>`                |
| `getGruppenHinweise(groupId)`      | `Future<List<GruppenHinweis>>` |
| `getAusgetretene()`                | `Future<Map<String, List<String>>>` |
| `dispose()`                        | `Future<void>`                |
