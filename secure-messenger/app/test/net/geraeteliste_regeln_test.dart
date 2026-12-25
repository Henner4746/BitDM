// geraeteliste_regeln_test.dart — wie weit eine Fassung vor der bekannten
// liegen darf, wenn sie nicht der Relay auf eigene Nachfrage liefert
// (docs/GERAETEABMELDUNG.md §12.3 Regel 6).
//
// Gegen die Attrappe und mit echten Gegenstellen, aus denselben Gruenden wie
// in geraeteliste_verschwiegen_test.dart.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/geraeteliste.dart';
import 'package:bitdm/core/net/payload.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/net/relay_protocol.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/absender.dart';
import '../support/relay_attrappe.dart';
import '../support/signal_hilfe.dart';
import 'geraeteliste_verschwiegen_test.dart' show Gegenstelle, jetzt;
import 'mehrgeraete_riegel_test.dart' show NahAttrappe;

/// Die groesste Epoche, die das Format zulaesst (2^53).
const int hoechste = 9007199254740992;

void main() {
  late Directory ordner;
  late SpeicherImKopf tresor;
  late Relaylage lage;
  late NahAttrappe nah;
  late RealMessengerCore kern;
  late List<String> woerter;
  late List<Message> angekommen;
  final abos = <StreamSubscription<Object?>>[];
  final karten = <String, Map<String, Object?> Function()>{};
  var q = 1000;
  var kernBuendelNr = 0;

  Future<bool> warteBis(bool Function() fertig,
      {Duration frist = const Duration(seconds: 10)}) async {
    final ende = DateTime.now().add(frist);
    while (!fertig() && DateTime.now().isBefore(ende)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    return fertig();
  }

  void baue({String relayUri = 'http://127.0.0.1:1'}) {
    nah = NahAttrappe();
    kern = RealMessengerCore(
      secretStore: tresor,
      databasePath: '${ordner.path}${Platform.pathSeparator}k.db',
      relayUri: Uri.parse(relayUri),
      relayFactory: (uri, id) {
        final r = ZaehlRelay(id, lage);
        lage.gebaut.add(r);
        return r;
      },
      nahFactory: () => nah,
    );
    kern.quittungsVerzug = () => Duration.zero;
    abos.add(kern.incomingMessages.listen(angekommen.add));
  }

  Future<void> beende() async {
    for (final a in abos) {
      await a.cancel();
    }
    abos.clear();
    await kern.dispose();
    await nah.dispose();
  }

  setUp(() async {
    await signalBereit();
    RealMessengerCore.geraeteNachweisPflicht = false;
    ordner = await Directory.systemTemp.createTemp('bitdm-regeln');
    karten.clear();
    tresor = SpeicherImKopf();
    angekommen = [];
    lage = Relaylage()
      ..liste = []
      ..kenntListen = true
      ..buendel = (wen) => karten[wen]?.call() ?? <String, Object?>{};
    baue();
    await kern.initialize();
    woerter = await kern.createIdentity();
    await kern.connect();
    lage.listeJe[kern.myId] = [kern.geraetId];
    expect(kern.geraeteStand, ListenStand.mitglied);
  });

  tearDown(() async {
    await beende();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {
      // Windows gibt Handles verzoegert frei.
    }
  });

  ZaehlRelay relay() => lage.gebaut.last as ZaehlRelay;

  Future<RelayBundleResponse> kernBuendel() async => buendelAusSpeicher(
      SignalStoreRepository(kern.datenbankFuerTest)
          .openStore(await KeyDerivation.fromMnemonic(woerter)),
      nr: kernBuendelNr++);

  Set<int> sitzungenZu(Gegenstelle x) => {
        for (final r in kern.datenbankFuerTest.raw
            .select('SELECT address FROM sessions'))
          if ((r['address']! as String).startsWith('${x.adresse}:'))
            int.parse((r['address']! as String).split(':').last),
      };

  Set<int> geraeteAn(String adresse, int ab) => {
        for (final s in lage.gesendet.skip(ab))
          if (s.an == adresse) s.geraet,
      };

  /// Die Epoche der Liste, die der Kern von [x] kennt — 0 ohne.
  int gemerkt(Gegenstelle x) {
    final roh = kern.datenbankFuerTest.meta('geraeteliste:${x.adresse}');
    return roh == null
        ? 0
        : Geraeteliste.pruefe(jsonDecode(roh), adresse: x.adresse).epoche;
  }

  String? ankuendigung(Gegenstelle x) =>
      kern.datenbankFuerTest.meta('geraeteliste_ank:${x.adresse}');

  void alsKontakt(Gegenstelle x) => kern.ablageFuerTest.speichereKontakt(
      Contact(id: x.adresse, addedAt: jetzt(), state: ContactState.active));

  /// [x] ist Kontakt, und der Kern kennt seine Liste [eins] (null: keine).
  /// Der Relay liefert danach, was in `lage.listen` steht.
  Future<void> verbinde(Gegenstelle x, List<int> geraete,
      {Geraeteliste? eins, bool Function()? mitSig}) async {
    if (eins != null) lage.listen[x.adresse] = eins.alsJson();
    lage.listeJe[x.adresse] = geraete;
    karten[x.adresse] = () => {
          ...x.karte([
            for (final g in geraete)
              x.geraetekarte(g, mitSig: mitSig?.call() ?? true),
          ]),
          'geraeteliste': ?lage.listen[x.adresse],
        };
    alsKontakt(x);
    final ab = lage.gesendet.length;
    await kern.sendMessage(x.adresse, 'hallo');
    expect(await warteBis(() => geraeteAn(x.adresse, ab).containsAll(geraete)),
        isTrue);
    expect(gemerkt(x), eins?.epoche ?? 0);
  }

  /// Ein Umschlag von Geraet [g] kommt herein. Rueckgabe: ob die Nachricht im
  /// Verlauf ankam. Quittiert wird in jedem Fall.
  Future<bool> kommtAn(Gegenstelle x, int g, Payload p,
      {bool neu = false, bool nachweis = true}) async {
    if (neu) {
      await x.speicher[g]!.deleteSession(adr(kern.myId, kern.geraetId));
    }
    final umschlag = await x.schreibe(g, kern.myId, kern.geraetId, p,
        buendel: await kernBuendel(), nachweis: nachweis);
    final n = q++;
    relay().herein(RelayMessage(
        from: x.adresse,
        vonGeraet: g,
        ciphertext: umschlag,
        at: jetzt(),
        q: n));
    expect(await warteBis(() => relay().bestaetigt.contains(n)), isTrue,
        reason: 'quittiert, sonst kaeme derselbe Umschlag wieder');
    return warteBis(() => angekommen.any((m) => m.id == p.messageId),
        frist: const Duration(milliseconds: 300));
  }

  Payload text(String id, {int? le, String? lh}) => Payload.text(id, id, jetzt())
      .gestempelt(listenEpoche: le, listenHash: lh, kenntEpoche: 1);

  Payload alsNachricht(String id, Geraeteliste l) =>
      Payload.geraeteliste(id, l.alsJson(), jetzt()).gestempelt(
          listenEpoche: l.epoche, listenHash: l.kurzHash, kenntEpoche: 1);

  // ═══════════════════════════════════════════════ Wie weit voraus (Regel 6)

  group('Eine Fassung, die nicht der Relay lieferte', () {
    test('ZU WEIT VORAUS WIRD NICHT UEBERNOMMEN — die naechste echte gilt',
        () async {
      final x = await Gegenstelle.mit([1, 7]);
      final eins = x.fassung(1, [1, 7], von: 1);
      await verbinde(x, [1, 7], eins: eins);

      await kommtAn(x, 7, alsNachricht('hoch', x.fassung(hoechste, [7], von: 7)));
      expect(gemerkt(x), 1);
      expect(ankuendigung(x), isNull,
          reason: 'auch ihr Stempel kuendigt nichts an');

      final zwei = x.fassung(2, [1], von: 1);
      await kommtAn(x, 1, alsNachricht('zurueck', zwei));
      expect(gemerkt(x), 2);
      expect(sitzungenZu(x), {1});
      expect(
          await kommtAn(x, 1, text('m-2', le: 2, lh: zwei.kurzHash)), isTrue);
    });

    test('GENAU 64 VORAUS GEHT NOCH, 65 nicht; ohne bekannte Fassung bis 4096',
        () async {
      final x = await Gegenstelle.mit([1]);
      await verbinde(x, [1], eins: x.fassung(1, [1], von: 1));
      await kommtAn(x, 1, alsNachricht('a', x.fassung(66, [1], von: 1)));
      expect(gemerkt(x), 1);
      await kommtAn(x, 1, alsNachricht('b', x.fassung(65, [1], von: 1)));
      expect(gemerkt(x), 65);
      await kommtAn(x, 1, alsNachricht('c', x.fassung(129, [1], von: 1)));
      expect(gemerkt(x), 129, reason: 'gezaehlt wird ab der bekannten');

      final y = await Gegenstelle.mit([1]);
      await verbinde(y, [1]);
      await kommtAn(y, 1, alsNachricht('d', y.fassung(4097, [1], von: 1)));
      expect(gemerkt(y), 0);
      expect(ankuendigung(y), isNull);
      await kommtAn(y, 1, alsNachricht('e', y.fassung(4096, [1], von: 1)));
      expect(gemerkt(y), 4096);
    });

    test('EIN ZU HOHER STEMPEL ZAEHLT WIE KEINER: die Nachricht kommt an, '
        'angekuendigt ist nichts', () async {
      final x = await Gegenstelle.mit([1, 7]);
      final eins = x.fassung(1, [1, 7], von: 1);
      await verbinde(x, [1, 7], eins: eins);

      expect(
          await kommtAn(x, 7, text('hoch', le: hoechste, lh: eins.kurzHash)),
          isTrue);
      expect(ankuendigung(x), isNull);
      expect(await kommtAn(x, 1, text('m-1', le: 1, lh: eins.kurzHash)), isTrue,
          reason: 'die anderen Geraete sprechen weiter fuer die Adresse');
      final ab = lage.gesendet.length;
      await kern.sendMessage(x.adresse, 'an beide');
      expect(await warteBis(() => geraeteAn(x.adresse, ab).length == 2), isTrue);

      // UND WIE KEINER AUCH DANN, wenn die Liste veraltet ist: Geraet 1
      // kuendigt Fassung 2 an, die der Relay nicht ausliefert.
      final zwei = x.fassung(2, [1], von: 1);
      expect(await kommtAn(x, 1, text('m-2', le: 2, lh: zwei.kurzHash)), isTrue);
      expect(ankuendigung(x), isNotNull);
      expect(
          await kommtAn(x, 7, text('hoch-2', le: hoechste, lh: eins.kurzHash)),
          isFalse);
      expect(jsonDecode(ankuendigung(x)!), containsPair('e', 2));
    });

    test('DIE ANTWORT DES RELAYS AUF EIGENE NACHFRAGE HAT KEINE GRENZE: wer '
        'viel verpasst hat, holt so auf', () async {
      // Ein Stempel weit voraus loest die Nachfrage aus.
      final x = await Gegenstelle.mit([1, 7]);
      await verbinde(x, [1, 7], eins: x.fassung(1, [1, 7], von: 1));
      final xSpaet = x.fassung(100, [1], von: 1);
      lage.listen[x.adresse] = xSpaet.alsJson();
      expect(await kommtAn(x, 1, text('m', le: 100, lh: xSpaet.kurzHash)), isTrue);
      expect(await warteBis(() => gemerkt(x) == 100), isTrue);
      expect(await warteBis(() => !sitzungenZu(x).contains(7)), isTrue);

      // Und eine direkt zugestellte Liste ebenso.
      final y = await Gegenstelle.mit([1, 7]);
      await verbinde(y, [1, 7], eins: y.fassung(1, [1, 7], von: 1));
      final ySpaet = y.fassung(5000, [1], von: 1);
      lage.listen[y.adresse] = ySpaet.alsJson();
      await kommtAn(y, 1, alsNachricht('l', ySpaet));
      expect(await warteBis(() => gemerkt(y) == 5000), isTrue);
    });
  });
}
