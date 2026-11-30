// zahlung_ende_zu_ende_test.dart — Zahlungsanfragen zwischen echten Kernen:
// echter Relay, echtes libsignal, Einzelchat und Gruppe.

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';
import '../support/relay_process.dart';
import '../support/zahlung_hilfe.dart';

void main() {
  Relay? relay;
  late Directory tmp;
  var n = 0;

  setUpAll(() async => relay = await Relay.starten());
  tearDownAll(() async => relay?.beenden());

  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_zahlung_e2e'));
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
    await u.core.createIdentity();
    await u.core.connect();
    return u;
  }

  Future<void> befreunde(Nutzer a, Nutzer b) async {
    await a.core.addContact(b.core.myId);
    expect(
        await Nutzer.warteBis(() => b.kontaktEreignisse.any((e) =>
            e.type == ContactEventType.incomingRequest &&
            e.contactId == a.core.myId)),
        isTrue);
    await b.core.acceptRequest(a.core.myId);
    expect(
        await Nutzer.warteBis(() => a.kontaktEreignisse.any((e) =>
            e.type == ContactEventType.requestAccepted &&
            e.contactId == b.core.myId)),
        isTrue);
  }

  test('Relay laeuft — sonst sagt hier nichts etwas aus', () {
    expect(relay, isNotNull);
  });

  test('EINZELCHAT: die Anfrage kommt als Karte an, mit allen Angaben, und bleibt so',
      () async {
    final alice = await nutzer('alice');
    final bob = await nutzer('bob');
    await befreunde(alice, bob);

    final z = Zahlungsanfrage.pruefe(Waehrung.monero, xmrUnter,
            betragEingabe: '0.75', notizEingabe: 'Konzertkarte')
        .anfrage!;
    final gesendet = await alice.core.sendeZahlungsanfrage(bob.core.myId, z);
    expect(gesendet.kind, MessageKind.zahlung);
    expect(await Nutzer.warteBis(() => bob.eingang.any((m) => m.id == gesendet.id)),
        isTrue, reason: 'die Anfrage kam nicht an');

    final drueben = bob.eingang.firstWhere((m) => m.id == gesendet.id);
    expect(drueben.kind, MessageKind.zahlung);
    final gelesen = Zahlungsanfrage.lies(drueben.text)!;
    expect([gelesen.waehrung, gelesen.ziel, gelesen.betrag, gelesen.notiz],
        [Waehrung.monero, xmrUnter, '0.75', 'Konzertkarte']);
    expect(drueben.senderId, alice.core.myId, reason: 'von wem sie stammt');

    // Aus der Datenbank, nicht nur aus dem Strom.
    final gespeichert = (await bob.core.getMessages(alice.core.myId))
        .firstWhere((m) => m.id == gesendet.id);
    expect(gespeichert.kind, MessageKind.zahlung);

    // Und der Absender kann sie nicht nachtraeglich umschreiben.
    await expectLater(
        alice.core.bearbeite(bob.core.myId, gesendet.id, 'bc1…'),
        throwsA(isA<BearbeitungNichtMoeglichException>()));

    // Eine Antwort darauf geht wie jede andere.
    final antwort = await bob.core
        .sendMessage(alice.core.myId, 'Ist unterwegs', antwortAuf: gesendet.id);
    expect(await Nutzer.warteBis(() => alice.eingang.any((m) => m.id == antwort.id)),
        isTrue);
    expect(alice.eingang.firstWhere((m) => m.id == antwort.id).antwortAuf, gesendet.id);
  });

  test('BELEG: kommt als Beleg an, nicht als Anfrage, mit Bezug auf die Anfrage', () async {
    final alice = await nutzer('alice');
    final bob = await nutzer('bob');
    await befreunde(alice, bob);
    final anfrage = await alice.core.sendeZahlungsanfrage(bob.core.myId,
        Zahlungsanfrage.pruefe(Waehrung.bitcoin, btcP2wpkh, betragEingabe: '0.0015').anfrage!);
    expect(await Nutzer.warteBis(() => bob.eingang.any((m) => m.id == anfrage.id)), isTrue);
    final beleg = Zahlungsbeleg.baue(
        adresse: btcP2wpkh, sat: 150000, txid: 'ab' * 32, anfrage: anfrage.id)!;
    final m = await bob.core.sendeZahlungsbeleg(alice.core.myId, beleg, antwortAuf: anfrage.id);
    expect(await Nutzer.warteBis(() => alice.eingang.any((x) => x.id == m.id)), isTrue);
    final drueben = alice.eingang.firstWhere((x) => x.id == m.id);
    expect(drueben.kind, MessageKind.zahlungsbeleg);
    expect(drueben.antwortAuf, anfrage.id);
    expect(Zahlungsbeleg.lies(drueben.text)!.txid, 'ab' * 32);
  });

  test('GRUPPE: jedes Mitglied sieht die Karte und wer sie geschickt hat', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    final g = await anna.core.legeGruppeAn('Kasse', [bob.core.myId, carl.core.myId]);
    final ende = DateTime.now().add(const Duration(seconds: 20));
    while (DateTime.now().isBefore(ende) &&
        !(await carl.core.getGruppen()).any((x) => x.id == g.id && x.aktiv)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    final z = Zahlungsanfrage.pruefe(Waehrung.bitcoin, btcP2tr, betragEingabe: '0.001')
        .anfrage!;
    final m = await bob.core.sendeZahlungsanfrage(g.id, z);
    expect(await Nutzer.warteBis(() => carl.eingang.any((x) => x.id == m.id)), isTrue,
        reason: 'Carl bekam die Anfrage nicht');
    final beiCarl = carl.eingang.firstWhere((x) => x.id == m.id);
    expect(beiCarl.kind, MessageKind.zahlung);
    expect(beiCarl.chatId, g.id);
    expect(beiCarl.senderId, bob.core.myId);
    expect(Zahlungsanfrage.lies(beiCarl.text)!.bezahlLink.toString(),
        'bitcoin:$btcP2tr?amount=0.001');
    expect(await Nutzer.warteBis(() => anna.eingang.any((x) => x.id == m.id)), isTrue);
  });
}
