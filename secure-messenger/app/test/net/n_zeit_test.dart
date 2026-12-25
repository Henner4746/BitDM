// n_zeit_test.dart — was mit der Zeit zu tun hat, Ende zu Ende: zwei echte
// Kerne, echter Relay. Verschwindende Nachrichten, die noch nicht hinaus sind,
// geplante Nachrichten, Entwuerfe, "Rueckgaengig" und das Ende einer Umfrage
// (Testlauf t04 und t05, 22.12.2026).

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

  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_nzeit3'));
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

  /// Zwei befreundete Nutzer, und Alice hat Bob schon eine Nachricht
  /// geschickt, die bei ihm liegt.
  Future<({Nutzer alice, Nutzer bob, Message erste})> paar() async {
    final alice = Nutzer('alice', '${tmp.path}/alice_${n++}.db', relay!.uri);
    final bob = Nutzer('bob', '${tmp.path}/bob_${n++}.db', relay!.uri);
    addTearDown(alice.aufraeumen);
    addTearDown(bob.aufraeumen);
    await alice.starten();
    await bob.starten();
    await alice.core.createIdentity();
    await bob.core.createIdentity();
    await _befreunde(alice, bob);

    final erste = await alice.core.sendMessage(bob.core.myId, 'Treffen um acht?');
    expect(await Nutzer.warteBis(() => bob.eingang.any((m) => m.id == erste.id)),
        isTrue,
        reason: 'die erste Nachricht kam nicht an');
    return (alice: alice, bob: bob, erste: erste);
  }

  Future<Message?> beiBob(Nutzer bob, String von, String id) async =>
      (await bob.core.getMessages(von)).where((m) => m.id == id).firstOrNull;

  Future<List<String>> texteBei(Nutzer wer, Nutzer mit) async =>
      [for (final m in await wer.core.getMessages(mit.core.myId)) m.text];

  test('OHNE NETZ GESCHRIEBEN, FRIST LAENGST UM: sie bleibt, geht nach dem Neustart hinaus und verschwindet dann', () async {
    final (:alice, :bob, erste: _) = await paar();
    await alice.core.setzeChatFrist(bob.core.myId, const Duration(seconds: 2));
    await alice.core.disconnect();
    final m = await alice.core.sendMessage(bob.core.myId, 'aus dem Funkloch');
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    await alice.core.purgeExpiredMessages();
    await alice.neustart();
    expect(await texteBei(alice, bob), contains('aus dem Funkloch'),
        reason: 'verschwunden, bevor sie je hinausging');

    await alice.core.connect();
    expect(await Nutzer.warteBis(() => bob.eingang.any((x) => x.id == m.id)), isTrue,
        reason: 'sie kam nie an');
    // Drueben zaehlt die Frist wie immer ab dem Eintreffen, hier ab dem Senden.
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    await alice.core.purgeExpiredMessages();
    await bob.core.purgeExpiredMessages();
    expect(await texteBei(alice, bob), isNot(contains('aus dem Funkloch')));
    expect(await texteBei(bob, alice), isNot(contains('aus dem Funkloch')));
  });

  test('GEPLANT MIT KURZER FRIST: sie wartet auf ihre Zeit', () async {
    final (:alice, :bob, erste: _) = await paar();
    await alice.core.setzeChatFrist(bob.core.myId, const Duration(seconds: 1));
    final m = await alice.core.sendMessage(bob.core.myId, 'spaeter',
        um: DateTime.now().add(const Duration(seconds: 3)));
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    await alice.core.purgeExpiredMessages();
    expect(await texteBei(alice, bob), contains('spaeter'));
    expect(await Nutzer.warteBis(() => bob.eingang.any((x) => x.id == m.id)), isTrue);
  });

  test('GEPLANTE: AUFLISTEN, JETZT SENDEN, und Geloeschtes geht nicht hinaus', () async {
    final (:alice, :bob, erste: _) = await paar();
    final an = bob.core.myId;
    final um = DateTime.now().add(const Duration(hours: 1));
    final a = await alice.core.sendMessage(an, 'gleich doch', um: um);
    final b = await alice.core.sendMessage(an, 'doch nicht', um: um);
    expect((await alice.core.getGeplante(an)).map((m) => m.id), [a.id, b.id]);
    await alice.core.loescheFuerMich(an, b.id);
    expect(await alice.core.verschiebeGeplante(an, b.id, null), isFalse);
    expect(await alice.core.verschiebeGeplante(an, a.id, null), isTrue);
    expect(await Nutzer.warteBis(() => bob.eingang.any((x) => x.id == a.id)), isTrue);
    expect(await alice.core.getGeplante(an), isEmpty);
    expect(await alice.core.verschiebeGeplante(an, a.id, um), isFalse,
        reason: 'sie ist schon hinaus');
    expect(bob.eingang.any((x) => x.id == b.id), isFalse);
  });

  test('GEPLANTE LOESCHEN: nur, solange sie wirklich noch wartet', () async {
    final (:alice, :bob, erste: _) = await paar();
    final an = bob.core.myId;
    final a = await alice.core.sendMessage(an, 'geht hinaus',
        um: DateTime.now().add(const Duration(seconds: 1)));
    final b = await alice.core.sendMessage(an, 'geht nicht hinaus',
        um: DateTime.now().add(const Duration(seconds: 3)));
    expect(await alice.core.loescheGeplante(an, b.id), isTrue);
    expect(await Nutzer.warteBis(() => bob.eingang.any((x) => x.id == a.id)), isTrue);
    expect(await alice.core.loescheGeplante(an, a.id), isFalse);
    expect(await texteBei(alice, bob), contains('geht hinaus'));
    await Future<void>.delayed(const Duration(seconds: 3));
    expect(bob.eingang.any((x) => x.id == b.id), isFalse);
    expect(await texteBei(alice, bob), isNot(contains('geht nicht hinaus')));
  });

  test('VORGEZOGEN gilt der neue Wecker, nicht der alte', () async {
    final (:alice, :bob, erste: _) = await paar();
    final m = await alice.core.sendMessage(bob.core.myId, 'frueher',
        um: DateTime.now().add(const Duration(hours: 1)));
    expect(
        await alice.core.verschiebeGeplante(
            bob.core.myId, m.id, DateTime.now().add(const Duration(seconds: 2))),
        isTrue);
    expect(await Nutzer.warteBis(() => bob.eingang.any((x) => x.id == m.id)), isTrue);
  });

  test('RUECKGAENGIG: kurz danach ja, nach dem Sperren nicht mehr', () async {
    final (:alice, :bob, :erste) = await paar();
    final an = bob.core.myId;
    await alice.core.loescheFuerMich(an, erste.id);
    expect(await texteBei(alice, bob), isNot(contains(erste.text)));
    expect(await alice.core.holeGeloeschteZurueck(an, erste.id), isTrue);
    expect(await texteBei(alice, bob), contains(erste.text));
    await alice.core.loescheFuerMich(an, erste.id);
    await alice.neustart();
    expect(await alice.core.holeGeloeschteZurueck(an, erste.id), isFalse);
    expect(await texteBei(alice, bob), isNot(contains(erste.text)));
  });

  test('CHAT LEEREN gilt nur hier', () async {
    final (:alice, :bob, :erste) = await paar();
    await alice.core.leereChat(bob.core.myId);
    expect(await alice.core.getMessages(bob.core.myId), isEmpty);
    expect((await beiBob(bob, alice.core.myId, erste.id)), isNotNull);
    // Und es geht danach weiter wie vorher.
    final m = await alice.core.sendMessage(bob.core.myId, 'weiter');
    expect(await Nutzer.warteBis(() => bob.eingang.any((x) => x.id == m.id)), isTrue);
  });

  test('CHAT LEEREN MIT GEPLANTEM: es geht nicht mehr hinaus, auch nicht nach dem Neustart', () async {
    final (:alice, :bob, erste: _) = await paar();
    final an = bob.core.myId;
    final gleich = await alice.core.sendMessage(an, 'gleich',
        um: DateTime.now().add(const Duration(seconds: 2)));
    final spaeter = await alice.core.sendMessage(an, 'spaeter',
        um: DateTime.now().add(const Duration(seconds: 4)));
    await alice.core.leereChat(an);
    expect(await alice.core.getGeplante(an), isEmpty);
    await Future<void>.delayed(const Duration(seconds: 3));
    await alice.neustart();
    await alice.core.connect();
    await Future<void>.delayed(const Duration(seconds: 3));
    // Was danach geschrieben wird, kommt an — die Leitung stand also.
    final m = await alice.core.sendMessage(an, 'danach');
    expect(await Nutzer.warteBis(() => bob.eingang.any((x) => x.id == m.id)), isTrue);
    expect(bob.eingang.where((x) => x.id == gleich.id || x.id == spaeter.id), isEmpty,
        reason: 'eine geplante Nachricht ging nach dem Leeren hinaus');
  });

  test('IN DEN NOTIZEN GILT DIE GRUNDEINSTELLUNG NICHT, eine eigene schon', () async {
    final (:alice, bob: _, erste: _) = await paar();
    final ich = await alice.core.oeffneNotizen();
    await alice.core.setPreferences((await alice.core.getPreferences())
        .copyWith(messageLifetime: const Duration(hours: 1)));
    expect((await alice.core.sendMessage(ich, 'Merkzettel')).verfaelltAm, isNull);
    await alice.core.setzeChatFrist(ich, const Duration(hours: 1));
    expect((await alice.core.sendMessage(ich, 'kurz')).verfaelltAm, isNotNull);
  });

  test('EIN ENTWURF UEBERLEBT DEN NEUSTART', () async {
    final (:alice, :bob, :erste) = await paar();
    final e = (text: 'angefangen', antwortAuf: erste.id);
    await alice.core.speichereEntwurf(bob.core.myId, e);
    await alice.neustart();
    expect(await alice.core.getEntwuerfe(), {bob.core.myId: e});
  });

  test('EINE UMFRAGE BEENDET NUR, WER SIE STELLTE — und das gilt drueben', () async {
    final (:alice, :bob, erste: _) = await paar();
    final u = await alice.core.sendeUmfrage(
        bob.core.myId, const Umfrage('Wann?', ['Heute', 'Morgen']));
    expect(await Nutzer.warteBis(() => bob.eingang.any((x) => x.id == u.id)), isTrue);
    await alice.core.stimme(bob.core.myId, u.id, [1]);
    await expectLater(bob.core.beendeUmfrage(alice.core.myId, u.id),
        throwsA(isA<BearbeitungNichtMoeglichException>()));

    await alice.core.beendeUmfrage(bob.core.myId, u.id);
    DateTime? ende(Message? m) => Umfrage.lies(m!.text)!.beendetAm;
    Message? drueben;
    final bis = DateTime.now().add(const Duration(seconds: 20));
    do {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      drueben = await beiBob(bob, alice.core.myId, u.id);
    } while (ende(drueben) == null && DateTime.now().isBefore(bis));
    expect(ende(drueben), isNotNull, reason: 'Bob erfuhr das Ende nicht');
    expect((await bob.core.getStimmen(alice.core.myId))[u.id], {alice.core.myId: [1]});
    await expectLater(bob.core.stimme(alice.core.myId, u.id, [0]),
        throwsA(isA<BearbeitungNichtMoeglichException>()));
  });
}
