// Nach "Alles loeschen" laeuft BitDM weiter. Im Arbeitsspeicher darf dann nichts mehr
// von den frueheren Kontakten stehen, auch nicht das, was "Rueckgaengig" gerade noch
// zurueckgeholt haette. Dasselbe nach einer Abmeldung: geraeteabmeldung_test.dart.

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';
import '../support/relay_process.dart';

void main() {
  test('NACH DEM LOESCHEN STEHT NICHTS MEHR DA', () async {
    final relay = (await Relay.starten())!;
    addTearDown(relay.beenden);
    final tmp = Directory.systemTemp.createTempSync('bitdm_reste');
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows gibt Handles verzoegert frei.
      }
    });
    final anna = Nutzer('anna', '${tmp.path}/anna.db', relay.uri);
    final bob = Nutzer('bob', '${tmp.path}/bob.db', relay.uri);
    for (final u in [anna, bob]) {
      addTearDown(u.aufraeumen);
      await u.starten();
      await u.core.createIdentity();
      u.core.quittungsVerzug = () => Duration.zero;
      await u.core.connect();
    }
    await anna.core.addContact(bob.core.myId);
    expect(await Nutzer.warteBis(() => bob.kontaktEreignisse.isNotEmpty), isTrue);
    await bob.core.acceptRequest(anna.core.myId);
    expect(await Nutzer.warteBis(() => anna.kontaktEreignisse.isNotEmpty), isTrue);

    final hin = await anna.core.sendMessage(bob.core.myId, 'bleibt nicht');
    expect(await Nutzer.warteBis(() => bob.eingang.isNotEmpty), isTrue);
    await bob.core.sendMessage(anna.core.myId, 'hallo');
    expect(await Nutzer.warteBis(() => anna.eingang.isNotEmpty), isTrue);
    await bob.core.markRead(anna.core.myId);
    expect(
        await Nutzer.warteBis(() => anna.statusEreignisse.any(
            (s) => s.messageId == hin.id && s.status == MessageStatus.read)),
        isTrue);
    await anna.core.loescheFuerMich(bob.core.myId, hin.id);

    final vorher = anna.core.nochVonFrueher;
    for (final k in ['geloeschte', 'ebenGelesen']) {
      expect(vorher[k], greaterThan(0), reason: 'sonst misst der Test nichts: $k, $vorher');
    }
    await anna.core.wipeEverything();
    expect(anna.core.nochVonFrueher..removeWhere((_, n) => n == 0), isEmpty);
  });
}
