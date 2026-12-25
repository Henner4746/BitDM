// Ein Geraet steht auf einem aelteren Stand, als die Gegenseite kennt
// (core/sitzung_gestoert.dart). Mit echten Kernen und dem echten Relay.
//
// Bis 25.12.2026 blieb der Chat danach in beide Richtungen still, und beide
// Seiten zeigten "Gesendet" (Funktionstest, B-001). Der volle Browser ist EIN Weg
// dorthin; am Handy und am Rechner genuegt ein zurueckgespielter Ordner.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/net/relay_protocol.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';
import '../support/relay_process.dart';
import '../support/speicherlage_attrappe.dart';

/// Der echte Client, durch den der Relay auch Erfundenes schicken kann.
class LuegenderRelay extends RelayClient {
  LuegenderRelay({required super.baseUri, required super.identity}) {
    super.events.listen((e) {
      if (e is RelayMessage) gekommen.add(e);
      _alle.add(e);
    });
  }
  final gekommen = <RelayMessage>[];
  int buendelAbrufe = 0;
  final _alle = StreamController<RelayEvent>.broadcast();
  void schiebeUnter(RelayEvent e) => _alle.add(e);
  @override
  Stream<RelayEvent> get events => _alle.stream;
  @override
  Future<RelayBundleResponse> fetchBundle(String userId) {
    buendelAbrufe++;
    return super.fetchBundle(userId);
  }
}

class BeiLuegner extends NutzerMitLage {
  BeiLuegner(super.name, super.pfad, super.relayUri);
  late LuegenderRelay relay;

  @override
  RealMessengerCore neuerKern() => RealMessengerCore(
        secretStore: tresor,
        databasePath: pfad,
        relayUri: relayUri,
        relayFactory: (uri, id) => relay = LuegenderRelay(baseUri: uri, identity: id),
      )..quittungsVerzug = (() => Duration.zero);
}

