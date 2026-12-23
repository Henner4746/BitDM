// id_unbekannt_test.dart — die Anfrage an eine ID, die der Relay nicht kennt.
//
// Nachttest vom 22.12.2026 (t06, Fund 3): "Anfrage gesendet", danach fuer immer
// "wartet". Der Relay hatte mit 404 geantwortet, und niemand erfuhr davon.

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';
import '../support/relay_process.dart';

void main() {
  Relay? relay;
  late Directory tmp;
  late Nutzer anna;
  late Nutzer bob;

  setUpAll(() async => relay = await Relay.starten());
  tearDownAll(() async => relay?.beenden());

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_unbekannt');
    anna = Nutzer('anna', '${tmp.path}/anna.db', relay!.uri);
    bob = Nutzer('bob', '${tmp.path}/bob.db', relay!.uri);
    await anna.starten();
    await bob.starten();
    await anna.core.createIdentity();
    // Bob hat seine ID schon, war aber noch nie verbunden.
    await bob.core.createIdentity();
    await anna.core.connect();
  });

  tearDown(() async {
    await anna.aufraeumen();
    await bob.aufraeumen();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  test('DIE APP WEISS ES, versucht es weiter und nimmt es zurueck', () async {
    final id = bob.core.myId;
    var gemeldet = 0;
    final abo = anna.core.leitungGeaendert.listen((_) => gemeldet++);
    addTearDown(abo.cancel);
    anna.core
      ..leitungsfristenFuerTest(unbekannteAlle: const Duration(seconds: 1))
      ..leitungBeobachten = true;

    await anna.core.addContact(id);
    expect(await Nutzer.warteBis(() => anna.core.relayKenntNicht(id)), isTrue);
    expect(await Nutzer.warteBis(() => gemeldet > 0), isTrue);

    // Bob verbindet sich zum ersten Mal. OHNE DASS ANNA NEU VERBINDET, geht
    // die Anfrage hinaus.
    await bob.core.connect();
    expect(await Nutzer.warteBis(() => !anna.core.relayKenntNicht(id)), isTrue);
    expect(
        await Nutzer.warteBis(() => bob.kontaktEreignisse
            .any((e) => e.type == ContactEventType.incomingRequest)),
        isTrue);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(
        bob.kontaktEreignisse
            .where((e) => e.type == ContactEventType.incomingRequest),
        hasLength(1));
  }, timeout: const Timeout(Duration(minutes: 2)));

  // Bei "Staendig" bleibt die Verbindung im Hintergrund stehen: dort fragt
  // niemand, und beim Zurueckkommen verbindet sich nichts neu.
  test('KAM DIE ABSAGE IM HINTERGRUND, wird gefragt, sobald jemand hinsieht',
      () async {
    final id = bob.core.myId;
    anna.core
        .leitungsfristenFuerTest(unbekannteAlle: const Duration(seconds: 1));
    await anna.core.addContact(id);
    expect(await Nutzer.warteBis(() => anna.core.relayKenntNicht(id)), isTrue);
    await bob.core.connect();
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(anna.core.relayKenntNicht(id), isTrue);

    anna.core.leitungBeobachten = true;
    expect(await Nutzer.warteBis(() => !anna.core.relayKenntNicht(id)), isTrue);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('EINE BEKANNTE ID wird nie so vermerkt', () async {
    await bob.core.connect();
    await anna.core.addContact(bob.core.myId);
    expect(
        await Nutzer.warteBis(() => bob.kontaktEreignisse
            .any((e) => e.type == ContactEventType.incomingRequest)),
        isTrue);
    expect(anna.core.relayKenntNicht(bob.core.myId), isFalse);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
