// nicht_angekommen_test.dart — nach vierzehn Tagen wirft der Relay eine
// Nachricht weg, die niemand abgeholt hat. Bis 22.12.2026 blieb sie beim
// Absender fuer immer auf "gesendet". Jetzt weiss die App, seit wann sie beim
// Relay liegt, und kann sie noch einmal schicken.

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/relay_attrappe.dart';

void main() {
  final jetzt = DateTime.utc(2027, 1, 20, 12);

  group('Wann die App es behaupten darf', () {
    Message m({
      DateTime? seit,
      MessageStatus status = MessageStatus.sent,
      bool eigene = true,
      bool widerrufen = false,
    }) =>
        Message(
            id: 'm',
            chatId: 'c',
            senderId: 's',
            text: 'x',
            isMine: eigene,
            timestamp: DateTime.utc(2026),
            status: status,
            beimRelaySeit: seit,
            widerrufen: widerrufen);
    DateTime vor(int tage) => jetzt.subtract(Duration(days: tage));

    test('erst nach vierzehn Tagen und der Stunde bis zum Aufraeumen', () {
      expect(m(seit: vor(15)).nichtAngekommen(jetzt), isTrue);
      expect(m(seit: vor(13)).nichtAngekommen(jetzt), isFalse);
      expect(
          m(seit: jetzt.subtract(const Duration(days: 14, minutes: 30)))
              .nichtAngekommen(jetzt),
          isFalse,
          reason: 'der Relay raeumt stuendlich — sie kann noch ankommen');
    });

    test('nicht, wo sie es nicht weiss oder es nicht stimmt', () {
      // Kopie vom anderen Geraet, aus einer Sicherung, von vor dem Update.
      expect(m().nichtAngekommen(jetzt), isFalse);
      expect(m(seit: vor(15), status: MessageStatus.delivered)
          .nichtAngekommen(jetzt), isFalse);
      expect(m(seit: vor(15), status: MessageStatus.read)
          .nichtAngekommen(jetzt), isFalse);
      expect(m(seit: vor(15), status: MessageStatus.sending)
          .nichtAngekommen(jetzt), isFalse, reason: 'die haengt noch hier');
      expect(m(seit: vor(15), eigene: false).nichtAngekommen(jetzt), isFalse);
      expect(m(seit: vor(15), widerrufen: true).nichtAngekommen(jetzt), isFalse);
    });

    test('WIEDER UNTERWEGS heisst: die Frist faengt von vorn an', () {
      final n = m(seit: vor(15))
          .copyWith(status: MessageStatus.sending)
          .copyWith(status: MessageStatus.sent);
      expect(n.nichtAngekommen(jetzt), isFalse);
    });
  });

  group('Der Kern', () {
    late Directory ordner;
    late Relaylage lage;
    late RealMessengerCore kern;

    Future<bool> warteBis(bool Function() fertig,
        {Duration frist = const Duration(seconds: 8)}) async {
      final ende = DateTime.now().add(frist);
      while (!fertig() && DateTime.now().isBefore(ende)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      return fertig();
    }

    setUp(() async {
      ordner = await Directory.systemTemp.createTemp('bitdm-nicht-da');
      lage = Relaylage();
      kern = RealMessengerCore(
        secretStore: SpeicherImKopf(),
        databasePath: '${ordner.path}${Platform.pathSeparator}t.db',
        relayUri: Uri.parse('http://127.0.0.1:1'),
        relayFactory: (uri, id) {
          final r = RelayAttrappe(id, lage);
          lage.gebaut.add(r);
          return r;
        },
      );
      await kern.initialize();
      await kern.createIdentity();
    });

    tearDown(() async {
      await kern.dispose();
      try {
        await ordner.delete(recursive: true);
      } catch (_) {}
    });

    Message nachricht(String chat, String id) =>
        kern.ablageFuerTest.nachricht(chat, kern.myId, id)!;
    int zahl(String an) => lage.gesendet.where((g) => g.an == an).length;

    /// Als laege sie schon [tage] Tage beim Relay.
    void altere(String id, int tage) => kern.datenbankFuerTest.transaction(
        (raw) => raw.execute(
                'UPDATE messages SET schon_beim_relay = ? WHERE id = ?', [
              DateTime.now()
                  .toUtc()
                  .subtract(Duration(days: tage))
                  .millisecondsSinceEpoch,
              id
            ]));

    Future<void> verbinde(List<Fremder> andere) async {
      lage.buendel = (wen) {
        for (final f in andere) {
          if (f.adresse == wen) return f.karte();
        }
        return const {};
      };
      await kern.connect();
      for (final f in andere) {
        kern.ablageFuerTest.speichereKontakt(Contact(
            id: f.adresse,
            addedAt: DateTime.now().toUtc(),
            state: ContactState.active));
      }
    }

    test('MERKT SICH, seit wann sie beim Relay liegt, und schickt sie auf '
        'Wunsch noch einmal', () async {
      final bob = await Fremder.mitGeraeten([1]);
      await verbinde([bob]);
      final id = (await kern.sendMessage(bob.adresse, 'hallo')).id;
      expect(
          await warteBis(
              () => nachricht(bob.adresse, id).status == MessageStatus.sent),
          isTrue);
      expect(nachricht(bob.adresse, id).beimRelaySeit, isNotNull);
      expect(nachricht(bob.adresse, id).nichtAngekommen(DateTime.now()), isFalse);

      altere(id, 15);
      expect(nachricht(bob.adresse, id).nichtAngekommen(DateTime.now()), isTrue);

      expect(await kern.sendeNochmal(bob.adresse, id), isTrue);
      expect(
          await warteBis(
              () => nachricht(bob.adresse, id).status == MessageStatus.sent),
          isTrue);
      expect(zahl(bob.adresse), 2);
      expect(nachricht(bob.adresse, id).nichtAngekommen(DateTime.now()), isFalse,
          reason: 'die Frist beginnt mit dem neuen Versand');
      expect((await kern.getMessages(bob.adresse)), hasLength(1),
          reason: 'dieselbe Nachricht, keine zweite');
    });

    test('OHNE VERBINDUNG wartet sie wie jede andere', () async {
      final bob = await Fremder.mitGeraeten([1]);
      await verbinde([bob]);
      final id = (await kern.sendMessage(bob.adresse, 'hallo')).id;
      await warteBis(
          () => nachricht(bob.adresse, id).status == MessageStatus.sent);
      altere(id, 15);
      await kern.disconnect();
      expect(await kern.sendeNochmal(bob.adresse, id), isTrue);
      expect(nachricht(bob.adresse, id).status, MessageStatus.sending);
      await kern.connect();
      expect(
          await warteBis(
              () => nachricht(bob.adresse, id).status == MessageStatus.sent),
          isTrue);
      expect(zahl(bob.adresse), 2);
    });

    test('WAS ANGEKOMMEN IST, geht nicht noch einmal hinaus', () async {
      final bob = await Fremder.mitGeraeten([1]);
      await verbinde([bob]);
      final id = (await kern.sendMessage(bob.adresse, 'hallo')).id;
      await warteBis(
          () => nachricht(bob.adresse, id).status == MessageStatus.sent);
      kern.ablageFuerTest
          .setzeStatus(bob.adresse, kern.myId, id, MessageStatus.delivered);
      expect(await kern.sendeNochmal(bob.adresse, id), isFalse);
      expect(nachricht(bob.adresse, id).status, MessageStatus.delivered);
      expect(await kern.sendeNochmal(bob.adresse, 'gibt-es-nicht'), isFalse);
    });

    test('DER ALTE VERMERK OHNE ZEIT (bis 2.2.0) sagt nichts', () async {
      final bob = await Fremder.mitGeraeten([1]);
      await verbinde([bob]);
      final id = (await kern.sendMessage(bob.adresse, 'hallo')).id;
      await warteBis(
          () => nachricht(bob.adresse, id).status == MessageStatus.sent);
      kern.datenbankFuerTest.transaction((raw) => raw.execute(
          'UPDATE messages SET schon_beim_relay = 1 WHERE id = ?', [id]));
      expect(nachricht(bob.adresse, id).schonBeimRelay, isTrue);
      expect(nachricht(bob.adresse, id).beimRelaySeit, isNull);
      expect(nachricht(bob.adresse, id).nichtAngekommen(DateTime.now()), isFalse);
    });

    test('WAR DAS EIGENE GERAET ZWEI WOCHEN WEG, behauptet die App nichts',
        () async {
      final bob = await Fremder.mitGeraeten([1]);
      await verbinde([bob]);
      final id = (await kern.sendMessage(bob.adresse, 'hallo')).id;
      await warteBis(
          () => nachricht(bob.adresse, id).status == MessageStatus.sent);
      altere(id, 20);

      /// Zumachen und wieder oeffnen, als waere sie [tage] Tage weg gewesen.
      Future<void> pause(int tage) async {
        await kern.disconnect();
        kern.datenbankFuerTest.transaction((raw) => raw.execute(
                "UPDATE meta SET value = ? WHERE key = 'relay_zuletzt_online'",
                [
                  '${DateTime.now().toUtc().subtract(Duration(days: tage)).millisecondsSinceEpoch}'
                ]));
        await kern.lock();
        expect(await kern.initialize(), isTrue);
      }

      await pause(5);
      expect(nachricht(bob.adresse, id).nichtAngekommen(DateTime.now()), isTrue,
          reason: 'eine Quittung laege noch beim Relay');
      await pause(15);
      expect(nachricht(bob.adresse, id).nichtAngekommen(DateTime.now()), isFalse,
          reason: 'die Quittung kann dort verfallen sein');
      expect(nachricht(bob.adresse, id).schonBeimRelay, isTrue);
    });

    test('SCHLIEF DER RECHNER ZWEI WOCHEN mit offener App, gilt dasselbe',
        () async {
      final bob = await Fremder.mitGeraeten([1]);
      await verbinde([bob]);
      final id = (await kern.sendMessage(bob.adresse, 'hallo')).id;
      await warteBis(
          () => nachricht(bob.adresse, id).status == MessageStatus.sent);
      altere(id, 20);
      await kern.disconnect();
      kern.abgeholtBis = DateTime.now().toUtc().subtract(const Duration(days: 15));
      final neuGelesen = <String>[];
      final abo = kern.verlaufGeaendert.listen(neuGelesen.add);
      addTearDown(abo.cancel);
      await kern.connect();
      expect(nachricht(bob.adresse, id).nichtAngekommen(DateTime.now()), isFalse,
          reason: 'die Quittung kann beim Relay verfallen sein');
      await warteBis(() => neuGelesen.isNotEmpty);
      expect(neuGelesen, contains(bob.adresse),
          reason: 'die offene Unterhaltung zeigt noch den alten Stand');
    });

    test('ERST ABHOLEN, DANN BEHAUPTEN: ohne Netz und gleich nach dem '
        'Verbinden kann die Quittung noch beim Relay liegen', () async {
      final bob = await Fremder.mitGeraeten([1]);
      await verbinde([bob]);
      final id = (await kern.sendMessage(bob.adresse, 'hallo')).id;
      await warteBis(
          () => nachricht(bob.adresse, id).status == MessageStatus.sent);
      altere(id, 15);
      bool behauptet() =>
          nachricht(bob.adresse, id).nichtAngekommen(kern.relayStand);

      await kern.disconnect();
      final zuletzt = DateTime.now().toUtc().subtract(const Duration(days: 3));
      kern.abgeholtBis = zuletzt;
      expect(behauptet(), isFalse, reason: 'ohne Netz');
      final neuGelesen = <String>[];
      final abo = kern.verlaufGeaendert.listen(neuGelesen.add);
      addTearDown(abo.cancel);
      kern.abholFrist = const Duration(milliseconds: 300);
      await kern.connect();
      expect(behauptet(), isFalse, reason: 'die Quittung ist noch unterwegs');
      expect(await warteBis(behauptet), isTrue);
      await warteBis(() => neuGelesen.isNotEmpty);
      expect(neuGelesen, contains(bob.adresse));

      // Der Deckel war drei Tage zu, und die Verbindung gilt noch als offen.
      kern.abgeholtBis = zuletzt;
      expect(behauptet(), isFalse, reason: 'die Leitung ist laengst tot');
      await kern.disconnect();
      expect(kern.abgeholtBis, zuletzt);
    });

    test('LAEUFT DIE APP SEIT WOCHEN, zaehlt ab der ersten Nachricht wieder '
        'die Uhr', () async {
      final bob = await Fremder.mitGeraeten([1]);
      await verbinde([bob]);
      kern.abholFrist = const Duration(milliseconds: 300);
      kern.abgeholtBis = DateTime.now().toUtc().subtract(const Duration(days: 20));
      final id = (await kern.sendMessage(bob.adresse, 'hallo')).id;
      await warteBis(
          () => nachricht(bob.adresse, id).status == MessageStatus.sent);
      altere(id, 15);
      expect(
          await warteBis(() =>
              nachricht(bob.adresse, id).nichtAngekommen(kern.relayStand)),
          isTrue);
    });

    test('GRUPPE: nur wer sie nicht hat, bekommt sie noch einmal', () async {
      const gid = 'g-NNNNNNNNNNNNNNNNNNNNNN';
      final bob = await Fremder.mitGeraeten([1]);
      final carla = await Fremder.mitGeraeten([1]);
      await verbinde([bob, carla]);
      kern.ablageFuerTest.speichereGruppe(Gruppe(
          id: gid,
          name: 'G',
          admin: kern.myId,
          mitglieder: [kern.myId, bob.adresse, carla.adresse]));
      final id = (await kern.sendMessage(gid, 'an alle')).id;
      expect(
          await warteBis(() => nachricht(gid, id).status == MessageStatus.sent),
          isTrue);
      // Bobs Quittung. Eine Zeile mit `am = 0` gibt es schon: "ging an ihn"
      // (gruppen_ablage.dart).
      kern.datenbankFuerTest.transaction((raw) => raw.execute(
          'INSERT OR REPLACE INTO gruppen_quittung '
          '(chat_id, message_id, mitglied, am) VALUES (?,?,?,?)',
          [gid, id, bob.adresse, DateTime.now().millisecondsSinceEpoch]));
      altere(id, 15);
      expect(await kern.sendeNochmal(gid, id), isTrue);
      expect(await warteBis(() => zahl(carla.adresse) == 2), isTrue);
      expect(zahl(bob.adresse), 1, reason: 'Bob hat sie schon');
    });
  });
}
