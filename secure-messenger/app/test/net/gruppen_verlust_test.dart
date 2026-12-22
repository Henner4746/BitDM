// gruppen_verlust_test.dart — in Gruppen geht nichts still verloren (T08,
// Fund 1 und 4, 22.12.2026). Drei echte Kerne, echter Relay.
//
// DER BEFUND: Carl entfernt Bob aus seinen Kontakten. Danach sind beide in
// einer Gruppe — und Bobs Nachrichten kommen bei Carl nicht an, ohne dass
// einer von beiden etwas merkt. Mit dem Kontakt war die Sitzung weg.
//
// Alles ueber echte Sitzungen: an einer Attrappe waere hier nichts zu sehen.

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';
import '../support/relay_process.dart';

void main() {
  Relay? relay;
  late Directory tmp;
  var n = 0;

  setUpAll(() async => relay = await Relay.starten());
  tearDownAll(() async => relay?.beenden());

  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_gverlust'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<Nutzer> nutzer(String name) async {
    final u = Nutzer(name, '${tmp.path}/${name}_${n++}.db', relay!.uri);
    addTearDown(u.aufraeumen);
    await u.starten();
    u.core.quittungsVerzug = () => Duration.zero;
    u.core.gruppenTakt = Duration.zero;
    await u.core.createIdentity();
    await u.core.connect();
    return u;
  }

  /// Wartet auf etwas, das man nur asynchron erfragen kann.
  Future<bool> bis(Future<bool> Function() wahr, {int sekunden = 20}) async {
    final ende = DateTime.now().add(Duration(seconds: sekunden));
    while (!await wahr()) {
      if (DateTime.now().isAfter(ende)) return false;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return true;
  }

  Future<ContactState?> stand(Nutzer bei, Nutzer von) async =>
      (await bei.core.getContacts())
          .where((k) => k.id == von.core.myId)
          .firstOrNull
          ?.state;

  /// Kontakte, die sich schon geschrieben haben: die Sitzungen sind damit
  /// auf beiden Seiten bestaetigt (keine PreKey-Nachrichten mehr).
  Future<void> befreunde(Nutzer a, Nutzer b) async {
    await a.core.addContact(b.core.myId);
    expect(await bis(() async => await stand(b, a) != null), isTrue);
    await b.core.acceptRequest(a.core.myId);
    expect(await bis(() async => await stand(a, b) == ContactState.active), isTrue);
    final hin = await a.core.sendMessage(b.core.myId, 'hin');
    expect(await Nutzer.warteBis(() => b.eingang.any((m) => m.id == hin.id)), isTrue);
    final her = await b.core.sendMessage(a.core.myId, 'her');
    expect(await Nutzer.warteBis(() => a.eingang.any((m) => m.id == her.id)), isTrue);
    expect(
        await Nutzer.warteBis(() =>
            a.statusEreignisse.any((s) =>
                s.messageId == hin.id && s.status == MessageStatus.delivered) &&
            b.statusEreignisse.any((s) =>
                s.messageId == her.id && s.status == MessageStatus.delivered)),
        isTrue);
  }

  Future<Gruppe?> gruppeBei(Nutzer u, String gid) async =>
      (await u.core.getGruppen()).where((g) => g.id == gid).firstOrNull;

  Future<void> kennt(Nutzer u, String gid) async => expect(
      await bis(() async => (await gruppeBei(u, gid))?.aktiv ?? false), isTrue,
      reason: '${u.name} kennt die Gruppe nicht');

  Future<bool> bekommt(Nutzer u, Message m) =>
      Nutzer.warteBis(() => u.eingang.any((x) => x.id == m.id));

  test('Relay laeuft — sonst sagt hier nichts etwas aus', () {
    expect(relay, isNotNull);
  });

  test('FRUEHER ENTFERNT, DANN IN EINER GRUPPE: seine Nachrichten kommen an',
      () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    await befreunde(bob, carl);

    // Ohne gemeinsame Gruppe raeumt das Entfernen die Sitzung mit ab.
    await carl.core.removeContact(bob.core.myId);
    final g = await anna.core
        .legeGruppeAn('Runde', [bob.core.myId, carl.core.myId]);
    await kennt(bob, g.id);
    await kennt(carl, g.id);

    // Bob verschluesselt an Carl noch mit der alten Sitzung.
    final eins = await bob.core.sendMessage(g.id, 'eins');
    final zwei = await bob.core.sendMessage(g.id, 'zwei');
    expect(await bekommt(anna, zwei), isTrue);
    expect(await bekommt(carl, eins), isTrue,
        reason: 'die erste Nachricht ist still verlorengegangen');
    expect(await bekommt(carl, zwei), isTrue);
    expect(
        await Nutzer.warteBis(() => bob.statusEreignisse.any((s) =>
            s.messageId == eins.id && s.status == MessageStatus.delivered)),
        isTrue,
        reason: 'und Bob sieht zwei Haken');

    // Danach laeuft es ohne Umweg, in beide Richtungen, und Bob bleibt fuer
    // Carl ein Fremder.
    final drei = await bob.core.sendMessage(g.id, 'drei');
    final vier = await carl.core.sendMessage(g.id, 'vier');
    expect(await bekommt(carl, drei), isTrue);
    expect(await bekommt(bob, vier), isTrue);
    expect(await stand(carl, bob), isNull);
    expect(carl.eingang.where((m) => m.chatId == g.id && m.id == eins.id), hasLength(1),
        reason: 'nachgereicht, aber nicht doppelt');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('AENDERUNGEN DES VERWALTERS KOMMEN AN, auch wenn die Sitzung fehlt',
      () async {
    // So sieht es nach 2.2.0 aus: Carl hat Anna entfernt, solange sie schon
    // eine Gruppe teilten, und die Sitzung fiel mit.
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    final g = await anna.core
        .legeGruppeAn('Runde', [bob.core.myId, carl.core.myId]);
    await kennt(carl, g.id);
    await carl.core.removeContact(anna.core.myId);
    await carl.core.signalStoreFuerTest.deleteAllSessions(anna.core.myId);

    await anna.core.benenneGruppe(g.id, 'Neuer Name');
    expect(
        await bis(() async => (await gruppeBei(carl, g.id))?.name == 'Neuer Name'),
        isTrue,
        reason: 'der neue Name ist still verlorengegangen');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('AUS DER GRUPPE UND AUS DEN KONTAKTEN, OHNE NETZ: er erfaehrt es doch',
      () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    final g = await anna.core
        .legeGruppeAn('Runde', [bob.core.myId, carl.core.myId]);
    await kennt(bob, g.id);

    await anna.core.disconnect();
    await anna.core.entferneAusGruppe(g.id, bob.core.myId);
    await anna.core.removeContact(bob.core.myId);
    await anna.core.connect();
    expect(await bis(() async => (await gruppeBei(bob, g.id))?.aktiv == false), isTrue,
        reason: 'Bob schreibt weiter in eine Gruppe, die ihn nicht mehr kennt');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('ZUGESTELLT AN: die Mitglieder beim Senden, nicht die von heute', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    final g = await anna.core.legeGruppeAn('Runde', [bob.core.myId]);
    await kennt(bob, g.id);

    // Ohne Netz geschrieben, dann kommt Carl dazu, dann geht sie hinaus.
    await anna.core.disconnect();
    final alt = await anna.core.sendMessage(g.id, 'nur fuer Bob');
    await anna.core.nachversandRuhtFuerTest;
    await anna.core.fuegeZuGruppeHinzu(g.id, [carl.core.myId]);
    await anna.core.connect();
    await kennt(carl, g.id);
    expect(await bekommt(bob, alt), isTrue);
    expect(
        await Nutzer.warteBis(() => anna.statusEreignisse.any((s) =>
            s.messageId == alt.id && s.status == MessageStatus.delivered)),
        isTrue,
        reason: 'Carl haelt die zwei Haken auf, obwohl sie nie an ihn ging');
    expect(await anna.core.empfaengerVon(g.id, alt.id), {bob.core.myId});
    expect(carl.eingang.any((m) => m.id == alt.id), isFalse,
        reason: 'vor seiner Zeit geschrieben');

    final neu = await anna.core.sendMessage(g.id, 'fuer beide');
    expect(await bekommt(carl, neu), isTrue);
    expect(await anna.core.empfaengerVon(g.id, neu.id),
        {bob.core.myId, carl.core.myId});
  }, timeout: const Timeout(Duration(minutes: 3)));
}
