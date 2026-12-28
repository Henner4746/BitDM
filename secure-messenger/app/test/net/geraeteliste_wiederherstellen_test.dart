// geraeteliste_wiederherstellen_test.dart — der Relay hat die Geraeteliste
// verloren oder eine aeltere (docs/GERAETEABMELDUNG.md §13).
//
// Gegen den echten relay_server.py: echter Kern, echte Datenbank je Geraet.
// Was der Relay "verliert", nimmt der Test ihm aus seiner Datenbank.
//
//  1) Liste weg, die letzte Aenderung war eine Selbstabmeldung.
//  2) Liste um mehrere Fassungen aelter.
//  3) Zwei Geraete stellen gleichzeitig wieder her.
//  4) Ein abgemeldetes Geraet meldet sich als erstes.
//  5) Nur ein Geraet uebrig, ein anderes hat neu angefangen.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import '../support/geraete_koppeln.dart';
import '../support/nutzer.dart';
import '../support/relay_process.dart';

class Stand {
  Stand(this.epoche, this.geraete);
  final int epoche;
  final List<int> geraete;

  @override
  bool operator ==(Object other) =>
      other is Stand &&
      other.epoche == epoche &&
      other.geraete.toSet().containsAll(geraete) &&
      other.geraete.length == geraete.length;

  @override
  int get hashCode => epoche;

  @override
  String toString() => 'Fassung $epoche: $geraete';
}

