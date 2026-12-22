// kontaktweg_test.dart — entfernen, blockieren, wieder hinzufuegen: findet man
// danach wieder zusammen? Zwei echte Kerne, echter Relay (T07, 22.12.2026).
//
// DER BEFUND: A blockiert B, B entfernt A, A hebt auf und fragt neu an — die
// Anfrage kam nie an. A stand fuer immer auf "wartet auf Bestaetigung", B sah
// nichts, und kein Neustart half. Die Ursache lag nicht am Relay und nicht am
// Kontaktzustand, sondern in der Sitzung darunter: wer blockiert, behaelt sie,
// wer entfernt, loescht sie. A verschluesselte mit einem Stand, den es bei B
// nicht mehr gab, und B verwarf den Umschlag still.
//
// Deshalb laeuft hier alles ueber echte Sitzungen. An einer Attrappe, die nur
// Zustaende vergleicht, waere jeder dieser Tests vorher gruen gewesen.

import 'dart:io';

import 'package:bitdm/core/crypto/sitzungsdatensatz.dart';
import 'package:bitdm/core/messenger_core.dart';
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

  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_kontaktweg'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<Nutzer> nutzer(String name, {List<String>? woerter}) async {
    final u = Nutzer(name, '${tmp.path}/${name}_${n++}.db', relay!.uri);
    addTearDown(u.aufraeumen);
    await u.starten();
    u.core.quittungsVerzug = () => Duration.zero;
    if (woerter == null) {
      await u.core.createIdentity();
    } else {
      await u.core.restoreIdentity(woerter);
    }
    await u.core.connect();
    return u;
  }

  Future<ContactState?> stand(Nutzer bei, Nutzer von) async =>
      (await bei.core.getContacts())
          .where((k) => k.id == von.core.myId)
          .firstOrNull
          ?.state;

  Future<bool> wird(Nutzer bei, Nutzer von, ContactState? soll,
      {Duration frist = const Duration(seconds: 20)}) async {
    final ende = DateTime.now().add(frist);
    while (await stand(bei, von) != soll) {
      if (DateTime.now().isAfter(ende)) return false;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return true;
  }

  /// Zwei Kontakte, die sich schon geschrieben haben: die Sitzungen sind
  /// damit auf beiden Seiten BESTAETIGT (keine PreKey-Nachrichten mehr).
  Future<(Nutzer, Nutzer)> kontakte() async {
    final a = await nutzer('a');
    final b = await nutzer('b');
    await a.core.addContact(b.core.myId);
    expect(await wird(b, a, ContactState.incomingPending), isTrue);
    await b.core.acceptRequest(a.core.myId);
    expect(await wird(a, b, ContactState.active), isTrue);
    await a.core.sendMessage(b.core.myId, 'eins');
    await b.core.sendMessage(a.core.myId, 'zwei');
    expect(
        await Nutzer.warteBis(
            () => a.eingang.isNotEmpty && b.eingang.isNotEmpty),
        isTrue);
    // Die Quittungen abwarten, damit nichts mehr unterwegs ist.
    expect(
        await Nutzer.warteBis(() =>
            a.statusEreignisse
                .any((s) => s.status == MessageStatus.delivered) &&
            b.statusEreignisse
                .any((s) => s.status == MessageStatus.delivered)),
        isTrue);
    a.eingang.clear();
    b.eingang.clear();
    return (a, b);
  }

  /// Und es laeuft wieder, in beide Richtungen.
  Future<void> redenMiteinander(Nutzer a, Nutzer b) async {
    final hin = await a.core.sendMessage(b.core.myId, 'hin');
    final her = await b.core.sendMessage(a.core.myId, 'her');
    expect(
        await Nutzer.warteBis(() =>
            b.eingang.any((m) => m.id == hin.id) &&
            a.eingang.any((m) => m.id == her.id)),
        isTrue,
        reason: 'die Kontakte stehen, aber Nachrichten kommen nicht an');
  }

  test('Relay laeuft — sonst sagt hier nichts etwas aus', () {
    expect(relay, isNotNull);
  });

  group('(1) Wieder zusammenfinden', () {
    test('A BLOCKIERT B, B ENTFERNT A, A HEBT AUF UND FRAGT NEU AN', () async {
      final (a, b) = await kontakte();
      await a.core.blockiere(b.core.myId);
      await b.core.removeContact(a.core.myId);

      await a.core.hebeBlockierungAuf(b.core.myId);
      await a.core.addContact(b.core.myId);

      expect(await wird(b, a, ContactState.incomingPending), isTrue,
          reason: 'die Anfrage ist auf der toten Sitzung verlorengegangen');
      await b.core.acceptRequest(a.core.myId);
      expect(await wird(a, b, ContactState.active), isTrue);
      await redenMiteinander(a, b);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('… und auch, wenn A die blockierte Adresse einfach wieder hinzufuegt',
        () async {
      // Derselbe Weg ohne den Umweg ueber die Einstellungen: `addContact`
      // hebt die Blockierung selbst auf.
      final (a, b) = await kontakte();
      await a.core.blockiere(b.core.myId);
      await b.core.removeContact(a.core.myId);
      await a.core.addContact(b.core.myId);
      expect(await wird(b, a, ContactState.incomingPending), isTrue);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('ABGELEHNT, DRUEBEN ENTFERNT, dann fragt der Ablehnende selbst an',
        () async {
      // Der zweite Weg aus T07: auch wer ablehnt, behaelt die Sitzung.
      final (a, b) = await kontakte();
      await a.core.removeContact(b.core.myId);
      await b.core.removeContact(a.core.myId);
      await b.core.addContact(a.core.myId);
      expect(await wird(a, b, ContactState.incomingPending), isTrue);
      await a.core.declineRequest(b.core.myId);
      expect(
          await Nutzer.warteBis(() => b.kontaktEreignisse
              .any((e) => e.type == ContactEventType.requestDeclined)),
          isTrue);
      await b.core.removeContact(a.core.myId);
      // Wie bis 2.2.0: dort loeschte Entfernen die Sitzung immer.
      b.core.ablageFuerTest.db.transaction((raw) => raw.execute(
          'DELETE FROM sessions WHERE address LIKE ?', ['${a.core.myId}%']));
      await b.neustart();
      b.core.quittungsVerzug = () => Duration.zero;
      await b.core.connect();

      await a.core.addContact(b.core.myId);
      expect(await wird(b, a, ContactState.incomingPending), isTrue);
      await b.core.acceptRequest(a.core.myId);
      expect(await wird(a, b, ContactState.active), isTrue);
      await redenMiteinander(a, b);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('EINE ANFRAGE, DIE SCHON AUF DER TOTEN SITZUNG HAENGT, HEILT SICH',
        () async {
      // Was 2.0.0 bis 2.2.0 hinterlassen haben: der Kontakt wartet seit Tagen,
      // die Sitzung ist laengst bestaetigt, und der Vermerk "Geraete geprueft"
      // steht nicht mehr auf 0. Das naechste Verbinden muss es richten.
      final (a, b) = await kontakte();
      await b.core.removeContact(a.core.myId);
      await a.core.disconnect();
      a.core.ablageFuerTest
        ..entferneKontakt(b.core.myId)
        ..speichereKontakt(Contact(
            id: b.core.myId,
            addedAt: DateTime.now().toUtc().subtract(const Duration(days: 3)),
            state: ContactState.outgoingPending))
        ..setzeGeraeteGeprueft(
            b.core.myId,
            DateTime.now()
                .toUtc()
                .subtract(const Duration(hours: 7))
                .millisecondsSinceEpoch);
      await a.core.connect();
      expect(await wird(b, a, ContactState.incomingPending), isTrue);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('EINE UNBEANTWORTETE ANFRAGE BAUT BEIM WIEDERHOLEN NICHT NEU', () async {
      // Jede neue Sitzung kostet die Gegenseite einen Einmalschluessel. Eine
      // Anfrage, die wochenlang wartet, duerfte ihren Vorrat nicht leeren.
      final a = await nutzer('a');
      final b = await nutzer('b');
      await b.core.disconnect();
      await a.core.addContact(b.core.myId);

      String? basis() {
        final r = a.core.datenbankFuerTest.raw
            .select('SELECT record FROM sessions WHERE address LIKE ?',
                ['${b.core.myId}%']);
        if (r.isEmpty) return null;
        return offenerBasisschluessel(r.single['record'] as List<int>)
            ?.join(',');
      }

      expect(await Nutzer.warteBis(() => basis() != null), isTrue);
      final vorher = basis();
      await a.core.disconnect();
      a.core.ablageFuerTest.setzeGeraeteGeprueft(
          b.core.myId,
          DateTime.now()
              .toUtc()
              .subtract(const Duration(hours: 7))
              .millisecondsSinceEpoch);
      await a.core.connect();
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(basis(), vorher);
      // Und sie kommt an, sobald die Gegenseite wieder da ist.
      await b.core.connect();
      expect(await wird(b, a, ContactState.incomingPending), isTrue);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('BEIDE ENTFERNEN SICH, einer fragt neu an', () async {
      final (a, b) = await kontakte();
      await a.core.removeContact(b.core.myId);
      await b.core.removeContact(a.core.myId);
      await a.core.addContact(b.core.myId);
      expect(await wird(b, a, ContactState.incomingPending), isTrue);
      await b.core.acceptRequest(a.core.myId);
      expect(await wird(a, b, ContactState.active), isTrue);
      await redenMiteinander(a, b);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('NUR EINER ENTFERNT UND FUEGT WIEDER HINZU: ohne neue Rueckfrage',
        () async {
      // Der andere hat den Kontakt nie aufgegeben; seine App sagt von selbst
      // noch einmal zu.
      final (a, b) = await kontakte();
      await b.core.removeContact(a.core.myId);
      await b.core.addContact(a.core.myId);
      expect(await wird(b, a, ContactState.active), isTrue);
      expect(await stand(a, b), ContactState.active);
      await redenMiteinander(a, b);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('BEIDE ENTFERNEN SICH UND FRAGEN GLEICHZEITIG AN', () async {
      final (a, b) = await kontakte();
      await a.core.removeContact(b.core.myId);
      await b.core.removeContact(a.core.myId);
      await Future.wait([
        a.core.addContact(b.core.myId),
        b.core.addContact(a.core.myId),
      ]);
      expect(await wird(a, b, ContactState.active), isTrue);
      expect(await wird(b, a, ContactState.active), isTrue);
      await redenMiteinander(a, b);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('BLOCKIERT UND ENTFERNT, dann fragen beide gleichzeitig an', () async {
      // Die unguenstigste Mischung: A mit alter Sitzung, B ohne.
      final (a, b) = await kontakte();
      await a.core.blockiere(b.core.myId);
      await b.core.removeContact(a.core.myId);
      await a.core.hebeBlockierungAuf(b.core.myId);
      await Future.wait([
        a.core.addContact(b.core.myId),
        b.core.addContact(a.core.myId),
      ]);
      expect(await wird(a, b, ContactState.active), isTrue);
      expect(await wird(b, a, ContactState.active), isTrue);
      await redenMiteinander(a, b);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('BEIDE BLOCKIEREN SICH, heben auf, einer fragt an', () async {
      final (a, b) = await kontakte();
      await a.core.blockiere(b.core.myId);
      await b.core.blockiere(a.core.myId);
      await a.core.hebeBlockierungAuf(b.core.myId);
      await b.core.hebeBlockierungAuf(a.core.myId);
      await a.core.addContact(b.core.myId);
      expect(await wird(b, a, ContactState.incomingPending), isTrue);
      await b.core.acceptRequest(a.core.myId);
      expect(await wird(a, b, ContactState.active), isTrue);
      await redenMiteinander(a, b);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('GERAETEWECHSEL OHNE DAS ALTE: das neue Geraet fragt an', () async {
      final (a, b) = await kontakte();
      final woerter = await b.core.getRecoveryPhrase();
      await b.core.disconnect();
      final neu = await nutzer('b_neu', woerter: woerter);
      expect(neu.core.geraeteStand, ListenStand.beitrittNoetig);
      await neu.core.setzeZurueck();
      expect(
          await Nutzer.warteBis(
              () => neu.core.connectionState == ConnectionState.online),
          isTrue);
      await neu.core.addContact(a.core.myId);
      expect(await wird(neu, a, ContactState.active), isTrue,
          reason: 'A hat den Kontakt noch und muss dem neuen Geraet zusagen');
      await redenMiteinander(a, neu);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('GERAETEWECHSEL, WAEHREND ES BLOCKIERT WAR: A fragt neu an', () async {
      final (a, b) = await kontakte();
      await a.core.blockiere(b.core.myId);
      final woerter = await b.core.getRecoveryPhrase();
      await b.core.disconnect();
      final neu = await nutzer('b_neu', woerter: woerter);
      await neu.core.setzeZurueck();
      expect(
          await Nutzer.warteBis(
              () => neu.core.connectionState == ConnectionState.online),
          isTrue);
      await a.core.addContact(b.core.myId);
      expect(await wird(neu, a, ContactState.incomingPending), isTrue);
      await neu.core.acceptRequest(a.core.myId);
      expect(await wird(a, neu, ContactState.active), isTrue);
      await redenMiteinander(a, neu);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('ZWEITES GERAET DAZU, WAEHREND ES BLOCKIERT WAR: beide bekommen die '
        'Anfrage', () async {
      final (a, b) = await kontakte();
      await a.core.blockiere(b.core.myId);
      await b.core.removeContact(a.core.myId);
      final zweites = await nutzer('b_zwei',
          woerter: await b.core.getRecoveryPhrase());
      await koppele(b, zweites);
      await a.core.addContact(b.core.myId);
      expect(await wird(b, a, ContactState.incomingPending), isTrue);
      expect(await wird(zweites, a, ContactState.incomingPending), isTrue);
    }, timeout: const Timeout(Duration(minutes: 3)));
  });

  group('Entfernen, ohne etwas still zu verlieren', () {
    test('GEMEINSAME GRUPPE: SEINE GRUPPENNACHRICHTEN KOMMEN WEITER AN',
        () async {
      final (a, b) = await kontakte();
      final g = await a.core.legeGruppeAn('Runde', [b.core.myId]);
      var da = false;
      for (var i = 0; i < 200 && !da; i++) {
        da = (await b.core.getGruppen()).any((x) => x.id == g.id);
        if (!da) await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(da, isTrue);

      await a.core.removeContact(b.core.myId);
      final m = await b.core.sendMessage(g.id, 'an alle');
      expect(
          await Nutzer.warteBis(() => a.eingang.any((x) => x.id == m.id)),
          isTrue,
          reason: 'mit der Sitzung war auch die Gruppe stumm');
      expect(await stand(a, b), isNull,
          reason: 'aus der Gruppe wird kein Kontakt');
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('EIGENE ANFRAGE ZURUECKGEZOGEN, die Gegenseite nimmt trotzdem an und '
        'schreibt: das kommt als Anfrage an', () async {
      final a = await nutzer('a');
      final b = await nutzer('b');
      await a.core.addContact(b.core.myId);
      expect(await wird(b, a, ContactState.incomingPending), isTrue);
      await a.core.removeContact(b.core.myId);
      expect(await stand(a, b), isNull);

      await b.core.acceptRequest(a.core.myId);
      await b.core.sendMessage(a.core.myId, 'gern');
      expect(await wird(a, b, ContactState.incomingPending), isTrue,
          reason: 'die Antwort fiel ins Leere, und B merkte nichts');
      expect(a.eingang.single.text, 'gern');
    }, timeout: const Timeout(Duration(minutes: 3)));
  });

  Future<MessageStatus> haken(Nutzer bei, Nutzer chat, String id) async =>
      (await bei.core.getMessages(chat.core.myId))
          .singleWhere((m) => m.id == id)
          .status;

  test('(7) DIE ZWEI HAKEN KOMMEN MIT DER ANNAHME, nicht vorher', () async {
    final a = await nutzer('a');
    final b = await nutzer('b');
    // A hat B schon als Kontakt, B kennt A nicht (mehr).
    a.core.ablageFuerTest.speichereKontakt(
        Contact(id: b.core.myId, addedAt: DateTime.now().toUtc()));
    final eins = await a.core.sendMessage(b.core.myId, 'eins');
    final zwei = await a.core.sendMessage(b.core.myId, 'zwei');
    expect(await Nutzer.warteBis(() => b.eingang.length == 2), isTrue);
    expect(await stand(b, a), ContactState.incomingPending);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(await haken(a, b, eins.id), MessageStatus.sent);
    expect(await haken(a, b, zwei.id), MessageStatus.sent);

    await b.core.acceptRequest(a.core.myId);
    expect(
        await Nutzer.warteBis(() => [eins, zwei].every((m) =>
            a.statusEreignisse.any((s) =>
                s.messageId == m.id && s.status == MessageStatus.delivered))),
        isTrue,
        reason: 'ohne Nachholen blieben sie fuer immer auf einem Haken');
    expect(await haken(a, b, eins.id), MessageStatus.delivered);
    expect(await haken(a, b, zwei.id), MessageStatus.delivered);
  }, timeout: const Timeout(Duration(minutes: 3)));

  group('(2) Haken, die stimmen', () {
    test('WAS WAEHREND "ENTFERNT" VERLORENGING, BLEIBT AUF EINEM HAKEN',
        () async {
      final (a, b) = await kontakte();
      await b.core.removeContact(a.core.myId);
      final verloren = await a.core.sendMessage(b.core.myId, 'verloren');
      expect(
          await Nutzer.warteBis(() => a.statusEreignisse.any((s) =>
              s.messageId == verloren.id && s.status == MessageStatus.sent)),
          isTrue);
      // Sicher drueben angekommen und dort verworfen, bevor es weitergeht.
      await Future<void>.delayed(const Duration(seconds: 1));

      await b.core.addContact(a.core.myId);
      expect(await wird(b, a, ContactState.active), isTrue);
      final danach = await a.core.sendMessage(b.core.myId, 'danach');
      expect(
          await Nutzer.warteBis(
              () => b.eingang.any((m) => m.id == danach.id)),
          isTrue);
      await b.core.markRead(a.core.myId);
      expect(
          await Nutzer.warteBis(() => a.statusEreignisse.any((s) =>
              s.messageId == danach.id && s.status == MessageStatus.read)),
          isTrue);

      expect(await haken(a, b, danach.id), MessageStatus.read);
      expect(await haken(a, b, verloren.id), MessageStatus.sent,
          reason: 'sie stand auf "gelesen", und niemand hatte sie je gesehen');
      expect(a.statusEreignisse.where((s) => s.messageId == verloren.id &&
          s.status == MessageStatus.read), isEmpty);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('DIE LESEBESTAETIGUNG UEBERHOLT DIE ZUSTELLQUITTUNG: beide gelesen',
        () async {
      // Beide warten ihre eigene Zufallszeit ab. Weil die Bestaetigung jede
      // neue Nachricht nennt, bleibt keine gelesene auf einem Haken stehen.
      final (a, b) = await kontakte();
      var n = 0;
      b.core.quittungsVerzug =
          () => n++ < 2 ? const Duration(seconds: 6) : Duration.zero;
      final eins = await a.core.sendMessage(b.core.myId, 'eins');
      final zwei = await a.core.sendMessage(b.core.myId, 'zwei');
      expect(await Nutzer.warteBis(() => b.eingang.length == 2), isTrue);
      await b.core.markRead(a.core.myId);
      expect(
          await Nutzer.warteBis(
              () => [eins, zwei].every((m) => a.statusEreignisse.any((s) =>
                  s.messageId == m.id && s.status == MessageStatus.read)),
              frist: const Duration(seconds: 5)),
          isTrue);
      // Und die spaeten Quittungen nehmen das nicht zurueck.
      await Future<void>.delayed(const Duration(seconds: 7));
      expect(await haken(a, b, eins.id), MessageStatus.read);
      expect(await haken(a, b, zwei.id), MessageStatus.read);
      expect(a.statusEreignisse.last.status, MessageStatus.read,
          reason: 'die offene Unterhaltung zeigt, was hier gemeldet wird');
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
