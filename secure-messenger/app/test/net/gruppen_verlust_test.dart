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
    // Erst wenn Carls Bestaetigung bei Anna ist. Sonst baut sie nach dem
    // Loeschen eine neue Sitzung, und Anna schickt noch mit der alten: dann
    // fehlt Carl die Sitzung nicht, sie ist nur die falsche.
    expect(
        await bis(() async =>
            !((await anna.core.getGruppenWartende())[g.id] ?? const {})
                .containsKey(carl.core.myId)),
        isTrue);
    await carl.core.removeContact(anna.core.myId);
    await carl.core.signalStoreFuerTest.deleteAllSessions(anna.core.myId);

    await anna.core.benenneGruppe(g.id, 'Neuer Name');
    expect(
        await bis(() async => (await gruppeBei(carl, g.id))?.name == 'Neuer Name'),
        isTrue,
        reason: 'der neue Name ist still verlorengegangen');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('DIE SITZUNG FEHLT, UND ZWEI NACHRICHTEN KREUZEN SICH: beide kommen an',
      () async {
    // Carl schreibt zuerst und baut damit eine neue Sitzung. Was Anna im
    // selben Augenblick schickt, ist noch mit der alten verschluesselt.
    final anna = await nutzer('anna');
    final carl = await nutzer('carl');
    await befreunde(anna, carl);
    final g = await anna.core.legeGruppeAn('Runde', [carl.core.myId]);
    await kennt(carl, g.id);
    expect(
        await bis(() async =>
            ((await anna.core.getGruppenWartende())[g.id] ?? const {}).isEmpty),
        isTrue);
    await carl.core.removeContact(anna.core.myId);
    await carl.core.signalStoreFuerTest.deleteAllSessions(anna.core.myId);

    final beide = await Future.wait([
      carl.core.sendMessage(g.id, 'von Carl'),
      anna.core.sendMessage(g.id, 'von Anna'),
    ]);
    expect(await bekommt(anna, beide.first), isTrue);
    expect(await bekommt(carl, beide.last), isTrue,
        reason: 'mit der alten Sitzung verschluesselt und still verworfen');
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

  test('ER HAT MICH NICHT (MEHR) ALS KONTAKT: ich erfahre es, und die Gruppe '
      'kommt nach, sobald er mich annimmt', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    await bob.core.removeContact(anna.core.myId);

    final g = await anna.core
        .legeGruppeAn('Runde', [bob.core.myId, carl.core.myId]);
    await kennt(carl, g.id);
    expect(
        await bis(() async =>
            (await anna.core.getGruppenWartende())[g.id]?.length == 1),
        isTrue,
        reason: 'Carl hat sie und muss das sagen');
    expect((await anna.core.getGruppenWartende())[g.id]!.keys, [bob.core.myId]);

    // Was in der Zwischenzeit geschrieben wird, kennt Bob noch nicht.
    final vonAnna = await anna.core.sendMessage(g.id, 'von Anna');
    final vonCarl = await carl.core.sendMessage(g.id, 'von Carl');
    expect(await bekommt(carl, vonAnna), isTrue);
    expect(await bekommt(anna, vonCarl), isTrue);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(await gruppeBei(bob, g.id), isNull,
        reason: 'ein Fremder darf niemanden in eine Gruppe stecken');
    expect((await anna.core.getGruppenWartende())[g.id]!.keys, [bob.core.myId]);

    await bob.core.addContact(anna.core.myId);
    await kennt(bob, g.id);
    expect(await bis(() async => (await anna.core.getGruppenWartende()).values
            .every((w) => w.isEmpty)), isTrue,
        reason: 'der Hinweis bei Anna bleibt stehen');
    expect(await bekommt(bob, vonAnna), isTrue,
        reason: 'was Anna inzwischen schrieb, ist weg');
    expect(await bekommt(bob, vonCarl), isTrue,
        reason: 'was Carl inzwischen schrieb, ist weg');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('ER FRAGT MICH, UND ICH NEHME AN: auch dann kommt die Gruppe nach',
      () async {
    // Dieselbe Lage, nur haben sich beide entfernt, und diesmal fragt er. Die
    // Zusage kommt dann von mir, nicht von ihm.
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    await befreunde(anna, bob);
    await bob.core.removeContact(anna.core.myId);
    final g = await anna.core.legeGruppeAn('Runde', [bob.core.myId]);
    final m = await anna.core.sendMessage(g.id, 'von Anna');
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(await gruppeBei(bob, g.id), isNull);
    await anna.core.removeContact(bob.core.myId);

    await bob.core.addContact(anna.core.myId);
    expect(
        await bis(() async =>
            await stand(anna, bob) == ContactState.incomingPending),
        isTrue);
    await anna.core.acceptRequest(bob.core.myId);
    await kennt(bob, g.id);
    expect(await bekommt(bob, m), isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('VERLASSENE GRUPPE GELOESCHT: sie bleibt weg — bis mich der Verwalter '
      'wieder aufnimmt', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    final g = await anna.core
        .legeGruppeAn('Runde', [bob.core.myId, carl.core.myId]);
    await kennt(bob, g.id);
    await kennt(carl, g.id);
    final m = await anna.core.sendMessage(g.id, 'hallo');
    expect(await bekommt(bob, m), isTrue);

    await expectLater(bob.core.loescheGruppe(g.id),
        throwsA(isA<BearbeitungNichtMoeglichException>()),
        reason: 'solange man dabei ist, wird ausgetreten, nicht geloescht');

    // Bob geht ohne Netz: Anna weiss es noch nicht und benennt um. Ihr Stand
    // fuehrt ihn weiter als Mitglied.
    await bob.core.disconnect();
    await bob.core.verlasseGruppe(g.id);
    for (final tat in <Future<Object?> Function()>[
      () => bob.core.reagiere(g.id, m.id, 'x'),
      () => bob.core.hefteAn(g.id, m.id, true),
      () => bob.core.sendeUmfrage(
          g.id, const Umfrage('Wann?', ['Sa', 'So'])),
    ]) {
      await expectLater(tat(), throwsA(isA<BearbeitungNichtMoeglichException>()),
          reason: 'wer raus ist, wirkt nicht mehr mit');
    }
    await bob.core.loescheGruppe(g.id);
    expect(await gruppeBei(bob, g.id), isNull);
    await anna.core.benenneGruppe(g.id, 'Neuer Name');
    await kennt(carl, g.id);
    await bob.core.connect();
    expect(
        await bis(() async => !(await gruppeBei(anna, g.id))!
            .mitglieder
            .contains(bob.core.myId)),
        isTrue,
        reason: 'der Austritt geht auch nach dem Loeschen noch hinaus');
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(await gruppeBei(bob, g.id), isNull,
        reason: 'ein veralteter Stand holt sie zurueck');

    await anna.core.fuegeZuGruppeHinzu(g.id, [bob.core.myId]);
    await kennt(bob, g.id);
    expect((await bob.core.getGruppenHinweise(g.id)).single.von, anna.core.myId);
    expect(await bob.core.getMessages(g.id), isEmpty);
    final neu = await anna.core.sendMessage(g.id, 'wieder da');
    expect(await bekommt(bob, neu), isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('EIN NAME FUER EIN MITGLIED, DAS KEIN KONTAKT IST: bleibt nach dem '
      'Neustart, und niemand wird dadurch Kontakt', () async {
    final bob = await nutzer('bob');
    final fremd = (await nutzer('carl')).core.myId;
    await bob.core.setzeMitgliedsName(fremd, '  Carl aus dem Verein ');
    expect((await bob.core.getContacts()).where((k) => k.id == fremd), isEmpty);
    await bob.neustart();
    expect(await bob.core.getMitgliedsNamen(), {fremd: 'Carl aus dem Verein'});
    // Unter "Blockiert" steht der Name, nicht nur die Kurz-ID.
    await bob.core.blockiere(fremd);
    expect((await bob.core.getBlockierte()).single.name, 'Carl aus dem Verein');
    await bob.core.setzeMitgliedsName(fremd, null);
    expect(await bob.core.getMitgliedsNamen(), isEmpty);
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

  // Browserpruefung vom 22.12.2026, Fund 2: Antworten standen vor der Frage.
  test('WER OFFLINE WAR, sieht die Gruppe in der Reihenfolge, in der geschrieben wurde',
      () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    await befreunde(bob, carl);
    final g = await anna.core
        .legeGruppeAn('Runde', [bob.core.myId, carl.core.myId]);
    await kennt(bob, g.id);
    await kennt(carl, g.id);

    await carl.core.disconnect();
    // Immer mehrere von einer Seite: genau dann ueberholte die andere.
    const folge = 'aaababbaaab';
    final geschrieben = <String>[];
    for (var i = 0; i < folge.length; i++) {
      final wer = folge[i] == 'a' ? anna : bob;
      final m = await wer.core.sendMessage(g.id, '${wer.name} $i');
      geschrieben.add(m.id);
      // Beim Relay ankommen lassen, sonst entscheidet schon das Senden.
      expect(await bekommt(wer == anna ? bob : anna, m), isTrue);
    }
    await carl.core.connect();
    expect(
        await Nutzer.warteBis(() =>
            geschrieben.every((id) => carl.eingang.any((m) => m.id == id))),
        isTrue);
    final verlauf = (await carl.core.getMessages(g.id))
        .map((m) => m.id)
        .where(geschrieben.contains)
        .toList();
    expect(verlauf, geschrieben);
  });

  // Funktionstest vom 25.12.2026: Datentraeger voll, dann wieder Platz.
  test('WAR HIER NICHTS ZU SPEICHERN, geht es danach von selbst hinaus', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    final g = await anna.core
        .legeGruppeAn('Runde', [bob.core.myId, carl.core.myId]);
    await kennt(bob, g.id);
    await kennt(carl, g.id);
    anna.core.schreibPause = const Duration(milliseconds: 300);

    for (final chat in [bob.core.myId, g.id]) {
      // Was noch hereinkommt (Quittungen), soll nicht in die Sperre laufen.
      await Future<void>.delayed(const Duration(seconds: 2));
      // Die Nachricht passt noch hinein, der Schluessel danach nicht mehr.
      final gesendet = anna.core.sendMessage(chat, 'an $chat');
      final db = anna.core.datenbankFuerTest.raw..execute('PRAGMA query_only = ON');
      final m = await gesendet;
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(bob.eingang.any((x) => x.id == m.id), isFalse,
          reason: 'sie ging hinaus — dann prueft dieser Test nichts');

      // Wieder Platz, die Verbindung steht die ganze Zeit.
      db.execute('PRAGMA query_only = OFF');
      expect(await bekommt(bob, m), isTrue, reason: 'sie steht noch auf der Uhr');
      expect(
          await Nutzer.warteBis(() => anna.statusEreignisse.any((s) =>
              s.messageId == m.id && s.status != MessageStatus.sending)),
          isTrue);
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('HAT EIN MITGLIED BITDM GELOESCHT, bleibt die Nachricht nicht auf der Uhr',
      () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    final g = await anna.core
        .legeGruppeAn('Runde', [bob.core.myId, carl.core.myId]);
    await kennt(bob, g.id);
    await kennt(carl, g.id);
    final vorher = await anna.core.sendMessage(g.id, 'an beide');
    expect(await bekommt(carl, vorher), isTrue);

    // "Alles loeschen", wie die App es tut.
    carl.core.verabschiedeVomRelay();
    await carl.core.wipeEverything();
    await Future<void>.delayed(const Duration(seconds: 1));

    for (final text in ['eins', 'zwei']) {
      final m = await anna.core.sendMessage(g.id, text);
      expect(await bekommt(bob, m), isTrue);
      expect(
          await Nutzer.warteBis(
              () => anna.statusEreignisse.any((s) =>
                  s.messageId == m.id && s.status != MessageStatus.sending),
              frist: const Duration(seconds: 8)),
          isTrue,
          reason: '"$text" steht noch auf der Uhr');
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