void main() {
  late Relay relay;
  late Directory tmp;
  late Nutzer anna, handy;
  late List<String> woerter;
  late String bob;
  var n = 0;

  setUpAll(() async => relay = (await Relay.starten())!);
  tearDownAll(() async => relay.beenden());

  T beimRelay<T>(T Function(Database db) tu) {
    final db = sqlite3.open('${relay.datenverzeichnis.path}/relay.db');
    try {
      db.execute('PRAGMA busy_timeout=5000');
      return tu(db);
    } finally {
      db.close();
    }
  }

  /// Die Liste, die der Relay gerade fuehrt.
  Stand? liste() => beimRelay((db) {
        final r = db.select(
            'SELECT liste FROM geraetelisten WHERE user_id=?', [bob]);
        if (r.isEmpty) return null;
        final j = jsonDecode(r.first['liste'] as String) as Map;
        return Stand(j['epoche'] as int,
            [for (final g in j['geraete'] as List) (g as List)[0] as int]);
      });

  Row zeile() => beimRelay((db) =>
      db.select('SELECT * FROM geraetelisten WHERE user_id=?', [bob]).single);

  void vergiss({bool alles = false}) => beimRelay((db) {
        db.execute('DELETE FROM geraetelisten WHERE user_id=?', [bob]);
        db.execute('DELETE FROM queue WHERE recipient=?', [bob]);
        if (!alles) return;
        db.execute('DELETE FROM one_time_prekeys WHERE user_id=?', [bob]);
        db.execute('DELETE FROM one_time_kyber_prekeys WHERE user_id=?', [bob]);
        db.execute('DELETE FROM identities WHERE user_id=?', [bob]);
      });

  /// Der Relay steht wieder bei einer frueheren Fassung.
  void dreheZurueck(Row z) => beimRelay((db) => db.execute(
      'INSERT OR REPLACE INTO geraetelisten (${z.keys.join(',')}) '
      'VALUES (${z.keys.map((_) => '?').join(',')})',
      z.values));

  int epocheBei(Nutzer x) {
    final roh = x.core.datenbankFuerTest.meta('geraeteliste:$bob');
    return roh == null
        ? 0
        : (jsonDecode((jsonDecode(roh) as Map)['liste'] as String)
            as Map)['epoche'] as int;
  }

  Nutzer nutzer(String name) {
    final x = Nutzer(name, '${tmp.path}/${name}_${n++}.db', relay.uri);
    addTearDown(x.aufraeumen);
    return x;
  }

  Future<Nutzer> neuesGeraet(String name) async {
    final x = nutzer(name);
    await x.starten();
    expect(await x.core.restoreIdentity(woerter), bob);
    await x.core.connect();
    return x;
  }

  /// Verbunden und in der Liste. Eine Trennung, die der Relay gerade
  /// verlangt hat, holt in der App AppState nach, hier der Test.
  Future<bool> online(Nutzer x) => Nutzer.warteBis(() {
        if (x.core.connectionState == ConnectionState.error &&
            x.core.geraeteStand == ListenStand.mitglied) {
          unawaited(x.core.connect());
        }
        return x.core.geraeteStand == ListenStand.mitglied &&
            x.core.connectionState == ConnectionState.online;
      });

  Future<void> neuVerbinden(Nutzer x) async {
    await x.core.disconnect();
    await x.core.connect();
  }

  bool hat(Nutzer x, String id) => x.eingang.any((m) => m.id == id);

  Future<String> annaSchreibt(String text) async =>
      (await anna.core.sendMessage(bob, text)).id;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_wieder');
    anna = nutzer('anna');
    handy = nutzer('handy');
    await anna.starten();
    await anna.core.createIdentity();
    await anna.core.connect();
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
  });
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  const frist = Timeout(Duration(minutes: 4));

  group('1) DIE LISTE IST WEG, zuletzt meldete sich ein Geraet selbst ab', () {
    test('das verbliebene unterschreibt die naechste, und ein neues laesst sich '
        'hinzufuegen', () async {
      final tablet = await neuesGeraet('tablet');
      await koppele(handy, tablet);
      await tablet.core.meldeDiesesGeraetAb();
      expect(await Nutzer.warteBis(() => epocheBei(handy) == 3), isTrue);
      vergiss();
      await neuVerbinden(handy);
      expect(await online(handy), isTrue);
      expect(liste(), Stand(4, [handy.core.geraetId]));
      expect(handy.core.relayVerschweigtListe, isNull);
      expect(await Nutzer.warteBis(() => epocheBei(anna) == 4), isTrue,
          reason: 'Kontakte kennen sie auch');

      final neu = await neuesGeraet('neu');
      await koppele(handy, neu);
      final m = await annaSchreibt('an beide');
      expect(await Nutzer.warteBis(() => hat(handy, m) && hat(neu, m)), isTrue);
      expect(await tablet.tresor.read(), isNull);
    }, timeout: frist);

    test('3) ZWEI GERAETE GLEICHZEITIG: beide kommen herein, mit derselben Liste',
        () async {
      final laptop = await neuesGeraet('laptop');
      await koppele(handy, laptop);
      final tablet = await neuesGeraet('tablet');
      await koppele(handy, tablet);
      await tablet.core.meldeDiesesGeraetAb();
      expect(
          await Nutzer.warteBis(
              () => epocheBei(handy) == 4 && epocheBei(laptop) == 4),
          isTrue);
      await handy.core.disconnect();
      await laptop.core.disconnect();
      vergiss();
      await Future.wait([handy.core.connect(), laptop.core.connect()]);
      expect(await online(handy) && await online(laptop), isTrue);
      expect(liste(), Stand(5, [handy.core.geraetId, laptop.core.geraetId]));
      expect(
          await Nutzer.warteBis(
              () => epocheBei(handy) == 5 && epocheBei(laptop) == 5),
          isTrue);
      expect(handy.core.geraetelisteWiderspruch(bob), isFalse);
      expect(laptop.core.geraetelisteWiderspruch(bob), isFalse);
      final m = await annaSchreibt('an beide');
      expect(await Nutzer.warteBis(() => hat(handy, m) && hat(laptop, m)), isTrue);
    }, timeout: frist);
  });

  test('2) DIE LISTE IST MEHRERE FASSUNGEN AELTER: ein Geraet, das in beiden '
      'steht, bringt sie auf den Stand', () async {
    final tablet = await neuesGeraet('tablet');
    await koppele(handy, tablet);
    final zwei = zeile();
    await handy.core.meldeGeraetAb(tablet.core.geraetId);
    final laptop = await neuesGeraet('laptop');
    await koppele(handy, laptop);
    expect(liste()!.epoche, 4);
    await handy.core.disconnect();
    await laptop.core.disconnect();
    dreheZurueck(zwei);

    // Der Laptop steht nicht in der alten. Aber seine unterschrieb das Handy,
    // und das steht dort.
    await laptop.core.connect();
    expect(await online(laptop), isTrue);
    expect(liste(), Stand(4, [handy.core.geraetId, laptop.core.geraetId]));
    await handy.core.connect();
    expect(await online(handy), isTrue);
    expect(liste()!.epoche, 4);
    final m = await annaSchreibt('an beide');
    expect(await Nutzer.warteBis(() => hat(handy, m) && hat(laptop, m)), isTrue);
  }, timeout: frist);

  group('4) EIN ABGEMELDETES GERAET MELDET SICH ALS ERSTES', () {
    late Nutzer tablet;

    /// Das Tablet war aus, als es abgemeldet wurde, und weiss nichts davon.
    /// Danach kennt der Relay keine Liste mehr.
    Future<void> aufbau() async {
      tablet = await neuesGeraet('tablet');
      await koppele(handy, tablet);
      await tablet.core.disconnect();
      await handy.core.meldeGeraetAb(tablet.core.geraetId);
      await handy.core.meldeAlleAnderenAb();
      await handy.core.meldeAlleAnderenAb();
      expect(await Nutzer.warteBis(() => epocheBei(anna) == 5), isTrue);
      await handy.core.disconnect();
      vergiss();
      await tablet.core.connect();
    }

    test('mit dem naechsten eigenen Geraet ist es wieder draussen', () async {
      await aufbau();
      final m = await annaSchreibt('nur ans Handy');
      await handy.core.connect();
      expect(await online(handy), isTrue);
      expect(
          await Nutzer.warteBis(
              () => tablet.core.geraeteStand == ListenStand.abgemeldet),
          isTrue);
      expect(await tablet.tresor.read(), isNull);
      expect(liste()!.geraete, [handy.core.geraetId]);
      expect(await Nutzer.warteBis(() => hat(handy, m)), isTrue);
      expect(tablet.eingang, isEmpty);
    }, timeout: frist);

    test('ein Kontakt, der die neuere Liste kennt, genuegt', () async {
      await aufbau();
      anna.core.ablageFuerTest.setzeGeraeteGeprueft(bob, 0);
      await annaSchreibt('nur ans Handy');
      expect(
          await Nutzer.warteBis(
              () => tablet.core.geraeteStand == ListenStand.abgemeldet),
          isTrue);
      expect(liste(), Stand(5, [handy.core.geraetId]));
      expect(tablet.eingang, isEmpty);
    }, timeout: frist);

    test('auch nicht ueber ein anderes Geraet, das von der Abmeldung nichts '
        'weiss und die Liste inzwischen aenderte', () async {
      tablet = await neuesGeraet('tablet');
      await koppele(handy, tablet);
      final laptop = await neuesGeraet('laptop');
      await koppele(handy, laptop);
      final tabletKennung = tablet.core.geraetId;
      await tablet.core.disconnect();
      await laptop.core.disconnect();
      await handy.core.meldeGeraetAb(tabletKennung);
      expect(await Nutzer.warteBis(() => epocheBei(anna) == 4), isTrue);
      await handy.core.disconnect();
      await anna.core.disconnect();
      vergiss();
      await laptop.core.connect();
      await tablet.core.connect();
      expect(await online(laptop) && await online(tablet), isTrue,
          reason: 'GEGENPROBE: von der Abmeldung weiss gerade niemand');
      // Zwei Aenderungen: Fassung 4 wie die echte, und 5 darueber.
      final neu = await neuesGeraet('neu');
      await koppele(laptop, neu);
      expect(liste()!.epoche, 4);
      final neu2 = await neuesGeraet('neu2');
      await koppele(laptop, neu2);
      expect(liste()!.epoche, 5, reason: '${liste()}');

      // Anna kennt die Abmeldung: das Tablet bekommt von ihr nichts.
      await anna.core.connect();
      anna.core.ablageFuerTest.setzeGeraeteGeprueft(bob, 0);
      final m = await annaSchreibt('nicht ans Tablet');
      expect(await Nutzer.warteBis(() => hat(laptop, m) && hat(neu, m)), isTrue);
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(tablet.eingang, isEmpty);

      await handy.core.connect();
      expect(await online(handy), isTrue);
      expect(
          await Nutzer.warteBis(
              () => tablet.core.geraeteStand == ListenStand.abgemeldet),
          isTrue);
      expect(liste()!.geraete, isNot(contains(tabletKennung)));
      expect(liste()!.geraete, contains(laptop.core.geraetId));
    }, timeout: frist);

    test('gleiche Nummer, anderer Inhalt: es gelten die gemeinsamen Geraete',
        () async {
      tablet = await neuesGeraet('tablet');
      await koppele(handy, tablet);
      final laptop = await neuesGeraet('laptop');
      await koppele(handy, laptop);
      await tablet.core.disconnect();
      await laptop.core.disconnect();
      await handy.core.meldeGeraetAb(tablet.core.geraetId);
      await handy.core.disconnect();
      vergiss();
      await laptop.core.connect();
      expect(await online(laptop), isTrue);
      final neu = await neuesGeraet('neu');
      await koppele(laptop, neu);
      expect(liste()!.epoche, 4);
      await handy.core.connect();
      expect(await online(handy), isTrue);
      expect(liste(), Stand(5, [handy.core.geraetId, laptop.core.geraetId]));
      await tablet.core.connect();
      expect(
          await Nutzer.warteBis(
              () => tablet.core.geraeteStand == ListenStand.abgemeldet),
          isTrue);
    }, timeout: frist);
  });

  group('5) NUR EIN GERAET UEBRIG, ein anderes hat neu angefangen', () {
    late Nutzer neu;

    /// Das Handy kennt Fassung 3, der Relay vergisst alles, und ein zweites
    /// Geraet legt mit denselben Woertern Fassung 1 an.
    Future<void> aufbau() async {
      await handy.core.meldeAlleAnderenAb();
      await handy.core.meldeAlleAnderenAb();
      expect(await Nutzer.warteBis(() => epocheBei(anna) == 3), isTrue);
      await handy.core.disconnect();
      vergiss(alles: true);
      neu = await neuesGeraet('neu');
      expect(await online(neu), isTrue);
      expect(liste()!.epoche, 1);
      await handy.core.connect();
      await Nutzer.warteBis(
          () => handy.core.connectionState != ConnectionState.connecting);
    }

    test('von selbst wirft keines das andere hinaus, beide sagen, woran es liegt',
        () async {
      await aufbau();
      for (var i = 0; i < 2; i++) {
        await handy.core.connect();
      }
      expect(handy.core.listeBeimServerAelter, isTrue);
      expect(await Nutzer.warteBis(() => neu.core.listeBeimServerAelter), isTrue);
      expect(neu.core.geraeteStand, ListenStand.beitrittNoetig,
          reason: 'es ist nicht bestaetigt');
      expect(neu.core.connectionState, isNot(ConnectionState.online));
      expect(neu.core.abgewiesen, isTrue, reason: 'keine Schleife');
      expect(await neu.tresor.read(), isNotNull);
      expect(await handy.tresor.read(), isNotNull);
      expect(liste()!.epoche, 1);
    }, timeout: frist);

    test('das neue bleibt: ein Knopf, und der Kontakt erreicht es sofort',
        () async {
      await aufbau();
      expect(await Nutzer.warteBis(() => neu.core.listeBeimServerAelter), isTrue);
      await neu.core.setzeZurueck();
      expect(await online(neu), isTrue);
      expect(neu.core.listeBeimServerAelter, isFalse);
      expect(liste(), Stand(4, [neu.core.geraetId]));
      await handy.core.connect();
      expect(handy.core.geraeteStand, ListenStand.abgemeldet);

      // Es hat noch keine Kontakte: es fuegt Anna hinzu und schreibt.
      await neu.core.addContact(anna.core.myId, displayName: 'Anna');
      expect(await Nutzer.warteBis(() => epocheBei(anna) == 4), isTrue);
      final m = await annaSchreibt('an das neue');
      expect(await Nutzer.warteBis(() => hat(neu, m)), isTrue);
    }, timeout: frist);

    test('das alte bleibt: derselbe Knopf, Verlauf und Kontakte sind noch da',
        () async {
      await aufbau();
      await handy.core.setzeZurueck();
      expect(await online(handy), isTrue);
      expect(handy.core.listeBeimServerAelter, isFalse);
      expect(liste(), Stand(4, [handy.core.geraetId]));
      await neu.core.connect();
      expect(
          await Nutzer.warteBis(
              () => neu.core.geraeteStand == ListenStand.abgemeldet),
          isTrue);
      final m = await annaSchreibt('an das alte');
      expect(await Nutzer.warteBis(() => hat(handy, m)), isTrue);
      final z = await handy.core.sendMessage(anna.core.myId, 'zurueck');
      expect(await Nutzer.warteBis(() => hat(anna, z.id)), isTrue);
    }, timeout: frist);
  });

  for (final erstes in [true, false]) {
    test('LOESCHT DIE PERSON BITDM AUF DEM ${erstes ? 'ERSTEN' : 'ZWEITEN'} '
        'GERAET und ist das andere aus, gilt die Nachricht als gesendet', () async {
      final tablet = await neuesGeraet('tablet');
      await koppele(handy, tablet);
      final weg = erstes ? handy : tablet, bleibt = erstes ? tablet : handy;
      anna.core.ablageFuerTest.setzeGeraeteGeprueft(bob, 0);
      final vorher = await annaSchreibt('an beide');
      expect(
          await Nutzer.warteBis(() => hat(handy, vorher) && hat(tablet, vorher)),
          isTrue);
      await bleibt.core.disconnect();
      await weg.core.wipeEverything();
      final m = await annaSchreibt('eine');
      expect(
          await Nutzer.warteBis(() => anna.statusEreignisse
              .any((u) => u.messageId == m && u.status == MessageStatus.sent)),
          isTrue);
      await bleibt.core.connect();
      expect(await Nutzer.warteBis(() => hat(bleibt, m)), isTrue);
    }, timeout: frist);
  }
}
