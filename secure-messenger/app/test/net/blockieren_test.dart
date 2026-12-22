// blockieren_test.dart — Absender blockieren, am echten Kern gemessen
// (Paket "blockieren", Dezember 2026, winget-Richtlinie 2.12).
//
// DIE LUECKE: "Ablehnen" loeschte nur den Kontakt, und dieselbe Adresse
// konnte sofort wieder anfragen. Eine Sperrliste gab es nicht.
//
// WAS HIER GEMESSEN WIRD, ist die Zusage aus der Rueckfrage in der App:
// von einer blockierten Adresse wird nichts gespeichert, nichts gemeldet, und
// es geht nichts an sie zurueck — keine Quittung, keine Absage. Nur der
// EIGENE Relay bekommt seinen Nachweis, damit die Zeile dort verschwindet.
//
// Aufbau wie in kontaktzustand_test.dart: jeder Absender hat einen eigenen
// libsignal-Speicher und verschluesselt echt, nachgebaut ist nur der
// Transport.

import 'dart:io';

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

void main() {
  late Directory ordner;
  late Relaylage lage;
  late RealMessengerCore kern;
  late List<String> woerter;
  late ZaehlRelay relay;
  final buendelJe = <String, RelayBundleResponse>{};
  final eingang = <Message>[];
  final ereignisse = <ContactEvent>[];

  Future<bool> warteBis(bool Function() fertig,
      {Duration frist = const Duration(seconds: 5)}) async {
    final ende = DateTime.now().add(frist);
    while (!fertig() && DateTime.now().isBefore(ende)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    return fertig();
  }

  setUp(() async {
    buendelJe.clear();
    eingang.clear();
    ereignisse.clear();
    ordner = await Directory.systemTemp.createTemp('bitdm-blockieren');
    lage = Relaylage();
    kern = RealMessengerCore(
      secretStore: SpeicherImKopf(),
      databasePath: '${ordner.path}${Platform.pathSeparator}t.db',
      relayUri: Uri.parse('http://127.0.0.1:1'),
      relayFactory: (uri, id) => relay = ZaehlRelay(id, lage),
    );
    kern.quittungsVerzug = () => Duration.zero;
    await kern.initialize();
    woerter = await kern.createIdentity();
    await kern.connect();
    kern.incomingMessages.listen(eingang.add);
    kern.contactEvents.listen(ereignisse.add);
  });

  tearDown(() async {
    await kern.dispose();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {}
  });

  Future<RelayBundleResponse> buendel({int nr = 0}) async {
    final store = SignalStoreRepository(kern.datenbankFuerTest)
        .openStore(await KeyDerivation.fromMnemonic(woerter));
    return buendelAusSpeicher(store, nr: nr);
  }

  /// Schickt [p] von [a] an den Kern, wie der Relay es zustellen wuerde, und
  /// wartet, bis der Kern den Umschlag bestaetigt hat — verarbeitet oder
  /// verworfen, beides endet mit dem Nachweis.
  Future<void> wirfEin(Absender a, Payload p, int q) async {
    final b = buendelJe[a.adresse] ??= await buendel(nr: buendelJe.length);
    relay.herein(RelayMessage(
        from: a.adresse,
        ciphertext: await a.an(kern.myId, b, p),
        at: DateTime.now().toUtc(),
        q: q));
    expect(await warteBis(() => relay.bestaetigt.contains(q)), isTrue,
        reason: 'verworfen heisst nicht: beim Relay liegengelassen');
  }

  void kontakt(Absender a, ContactState zustand) =>
      kern.ablageFuerTest.speichereKontakt(Contact(
          id: a.adresse, addedAt: DateTime.now().toUtc(), state: zustand));

  DateTime jetzt() => DateTime.now().toUtc();

  /// Was an [a] hinausgehen sollte — auch abgewiesene Versuche zaehlen.
  int anIhn(Absender a) => lage.versucht.where((v) => v.an == a.adresse).length;

  /// Kurz warten, damit eine Quittung, die faelschlich hinausginge, auch
  /// wirklich Zeit dazu hatte (der Verzug steht auf null).
  Future<void> ruhe() => Future<void>.delayed(const Duration(milliseconds: 150));

  group('Eine blockierte Adresse', () {
    test('KOMMT NICHT DURCH: KEINE ANFRAGE, KEIN VERLAUF, KEINE MELDUNG',
        () async {
      final a = await Absender.neu();
      await kern.blockiere(a.adresse);

      await wirfEin(a, Payload.text('b-1', 'hallo', jetzt()), 101);
      await wirfEin(
          a, Payload.control(PayloadKind.contactRequest, 'b-2', jetzt()), 102);
      await ruhe();

      expect(await kern.getContacts(), isEmpty,
          reason: 'eine blockierte Adresse darf keine Anfrage anlegen');
      expect(eingang, isEmpty, reason: 'keine Nachricht, also keine Meldung');
      expect(ereignisse, isEmpty);
      expect(anIhn(a), 0,
          reason: 'keine Empfangsbestaetigung an den Absender');
    });

    test('ZUM VERGLEICH: OHNE BLOCKIERUNG WIRD SIE ANFRAGE, UND MIT DER '
        'ANNAHME KOMMT DIE QUITTUNG', () async {
      // Ohne diese Gegenprobe saehe der Test oben auch dann gruen aus, wenn
      // der Aufbau gar nichts zustellen koennte.
      final a = await Absender.neu();
      await wirfEin(a, Payload.text('v-1', 'hallo', jetzt()), 103);

      expect(await warteBis(() => eingang.isNotEmpty), isTrue);
      expect((await kern.getContacts()).single.state,
          ContactState.incomingPending);
      // Erst mit der Annahme, siehe den naechsten Test.
      await kern.acceptRequest(a.adresse);
      expect(await warteBis(() => anIhn(a) > 0), isTrue,
          reason: 'eine gewoehnliche Nachricht wird quittiert');
    });

    test('EINE OFFENE ANFRAGE BEKOMMT KEIN LEBENSZEICHEN (G2, Fund 11)',
        () async {
      // Eine Zustellquittung sagte jedem Fremden: diese Adresse wird benutzt,
      // und ihr Geraet ist gerade am Netz. Auch wer danach ablehnt oder
      // blockiert, hatte das schon verraten.
      final a = await Absender.neu();
      await wirfEin(a, Payload.text('o-1', 'hallo', jetzt()), 141);
      await wirfEin(a, Payload.text('o-2', 'noch da?', jetzt()), 142);
      await wirfEin(a, Payload.text('o-2', 'noch da?', jetzt()), 143);
      expect(await warteBis(() => eingang.length == 2), isTrue);
      await kern.markRead(a.adresse);
      await ruhe();
      expect(anIhn(a), 0,
          reason: 'weder "zugestellt" noch "gelesen", solange die Anfrage '
              'offen ist');
      expect(kern.ablageFuerTest.ausgang(), isEmpty,
          reason: 'sonst ginge es beim naechsten Verbinden hinaus');
    });

    test('ABLEHNEN UND BLOCKIEREN: DIE ANFRAGE GEHT OHNE ABSAGE UND KOMMT NICHT '
        'WIEDER', () async {
      final a = await Absender.neu();
      await wirfEin(a,
          Payload.control(PayloadKind.contactRequest, 'r-1', jetzt()), 104);
      expect((await kern.getContacts()).single.state,
          ContactState.incomingPending);
      final vorher = anIhn(a);

      await kern.blockiere(a.adresse);
      await ruhe();
      expect(await kern.getContacts(), isEmpty, reason: 'die Karte ist weg');
      expect(anIhn(a), vorher,
          reason: 'anders als "Ablehnen" geht keine Absage hinaus');
      expect((await kern.getBlockierte()).map((b) => b.adresse), [a.adresse]);

      // Dieselbe Adresse fragt noch einmal an — und bleibt draussen.
      await wirfEin(a,
          Payload.control(PayloadKind.contactRequest, 'r-2', jetzt()), 105);
      await wirfEin(a, Payload.text('r-3', 'bitte', jetzt()), 106);
      await ruhe();
      expect(await kern.getContacts(), isEmpty,
          reason: 'genau das war die Luecke: sie konnte sofort wieder anfragen');
      expect(anIhn(a), vorher);
    });

    test('EIN AKTIVER KONTAKT: VERLAUF WEG, DANACH NICHTS MEHR', () async {
      final a = await Absender.neu();
      kontakt(a, ContactState.active);
      await wirfEin(a, Payload.text('k-1', 'vorher', jetzt()), 107);
      expect(await warteBis(() => anIhn(a) > 0), isTrue);
      expect(await kern.getMessages(a.adresse), hasLength(1));

      await kern.blockiere(a.adresse);
      await ruhe();
      final vorher = anIhn(a);
      eingang.clear();
      expect((await kern.getContacts()).map((k) => k.id),
          isNot(contains(a.adresse)),
          reason: 'der Kontakt samt Verlauf verschwindet von diesem Geraet');

      await wirfEin(a, Payload.text('k-2', 'nachher', jetzt()), 108);
      await wirfEin(a,
          Payload.control(PayloadKind.contactAccept, 'k-3', jetzt()), 109);
      await ruhe();
      expect(eingang, isEmpty);
      expect(await kern.getContacts(), isEmpty);
      expect(anIhn(a), vorher, reason: 'keine Quittung mehr an ihn');
    });

    test('AUFHEBEN: SIE KANN WIEDER SCHREIBEN', () async {
      final a = await Absender.neu();
      await kern.blockiere(a.adresse);
      await wirfEin(a, Payload.text('a-1', 'blockiert', jetzt()), 110);
      expect(await kern.getContacts(), isEmpty);

      await kern.hebeBlockierungAuf(a.adresse);
      expect(await kern.getBlockierte(), isEmpty);

      await wirfEin(a, Payload.text('a-2', 'wieder da', jetzt()), 111);
      expect(await warteBis(() => eingang.isNotEmpty), isTrue);
      expect(eingang.single.text, 'wieder da',
          reason: 'was waehrend der Blockierung kam, bleibt verworfen');
      expect((await kern.getContacts()).single.state,
          ContactState.incomingPending);
    });

    test('WER SIE SELBST HINZUFUEGT, HEBT DIE BLOCKIERUNG AUF', () async {
      // Sonst verwuerfe dieses Geraet die Zusage auf die eigene Anfrage, und
      // der Kontakt stuende fuer immer auf "wartet".
      final a = await Absender.neu();
      await kern.blockiere(a.adresse);
      await kern.addContact(a.adresse);
      expect(await kern.getBlockierte(), isEmpty);
    });

    test('DIE EIGENE ADRESSE UND UNSINN LASSEN SICH NICHT BLOCKIEREN', () async {
      await expectLater(kern.blockiere(kern.myId),
          throwsA(isA<InvalidAddressException>()));
      await expectLater(kern.blockiere('keine adresse'),
          throwsA(isA<InvalidAddressException>()));
      expect(await kern.getBlockierte(), isEmpty);
    });
  });

  group('In einer gemeinsamen Gruppe', () {
    const gid = 'g-AAAAAAAAAAAAAAAAAAAAAA';
    late Absender a;
    late Absender b;

    setUp(() async {
      a = await Absender.neu();
      b = await Absender.neu();
      kontakt(a, ContactState.active);
      kontakt(b, ContactState.active);
      kern.ablageFuerTest.speichereGruppe(Gruppe(
          id: gid,
          name: 'G',
          admin: a.adresse,
          mitglieder: [a.adresse, b.adresse, kern.myId]));
      await kern.blockiere(a.adresse);
    });

    test('SEINE NACHRICHTEN KOMMEN NICHT AN, DIE DER ANDEREN SCHON', () async {
      await wirfEin(
          a, Payload.inGruppe(gid, Payload.text('gn-1', 'von a', jetzt())), 120);
      await wirfEin(
          b, Payload.inGruppe(gid, Payload.text('gn-2', 'von b', jetzt())), 121);

      expect(await warteBis(() => eingang.isNotEmpty), isTrue,
          reason: 'die Nachricht des anderen Mitglieds muss ankommen');
      await ruhe();
      final verlauf = await kern.getMessages(gid);
      expect(verlauf.map((m) => m.text), ['von b']);
      expect(eingang.map((m) => m.senderId), [b.adresse]);
      expect(anIhn(a), 0, reason: 'auch in der Gruppe keine Quittung an ihn');
      expect(await warteBis(() => anIhn(b) > 0), isTrue,
          reason: 'zum Vergleich: der andere bekommt seine');
    });

    test('AUCH SEIN 1:1-WEG BLEIBT ZU', () async {
      await wirfEin(a, Payload.text('d-1', 'privat', jetzt()), 122);
      await ruhe();
      expect(eingang, isEmpty);
      expect((await kern.getContacts()).map((k) => k.id),
          isNot(contains(a.adresse)));
      expect(anIhn(a), 0);
    });

    test('SEIN GRUPPENSTAND GILT WEITER — SONST LIEFE DIE GRUPPE AUSEINANDER',
        () async {
      final neu = Gruppe(
          id: gid,
          name: 'Neu',
          admin: a.adresse,
          mitglieder: [a.adresse, b.adresse, kern.myId],
          version: 2);
      await wirfEin(
          a, Payload.gruppenStand('st-1', gid, neu.standText(), jetzt()), 123);
      expect(
          await warteBis(() =>
              kern.ablageFuerTest.gruppe(gid)?.name == 'Neu'),
          isTrue);
    });
  });
}