void main() {
  late Relay relay;
  late Directory tmp;
  late BeiLuegner anna, ben;

  setUpAll(() async => relay = (await Relay.starten())!);
  tearDownAll(() async => relay.beenden());

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_gestoert');
    anna = BeiLuegner('anna', '${tmp.path}/anna.db', relay.uri);
    ben = BeiLuegner('ben', '${tmp.path}/ben.db', relay.uri);
    for (final n in [anna, ben]) {
      await n.starten();
      await n.core.createIdentity();
      await n.core.connect();
    }
    await anna.core.addContact(ben.core.myId);
    expect(
        await Nutzer.warteBis(() => ben.kontaktEreignisse
            .any((e) => e.type == ContactEventType.incomingRequest)),
        isTrue);
    await ben.core.acceptRequest(anna.core.myId);
    expect(
        await Nutzer.warteBis(() => anna.kontaktEreignisse
            .any((e) => e.type == ContactEventType.requestAccepted)),
        isTrue);
  });

  tearDown(() async {
    await anna.aufraeumen();
    await ben.aufraeumen();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<bool> hat(Nutzer wer, Nutzer von, List<String> texte,
      {int sekunden = 15}) async {
    final ende = DateTime.now().add(Duration(seconds: sekunden));
    do {
      final da = {for (final m in await wer.core.getMessages(von.core.myId)) m.text};
      if (da.containsAll(texte)) return true;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    } while (DateTime.now().isBefore(ende));
    return false;
  }

  Future<void> hinUndHer(String was, [int n = 1]) async {
    for (var i = 1; i <= n; i++) {
      await anna.core.sendMessage(ben.core.myId, '$was, Anna $i');
      await ben.core.sendMessage(anna.core.myId, '$was, Ben $i');
      expect(await hat(ben, anna, ['$was, Anna $i']), isTrue, reason: '$was, Anna $i');
      expect(await hat(anna, ben, ['$was, Ben $i']), isTrue, reason: '$was, Ben $i');
    }
  }

  Stoerung? bei(Nutzer wer, Nutzer mit) => wer.core.stoerungBei(mit.core.myId);

  /// Ben steht danach auf einem Stand von vor sechs Nachrichten.
  Future<void> benZurueck() async {
    await hinUndHer('frueher');
    ben.abschrift();
    await hinUndHer('dazwischen', 3);
    await ben.neuLaden();
    await ben.core.connect();
    await anna.core.sendMessage(ben.core.myId, 'hoerst du mich');
    await ben.core.sendMessage(anna.core.myId, 'hallo');
  }

  for (final wer in ['der Zurueckgesetzte', 'der andere']) {
    test('BEIDE CHATS SAGEN ES, und erneuert $wer, geht alles weiter', () async {
      await benZurueck();
      expect(await Nutzer.warteBis(() => bei(anna, ben) != null && bei(ben, anna) != null),
          isTrue,
          reason: 'Anna: ${bei(anna, ben)}, Ben: ${bei(ben, anna)}');
      expect(await hat(ben, anna, ['hoerst du mich'], sekunden: 1), isFalse,
          reason: 'sonst misst der Test nichts');

      final erneuert = wer == 'der andere' ? anna : ben;
      await erneuert.core
          .erneuereVerschluesselung((identical(erneuert, anna) ? ben : anna).core.myId);
      expect(await hat(ben, anna, ['hoerst du mich']), isTrue,
          reason: 'was nie ankam, geht noch einmal hinaus');
      expect(await hat(anna, ben, ['hallo']), isTrue);
      await hinUndHer('danach', 3);
      expect(bei(anna, ben), isNull);
      expect(bei(ben, anna), isNull);
      for (final (n, m) in [(anna, ben), (ben, anna)]) {
        final texte = [for (final x in await n.core.getMessages(m.core.myId)) x.text];
        expect(texte.toSet(), hasLength(texte.length), reason: 'nichts doppelt');
      }
    }, timeout: const Timeout(Duration(minutes: 2)));
  }

  // Was Ben noch mit der alten Sitzung losgeschickt hatte, kommt erst nach dem
  // Erneuern an. Sonst stuende der Hinweis bei Anna gleich wieder da, und fuer
  // immer: ihre neue Sitzung ist ja in Ordnung.
  test('NACH DEM ERNEUERN MELDET EIN NACHZUEGLER NICHTS', () async {
    await hinUndHer('vorher', 2);
    final alt = anna.relay.gekommen.last;
    RelayMessage nachzuegler(int xor) => RelayMessage(
        from: alt.from,
        ciphertext: Uint8List.fromList(alt.ciphertext)..[alt.ciphertext.length - 1] ^= xor,
        at: DateTime.now().toUtc());
    // Zur Probe: so sieht er aus, wenn nichts erneuert wurde.
    anna.relay.schiebeUnter(nachzuegler(1));
    expect(await Nutzer.warteBis(() => bei(anna, ben) == Stoerung.verbraucht), isTrue);

    await ben.core.disconnect();
    await anna.core.erneuereVerschluesselung(ben.core.myId);
    expect(bei(anna, ben), isNull);
    anna.relay.schiebeUnter(nachzuegler(2));
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(bei(anna, ben), isNull);
    await ben.core.connect();
    await hinUndHer('danach', 2);
    expect(bei(anna, ben), isNull);
    // Und ab da zaehlt es wieder.
    anna.relay.schiebeUnter(nachzuegler(3));
    expect(await Nutzer.warteBis(() => bei(anna, ben) != null), isTrue);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('der Hinweis uebersteht den Neustart', () async {
    await benZurueck();
    expect(await Nutzer.warteBis(() => bei(ben, anna) != null), isTrue);
    await ben.neustart();
    expect(bei(ben, anna), Stoerung.unlesbar);
  }, timeout: const Timeout(Duration(minutes: 2)));

  // SICHERHEIT: der Relay sieht jeden Umschlag und kann ihn veraendern oder noch
  // einmal schicken. Damit darf er keine Sitzung zuruecksetzen.
  test('ERFUNDENES VOM RELAY BAUT NICHTS NEU, und Wiederholtes ist kein Fund', () async {
    await hinUndHer('vorher', 2);
    final echt = ben.relay.gekommen.last;
    List<Object?> sitzungen() => [
          for (final z in ben.core.datenbankFuerTest.raw
              .select('SELECT address, record FROM sessions ORDER BY address'))
            ...z.values
        ];
    final vorher = sitzungen();
    final abrufe = ben.relay.buendelAbrufe;
    RelayMessage mit(Uint8List c) =>
        RelayMessage(from: echt.from, ciphertext: c, at: DateTime.now().toUtc());

    ben.relay.schiebeUnter(mit(echt.ciphertext));
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(bei(ben, anna), isNull, reason: 'derselbe Umschlag noch einmal');

    for (final stelle in [echt.ciphertext.length - 1, echt.ciphertext.length ~/ 2, 8]) {
      ben.relay.schiebeUnter(
          mit(Uint8List.fromList(echt.ciphertext)..[stelle] ^= 0x55));
    }
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(sitzungen(), hasLength(vorher.length));
    expect(ben.relay.buendelAbrufe, abrufe, reason: 'kein Neuaufbau');
    await hinUndHer('nachher', 2);
    expect(bei(anna, ben), isNull, reason: 'bei Anna ist nichts kaputt');
  }, timeout: const Timeout(Duration(minutes: 2)));

  // Datentraeger voll am Handy oder Rechner: SQLite wirft beim Speichern. Der
  // Ratchet war da schon weiter, und die Zustellung danach galt als Wiederholung.
  test('LIESS SIE SICH NICHT SPEICHERN, KOMMT DIE NACHRICHT NOCH EINMAL', () async {
    await hinUndHer('vorher');
    final roh = ben.core.datenbankFuerTest.raw
      ..execute("CREATE TRIGGER voll BEFORE INSERT ON messages "
          "BEGIN SELECT RAISE(FAIL, 'database or disk is full'); END");
    final fehler = <Object>[];
    await runZonedGuarded(() async {
      await ben.core.disconnect();
      await ben.core.connect();
      await anna.core.sendMessage(ben.core.myId, 'gerade kein Platz');
      await Nutzer.warteBis(() => fehler.isNotEmpty);
    }, (e, _) => fehler.add(e));
    expect(fehler, isNotEmpty);

    roh.execute('DROP TRIGGER voll');
    await ben.core.disconnect();
    await ben.core.connect();
    expect(await hat(ben, anna, ['gerade kein Platz']), isTrue);
    await hinUndHer('nachher');
    expect(bei(ben, anna), isNull);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
