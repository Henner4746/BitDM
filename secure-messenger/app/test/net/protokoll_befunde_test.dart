// protokoll_befunde_test.dart — die Protokollbefunde vom 25.09.2026, am
// echten Kern gemessen.
//
// Jeder Fall hier braucht einen Umschlag, den eine GEGENSTELLE so geschickt
// hat: eine Nutzlast, die nicht so aussieht, wie sie soll; eine Kennung, die
// schon mir gehoert; eine Wiederholung; einen Gruppenstand in der falschen
// Reihenfolge. Deshalb hat jeder Absender hier einen eigenen libsignal-
// Speicher und verschluesselt echt — nachgebaut ist nur der Transport
// (RelayAttrappe), damit sich jeder Umschlag gezielt einwerfen laesst.
//
// Die Befundnummern (H4, L1, ...) stehen am jeweiligen Fall.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/payload.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/net/relay_protocol.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/signal_hilfe.dart';
import '../support/absender.dart';
import '../support/relay_attrappe.dart';

/// Eine Nutzlast von Hand, mit Auffuellung — fuer Inhalte, die kein
/// ordentlicher Client baut.
Uint8List handNutzlast(int art, Map<String, Object?> json) {
  final inhalt = [art, ...utf8.encode(jsonEncode(json)), 0x80];
  final fehlend = (256 - inhalt.length % 256) % 256;
  return Uint8List.fromList([...inhalt, ...List.filled(fehlend, 0)]);
}

