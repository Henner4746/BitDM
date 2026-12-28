// zustellung_ende_zu_ende_test.dart — "Nichts geht verloren", mit echten Kernen
// und dem echten Relay (Nacht vom 22.12.2026, Paket "zustellung").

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
  var n = 0;

  setUpAll(() async => relay = await Relay.starten());
  tearDownAll(() async => relay?.beenden());

  Future<Nutzer> nutzer(String name) async {
    final u = Nutzer(name, '${tmp.path}/${name}_${n++}.db', relay!.uri);
    addTearDown(u.aufraeumen);
    await u.starten();
    u.core.quittungsVerzug = () => Duration.zero;
    return u;
  }

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_zustellung');
    anna = await nutzer('anna');
    bob = await nutzer('bob');
    for (final u in [anna, bob]) {
      await u.core.createIdentity();
      await u.core.connect();
    }
    await anna.core.addContact(bob.core.myId);
    expect(
        await Nutzer.warteBis(() => bob.kontaktEreignisse
            .any((e) => e.type == ContactEventType.incomingRequest)),
        isTrue);
    await bob.core.acceptRequest(anna.core.myId);
    expect(
        await Nutzer.warteBis(() => anna.kontaktEreignisse
            .any((e) => e.type == ContactEventType.requestAccepted)),
        isTrue);
  });
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<List<String>> bei(Nutzer u, Nutzer andere) async => [
        for (final m
            in await u.core.getMessages(andere.core.myId, limit: 1000))
          m.text
      ];

  /// Bobs Handy ist weg; ein neues mit denselben Woertern, das alte abgemeldet.
  Future<Nutzer> neuesHandy() async {
    final woerter = await bob.core.getRecoveryPhrase();
    await bob.core.disconnect();
    final neu = await nutzer('bob_neu');
    await neu.core.restoreIdentity(woerter);
    await neu.core.connect();
    expect(neu.core.geraeteStand, ListenStand.beitrittNoetig);
    await neu.core.setzeZurueck();
    // Klappt der erste Anlauf nicht (Bremse des Relays, volle Maschine),
    // verbindet in der App AppState neu. Hier gibt es nur den Kern.
    bool online() => neu.core.connectionState == ConnectionState.online;
    for (var i = 0; i < 6; i++) {
      if (await Nutzer.warteBis(online, frist: const Duration(seconds: 5))) break;
      await neu.core.connect();
    }
    expect(online(), isTrue);
    return neu;
  }

  test('150 NACHRICHTEN AN EIN AUSGESCHALTETES HANDY: alle da, in der '
      'richtigen Reihenfolge', () async {
    await bob.core.disconnect();
    final texte = [for (var i = 0; i < 150; i++) 'Zeile $i'];
    for (final t in texte) {
      await anna.core.sendMessage(bob.core.myId, t);
    }
    await bob.core.connect();
    // SOLANGE ES WEITERGEHT, wird gewartet: jede Nachricht wird einzeln auf die Platte
    // geschrieben, und die gehoert auf dem Pruefrechner auch dem Test nebenan.
    for (var vorher = -1; bob.eingang.length < 150 && bob.eingang.length > vorher;) {
      vorher = bob.eingang.length;
      await Nutzer.warteBis(() => bob.eingang.length >= 150);
    }
    expect(bob.eingang.length, 150);
    expect(await bei(bob, anna), texte);
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('HANDY VERLOREN, KEINE SICHERUNG: Annas Nachrichten kommen auf dem '
      'neuen Handy an, sobald Bob sie wieder hinzufuegt', () async {
    await anna.core.sendMessage(bob.core.myId, 'kennt nur das alte');
    expect(await Nutzer.warteBis(() => bob.eingang.length == 1), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await bob.core.disconnect();
    for (final t in ['wo bist du', 'melde dich']) {
      await anna.core.sendMessage(bob.core.myId, t);
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));

    final neu = await neuesHandy();
    await neu.core.addContact(anna.core.myId);
    expect(
        await Nutzer.warteBis(() => neu.eingang.length >= 2,
            frist: const Duration(seconds: 45)),
        isTrue,
        reason: 'sie standen bei Anna fuer immer auf "gesendet"');
    expect(await bei(neu, anna), ['wo bist du', 'melde dich']);
    expect(
        await Nutzer.warteBis(() => anna.statusEreignisse
                .where((s) => s.status == MessageStatus.delivered)
                .length >=
            3),
        isTrue,
        reason: 'Anna muss sehen, dass sie jetzt angekommen sind');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('SICHERUNG ERST NACH DEN ERSTEN NEUEN NACHRICHTEN: alt vor neu, die '
      'Freundin ist wieder Kontakt', () async {
    for (final t in ['alt eins', 'alt zwei']) {
      await anna.core.sendMessage(bob.core.myId, t);
    }
    expect(await Nutzer.warteBis(() => bob.eingang.length == 2), isTrue);
    // Annas Haken muessen da sein: was ihr noch als unterwegs gilt, schickt sie dem neuen
    // Handy noch einmal, und in der Sicherung zaehlt es dann nicht als neu.
    expect(
        await Nutzer.warteBis(() =>
            anna.statusEreignisse.where((s) => s.status == MessageStatus.delivered).length >= 2),
        isTrue);
    await bob.core.markRead(anna.core.myId);
    final sicherung = await bob.core.erstelleSicherung();

    final neu = await neuesHandy();
    // Anna schreibt dem neuen Handy, bevor jemand die Datei gefunden hat.
    anna.core.ablageFuerTest.setzeGeraeteGeprueft(bob.core.myId, 0);
    await anna.core.sendMessage(neu.core.myId, 'schon auf dem neuen');
    expect(
        await Nutzer.warteBis(() => neu.eingang.isNotEmpty,
            frist: const Duration(seconds: 45)),
        isTrue);
    expect((await neu.core.getContacts()).single.state,
        ContactState.incomingPending);

    expect(await neu.core.spieleSicherungEin(sicherung), 2);
    expect(await bei(neu, anna), ['alt eins', 'alt zwei', 'schon auf dem neuen']);
    expect(await neu.core.ungelesenJeChat(), {anna.core.myId: 1});
    expect((await neu.core.getContacts()).single.state, ContactState.active,
        reason: 'in der Sicherung ist sie laengst angenommen');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
