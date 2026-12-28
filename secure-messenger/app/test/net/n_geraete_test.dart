// n_geraete_test.dart — "Alles Neue erscheint auf beiden", gegen den echten
// Relay und OHNE dass jemand zwischendurch neu verbindet.
//
// Paket "geraete" (22.12.2026), Bericht t10-geraete Funde 1, 2, 5, 6, 7, 8.
// Echter Kern, echte Datenbank je Geraet, echter relay_server.py.
//
// ZWEI MINUTEN FUER EINEN GANZEN FALL. Rot wird ein Fall, wenn etwas [wartet]
// 25 Sekunden lang nicht ankommt, und dann steht da, was. Mit den gewoehnlichen
// 30 Sekunden um das Ganze ging die aeussere Uhr zuerst: am 27.12.2026 stand
// der Rechner bei GitHub zwoelf Sekunden still (auch die Datei daneben), und
// der letzte Schritt bekam noch drei.
@Timeout(Duration(minutes: 2))
library;

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/geraeteliste.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/geraete_koppeln.dart';
import '../support/nutzer.dart';
import '../support/relay_process.dart';

void main() {
  Relay? relay;
  late Directory tmp;
  var n = 0;

  setUpAll(() async => relay = await Relay.starten());
  tearDownAll(() async => relay?.beenden());

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('bitdm_n_geraete');
    if (relay == null) markTestSkipped('relay_server.py liess sich nicht starten');
  });
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Nutzer nutzer(String name) {
    final x = Nutzer(name, '${tmp.path}/${name}_${n++}.db', relay!.uri);
    addTearDown(x.aufraeumen);
    return x;
  }

  late Nutzer anna, handy, laptop;
  late List<String> woerter;
  late String bob;

  Future<Nutzer> neuerKontakt(String name) async {
    final x = nutzer(name);
    await x.starten();
    await x.core.createIdentity();
    await x.core.connect();
    return x;
  }

  /// Anna und Bobs Handy kennen sich; der Laptop hat noch nichts.
  Future<void> aufbau() async {
    anna = await neuerKontakt('anna');
    handy = nutzer('bob-handy');
    await handy.starten();
    woerter = await handy.core.createIdentity();
    bob = handy.core.myId;
    await handy.core.connect();
    await anna.core.addContact(bob, displayName: 'Bob');
    expect(await Nutzer.warteBis(() => handy.kontaktEreignisse.isNotEmpty), isTrue);
    await handy.core.acceptRequest(anna.core.myId);
    expect(
        await Nutzer.warteBis(() => anna.kontaktEreignisse
            .any((e) => e.type == ContactEventType.requestAccepted)),
        isTrue);
  }

  /// Ein weiteres Geraet mit Bobs Woertern, noch ohne Bestaetigung.
  Future<Nutzer> bobsGeraet(String name) async {
    final x = nutzer(name);
    await x.starten();
    expect(await x.core.restoreIdentity(woerter), bob);
    await x.core.connect();
    expect(x.core.geraeteStand, ListenStand.beitrittNoetig);
    return x;
  }

  Future<bool> wartet(Future<bool> Function() frage,
      {Duration frist = const Duration(seconds: 25)}) async {
    final ende = DateTime.now().add(frist);
    while (DateTime.now().isBefore(ende)) {
      try {
        if (await frage()) return true;
      } on MessengerException {
        // Den Chat gibt es dort noch nicht.
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return false;
  }

  Future<bool> hat(Nutzer x, String chat, String text) => wartet(() async =>
      (await x.core.getMessages(chat)).any((m) => m.text == text));

  Future<Contact?> kontakt(Nutzer x, String id) async =>
      (await x.core.getContacts()).where((k) => k.id == id).firstOrNull;

  Future<Gruppe?> gruppe(Nutzer x, String id) async =>
      (await x.core.getGruppen()).where((g) => g.id == id).firstOrNull;

  group('gleich nach dem Koppeln', () {
    test('was im Augenblick der Aufnahme geschrieben wird, kommt am neuen '
        'Geraet an — ohne neu zu verbinden', () async {
      await aufbau();
      laptop = await bobsGeraet('bob-laptop');
      final notizen = await handy.core.oeffneNotizen();
      final g = await handy.core.legeGruppeAn('Garten', [anna.core.myId]);

      final code = await handy.core.starteHinzufuegen();
      await laptop.core.trittBei(code);
      // DER FRUEHESTE AUGENBLICK: das Handy hat den Laptop eben in die Liste
      // geschrieben, der Laptop hat sich noch nicht angemeldet.
      expect(await Nutzer.warteBis(() => handy.core.zuletztHinzugefuegt != null),
          isTrue);
      final m = await handy.core.sendMessage(anna.core.myId, 'sofort danach');
      await handy.core.sendMessage(notizen, 'eine Notiz');
      await handy.core.sendMessage(g.id, 'in die Gruppe');
      await handy.core.reagiere(anna.core.myId, m.id, '👍');

      expect(await hat(laptop, anna.core.myId, 'sofort danach'), isTrue);
      expect(await hat(laptop, bob, 'eine Notiz'), isTrue);
      expect(await hat(laptop, g.id, 'in die Gruppe'), isTrue);
      expect(
          await wartet(() async =>
              (await laptop.core.getReaktionen(anna.core.myId))[m.id]
                  ?.isNotEmpty ??
              false),
          isTrue,
          reason: 'auch die Steuernachrichten warten auf das neue Geraet');
      // Und in die andere Richtung.
      await laptop.core.sendMessage(anna.core.myId, 'vom Laptop');
      expect(await hat(handy, anna.core.myId, 'vom Laptop'), isTrue);
      expect(await hat(anna, bob, 'vom Laptop'), isTrue);
    });

    test('Kontakte mit Namen, offene Anfragen und Gruppen von vorher kommen mit',
        () async {
      await aufbau();
      final carl = await neuerKontakt('carl');
      final dora = await neuerKontakt('dora');
      final egon = await neuerKontakt('egon');
      await handy.core.setzeSpitzname(anna.core.myId, 'Oma Anna');
      await handy.core.setzeChatFrist(anna.core.myId, const Duration(days: 1));
      // Dora wartet auf Bobs Antwort, Carl auf Bobs Frage, Egon ist blockiert.
      await dora.core.addContact(bob);
      expect(
          await wartet(() async => await kontakt(handy, dora.core.myId) != null),
          isTrue);
      await handy.core.addContact(carl.core.myId, displayName: 'Carl');
      await handy.core.blockiere(egon.core.myId);
      final vonAnna = await anna.core.legeGruppeAn('Chor', [bob]);
      final vonBob = await handy.core.legeGruppeAn('Garten', [anna.core.myId]);
      expect(await wartet(() async => await gruppe(handy, vonAnna.id) != null),
          isTrue);

      laptop = await bobsGeraet('bob-laptop');
      await koppele(handy, laptop);

      expect(
          await wartet(() async =>
              await gruppe(laptop, vonAnna.id) != null &&
              await gruppe(laptop, vonBob.id) != null),
          isTrue,
          reason: 'die Gruppen von vor dem Koppeln fehlen');
      final a = await kontakt(laptop, anna.core.myId);
      expect(a?.state, ContactState.active);
      expect(a?.displayName, 'Oma Anna');
      expect(a?.fristSekunden, 86400);
      final c = await kontakt(laptop, carl.core.myId);
      expect(c?.state, ContactState.outgoingPending);
      expect(c?.displayName, 'Carl');
      expect((await kontakt(laptop, dora.core.myId))?.state,
          ContactState.incomingPending);
      expect((await laptop.core.getBlockierte()).single.adresse, egon.core.myId);

      // Und die Gruppen leben: Anna schreibt, der Laptop liest und antwortet.
      await anna.core.sendMessage(vonAnna.id, 'Probe um acht');
      expect(await hat(laptop, vonAnna.id, 'Probe um acht'), isTrue);
      await laptop.core.sendMessage(vonAnna.id, 'bin dabei');
      expect(await hat(anna, vonAnna.id, 'bin dabei'), isTrue);
      expect(await hat(handy, vonAnna.id, 'bin dabei'), isTrue);
    });

    test('drei Geraete: der Laptop nimmt das Tablet auf, und auch das Handy '
        'schreibt ihm', () async {
      await aufbau();
      laptop = await bobsGeraet('bob-laptop');
      await koppele(handy, laptop);
      final tablet = await bobsGeraet('bob-tablet');
      await koppele(laptop, tablet);
      await handy.core.sendMessage(anna.core.myId, 'an alle dreie');
      expect(await hat(laptop, anna.core.myId, 'an alle dreie'), isTrue);
      expect(await hat(tablet, anna.core.myId, 'an alle dreie'), isTrue);
      await tablet.core.sendMessage(anna.core.myId, 'vom Tablet');
      expect(await hat(handy, anna.core.myId, 'vom Tablet'), isTrue);
      expect(await hat(laptop, anna.core.myId, 'vom Tablet'), isTrue);
    });
  });

  group('auf einem erledigt, auf allen erledigt', () {
    Future<void> zuZweit() async {
      await aufbau();
      laptop = await bobsGeraet('bob-laptop');
      await koppele(handy, laptop);
      expect(
          await wartet(
              () async => await kontakt(laptop, anna.core.myId) != null),
          isTrue);
    }

    Future<int> ungelesen(Nutzer x, String chat) async =>
        (await x.core.ungelesenJeChat())[chat] ?? 0;

    test('eine angenommene und eine abgelehnte Anfrage', () async {
      await zuZweit();
      final carl = await neuerKontakt('carl');
      final dora = await neuerKontakt('dora');
      await carl.core.addContact(bob);
      await dora.core.addContact(bob);
      for (final x in [handy, laptop]) {
        for (final wer in [carl, dora]) {
          expect(
              await wartet(() async =>
                  (await kontakt(x, wer.core.myId))?.state ==
                  ContactState.incomingPending),
              isTrue);
        }
      }
      laptop.kontaktEreignisse.clear();
      await handy.core.declineRequest(dora.core.myId);
      await handy.core.acceptRequest(carl.core.myId);
      expect(
          await wartet(
              () async => await kontakt(laptop, dora.core.myId) == null),
          isTrue,
          reason: 'die abgelehnte Anfrage steht am Laptop noch da');
      expect(
          await wartet(() async =>
              (await kontakt(laptop, carl.core.myId))?.state ==
              ContactState.active),
          isTrue);
      expect(
          await Nutzer.warteBis(() => laptop.kontaktEreignisse.any((e) =>
              e.contactId == carl.core.myId &&
              e.type == ContactEventType.requestAccepted)),
          isTrue,
          reason: 'ohne Ereignis bleibt die Karte bis zum Neustart stehen');
    });

    test('blockieren gilt auf beiden, der Verlauf nebenan bleibt', () async {
      await zuZweit();
      await anna.core.sendMessage(bob, 'vorher');
      expect(await hat(laptop, anna.core.myId, 'vorher'), isTrue);
      await handy.core.blockiere(anna.core.myId);
      expect(
          await wartet(
              () async => (await laptop.core.getBlockierte()).isNotEmpty),
          isTrue);
      expect((await laptop.core.getMessages(anna.core.myId)).single.text,
          'vorher',
          reason: 'KEIN GERAET LOESCHT EINEM ANDEREN DEN VERLAUF');
      await anna.core.sendMessage(bob, 'hinterher');
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(await laptop.core.getMessages(anna.core.myId), hasLength(1));

      await laptop.core.hebeBlockierungAuf(anna.core.myId);
      expect(
          await wartet(
              () async => (await handy.core.getBlockierte()).isEmpty),
          isTrue);
      expect((await kontakt(handy, anna.core.myId))?.state, ContactState.active,
          reason: 'sonst meldet sich Anna am Handy als Fremde');
    });

    test('WAS IN EINER BLOCKADE KAM, erscheint auch auf einem spaeter '
        'gekoppelten Geraet nicht', () async {
      await aufbau();
      final a = anna.core.myId;
      await handy.core.blockiere(a);
      await anna.core.sendMessage(bob, 'waehrend der Sperre');
      await Future<void>.delayed(const Duration(seconds: 1));
      await handy.core.hebeBlockierungAuf(a);
      await handy.core.addContact(a, displayName: 'Anna');
      expect(
          await wartet(() async =>
              (await kontakt(handy, a))?.state == ContactState.active),
          isTrue);

      laptop = await bobsGeraet('bob-laptop');
      await koppele(handy, laptop);
      expect(await wartet(() async => await kontakt(laptop, a) != null), isTrue);
      // GEGENPROBE: danach Geschriebenes kommt auf beiden an. Es geht nach dem
      // Nachgereichten hinaus; ist es da, waere das andere auch da.
      await anna.core.sendMessage(bob, 'danach');
      expect(await hat(laptop, a, 'danach'), isTrue);
      expect(await hat(handy, a, 'danach'), isTrue);
      await Future<void>.delayed(const Duration(seconds: 3));
      for (final x in [laptop, handy]) {
        expect((await x.core.getMessages(a)).map((m) => m.text),
            isNot(contains('waehrend der Sperre')),
            reason: x.name);
      }
      expect(
          (await anna.core.getMessages(bob))
              .firstWhere((m) => m.text == 'waehrend der Sperre')
              .status,
          MessageStatus.sent,
          reason: 'sie erfuehre sonst, dass es gelesen wurde');
    });

    test('gelesen, Name, Frist und Anheften', () async {
      await zuZweit();
      final a = anna.core.myId;
      await anna.core.sendMessage(bob, 'eins');
      await anna.core.sendMessage(bob, 'zwei');
      expect(await wartet(() async => await ungelesen(laptop, a) == 2), isTrue);
      expect(await wartet(() async => await ungelesen(handy, a) == 2), isTrue);
      await handy.core.markRead(a);
      expect(await wartet(() async => await ungelesen(laptop, a) == 0), isTrue,
          reason: 'am Handy gelesen, am Laptop weiter als neu gezaehlt');
      // GEGENPROBE: was danach kommt, ist auf beiden neu.
      await anna.core.sendMessage(bob, 'drei');
      expect(await wartet(() async => await ungelesen(laptop, a) == 1), isTrue);

      await laptop.core.setzeSpitzname(a, 'Oma Anna');
      await laptop.core.setzeChatFrist(a, const Duration(hours: 1));
      await laptop.core.setzeOrdnung(a, angeheftet: true, stumm: true);
      expect(
          await wartet(() async {
            final k = await kontakt(handy, a);
            return k?.displayName == 'Oma Anna' &&
                k?.fristSekunden == 3600 &&
                (k?.angeheftet ?? false);
          }),
          isTrue);
      expect((await kontakt(handy, a))!.stumm, isFalse,
          reason: 'stumm bleibt je Geraet');
    });
  });

  // ═══════════════════════ Eines der Geraete war aus (Gegenpruefung, 22.12.2026)
  group('ein Geraet war aus', () {
    Future<void> zuZweit() async {
      await aufbau();
      laptop = await bobsGeraet('bob-laptop');
      await koppele(handy, laptop);
      expect(
          await wartet(
              () async => await kontakt(laptop, anna.core.myId) != null),
          isTrue);
    }

    test('eine Anfrage, die inzwischen abgelehnt ist, steht dort nicht wieder '
        'auf', () async {
      await zuZweit();
      await laptop.core.disconnect();
      final carl = await neuerKontakt('carl');
      final c = carl.core.myId;
      await carl.core.addContact(bob);
      expect(await wartet(() async => await kontakt(handy, c) != null), isTrue);
      await handy.core.declineRequest(c);
      await Future<void>.delayed(const Duration(seconds: 1));

      // Erst jetzt geht der Laptop an und bekommt beides auf einmal.
      laptop.kontaktEreignisse.clear();
      await laptop.core.connect();
      await anna.core.sendMessage(bob, 'danach');
      expect(await hat(laptop, anna.core.myId, 'danach'), isTrue);
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(await kontakt(laptop, c), isNull,
          reason: 'am Handy abgelehnt, am Laptop steht die Karte noch da');

      // GEGENPROBE: fragt Carl danach noch einmal, ist das eine neue Anfrage.
      await carl.core.removeContact(bob);
      await carl.core.addContact(bob);
      expect(await wartet(() async => await kontakt(laptop, c) != null), isTrue);
      expect(await wartet(() async => await kontakt(handy, c) != null), isTrue);
    });

    test('ein Name dort und ein Anheften hier heben einander nicht auf',
        () async {
      await zuZweit();
      final a = anna.core.myId;
      await handy.core.disconnect();
      await laptop.core.disconnect();
      await handy.core.setzeSpitzname(a, 'Oma Anna');
      await laptop.core.setzeOrdnung(a, angeheftet: true);
      await handy.core.connect();
      await laptop.core.connect();
      Future<bool> beides(Nutzer x) => wartet(() async {
            final k = await kontakt(x, a);
            return k?.displayName == 'Oma Anna' && (k?.angeheftet ?? false);
          });
      expect(await beides(laptop), isTrue, reason: 'am Laptop fehlt etwas');
      expect(await beides(handy), isTrue, reason: 'am Handy fehlt etwas');
      await Future<void>.delayed(const Duration(seconds: 2));
      expect((await kontakt(handy, a))?.displayName, 'Oma Anna');
      expect((await kontakt(laptop, a))?.angeheftet, isTrue);
    });

    test('eine alte Aenderung, die liegen blieb, ueberschreibt keine neuere',
        () async {
      await zuZweit();
      final a = anna.core.myId;
      await handy.core.disconnect();
      await handy.core.setzeSpitzname(a, 'alt');
      await handy.core.blockiere(a);
      await handy.core.hebeBlockierungAuf(a);
      await handy.core.blockiere(a);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      // Am Laptop geschieht dasselbe SPAETER und anders.
      await laptop.core.setzeSpitzname(a, 'neu');
      await laptop.core.blockiere(a);
      await laptop.core.hebeBlockierungAuf(a);
      await handy.core.connect();
      expect(
          await wartet(
              () async => (await handy.core.getBlockierte()).isEmpty),
          isTrue,
          reason: 'der Laptop hat zuletzt aufgehoben');
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(await laptop.core.getBlockierte(), isEmpty,
          reason: 'eine laengst aufgehobene Sperre griffe still wieder');
      expect(await handy.core.getBlockierte(), isEmpty);
    });

    test('wer nebenan blockiert ist, bekommt auch von hier nichts mehr: keine '
        'geplante Nachricht, kein "gelesen"', () async {
      await zuZweit();
      final a = anna.core.myId;
      final m = await anna.core.sendMessage(bob, 'liest du das?');
      expect(await hat(handy, a, 'liest du das?'), isTrue);
      await handy.core.sendMessage(a, 'geplant',
          um: DateTime.now().add(const Duration(seconds: 5)));
      await laptop.core.blockiere(a);
      expect(
          await wartet(
              () async => (await handy.core.getBlockierte()).isNotEmpty),
          isTrue);
      await handy.core.markRead(a);
      await Future<void>.delayed(const Duration(seconds: 8));
      final beiAnna = await anna.core.getMessages(bob);
      expect(beiAnna.map((x) => x.text), isNot(contains('geplant')));
      expect(beiAnna.firstWhere((x) => x.id == m.id).status,
          isNot(MessageStatus.read));
    });

    test('gelesen und gleich weggelegt: der andere erfaehrt es trotzdem',
        () async {
      await zuZweit();
      final a = anna.core.myId;
      await anna.core.sendMessage(bob, 'kurz geguckt');
      Future<bool> offen(Nutzer x, int n) => wartet(
          () async => ((await x.core.ungelesenJeChat())[a] ?? 0) == n);
      expect(await offen(handy, 1), isTrue);
      expect(await offen(laptop, 1), isTrue);
      await handy.core.markRead(a);
      await handy.neustart();
      await handy.core.connect();
      expect(await offen(laptop, 0), isTrue);
    });

    test('das neue Geraet wird beim Warten geschlossen: der Code gilt weiter, '
        'und die Kontakte kommen mit', () async {
      await aufbau();
      await handy.core.setzeSpitzname(anna.core.myId, 'Oma Anna');
      laptop = await bobsGeraet('bob-laptop');
      final code = await handy.core.starteHinzufuegen();
      // Das Handy ist kurz ohne Netz und sieht die Anfrage noch nicht.
      await handy.core.disconnect();
      await laptop.core.trittBei(code);
      await laptop.neustart();
      await laptop.core.connect();
      expect(
          await Nutzer.warteBis(() =>
              laptop.core.geraeteStand == ListenStand.wartetAufBestaetigung),
          isTrue,
          reason: 'die Anfrage liegt noch beim Relay, also wartet es weiter');
      await handy.core.connect();
      expect(
          await Nutzer.warteBis(
              () => laptop.core.geraeteStand == ListenStand.mitglied),
          isTrue);
      expect(
          await wartet(() async =>
              (await kontakt(laptop, anna.core.myId))?.displayName ==
              'Oma Anna'),
          isTrue);
    });

    test('NACH "ABBRECHEN" WARTET DAS NEUE GERAET NICHT WIEDER, auch nicht nach einem '
        'Neustart, und ein neuer Code geht', () async {
      await aufbau();
      laptop = await bobsGeraet('bob-laptop');
      await laptop.core.connect();
      // Ein echter Code, aber nicht der des Handys.
      await laptop.core.trittBei(Beitrittscode.zeige(Beitrittscode.neu()));
      expect(laptop.core.geraeteStand, ListenStand.wartetAufBestaetigung);
      laptop.core.brichBeitrittAb();
      for (var i = 0; i < 2; i++) {
        await laptop.neustart();
        await laptop.core.connect();
        await Future<void>.delayed(const Duration(seconds: 2));
        expect(laptop.core.geraeteStand, ListenStand.beitrittNoetig,
            reason: 'der Kreisel drehte sich wieder, das Eingabefeld war weg');
      }
      final code = await handy.core.starteHinzufuegen();
      await laptop.core.trittBei(code);
      expect(
          await Nutzer.warteBis(
              () => laptop.core.geraeteStand == ListenStand.mitglied),
          isTrue);
    });

    test('aufgenommen, waehrend das neue Geraet zu war: die Kontakte kommen '
        'mit', () async {
      await aufbau();
      laptop = await bobsGeraet('bob-laptop');
      final code = await handy.core.starteHinzufuegen();
      await handy.core.disconnect();
      await laptop.core.trittBei(code);
      await laptop.neustart();
      await handy.core.connect();
      expect(await Nutzer.warteBis(() => handy.core.zuletztHinzugefuegt != null),
          isTrue);
      await laptop.core.connect();
      expect(laptop.core.geraeteStand, ListenStand.mitglied);
      expect(
          await wartet(
              () async => await kontakt(laptop, anna.core.myId) != null),
          isTrue);
    });

    test('ein Geraet, das wiederkommt, weiss vom Austritt aus einer Gruppe',
        () async {
      await zuZweit();
      final g = await anna.core.legeGruppeAn('Chor', [bob]);
      final carl = await neuerKontakt('carl');
      await carl.core.addContact(anna.core.myId);
      expect(
          await wartet(
              () async => await kontakt(anna, carl.core.myId) != null),
          isTrue);
      await anna.core.acceptRequest(carl.core.myId);
      await anna.core.fuegeZuGruppeHinzu(g.id, [carl.core.myId]);
      for (final x in [handy, laptop]) {
        expect(
            await wartet(() async =>
                (await gruppe(x, g.id))?.mitglieder.length == 3),
            isTrue);
      }
      await handy.core.meldeGeraetAb(laptop.core.geraetId);
      expect(
          await Nutzer.warteBis(
              () => laptop.core.geraeteStand == ListenStand.abgemeldet),
          isTrue);
      await handy.core.verlasseGruppe(g.id);
      expect(await laptop.core.restoreIdentity(woerter), bob);
      await laptop.core.connect();
      await koppele(handy, laptop);
      expect(
          await wartet(
              () async => (await gruppe(laptop, g.id))?.verlassen ?? false),
          isTrue,
          reason: 'der Laptop schriebe sonst in eine Gruppe, in der er nicht '
              'mehr ist');
    });
  });

  group('der Code und ein unerwartetes Geraet', () {
    test('ein falscher Code meldet sich am alten Geraet, der richtige gilt '
        'weiter', () async {
      await aufbau();
      final code = await handy.core.starteHinzufuegen();
      // Das Geraet stellt sich vor, waehrend der Code offen ist: kein Versuch.
      laptop = await bobsGeraet('bob-laptop');
      await Future<void>.delayed(const Duration(seconds: 5));
      expect(handy.core.falscheCodes, 0);
      expect(handy.core.neuesGeraetDa, isFalse,
          reason: 'wer den Code zeigt, erwartet das Geraet');
      expect(handy.core.beitrittscodeBis, isNotNull);

      await laptop.core.trittBei(Beitrittscode.zeige(Beitrittscode.neu()));
      expect(await Nutzer.warteBis(() => handy.core.falscheCodes == 1), isTrue);
      await Future<void>.delayed(const Duration(seconds: 3));
      expect(handy.core.falscheCodes, 1, reason: 'einer, nicht einer je Takt');

      laptop.core.brichBeitrittAb();
      await laptop.core.trittBei(code);
      expect(
          await Nutzer.warteBis(
              () => laptop.core.geraeteStand == ListenStand.mitglied),
          isTrue);
      await handy.core.starteHinzufuegen();
      expect(handy.core.falscheCodes, 0, reason: 'neuer Code, neue Zaehlung');
      handy.core.beendeHinzufuegen();
    });

    test('DAS FENSTER MIT DEM CODE IST ZU: das neue Geraet erfaehrt es gleich, ein '
        'drittes fragt nicht nach, und ein neuer Code geht', () async {
      await aufbau();
      final tablet = await bobsGeraet('bob-tablet');
      await tablet.core.trittBei(await handy.core.starteHinzufuegen());
      expect(
          await Nutzer.warteBis(
              () => tablet.core.geraeteStand == ListenStand.mitglied),
          isTrue);
      laptop = await bobsGeraet('bob-laptop');
      expect(await Nutzer.warteBis(() => tablet.core.neuesGeraetDa), isTrue);
      tablet.core.vergissNeuesGeraet();

      final code = await handy.core.starteHinzufuegen();
      // Das Tablet zeigt gerade selbst einen Code; die Absage ist dort kein Versuch.
      await tablet.core.starteHinzufuegen();
      handy.core.beendeHinzufuegen();
      final uhr = Stopwatch()..start();
      await laptop.core.trittBei(code);
      expect(
          await Nutzer.warteBis(
              () => laptop.core.geraeteStand == ListenStand.beitrittNoetig),
          isTrue,
          reason: 'es wartete auf eine Antwort, die nicht kommen konnte');
      expect(uhr.elapsed, lessThan(const Duration(seconds: 10)));
      expect(laptop.core.beitrittscodeIstZu, isTrue);
      await Future<void>.delayed(const Duration(seconds: 3));
      expect(tablet.core.falscheCodes, lessThanOrEqualTo(1),
          reason: 'hoechstens der Versuch des Laptops, nicht die Absage');
      tablet.core.beendeHinzufuegen();
      expect(tablet.core.neuesGeraetDa, isFalse);

      // Ein falscher Code bleibt ohne Antwort.
      await laptop.core.trittBei(Beitrittscode.zeige(Beitrittscode.neu()));
      expect(laptop.core.beitrittscodeIstZu, isFalse);
      await Future<void>.delayed(const Duration(seconds: 6));
      expect(laptop.core.geraeteStand, ListenStand.wartetAufBestaetigung);
      laptop.core.brichBeitrittAb();

      await laptop.core.trittBei(await handy.core.starteHinzufuegen());
      expect(
          await Nutzer.warteBis(
              () => laptop.core.geraeteStand == ListenStand.mitglied),
          isTrue);
    });

    test('gibt jemand anderswo die zwoelf Woerter ein, fragt das alte Geraet',
        () async {
      await aufbau();
      expect(handy.core.neuesGeraetDa, isFalse);
      laptop = await bobsGeraet('bob-laptop');
      expect(await Nutzer.warteBis(() => handy.core.neuesGeraetDa), isTrue);
      handy.core.vergissNeuesGeraet();
      expect(handy.core.neuesGeraetDa, isFalse);
      await handy.core.disconnect();
      await handy.core.connect();
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(handy.core.neuesGeraetDa, isFalse,
          reason: 'beantwortet ist beantwortet');
      // Und war es doch der Besitzer, geht das Koppeln wie immer.
      await koppele(handy, laptop);

      // Ein eigener Name, und beide kennen ihn.
      await handy.core.benenneGeraet(laptop.core.geraetId, ' Wohnzimmer ');
      String? name(Nutzer x) => x.core.eigeneGeraete
          .where((g) => g.id == laptop.core.geraetId)
          .single
          .eigenerName;
      expect(name(handy), 'Wohnzimmer');
      expect(await Nutzer.warteBis(() => name(laptop) == 'Wohnzimmer'), isTrue);
    });

    test('hat ein ANDERES Geraet das neue aufgenommen, fragt dieses nicht '
        'weiter', () async {
      await aufbau();
      laptop = await bobsGeraet('bob-laptop');
      await koppele(handy, laptop);
      final tablet = await bobsGeraet('bob-tablet');
      expect(await Nutzer.warteBis(() => handy.core.neuesGeraetDa), isTrue);
      expect(await Nutzer.warteBis(() => laptop.core.neuesGeraetDa), isTrue);
      await koppele(laptop, tablet);
      expect(
          await Nutzer.warteBis(() => handy.core.eigeneGeraete.length == 3),
          isTrue);
      expect(handy.core.neuesGeraetDa, isFalse,
          reason: 'das Handy fragt weiter nach einem Geraet, das laengst '
              'bestaetigt ist');
    });

    test('selbst nicht (mehr) in der Liste: keine Frage nach anderen', () async {
      await aufbau();
      laptop = await bobsGeraet('bob-laptop');
      expect(await Nutzer.warteBis(() => handy.core.neuesGeraetDa), isTrue);
      expect(handy.core.geraeteStand, ListenStand.mitglied);
      expect(laptop.core.geraeteStand, isNot(ListenStand.mitglied));
      expect(laptop.core.neuesGeraetDa, isFalse);
    });

    test('nach "Alles loeschen" fragt eine neue Identitaet nicht nach dem '
        'fremden Geraet der alten', () async {
      await aufbau();
      laptop = await bobsGeraet('bob-laptop');
      expect(await Nutzer.warteBis(() => handy.core.neuesGeraetDa), isTrue);
      await handy.core.wipeEverything();
      expect(handy.core.neuesGeraetDa, isFalse);
    });
  });
}
