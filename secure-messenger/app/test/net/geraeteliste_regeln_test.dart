// geraeteliste_regeln_test.dart — zwei Regeln fuer Geraetelisten
// (docs/GERAETEABMELDUNG.md §12.3 Regel 6 und §12.5).
//
//   * WIE WEIT eine Fassung vor der bekannten liegen darf, wenn sie nicht der
//     Relay auf eigene Nachfrage liefert.
//   * WER EINMAL EINEN GERAETENACHWEIS BRACHTE, laesst ihn nicht wieder weg.
//
// Gegen die Attrappe und mit echten Gegenstellen, aus denselben Gruenden wie
// in geraeteliste_verschwiegen_test.dart.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/crypto/address.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/nah/nahbereich.dart';
import 'package:bitdm/core/net/geraeteliste.dart';
import 'package:bitdm/core/net/payload.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/net/relay_protocol.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libsignal/libsignal.dart';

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

  /// Die App geht zu und wieder auf, auf Wunsch mit einem anderen Relay.
  Future<void> neustart({String relayUri = 'http://127.0.0.1:1'}) async {
    await beende();
    baue(relayUri: relayUri);
    await kern.initialize();
    await kern.connect();
    expect(kern.geraeteStand, ListenStand.mitglied);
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

  // ═══════════════════════ Der Relay hat Daten verloren (GERAETEABMELDUNG §13)

  group('Die Liste einer Gegenstelle nach einem Verlust', () {
    test('EIN ABGEMELDETER SCHLUESSEL BEKOMMT NICHTS, auch wenn eine spaetere '
        'Fassung ihn wieder nennt — ausser sie nennt nur ihn', () async {
      final x = await Gegenstelle.mit([1, 7]);
      await verbinde(x, [1, 7], eins: x.fassung(1, [1, 7], von: 1));
      await kommtAn(x, 1, alsNachricht('zwei', x.fassung(2, [1], von: 1)));
      final drei = x.fassung(3, [1, 7], von: 1);
      await kommtAn(x, 1, alsNachricht('drei', drei));
      expect(gemerkt(x), 3, reason: 'die Fassung gilt');
      lage.listen[x.adresse] = drei.alsJson();

      Future<Set<int>> schreibe(String text) async {
        kern.ablageFuerTest.setzeGeraeteGeprueft(x.adresse, 0);
        final ab = lage.gesendet.length;
        await kern.sendMessage(x.adresse, text);
        await warteBis(() => geraeteAn(x.adresse, ab).isNotEmpty);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        return geraeteAn(x.adresse, ab);
      }

      expect(await schreibe('eins'), {1});
      expect(await kommtAn(x, 7, text('von7'), neu: true), isFalse);
      await neustart();
      expect(await schreibe('nach dem Neustart'), {1});

      // Ausdrueckliches Zuruecksetzen auf dieses eine Geraet (§4).
      final vier = x.fassung(4, [7], von: 7);
      lage.listen[x.adresse] = vier.alsJson();
      expect(await schreibe('zurueckgesetzt'), {7});
      expect(gemerkt(x), 4);
    });

    test('LIEFERT DER RELAY EINE AELTERE, bekommt er die bekannte als Beleg — '
        'einmal, und nur wenn er Belege kennt', () async {
      final x = await Gegenstelle.mit([1]);
      final eins = x.fassung(1, [1], von: 1);
      final fuenf = x.fassung(5, [1], von: 1);
      await verbinde(x, [1], eins: fuenf);
      final ab = lage.eingereicht.length;
      Future<void> frage(Map<String, Object?> liste) async {
        lage.listen[x.adresse] = liste;
        kern.ablageFuerTest.setzeGeraeteGeprueft(x.adresse, 0);
        await kern.sendMessage(x.adresse, 'hallo');
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }

      await frage(eins.alsJson());
      expect(lage.eingereicht.skip(ab), isEmpty, reason: 'Relay bis 3.0.0');
      await neustart();
      final ab2 = lage.eingereicht.length;
      for (var i = 0; i < 2; i++) {
        await frage({...eins.alsJson(), 'beleg': null});
      }
      final e = lage.eingereicht.skip(ab2).single;
      expect(e.zweck, zweckBeleg);
      expect(e.liste.roh, fuenf.roh);
      expect(gemerkt(x), 5);
    });
  });

  // ═════════════════════════════════ Einmal nachgewiesen, immer nachgewiesen

  group('Eine neue Sitzung ohne Geraetenachweis', () {
    test('GEHT, BIS DAS GERAET EINMAL EINEN BRACHTE — auch nach einem '
        'Neustart nicht mehr', () async {
      final x = await Gegenstelle.mit([1, 3]);
      await verbinde(x, [1, 3], eins: x.fassung(1, [1, 3], von: 1));

      expect(await kommtAn(x, 3, text('ohne-1'), neu: true, nachweis: false),
          isTrue,
          reason: 'eine App vor 2.0.1 schickt nie einen');
      expect(await kommtAn(x, 3, text('mit-1'), neu: true), isTrue);
      expect(await kommtAn(x, 3, text('mit-2'), nachweis: false), isTrue,
          reason: 'dieselbe, schon belegte Sitzung: so gehen "tippt" und der '
              'Abschied bis 2.3.1 hinaus');
      expect(await kommtAn(x, 3, text('ohne-2'), neu: true, nachweis: false),
          isFalse);
      expect(sitzungenZu(x), contains(3), reason: 'die alte Sitzung bleibt');
      expect(await kommtAn(x, 1, text('eins'), neu: true, nachweis: false),
          isTrue,
          reason: 'gemerkt je Geraet, nicht je Adresse');

      await neustart();
      expect(await kommtAn(x, 3, text('ohne-3'), neu: true, nachweis: false),
          isFalse);
      expect(await kommtAn(x, 3, text('mit-3'), neu: true), isTrue);
    });

    test('EIN STEMPEL AUS EINER BESTEHENDEN SITZUNG GENUEGT, um ihn ab dann zu '
        'verlangen', () async {
      final x = await Gegenstelle.mit([1, 3]);
      final eins = x.fassung(1, [1, 3], von: 1);
      await verbinde(x, [1, 3], eins: eins);
      // Beide lesen das "hallo" des Kerns und antworten darin: keine
      // Erstnachricht mehr.
      for (final g in [1, 3]) {
        final s = lage.gesendet
            .firstWhere((s) => s.an == x.adresse && s.geraet == g);
        await x.lies(g, s.umschlag, kern.myId, kern.geraetId);
      }
      expect(await kommtAn(x, 1, text('alt')), isTrue);
      expect(
          await kommtAn(x, 3, text('neu', le: 1, lh: eins.kurzHash)), isTrue);

      expect(await kommtAn(x, 1, text('alt-2'), neu: true, nachweis: false),
          isTrue,
          reason: 'eine App ohne Stempel (2.0.0) laeuft weiter');
      expect(await kommtAn(x, 3, text('neu-2'), neu: true, nachweis: false),
          isFalse);
    });

    test('EIN ANDERES GERAET UNTER DERSELBEN KENNUNG FAENGT NEU AN', () async {
      final x = await Gegenstelle.mit([1, 3]);
      await verbinde(x, [1, 3], eins: x.fassung(1, [1, 3], von: 1));
      expect(await kommtAn(x, 3, text('mit'), neu: true), isTrue);
      x.schluessel[3] = PrivateKey.generate();
      await kommtAn(x, 1, alsNachricht('l-2', x.fassung(2, [1, 3], von: 1)));
      expect(gemerkt(x), 2);
      expect(await kommtAn(x, 3, text('ohne'), neu: true, nachweis: false),
          isTrue);
    });
  });

  group('Ein Buendel ohne Geraetenachweis', () {
    /// Vergisst die Sitzungen zu [x] und schreibt ihm: zu welchen Geraeten
    /// entsteht wieder eine?
    Future<Set<int>> aufbau(Gegenstelle x) async {
      final store = kern.signalStoreFuerTest;
      await kern.signalExklusivFuerTest(() async {
        for (final g in x.speicher.keys) {
          await store.deleteSession(adr(x.adresse, g));
        }
        SignalStoreRepository(kern.datenbankFuerTest).commit(store);
      });
      expect(sitzungenZu(x), isEmpty);
      final abrufe = lage.buendelAbrufe;
      unawaited(kern
          .sendMessage(x.adresse, 'neu ${q++}')
          .then<void>((_) {}, onError: (_) {}));
      expect(await warteBis(() => lage.buendelAbrufe > abrufe), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return sitzungenZu(x);
    }

    test('GEHT, BIS DIESER RELAY EINMAL EINEN AUSLIEFERTE — je Relay und '
        'Geraeteschluessel gemerkt', () async {
      var mitSig = true;
      final x = await Gegenstelle.mit([1, 3]);
      await verbinde(x, [1, 3],
          eins: x.fassung(1, [1, 3], von: 1), mitSig: () => mitSig);
      mitSig = false;
      expect(await aufbau(x), isEmpty);
      mitSig = true;
      expect(await aufbau(x), {1, 3}, reason: 'GEGENPROBE');

      await neustart();
      mitSig = false;
      expect(await aufbau(x), isEmpty, reason: 'uebersteht einen Neustart');

      // Geraet 3 ist jetzt ein anderes.
      x.schluessel[3] = PrivateKey.generate();
      lage.listen[x.adresse] = x.fassung(2, [1, 3], von: 1).alsJson();
      expect(await aufbau(x), {3});

      // Ein anderer Relay, der das Feld noch nie auslieferte.
      await neustart(relayUri: 'http://127.0.0.1:2');
      expect(await aufbau(x), {1, 3});
    });

    test('EIN RELAY VON VOR 2.0.1 LIEFERT IHN NIE: Sitzungen entstehen weiter',
        () async {
      final x = await Gegenstelle.mit([1, 3]);
      await verbinde(x, [1, 3],
          eins: x.fassung(1, [1, 3], von: 1), mitSig: () => false);
      // Ein Nachweis IN einer Sitzung aendert daran nichts.
      expect(await kommtAn(x, 3, text('mit'), neu: true), isTrue);
      expect(await aufbau(x), {1, 3});
    });
  });

  group('Das Buendel ueber Funk', () {
    test('TRAEGT DEN NACHWEIS DIESES GERAETS', () async {
      expect(kern.geraetId, 1);
      await kern.setPreferences(const AppPreferences(naheAn: true));
      await kern.nahRuhtFuerTest;
      final x = await Gegenstelle.mit([1]);
      nah.poste(
          NahSonderpost(x.adresse, Nahtyp.buendelAnfrage, Uint8List(0)));
      expect(await warteBis(() => nah.sonderGesendet.isNotEmpty), isTrue);
      final karte =
          (jsonDecode(utf8.decode(nah.sonderGesendet.single.nutzlast)) as Map)
              .cast<String, Object?>();
      // Adresse und Identitaetsschluessel reisen nicht mit; der Empfaenger
      // setzt sie aus seiner Kontaktliste ein.
      expect(karte.keys, isNot(contains('user_id')));
      expect(karte.keys, isNot(contains('identity_key')));
      final b = RelayBundleResponse.fromJson({
        ...karte,
        'user_id': kern.myId,
        'identity_key': base64.encode(BitdmAddress.decode(kern.myId)),
      });
      final eigene =
          Geraeteliste.pruefe(lage.listen[kern.myId], adresse: kern.myId);
      expect(b.spkGeraeteSig, isNotNull);
      expect(
          signaturGilt(
              eigene.schluesselVon(1)!,
              spkNachricht(kern.myId, 1, b.signedPreKeyId, b.signedPreKey),
              base64.decode(b.spkGeraeteSig!)),
          isTrue);
    });

    test('EIN FALSCHER WIRD ABGEWIESEN, ein fehlender geht durch',
        () async {
      await kern.setPreferences(const AppPreferences(naheAn: true));
      await kern.nahRuhtFuerTest;

      Future<bool> nimmt(Map<String, Object?> Function(Gegenstelle x) karte) async {
        final x = await Gegenstelle.mit([1, 7]);
        await verbinde(x, [1], eins: x.fassung(1, [1], von: 1));
        final store = kern.signalStoreFuerTest;
        await kern.signalExklusivFuerTest(() async {
          await store.deleteSession(adr(x.adresse, 1));
        });
        nah.poste(NahSonderpost(x.adresse, Nahtyp.buendelAntwort,
            Uint8List.fromList(utf8.encode(jsonEncode({
              'user_id': x.adresse,
              'identity_key': base64.encode(x.identitaet.rawPublicKey),
              ...karte(x),
            })))));
        return warteBis(
            () => store.state.sessions.keys.contains('${x.adresse}:1'),
            frist: const Duration(seconds: 2));
      }

      expect(await nimmt((x) => x.geraetekarte(1)), isTrue);
      expect(await nimmt((x) => x.geraetekarte(1, mitSig: false)), isTrue);
      expect(await nimmt((x) => x.geraetekarte(1, prekeysVon: 7)), isFalse,
          reason: 'das Buendel eines Geraets, das nicht in der Liste steht');
    });
  });
}