void main() {
  late Directory ordner;
  late Relaylage lage;
  late RealMessengerCore kern;
  late List<String> woerter;
  late ZaehlRelay relay;

  Future<bool> warteBis(bool Function() fertig,
      {Duration frist = const Duration(seconds: 5)}) async {
    final ende = DateTime.now().add(frist);
    while (!fertig() && DateTime.now().isBefore(ende)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    return fertig();
  }

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('bitdm-befunde');
    lage = Relaylage();
    kern = RealMessengerCore(
      secretStore: SpeicherImKopf(),
      databasePath: '${ordner.path}${Platform.pathSeparator}t.db',
      relayUri: Uri.parse('http://127.0.0.1:1'),
      relayFactory: (uri, id) {
        final r = ZaehlRelay(id, lage);
        lage.gebaut.add(r);
        return relay = r;
      },
    );
    kern.quittungsVerzug = () => Duration.zero;
    await kern.initialize();
    woerter = await kern.createIdentity();
    await kern.connect();
  });

  tearDown(() async {
    await kern.dispose();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {}
  });

  /// Das eigene Buendel des Kerns, frisch aus der Datei — nach jedem
  /// verbrauchten Einmalschluessel ein anderes.
  Future<RelayBundleResponse> buendel({int nr = 0}) async {
    final store = SignalStoreRepository(kern.datenbankFuerTest)
        .openStore(await KeyDerivation.fromMnemonic(woerter));
    return buendelAusSpeicher(store, nr: nr);
  }

  final buendelJe = <String, RelayBundleResponse>{};

  /// Schickt [p] von [a] an den Kern, wie der Relay es zustellen wuerde.
  Future<void> wirfEin(Absender a, Payload p, {int? q}) async {
    final b = buendelJe[a.adresse] ??= await buendel(nr: buendelJe.length);
    relay.herein(RelayMessage(
        from: a.adresse,
        ciphertext: await a.an(kern.myId, b, p),
        at: DateTime.now().toUtc(),
        q: q));
  }

  void kontakt(Absender a, {ContactState zustand = ContactState.active}) =>
      kern.ablageFuerTest.speichereKontakt(Contact(
          id: a.adresse, addedAt: DateTime.now().toUtc(), state: zustand));

  DateTime jetzt() => DateTime.now().toUtc();

  // ═══════════════════════════════════════════════════════════════════ L1
  group('L1: eine kaputte Nutzlast haelt den Empfang nicht auf', () {
    test('EIN STUECK, DAS KEIN OBJEKT IST: bestaetigt, Sitzung gespeichert',
        () async {
      // Rezept.ausText warf hier einen TypeError, an _legeAnhangAb vorbei:
      // kein Nachweis, kein gespeicherter Ratchet, dieselbe Zeile bei jedem
      // Verbinden.
      final a = await Absender.neu();
      kontakt(a);
      await wirfEin(
          a,
          Payload.anhang('kaputt-1', '{"v":1,"n":"x","g":1,"p":"","st":[1]}',
              jetzt()),
          q: 41);
      expect(await warteBis(() => relay.bestaetigt.contains(41)), isTrue,
          reason: 'der Umschlag blieb unbestaetigt liegen');

      // Die Sitzung lebt: die naechste Nachricht derselben Gegenstelle kommt an.
      final da = kern.incomingMessages.first;
      await wirfEin(a, Payload.text('danach-1', 'geht noch', jetzt()), q: 42);
      expect((await da.timeout(const Duration(seconds: 5))).text, 'geht noch');
    });

    test('EINE INNERE NUTZLAST MIT "r" OHNE LISTE (Gruppe): bestaetigt',
        () async {
      final a = await Absender.neu();
      kontakt(a);
      const gid = 'g-AAAAAAAAAAAAAAAAAAAAAA';
      kern.ablageFuerTest.speichereGruppe(Gruppe(
          id: gid, name: 'G', admin: a.adresse, mitglieder: [a.adresse, kern.myId]));
      final innen = handNutzlast(PayloadKind.reaktion.code, {
        'id': 'r-1',
        't': jetzt().millisecondsSinceEpoch,
        'x': ':)',
        'r': 5,
      });
      await wirfEin(
          a,
          Payload(
              kind: PayloadKind.gruppe,
              messageId: 'huelle-1',
              sentAt: jetzt(),
              gruppe: gid,
              text: base64.encode(innen)),
          q: 43);
      expect(await warteBis(() => relay.bestaetigt.contains(43)), isTrue);
    });
  });

  // ═══════════════════════════════════════════════════════════════════ L4
  test('L4: EIN "from" IN ANDERER SCHREIBWEISE WIRD VERWORFEN (und bestaetigt)',
      () async {
    final a = await Absender.neu();
    final b = await buendel();
    relay.herein(RelayMessage(
        from: a.adresse.toUpperCase(),
        ciphertext: await a.an(kern.myId, b, Payload.text('x-1', 'hi', jetzt())),
        at: jetzt(),
        q: 44));
    expect(await warteBis(() => relay.bestaetigt.contains(44)), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(await kern.getContacts(), isEmpty,
        reason: 'es entstand ein Kontakt unter einer zweiten Schreibweise');
  });

  // ═══════════════════════════════════════════════════════════════════ M1
  test('M1: EINE KENNUNG, DIE SCHON MIR GEHOERT, WIRD NICHT ANGENOMMEN',
      () async {
    final a = await Absender.neu();
    kontakt(a);
    kern.ablageFuerTest.speichereEigene(Message(
        id: 'meine-1',
        chatId: a.adresse,
        senderId: kern.myId,
        text: 'von mir',
        isMine: true,
        timestamp: jetzt(),
        status: MessageStatus.sent));
    await wirfEin(a, Payload.text('meine-1', 'untergeschoben', jetzt()), q: 45);
    expect(await warteBis(() => relay.bestaetigt.contains(45)), isTrue,
        reason: 'verworfen heisst nicht: liegengelassen');
    final verlauf = await kern.getMessages(a.adresse);
    expect(verlauf.map((m) => m.text), ['von mir']);
  });

  // ═══════════════════════════════════════════════════════════════════ L3
  group('L3: Quittungen', () {
    test('EINE WIEDERHOLUNG WIRD NOCH EINMAL QUITTIERT', () async {
      final a = await Absender.neu();
      kontakt(a);
      await wirfEin(a, Payload.text('d-1', 'zweimal', jetzt()));
      expect(
          await warteBis(
              () => lage.gesendet.where((g) => g.an == a.adresse).length == 1),
          isTrue,
          reason: 'die erste Quittung fehlt');
      await wirfEin(a, Payload.text('d-1', 'zweimal', jetzt()));
      expect(
          await warteBis(
              () => lage.gesendet.where((g) => g.an == a.adresse).length == 2),
          isTrue,
          reason: 'auf die Wiederholung kam keine Quittung — der Absender '
              'schickte sie sonst bei jedem Verbinden erneut');
      expect((await kern.getMessages(a.adresse)), hasLength(1));
    });

    test('OHNE LEITUNG WARTET DIE QUITTUNG IM AUSGANG', () async {
      final a = await Absender.neu();
      kontakt(a);
      kern.quittungsVerzug = () => const Duration(milliseconds: 200);
      await wirfEin(a, Payload.text('q-1', 'hallo', jetzt()));
      expect(await warteBis(() => kern.ablageFuerTest.verlauf(a.adresse).isNotEmpty),
          isTrue);
      relay.verbunden = false; // die Leitung bricht vor der Quittung ab
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(lage.gesendet.where((g) => g.an == a.adresse), isEmpty);
      expect(kern.ablageFuerTest.ausgang(), hasLength(1),
          reason: 'bis 25.09.2026 war sie hier einfach weg');

      await kern.disconnect();
      await kern.connect();
      expect(
          await warteBis(
              () => lage.gesendet.where((g) => g.an == a.adresse).isNotEmpty),
          isTrue,
          reason: 'der Nachversand holt die Quittung nach');
      expect(await warteBis(() => kern.ablageFuerTest.ausgang().isEmpty), isTrue);
    });
  });

  // ═══════════════════════════════════════════════════════════════════ L7
  test('L7: VIELE UMSCHLAEGE DERSELBEN GEGENSTELLE AUF EINMAL — alle lesbar',
      () async {
    final a = await Absender.neu();
    kontakt(a);
    final b = buendelJe[a.adresse] ??= await buendel(nr: buendelJe.length);
    // Erst alle verschluesseln, dann in einem Zug einwerfen.
    final umschlaege = [
      for (var i = 0; i < 6; i++)
        await a.an(kern.myId, b, Payload.text('s-$i', 'nr $i', jetzt())),
    ];
    for (final u in umschlaege) {
      relay.herein(RelayMessage(from: a.adresse, ciphertext: u, at: jetzt()));
    }
    expect(
        await warteBis(
            () => kern.ablageFuerTest.verlauf(a.adresse).length == 6),
        isTrue,
        reason: 'gleichzeitig entschluesselt, und der Ratchet verlor Schritte');
  });

  // ══════════════════════════════════════════════════════════════ C4 + C5
  group('Fernloeschung (C4, C5)', () {
    Future<void> vertraue(List<Absender> wem) => kern.setzeFernloeschung(
        Fernloeschung(
            an: true, schwelle: 2, vertraute: [for (final a in wem) a.adresse]));

    test('C4: WER ENTFERNT WIRD, VERLIERT SEIN LOESCHRECHT', () async {
      final a = await Absender.neu();
      kontakt(a);
      await vertraue([a]);
      await kern.removeContact(a.adresse);
      expect((await kern.getFernloeschung()).vertraute, isEmpty);
    });

    test('C4: NUR EIN AKTIVER KONTAKT ZAEHLT', () async {
      final a = await Absender.neu();
      kontakt(a, zustand: ContactState.incomingPending);
      await vertraue([a]);
      await wirfEin(a,
          Payload.control(PayloadKind.loeschanfrage, 'l-1', jetzt()), q: 46);
      expect(await warteBis(() => relay.bestaetigt.contains(46)), isTrue);
      expect((await kern.getFernloeschung()).anfragen, isEmpty);

      // Gegenprobe: aktiv zaehlt.
      kontakt(a);
      await wirfEin(a,
          Payload.control(PayloadKind.loeschanfrage, 'l-2', jetzt()), q: 47);
      expect(await warteBis(() => relay.bestaetigt.contains(47)), isTrue);
      expect((await kern.getFernloeschung()).anfragen.keys, [a.adresse]);
    });

    test('C5: EINE ALTE ANFRAGE ZAEHLT NICHT, AUCH WENN SIE JETZT ANKOMMT',
        () async {
      final a = await Absender.neu();
      kontakt(a);
      await vertraue([a]);
      await wirfEin(
          a,
          Payload.control(PayloadKind.loeschanfrage, 'l-3',
              jetzt().subtract(const Duration(days: 3))),
          q: 48);
      expect(await warteBis(() => relay.bestaetigt.contains(48)), isTrue);
      expect((await kern.getFernloeschung()).anfragen, isEmpty,
          reason: 'drei Tage beim Relay, und sie galt als frisch');
    });
  });

  // ═══════════════════════════════════════════════════ Bitte ums Schwaerzen
  group('Eine Quittung bittet ums Schwaerzen', () {
    late Absender a;
    var q = 700;

    setUp(() async {
      a = await Absender.neu();
      kontakt(a);
    });

    void eigene(String id, MessageStatus status,
            {MessageKind art = MessageKind.text}) =>
        kern.ablageFuerTest.speichereEigene(Message(
            id: id,
            chatId: a.adresse,
            senderId: kern.myId,
            text: 'Text $id',
            kind: art,
            isMine: true,
            timestamp: jetzt().subtract(const Duration(days: 3)),
            status: status));

    Future<void> quittung(List<String> refs, {bool tilgen = true}) async {
      final nr = q++;
      await wirfEin(
          a,
          Payload.control(PayloadKind.deliveryReceipt, 'q-$nr', jetzt(),
              refs: refs, text: tilgen ? Payload.quittungTilgen : ''),
          q: nr);
      expect(await warteBis(() => relay.bestaetigt.contains(nr)), isTrue);
    }

    String text(String id) =>
        kern.ablageFuerTest.nachricht(a.adresse, kern.myId, id)!.text;

    test('MEHRERE AUF EINMAL: der Verlauf bleibt, wie er ist', () async {
      for (final id in ['m-1', 'm-2', 'm-3']) {
        eigene(id, MessageStatus.sent);
      }
      await quittung(['m-1', 'm-2', 'm-3']);
      expect([text('m-1'), text('m-2'), text('m-3')],
          ['Text m-1', 'Text m-2', 'Text m-3']);
      expect(
          kern.ablageFuerTest.nachricht(a.adresse, kern.myId, 'm-1')!.status,
          MessageStatus.delivered,
          reason: 'als Quittung zaehlt sie trotzdem');
    });

    test('LAENGST ZUGESTELLT ODER GELESEN: bleibt', () async {
      eigene('alt-1', MessageStatus.delivered);
      eigene('alt-2', MessageStatus.read);
      await quittung(['alt-1']);
      await quittung(['alt-2']);
      expect([text('alt-1'), text('alt-2')], ['Text alt-1', 'Text alt-2']);
    });

    test('NUR TEXT: der Name eines Anhangs bleibt', () async {
      eigene('an-1', MessageStatus.sent, art: MessageKind.anhang);
      await quittung(['an-1']);
      expect(text('an-1'), 'Text an-1');
    });

    test('BEI DER ZUSTELLUNG WIRD GESCHWAERZT, auch Tage nach dem Absenden',
        () async {
      eigene('neu-1', MessageStatus.sent);
      await quittung(['neu-1']);
      expect(text('neu-1'), '••••••');
    });

    test('EIN ZWEITES GERAET DARF KURZ DANACH NOCH BITTEN', () async {
      eigene('zwei-1', MessageStatus.sent);
      await quittung(['zwei-1'], tilgen: false);
      expect(text('zwei-1'), 'Text zwei-1');
      await quittung(['zwei-1']);
      expect(text('zwei-1'), '••••••');
    });
  });

  // ═══════════════════════════════════════════════════════════════════ M3
  group('M3: Gruppen finden zusammen', () {
    const gid = 'g-BBBBBBBBBBBBBBBBBBBBBB';

    Future<void> standVon(Absender a, Gruppe g, {int? q}) => wirfEin(
        a, Payload.gruppenStand('st-${g.version}', gid, g.standText(), jetzt()),
        q: q);

    test('(a) WER SELBST GING, WIRD VON EINEM ALTEN STAND NICHT ZURUECKGEHOLT',
        () async {
      final admin = await Absender.neu();
      final b = await Absender.neu();
      kontakt(admin);
      final g = Gruppe(
          id: gid,
          name: 'G',
          admin: admin.adresse,
          mitglieder: [admin.adresse, kern.myId, b.adresse]);
      kern.ablageFuerTest.speichereGruppe(g);
      await kern.verlasseGruppe(gid);

      // Der Admin kennt den Austritt noch nicht und benennt um.
      await standVon(admin, g.copyWith(name: 'Neu', version: 2), q: 49);
      expect(await warteBis(() => relay.bestaetigt.contains(49)), isTrue);
      final jetztG = (await kern.getGruppen()).single;
      expect(jetztG.aktiv, isFalse,
          reason: 'bis 25.09.2026 machte der veraltete Stand mich wieder aktiv');
      expect(jetztG.verlassen, isTrue);
    });

    test('T1-GRP-003: WER SELBST GING, KOMMT ZURUECK, WENN DER ADMIN IHN '
        'WIEDER AUFNIMMT', () async {
      // QA-Bericht vom 18.11.2026: Austreten, der Admin nimmt wieder auf —
      // und das Mitglied hielt sich fuer immer fuer draussen. Alles an es
      // blieb auf einem Haken, der Admin sah keinen Fehler.
      final admin = await Absender.neu();
      final b = await Absender.neu();
      kontakt(admin);
      final g = Gruppe(
          id: gid,
          name: 'G',
          admin: admin.adresse,
          mitglieder: [admin.adresse, kern.myId, b.adresse],
          version: 4);
      kern.ablageFuerTest.speichereGruppe(g);
      await kern.verlasseGruppe(gid);

      // Der Admin hat den Austritt verarbeitet (Fassung 5, ohne mich) und
      // nimmt mich in Fassung 6 ausdruecklich wieder auf.
      await standVon(
          admin,
          g.copyWith(
              version: 6,
              mitglieder: [admin.adresse, b.adresse, kern.myId],
              aufgenommen: {kern.myId: 6}),
          q: 60);
      expect(await warteBis(() => relay.bestaetigt.contains(60)), isTrue);
      final jetztG = (await kern.getGruppen()).single;
      expect(jetztG.aktiv, isTrue, reason: 'wieder aufgenommen und doch draussen');
      expect(jetztG.verlassen, isFalse,
          reason: 'sonst holte mich der naechste Stand nicht mehr zurueck');
      expect(jetztG.version, 6);
      expect(jetztG.aufgenommen, {kern.myId: 6});

      // Und eine Nachricht des Admins kommt jetzt an und wird quittiert.
      final da = kern.incomingMessages.first;
      await wirfEin(
          admin,
          Payload.inGruppe(gid, Payload.text('wieder-1', 'Schoen, dass du da bist', jetzt())),
          q: 61);
      final m = await da.timeout(const Duration(seconds: 5));
      expect(m.chatId, gid);
      expect(m.text, 'Schoen, dass du da bist');
    });

    test('T1-GRP-003: EIN VERALTETER STAND MIT DER ALTEN AUFNAHMEFASSUNG '
        'HOLT NIEMANDEN ZURUECK', () async {
      // Wer in Fassung 3 dazukam und in Fassung 4 ging, bekommt vom Admin,
      // der den Austritt noch nicht kennt, weiter "aufgenommen in 3".
      final admin = await Absender.neu();
      final b = await Absender.neu();
      kontakt(admin);
      final g = Gruppe(
          id: gid,
          name: 'G',
          admin: admin.adresse,
          mitglieder: [admin.adresse, b.adresse, kern.myId],
          version: 4,
          aufgenommen: {kern.myId: 3});
      kern.ablageFuerTest.speichereGruppe(g);
      await kern.verlasseGruppe(gid);

      await standVon(admin, g.copyWith(name: 'Neu', version: 5), q: 62);
      expect(await warteBis(() => relay.bestaetigt.contains(62)), isTrue);
      var jetztG = (await kern.getGruppen()).single;
      expect(jetztG.aktiv, isFalse);
      expect(jetztG.verlassen, isTrue);

      // Auch "aufgenommen in 4" reicht nicht: in 4 war ich noch dabei.
      await standVon(
          admin, g.copyWith(version: 6, aufgenommen: {kern.myId: 4}), q: 63);
      expect(await warteBis(() => relay.bestaetigt.contains(63)), isTrue);
      jetztG = (await kern.getGruppen()).single;
      expect(jetztG.aktiv, isFalse);
      expect(jetztG.version, 4, reason: 'draussen nimmt dieses Geraet keinen Stand an');
    });

    test('T1-GRP-003: NUR DER ADMIN KANN WIEDER AUFNEHMEN', () async {
      final admin = await Absender.neu();
      final b = await Absender.neu();
      final c = await Absender.neu();
      kontakt(admin);
      kontakt(c);
      final g = Gruppe(
          id: gid,
          name: 'G',
          admin: admin.adresse,
          mitglieder: [admin.adresse, kern.myId, b.adresse, c.adresse]);
      kern.ablageFuerTest.speichereGruppe(g);
      await kern.verlasseGruppe(gid);
      // c (weder Admin noch Nachfolger, aber ein Kontakt) behauptet, Admin zu
      // sein, und nimmt mich auf.
      await standVon(
          c,
          Gruppe(
              id: gid,
              name: 'G',
              admin: c.adresse,
              mitglieder: [c.adresse, kern.myId],
              version: 9,
              aufgenommen: {kern.myId: 9}),
          q: 64);
      expect(await warteBis(() => relay.bestaetigt.contains(64)), isTrue);
      expect((await kern.getGruppen()).single.aktiv, isFalse);
    });

    test('(b) DER STAND DES NACHFOLGERS WARTET AUF DEN AUSTRITT DES ADMINS',
        () async {
      final admin = await Absender.neu();
      final nachfolger = await Absender.neu();
      kontakt(admin);
      kern.ablageFuerTest.speichereGruppe(Gruppe(
          id: gid,
          name: 'G',
          admin: admin.adresse,
          mitglieder: [admin.adresse, nachfolger.adresse, kern.myId]));
      // Bis zum 25.12.2026 galt er sofort. Ob der Admin gegangen ist, sagt
      // aber nur der Admin selbst.
      final uebernahme = Gruppe(
          id: gid,
          name: 'G',
          admin: nachfolger.adresse,
          mitglieder: [nachfolger.adresse, kern.myId],
          version: 2);
      await standVon(nachfolger, uebernahme, q: 50);
      expect(await warteBis(() => relay.bestaetigt.contains(50)), isTrue);
      var g = (await kern.getGruppen()).single;
      expect(g.admin, admin.adresse);
      expect(g.version, 1);
      expect(g.mitglieder, [admin.adresse, nachfolger.adresse, kern.myId]);

      // Seine naechste Aenderung ueberholt den Austritt auch noch.
      await standVon(
          nachfolger, uebernahme.copyWith(name: 'Neu', version: 3), q: 70);
      expect(await warteBis(() => relay.bestaetigt.contains(70)), isTrue);
      expect((await kern.getGruppen()).single.name, 'G');

      await wirfEin(admin, Payload.gruppenAustritt('aus-b', gid, jetzt()),
          q: 71);
      expect(await warteBis(() => relay.bestaetigt.contains(71)), isTrue);
      g = (await kern.getGruppen()).single;
      expect(g.admin, nachfolger.adresse);
      expect(g.version, 3,
          reason: 'die ersten Aenderungen des neuen Admins gingen verloren');
      expect(g.name, 'Neu');
      expect(g.mitglieder, [nachfolger.adresse, kern.myId]);
    });

    test('(b) OHNE AUSTRITT SCHREIBT DER ADMIN WEITER, UND SEINE STAENDE GELTEN',
        () async {
      final admin = await Absender.neu();
      final nachfolger = await Absender.neu();
      final g = Gruppe(
          id: gid,
          name: 'G',
          admin: admin.adresse,
          mitglieder: [admin.adresse, nachfolger.adresse, kern.myId]);
      kern.ablageFuerTest.speichereGruppe(g);
      await standVon(
          nachfolger,
          g.copyWith(
              admin: nachfolger.adresse,
              mitglieder: [nachfolger.adresse, kern.myId],
              version: 2),
          q: 72);
      expect(await warteBis(() => relay.bestaetigt.contains(72)), isTrue);

      final da = kern.incomingMessages.first;
      await wirfEin(admin,
          Payload.inGruppe(gid, Payload.text('noch-1', 'Ich bin noch da', jetzt())));
      expect((await da.timeout(const Duration(seconds: 5))).text,
          'Ich bin noch da');
      await standVon(admin, g.copyWith(name: 'Umbenannt', version: 2), q: 73);
      expect(await warteBis(() => relay.bestaetigt.contains(73)), isTrue);
      final jetztG = (await kern.getGruppen()).single;
      expect(jetztG.admin, admin.adresse);
      expect(jetztG.name, 'Umbenannt');
    });

    test('(b) auch nicht, wenn er dabei noch jemanden aufnimmt', () async {
      final admin = await Absender.neu();
      final nachfolger = await Absender.neu();
      final dritter = await Absender.neu();
      kern.ablageFuerTest.speichereGruppe(Gruppe(
          id: gid,
          name: 'G',
          admin: admin.adresse,
          mitglieder: [admin.adresse, nachfolger.adresse, kern.myId]));
      await standVon(
          nachfolger,
          Gruppe(
              id: gid,
              name: 'G',
              admin: nachfolger.adresse,
              mitglieder: [nachfolger.adresse, kern.myId, dritter.adresse],
              version: 2),
          q: 51);
      expect(await warteBis(() => relay.bestaetigt.contains(51)), isTrue);
      expect((await kern.getGruppen()).single.admin, admin.adresse);
    });

    test('EIN ADMIN VERKUENDET NACH EINEM AUSTRITT DEN NEUEN STAND', () async {
      final a = await Absender.neu();
      final b = await Absender.neu();
      lage.buendel = (wen) => wen == b.adresse ? b.karte() : const {};
      kern.ablageFuerTest.speichereGruppe(Gruppe(
          id: gid,
          name: 'G',
          admin: kern.myId,
          mitglieder: [kern.myId, a.adresse, b.adresse]));
      await wirfEin(a, Payload.gruppenAustritt('aus-1', gid, jetzt()), q: 52);
      expect(await warteBis(() => relay.bestaetigt.contains(52)), isTrue);
      final g = (await kern.getGruppen()).single;
      expect(g.mitglieder, [kern.myId, b.adresse]);
      expect(g.version, 2, reason: 'eine Fassung hoeher, damit es ueberall greift');
      expect(
          await warteBis(() => lage.gesendet.any((x) => x.an == b.adresse)),
          isTrue,
          reason: 'B haengt sonst an einer Liste, die es nicht mehr gibt');
    });

    test('ALS NACHFOLGER UEBERNEHME UND VERKUENDE ICH', () async {
      final admin = await Absender.neu();
      final b = await Absender.neu();
      lage.buendel = (wen) => wen == b.adresse ? b.karte() : const {};
      kern.ablageFuerTest.speichereGruppe(Gruppe(
          id: gid,
          name: 'G',
          admin: admin.adresse,
          mitglieder: [admin.adresse, kern.myId, b.adresse]));
      await wirfEin(admin, Payload.gruppenAustritt('aus-2', gid, jetzt()), q: 53);
      expect(await warteBis(() => relay.bestaetigt.contains(53)), isTrue);
      final g = (await kern.getGruppen()).single;
      expect(g.admin, kern.myId);
      expect(g.version, 2);
      expect(
          await warteBis(() => lage.gesendet.any((x) => x.an == b.adresse)),
          isTrue);
    });

    Future<List<GruppenHinweis>> zweite() async => [
          for (final h in await kern.getGruppenHinweise(gid))
            if (h.art.name == 'zweiterVerwalter') h,
        ];

    test('ZWEI VERWALTER FUER EINE KENNUNG: EIN HINWEIS, SONST AENDERT SICH '
        'NICHTS', () async {
      final erster = await Absender.neu();
      final zweiter = await Absender.neu();
      kontakt(erster);
      kontakt(zweiter);
      Gruppe von(Absender a, {int version = 1}) => Gruppe(
          id: gid,
          name: 'G',
          admin: a.adresse,
          mitglieder: [a.adresse, kern.myId],
          version: version);
      await standVon(erster, von(erster), q: 80);
      expect(await warteBis(() => relay.bestaetigt.contains(80)), isTrue);
      expect(await zweite(), isEmpty);

      final gemeldet = <String>[];
      final abo = kern.gruppenGeaendert.listen(gemeldet.add);
      await standVon(zweiter, von(zweiter), q: 81);
      expect(await warteBis(() => relay.bestaetigt.contains(81)), isTrue);
      expect((await kern.getGruppen()).single.admin, erster.adresse);
      expect((await zweite()).map((h) => h.wer), [zweiter.adresse]);
      expect(await warteBis(() => gemeldet.contains(gid)), isTrue,
          reason: 'ein offener Chat muss die Zeile gleich zeigen');

      // Eine Wiederholung bringt keine zweite Zeile.
      await standVon(zweiter, von(zweiter, version: 5), q: 82);
      expect(await warteBis(() => relay.bestaetigt.contains(82)), isTrue);
      expect(await zweite(), hasLength(1));
      await abo.cancel();
    });

    test('KEIN HINWEIS auf den Nachfolger, auf wen, der ging, auf Fremde',
        () async {
      final admin = await Absender.neu();
      final nachfolger = await Absender.neu();
      final gegangen = await Absender.neu();
      final fremd = await Absender.neu();
      kontakt(gegangen);
      kern.ablageFuerTest.speichereGruppe(Gruppe(
          id: gid,
          name: 'G',
          admin: admin.adresse,
          mitglieder: [
            admin.adresse,
            nachfolger.adresse,
            kern.myId,
            gegangen.adresse
          ]));
      await wirfEin(gegangen, Payload.gruppenAustritt('aus-7', gid, jetzt()),
          q: 83);
      expect(await warteBis(() => relay.bestaetigt.contains(83)), isTrue);
      var nr = 84;
      for (final a in [nachfolger, gegangen, fremd]) {
        await standVon(
            a,
            Gruppe(
                id: gid,
                name: 'G',
                admin: a.adresse,
                mitglieder: [a.adresse, kern.myId],
                version: 2),
            q: nr);
        expect(await warteBis(() => relay.bestaetigt.contains(nr)), isTrue);
        nr++;
      }
      expect(await zweite(), isEmpty);
      expect((await kern.getGruppen()).single.admin, admin.adresse);
    });

    test('EINE NEUE GRUPPE BEGINNT NICHT AM ENDE DER ZAHLEN', () async {
      final admin = await Absender.neu();
      kontakt(admin);
      Gruppe stand(int version) => Gruppe(
          id: gid,
          name: 'G',
          admin: admin.adresse,
          mitglieder: [admin.adresse, kern.myId],
          version: version);
      await standVon(admin, stand(1 << 30), q: 90);
      expect(await warteBis(() => relay.bestaetigt.contains(90)), isTrue);
      expect(await kern.getGruppen(), isEmpty);
      await standVon(admin, stand(40), q: 91);
      expect(await warteBis(() => relay.bestaetigt.contains(91)), isTrue);
      expect((await kern.getGruppen()).single.version, 40);
    });

    test('EIN SPRUNG ANS ENDE DER ZAHLEN WIRD ABGEWIESEN', () async {
      final admin = await Absender.neu();
      final g = Gruppe(
          id: gid,
          name: 'G',
          admin: admin.adresse,
          mitglieder: [admin.adresse, kern.myId]);
      kern.ablageFuerTest.speichereGruppe(g);
      await standVon(admin, g.copyWith(name: 'Weit', version: 1 << 30), q: 54);
      expect(await warteBis(() => relay.bestaetigt.contains(54)), isTrue);
      expect((await kern.getGruppen()).single.version, 1);
    });
  });

  // ══════════════════════════════════════════════════════════════ H4 + L2
  group('Gruppenversand (H4, L2)', () {
    const gid = 'g-CCCCCCCCCCCCCCCCCCCCCC';

    Future<MessageStatus> statusNach(String id) async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      return kern.ablageFuerTest.nachricht(gid, kern.myId, id)!.status;
    }

    test('H4: EIN BREMSENDER RELAY (429) BEI EINEM MITGLIED HEISST "LIEGT"',
        () async {
      final a = await Absender.neu();
      final b = await Absender.neu();
      lage.buendel = (wen) {
        if (wen == b.adresse) {
          throw const RelayException('zu viele Anfragen', statusCode: 429);
        }
        return wen == a.adresse ? a.karte() : const {};
      };
      kern.ablageFuerTest.speichereGruppe(Gruppe(
          id: gid,
          name: 'G',
          admin: kern.myId,
          mitglieder: [kern.myId, a.adresse, b.adresse]));
      final m = await kern.sendMessage(gid, 'an alle');
      expect(await statusNach(m.id), MessageStatus.sending,
          reason: 'bis 25.09.2026 stand sie hier auf "gesendet" — und B '
              'bekam sie nie');
    });

    test('H4: NUR EIN UNBEKANNTES KONTO (404) WIRD UEBERSPRUNGEN', () async {
      final a = await Absender.neu();
      final weg = await Absender.neu();
      lage.buendel = (wen) => wen == a.adresse ? a.karte() : const {};
      kern.ablageFuerTest.speichereGruppe(Gruppe(
          id: gid,
          name: 'G',
          admin: kern.myId,
          mitglieder: [kern.myId, a.adresse, weg.adresse]));
      final m = await kern.sendMessage(gid, 'an alle');
      expect(await statusNach(m.id), MessageStatus.sent);
    });

    test('T2: GEBREMST BEI EINEM MITGLIED — NUR DIESES BEKOMMT SIE NOCH '
        'EINMAL, UND ZWAR VON SELBST', () async {
      // QA-Bericht vom 18.11.2026: ein Stoss in einer grossen Gruppe lief in
      // die Bremse des Relays, und der Rest lag, bis die App neu verband —
      // und dann ging die Nachricht wieder an ALLE, auch an die, die sie
      // schon hatten, und lief damit erneut in dieselbe Bremse.
      final a = await Absender.neu();
      final b = await Absender.neu();
      lage.buendel = (wen) => wen == a.adresse
          ? a.karte()
          : wen == b.adresse
              ? b.karte()
              : const {};
      lage.bremseFuer[b.adresse] = 1;
      kern.ablageFuerTest.speichereGruppe(Gruppe(
          id: gid,
          name: 'G',
          admin: kern.myId,
          mitglieder: [kern.myId, a.adresse, b.adresse]));
      final m = await kern.sendMessage(gid, 'Stoss');
      expect(await statusNach(m.id), MessageStatus.sending,
          reason: 'bei B liegt sie, also liegt sie');

      // KEIN Neuverbinden: der Wecker nach der Bremse schickt nach.
      expect(
          await warteBis(
              () => lage.gesendet.any((x) => x.an == b.adresse),
              frist: RealMessengerCore.bremsPauseAnfang * 3),
          isTrue,
          reason: 'B bekam sie erst beim naechsten Verbinden');
      expect(
          await warteBis(() =>
              kern.ablageFuerTest.nachricht(gid, kern.myId, m.id)!.status ==
              MessageStatus.sent),
          isTrue);
      expect(lage.gesendet.where((x) => x.an == a.adresse), hasLength(1),
          reason: 'A hatte sie beim Relay schon — jede Wiederholung kostet '
              'eine Marke derselben Bremse');
      expect(lage.gesendet.where((x) => x.an == b.adresse), hasLength(1));
    });

    test('T2: AUCH EINE EINZELNACHRICHT AN DER BREMSE GEHT VON SELBST NOCH '
        'EINMAL', () async {
      final a = await Absender.neu();
      lage.buendel = (wen) => wen == a.adresse ? a.karte() : const {};
      kontakt(a);
      lage.bremseFuer[a.adresse] = 1;
      final m = await kern.sendMessage(a.adresse, 'einzeln');
      expect(
          await warteBis(
              () => lage.gesendet.any((x) => x.an == a.adresse),
              frist: RealMessengerCore.bremsPauseAnfang * 3),
          isTrue,
          reason: 'sie lag, bis die App neu verband');
      expect(
          await warteBis(() =>
              kern.ablageFuerTest.nachricht(a.adresse, kern.myId, m.id)!.status ==
              MessageStatus.sent),
          isTrue);
    });

    test('L2: IN EINER GRUPPE OHNE MICH WIRD NICHTS "GESENDET"', () async {
      kern.ablageFuerTest.speichereGruppe(Gruppe(
          id: gid,
          name: 'G',
          admin: 'x',
          mitglieder: const ['x', 'y'],
          aktiv: false));
      final m = await kern.sendMessage(gid, 'ins Leere');
      expect(await statusNach(m.id), MessageStatus.failed,
          reason: 'bis 25.09.2026 kam hier "gesendet" heraus');
      // "Erneut senden" bringt hier nichts, aber sie bleibt auch nicht haengen.
      expect(await kern.sendeErneut(gid, m.id), isTrue);
      expect(await statusNach(m.id), MessageStatus.failed);
    });

    test('EINE GEPLANTE LAESST SICH AENDERN, UND NIEMAND ERFAEHRT DAVON', () async {
      final a = await Absender.neu();
      lage.buendel = (wen) => wen == a.adresse ? a.karte() : const {};
      kontakt(a);
      final m = await kern.sendMessage(a.adresse, 'alter Text',
          um: jetzt().add(const Duration(milliseconds: 1500)));
      final neu = await kern.bearbeite(a.adresse, m.id, 'neuer Text');
      expect(neu.text, 'neuer Text');
      expect(neu.bearbeitet, isFalse);
      expect(neu.geplantFuer, isNotNull);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(lage.gesendet.where((x) => x.an == a.adresse), isEmpty,
          reason: 'eine Bearbeitung zu etwas, das noch niemand hat');
      MessageStatus stand() => kern.ablageFuerTest.nachricht(a.adresse, kern.myId, m.id)!.status;
      expect(await warteBis(() => stand() == MessageStatus.sent), isTrue);
      expect(lage.gesendet.where((x) => x.an == a.adresse), hasLength(1));
      // Ab jetzt gelten die gewoehnlichen Regeln.
      expect((await kern.bearbeite(a.adresse, m.id, 'noch neuer')).bearbeitet, isTrue);
    });

    test('ERNEUT SENDEN: EINE GESCHEITERTE GEHT HINAUS, GENAU EINMAL, ALS DIESELBE',
        () async {
      final a = await Absender.neu();
      lage.buendel = (wen) => wen == a.adresse ? a.karte() : const {};
      kontakt(a);
      final ablage = kern.ablageFuerTest;
      // So steht sie nach dem Einspielen einer Sicherung da.
      ablage.speichereEigene(Message(
          id: 'alt-1',
          chatId: a.adresse,
          senderId: kern.myId,
          text: 'nie hinausgegangen',
          isMine: true,
          timestamp: DateTime.now().toUtc().subtract(const Duration(days: 3)),
          status: MessageStatus.failed));
      MessageStatus stand() => ablage.nachricht(a.adresse, kern.myId, 'alt-1')!.status;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(stand(), MessageStatus.failed, reason: 'von selbst geht sie nicht');
      expect(await kern.sendeErneut(a.adresse, 'gibt es nicht'), isFalse);

      expect(await kern.sendeErneut(a.adresse, 'alt-1'), isTrue);
      expect(await warteBis(() => stand() == MessageStatus.sent), isTrue);
      expect(lage.gesendet.where((x) => x.an == a.adresse), hasLength(1));
      expect(ablage.verlauf(a.adresse), hasLength(1));
      // Ist sie draussen, gibt es nichts zu wiederholen.
      expect(await kern.sendeErneut(a.adresse, 'alt-1'), isFalse);
    });
  });
}
