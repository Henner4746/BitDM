// weiterleiten_ende_zu_ende_test.dart — der Vermerk "weitergeleitet" kommt
// drueben an: zwei echte Kerne, echter Relay, echtes libsignal
// (Erstnutzer-Paket, Dezember 2026).
//
// Was im Menue angeboten wird und was gesperrt ist, prueft
// test/oberflaeche/weiterleiten_test.dart; das Format auf der Leitung
// test/core/weiterleitung_test.dart. Hier geht es darum, dass der Vermerk die
// Verschluesselung, das Speichern und den eigenen Verlauf uebersteht.

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';
import '../support/relay_process.dart';

/// Alice und Bob bis zum aktiven Kontakt bringen.
Future<void> _befreunde(Nutzer alice, Nutzer bob) async {
  await alice.core.connect();
  await bob.core.connect();
  await alice.core.addContact(bob.core.myId, displayName: 'Bob');
  expect(
      await Nutzer.warteBis(() => bob.kontaktEreignisse
          .any((e) => e.type == ContactEventType.incomingRequest)),
      isTrue,
      reason: 'Bob bekam keine Kontaktanfrage');
  await bob.core.acceptRequest(alice.core.myId);
  expect(
      await Nutzer.warteBis(() => alice.kontaktEreignisse
          .any((e) => e.type == ContactEventType.requestAccepted)),
      isTrue,
      reason: 'Alice sah die Annahme nicht');
}

void main() {
  Relay? relay;
  late Directory tmp;
  var n = 0;

  setUpAll(() async => relay = await Relay.starten());
  tearDownAll(() async => relay?.beenden());

  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_weiterleiten'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  test('Relay laeuft — sonst sagt hier nichts etwas aus', () {
    expect(relay, isNotNull,
        reason: 'relay_server.py liess sich nicht starten. '
            'py -3 -m pip install -r secure-messenger/server/requirements.txt');
  });

  test('EINE WEITERLEITUNG KOMMT MIT VERMERK AN, EINE GEWOEHNLICHE OHNE',
      () async {
    final alice = Nutzer('alice', '${tmp.path}/alice_${n++}.db', relay!.uri);
    final bob = Nutzer('bob', '${tmp.path}/bob_${n++}.db', relay!.uri);
    addTearDown(alice.aufraeumen);
    addTearDown(bob.aufraeumen);
    await alice.starten();
    await bob.starten();
    await alice.core.createIdentity();
    await bob.core.createIdentity();
    await _befreunde(alice, bob);

    final weiter = await alice.core.sendMessage(
        bob.core.myId, 'Treffen um acht?',
        weitergeleitet: true);
    final normal = await alice.core.sendMessage(bob.core.myId, 'Bis dann');
    expect(weiter.weitergeleitet, isTrue);
    expect(
        await Nutzer.warteBis(() =>
            bob.eingang.any((m) => m.id == weiter.id) &&
            bob.eingang.any((m) => m.id == normal.id)),
        isTrue,
        reason: 'die Nachrichten kamen nicht an');

    final angekommen = bob.eingang.firstWhere((m) => m.id == weiter.id);
    expect(angekommen.weitergeleitet, isTrue,
        reason: 'der Vermerk ging unterwegs verloren');
    expect(angekommen.text, 'Treffen um acht?');
    expect(angekommen.senderId, alice.core.myId,
        reason: 'die Weiterleitung kommt von der, die sie weiterleitet');
    expect(bob.eingang.firstWhere((m) => m.id == normal.id).weitergeleitet,
        isFalse);

    // Und er uebersteht das Speichern — auf beiden Seiten.
    final beiBob = (await bob.core.getMessages(alice.core.myId))
        .firstWhere((m) => m.id == weiter.id);
    expect(beiBob.weitergeleitet, isTrue);
    final beiAlice = (await alice.core.getMessages(bob.core.myId))
        .firstWhere((m) => m.id == weiter.id);
    expect(beiAlice.weitergeleitet, isTrue);
  });

  test('AUCH IN EINER GRUPPE KOMMT DER VERMERK AN', () async {
    final alice = Nutzer('alice', '${tmp.path}/alice_${n++}.db', relay!.uri);
    final bob = Nutzer('bob', '${tmp.path}/bob_${n++}.db', relay!.uri);
    addTearDown(alice.aufraeumen);
    addTearDown(bob.aufraeumen);
    await alice.starten();
    await bob.starten();
    await alice.core.createIdentity();
    await bob.core.createIdentity();
    await _befreunde(alice, bob);

    final g = await alice.core.legeGruppeAn('Wanderung', [bob.core.myId]);
    final ende = DateTime.now().add(const Duration(seconds: 20));
    while (!(await bob.core.getGruppen()).any((x) => x.id == g.id && x.aktiv) &&
        DateTime.now().isBefore(ende)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    final weiter = await alice.core
        .sendMessage(g.id, 'Samstag um neun', weitergeleitet: true);
    expect(await Nutzer.warteBis(() => bob.eingang.any((m) => m.id == weiter.id)),
        isTrue,
        reason: 'die Gruppennachricht kam nicht an');
    final angekommen = bob.eingang.firstWhere((m) => m.id == weiter.id);
    expect(angekommen.chatId, g.id);
    expect(angekommen.weitergeleitet, isTrue,
        reason: 'der Vermerk ging in der Gruppenhuelle verloren');
    expect(
        (await bob.core.getMessages(g.id))
            .firstWhere((m) => m.id == weiter.id)
            .weitergeleitet,
        isTrue);
  });
}
