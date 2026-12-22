// neues_geraet_test.dart — Handy verloren, keine Sicherung, neu eingerichtet
// (Nacht vom 22.12.2026, Paket "zustellung").
//
// Was ein Freund in der Zwischenzeit schrieb, liegt fuer das ALTE Geraet beim
// Relay und ist fuer niemanden mehr lesbar. Beim Absender stand "gesendet",
// und dabei blieb es. Jetzt reicht seine App es dem neuen Geraet nach.

import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/envelope.dart';
import 'package:bitdm/core/net/payload.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/absender.dart';
import '../support/relay_attrappe.dart';
import '../support/signal_hilfe.dart';

void main() {
  late Directory ordner;
  late Relaylage lage;
  late RealMessengerCore kern;
  late List<String> meineWoerter;
  late RelayAttrappe relay;
  late Absender altesHandy;
  late Absender neuesHandy;
  late String bob;
  var schluesselNr = 0;

  Future<bool> warteBis(bool Function() fertig,
      {Duration frist = const Duration(seconds: 8)}) async {
    final ende = DateTime.now().add(frist);
    while (!fertig() && DateTime.now().isBefore(ende)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    return fertig();
  }

  Future<void> ruhe([int ms = 300]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  DateTime jetzt() => DateTime.now().toUtc();

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('bitdm-neues-geraet');
    lage = Relaylage();
    kern = RealMessengerCore(
      secretStore: SpeicherImKopf(),
      databasePath: '${ordner.path}${Platform.pathSeparator}t.db',
      relayUri: Uri.parse('http://127.0.0.1:1'),
      relayFactory: (uri, id) {
        final r = RelayAttrappe(id, lage);
        lage.gebaut.add(r);
        return relay = r;
      },
    );
    kern.quittungsVerzug = () => Duration.zero;
    await kern.initialize();
    meineWoerter = await kern.createIdentity();
    schluesselNr = 0;
    final bobsWoerter = Bip39.generate();
    altesHandy = await Absender.neu(woerter: bobsWoerter);
    neuesHandy = await Absender.neu(woerter: bobsWoerter);
    bob = altesHandy.adresse;
    lage.buendel = (wen) => wen == bob ? altesHandy.karte() : const {};
    await kern.connect();
    kern.ablageFuerTest.speichereKontakt(
        Contact(id: bob, addedAt: jetzt(), state: ContactState.active));
  });

  tearDown(() async {
    await kern.dispose();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {}
  });

  /// [p] von einem von Bobs Geraeten an den Kern.
  Future<void> wirfEin(Absender a, int geraet, Payload p) async {
    final store = SignalStoreRepository(kern.datenbankFuerTest)
        .openStore(await KeyDerivation.fromMnemonic(meineWoerter));
    relay.herein(RelayMessage(
        from: a.adresse,
        vonGeraet: geraet,
        ciphertext: await a.an(
            kern.myId, await buendelAusSpeicher(store, nr: schluesselNr++), p),
        at: jetzt()));
  }

  /// Was an Bobs Geraet [geraet] ging, von [leser] entschluesselt.
  Future<List<Payload>> gelesenVon(Absender leser, int geraet) async => [
        for (final g in lage.gesendet
            .where((g) => g.an == bob && g.geraet == geraet)
            .toList())
          Payload.fromBytes(await Envelope.fromBytes(g.umschlag)
              .decrypt(chiffreVon(leser.store, geraet: geraet), adr(kern.myId))),
      ];
  int zahl(int geraet) =>
      lage.gesendet.where((g) => g.an == bob && g.geraet == geraet).length;

  Future<List<String>> schreibe(List<String> texte) async {
    final ids = <String>[];
    for (final t in texte) {
      ids.add((await kern.sendMessage(bob, t)).id);
    }
    expect(await warteBis(() => zahl(1) == texte.length), isTrue);
    await ruhe(100);
    return ids;
  }

  MessageStatus status(String id) =>
      kern.ablageFuerTest.nachricht(bob, kern.myId, id)!.status;
  void setze(String sql, List<Object?> werte) =>
      kern.datenbankFuerTest.transaction((raw) => raw.execute(sql, werte));

  test('DAS NEUE HANDY BEKOMMT, WAS NOCH UNTERWEGS WAR: alt vor neu, nichts '
      'doppelt', () async {
    final ids = await schreibe(['eins', 'zwei', 'drei']);
    // Die zweite kam noch an, bevor das Handy weg war.
    kern.ablageFuerTest
        .setzeStatus(bob, kern.myId, ids[1], MessageStatus.delivered);

    await wirfEin(neuesHandy, 57,
        Payload.control(PayloadKind.contactRequest, 'anfrage-1', jetzt()));
    expect(await warteBis(() => zahl(57) >= 3), isTrue,
        reason: 'beim Absender stand weiter "gesendet", und Bob sah nie etwas');
    await ruhe();

    final da = await gelesenVon(neuesHandy, 57);
    expect([for (final p in da) if (p.kind == PayloadKind.text) p.text],
        ['eins', 'drei']);
    expect([for (final p in da) if (p.kind == PayloadKind.text) p.messageId],
        [ids[0], ids[2]],
        reason: 'eine neue Kennung waere auf einem zweiten Geraet eine zweite '
            'Nachricht');
    expect(status(ids[0]), MessageStatus.sent);
    expect(zahl(1), 3 + 1, reason: 'ans alte Handy nur noch die Zusage');
    expect(kern.ablageFuerTest.nachzuegler(), isEmpty);

    // Und die Quittung vom neuen Handy zaehlt.
    relay.herein(RelayMessage(
        from: bob,
        vonGeraet: 57,
        ciphertext: await neuesHandy.rohAn(
            kern.myId,
            await buendelAusSpeicher(SignalStoreRepository(kern.datenbankFuerTest)
                .openStore(await KeyDerivation.fromMnemonic(meineWoerter))),
            Payload(
                kind: PayloadKind.deliveryReceipt,
                messageId: 'q-1',
                sentAt: jetzt(),
                refs: [ids[0], ids[2]]).toBytes()),
        at: jetzt()));
    expect(await warteBis(() => status(ids[2]) == MessageStatus.delivered), isTrue);
  });

  test('WAS AELTER ALS VIERZEHN TAGE IST, geht nur auf Wunsch noch einmal',
      () async {
    final ids = await schreibe(['alt', 'neu']);
    setze('UPDATE messages SET schon_beim_relay = ? WHERE id = ?', [
      jetzt().subtract(const Duration(days: 15)).millisecondsSinceEpoch,
      ids[0]
    ]);
    await wirfEin(neuesHandy, 57,
        Payload.control(PayloadKind.contactRequest, 'anfrage-1', jetzt()));
    expect(await warteBis(() => zahl(57) >= 2), isTrue);
    await ruhe();
    expect([
      for (final p in await gelesenVon(neuesHandy, 57))
        if (p.kind == PayloadKind.text) p.text
    ], ['neu']);
  });

  test('DASSELBE GERAET MIT NEUER SITZUNG bekommt nichts nach: dort wurde der '
      'Kontakt entfernt oder blockiert', () async {
    await schreibe(['eins', 'zwei']);
    await wirfEin(neuesHandy, 1,
        Payload.control(PayloadKind.contactRequest, 'anfrage-1', jetzt()));
    expect(await warteBis(() => zahl(1) == 3), isTrue, reason: 'die Zusage');
    await ruhe();
    expect(zahl(1), 3);
    expect(kern.ablageFuerTest.nachzuegler(), isEmpty);
  });

  test('OHNE FREUNDSCHAFT GEHT NICHTS NACH', () async {
    await schreibe(['eins']);
    kern.ablageFuerTest.speichereKontakt(Contact(
        id: bob, addedAt: jetzt(), state: ContactState.incomingPending));
    await wirfEin(
        neuesHandy, 57, Payload.text('hallo-1', 'bin wieder da', jetzt()));
    expect(
        await warteBis(() => kern.ablageFuerTest
            .verlauf(bob)
            .any((m) => m.text == 'bin wieder da')),
        isTrue);
    await ruhe();
    expect(kern.ablageFuerTest.nachzuegler(), isEmpty);
  });

  test('SCHREIBT MAN SELBST ZUERST, findet die Auffrischung das neue Handy',
      () async {
    await schreibe(['eins']);
    lage.listeJe[bob] = [57];
    lage.buendel = (wen) => wen == bob
        ? {
            ...neuesHandy.karte(),
            'geraete': [
              {...neuesHandy.karte(), 'device_id': 57}
            ],
          }
        : const {};
    kern.ablageFuerTest.setzeGeraeteGeprueft(bob, 0);
    await kern.sendMessage(bob, 'zwei');
    expect(await warteBis(() => zahl(57) == 2), isTrue);
    expect({for (final p in await gelesenVon(neuesHandy, 57)) p.text},
        {'eins', 'zwei'});
  });

  // Gefunden am 22.12.2026: 3 von 320 Laeufen von n_geraete_test.dart. Erst
  // nach dem Senden wurde gefragt, welches Geraet noch keine Schluessel hat —
  // hatte es sie inzwischen, fehlte ihm die Nachricht fuer immer.
  group('MELDET SICH DAS NEUE HANDY, WAEHREND DIE NACHRICHT HINAUSGEHT', () {
    void mittendrin() => lage.beimSenden = (an, geraet) async {
          lage.beimSenden = null;
          await wirfEin(neuesHandy, 57,
              Payload.control(PayloadKind.contactRequest, 'anfrage-1', jetzt()));
          expect(await warteBis(() => zahl(57) >= 1), isTrue, reason: 'die Zusage');
        };

    /// [post]: wie viele Umschlaege das neue Handy insgesamt bekommt.
    Future<void> genauEinmal(String text, {required int post}) async {
      expect(await warteBis(() => zahl(57) >= post), isTrue,
          reason: 'auf dem neuen Handy fehlt "$text" fuer immer');
      await ruhe();
      final da = await gelesenVon(neuesHandy, 57);
      final texte = [
        for (final p in da) p.kind == PayloadKind.gruppe ? p.innere.text : p.text
      ];
      expect(texte.where((t) => t == text), hasLength(1));
      expect(da, hasLength(post));
      expect(kern.ablageFuerTest.nachzuegler(), isEmpty);
    }

    test('bekommt es sie auch', () async {
      mittendrin();
      final m = await kern.sendMessage(bob, 'mitten hinein');
      await genauEinmal('mitten hinein', post: 2);
      expect(status(m.id), MessageStatus.sent);
    });

    test('auch in einer Gruppe', () async {
      final g = await kern.legeGruppeAn('Wanderung', [bob]);
      expect(await warteBis(() => zahl(1) == 1), isTrue);
      mittendrin();
      await kern.sendMessage(g.id, 'mitten in die Gruppe');
      await genauEinmal('mitten in die Gruppe', post: 3);
    });
  });

  group('Gruppen', () {
    test('DER ADMIN BRINGT DAS NEUE HANDY ZURUECK, sobald es ihn wieder kennt',
        () async {
      final g = await kern.legeGruppeAn('Wanderung', [bob]);
      expect(await warteBis(() => zahl(1) == 1), isTrue);
      await wirfEin(neuesHandy, 57,
          Payload.control(PayloadKind.contactRequest, 'anfrage-1', jetzt()));
      expect(await warteBis(() => zahl(57) == 2), isTrue,
          reason: 'die Gruppe kam erst beim naechsten Umbenennen wieder');
      final da = await gelesenVon(neuesHandy, 57);
      expect([for (final p in da) p.kind],
          [PayloadKind.contactAccept, PayloadKind.gruppenStand],
          reason: 'vor der Zusage nimmt das neue Handy keinen Stand an');
      expect(da.last.gruppe, g.id);
      expect(Gruppe.lies(g.id, da.last.text, adresseTaugt: (_) => true)!.version,
          g.version,
          reason: 'wer die Gruppe noch hat, uebergeht dieselbe Fassung');
    });

    test('auch nach "Annehmen" auf dem neuen Handy', () async {
      await kern.legeGruppeAn('Wanderung', [bob]);
      expect(await warteBis(() => zahl(1) == 1), isTrue);
      await wirfEin(neuesHandy, 57,
          Payload.control(PayloadKind.contactAccept, 'zusage-1', jetzt()));
      expect(await warteBis(() => zahl(57) == 1), isTrue);
      expect((await gelesenVon(neuesHandy, 57)).single.kind,
          PayloadKind.gruppenStand);
    });

    test('NUR DER ADMIN: ein Mitglied verkuendet nichts', () async {
      final g = await kern.legeGruppeAn('Wanderung', [bob]);
      expect(await warteBis(() => zahl(1) == 1), isTrue);
      kern.ablageFuerTest.speichereGruppe(g.copyWith(admin: bob));
      await wirfEin(neuesHandy, 57,
          Payload.control(PayloadKind.contactRequest, 'anfrage-1', jetzt()));
      expect(await warteBis(() => zahl(57) == 1), isTrue);
      await ruhe();
      expect(zahl(57), 1);
    });
  });
}
