// leitung_tot_test.dart — merkt die App, dass die Leitung tot ist?
//
// Nachttest vom 22.12.2026: nach einem Neustart des Routers stand oben
// "Verbunden", Eigenes blieb minutenlang auf der Uhr, Fremdes kam nicht an, und
// "Verbindung pruefen" meldete alles gruen. Eine Leitung, die alles schluckt,
// schliesst sich nicht; gemerkt wird es nur an der Antwort, die ausbleibt.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/crypto/signal_identity.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/net/relay_protocol.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/verbindungstest.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/absender.dart';
import '../support/loch.dart';
import '../support/nutzer.dart';
import '../support/relay_attrappe.dart';
import '../support/relay_process.dart';

const _kurz = Duration(milliseconds: 400);

/// Eine tote Leitung zu schliessen dauert: die Gegenseite antwortet ja nicht
/// (dart:io wartet fuenf Sekunden, der Browser drei).
class _ZaehesRelay extends ZaehlRelay {
  _ZaehesRelay(super.identity, super.lage, this.schliessen);
  final Duration Function() schliessen;
  @override
  Future<void> dispose() async {
    final d = schliessen();
    if (d > Duration.zero) await Future<void>.delayed(d);
    await super.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  setUp(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
          const MethodChannel('bitdm/fenster'), (_) async => true));

  group('Der Client an einem Server, der nach der Anmeldung tut, was er soll',
      () {
    late HttpServer server;
    late RelayClient client;
    late void Function(Duration anlauf) neuerClient;
    late List<RelayEvent> ereignisse;

    /// Was nach der Anmeldung hereinkam.
    late List<Map<String, Object?>> bekommen;
    late void Function(WebSocket, Map<String, Object?>) antwort;
    var fluechtig = true;

    void bestaetige(WebSocket s, Map<String, Object?> m) =>
        s.add(jsonEncode({'type': 'ack', 'id': m['id']}));

    setUp(() async {
      final ich = SignalIdentityBridge.fromDerived(
          await KeyDerivation.fromMnemonic(Bip39.generate()),
          registrationId: SignalIdentityBridge.newRegistrationId());
      fluechtig = true;
      bekommen = [];
      ereignisse = [];
      antwort = bestaetige;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final s = await WebSocketTransformer.upgrade(req);
        s.add(jsonEncode({
          'type': 'challenge',
          'nonce': base64.encode(List.filled(32, 7))
        }));
        var angemeldet = false;
        s.listen((roh) {
          final m = (jsonDecode(roh as String) as Map).cast<String, Object?>();
          if (!angemeldet) {
            angemeldet = true;
            s.add(jsonEncode({
              'type': 'auth_result',
              'ok': true,
              if (fluechtig) 'fluechtig': true
            }));
            return;
          }
          bekommen.add(m);
          antwort(s, m);
        });
      });
      neuerClient = (anlauf) {
        client = RelayClient(
            baseUri: Uri.parse('http://127.0.0.1:${server.port}'),
            identity: ich,
            ackTimeout: _kurz,
            anlaufFrist: anlauf);
        client.events.listen(ereignisse.add);
      };
      neuerClient(Duration.zero);
    });

    tearDown(() async {
      await client.dispose();
      await server.close(force: true);
    });

    Iterable<RelayDisconnected> abbrueche() =>
        ereignisse.whereType<RelayDisconnected>();

    Future<void> schicke() =>
        client.send('b' * 56, Uint8List.fromList(List.filled(300, 1)));

    test('KEINE BESTAETIGUNG UND SONST NICHTS: geschlossen und gemeldet, '
        'genau einmal', () async {
      await client.connect();
      await schicke();
      antwort = (_, _) {};
      await expectLater(schicke(), throwsA(isA<RelayException>()));
      expect(client.isConnected, isFalse);
      // Der Abbruch kommt sofort; das Schliessen des Sockets danach meldet
      // nichts mehr.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(abbrueche(), hasLength(1));
      expect(abbrueche().single.stillTot, isTrue);
      expect(abbrueche().single.hatGeantwortet, isTrue,
          reason: 'die erste Nachricht hatte er bestaetigt');
      // Und dasselbe Objekt kann neu verbinden.
      antwort = bestaetige;
      await client.connect();
      await schicke();
      expect(client.isConnected, isTrue);
    });

    test('DER RELAY HAT NIE GEANTWORTET: das steht dabei', () async {
      antwort = (_, _) {};
      await client.connect();
      await expectLater(schicke(), throwsA(isA<RelayException>()));
      await Future<void>.delayed(Duration.zero);
      expect(abbrueche().single.hatGeantwortet, isFalse);
    });

    // Der Relay raeumt beim Anmelden erst die alte, stumm gestorbene Leitung
    // desselben Geraets weg und wartet dabei selbst.
    test('EINE FRISCHE LEITUNG DARF ERST EINMAL STUMM SEIN', () async {
      await client.dispose();
      neuerClient(const Duration(seconds: 10));
      final bis = DateTime.now().add(const Duration(milliseconds: 1500));
      antwort = (s, m) => Timer(
          bis.difference(DateTime.now()) + const Duration(milliseconds: 1),
          () => bestaetige(s, m));
      await client.connect();
      await schicke();
      expect(client.isConnected, isTrue);
      expect(abbrueche(), isEmpty);
      // Danach gilt die gewoehnliche Geduld.
      antwort = (_, _) {};
      await expectLater(schicke(), throwsA(isA<RelayException>()));
      expect(client.isConnected, isFalse);
    });

    // Der Abgleich zwischen zwei Geraeten schickt Stuecke von zwanzig,
    // dreissig Kilobyte. Mit fester Frist fiele auf gedrosselter Leitung
    // mitten im Hochladen jedes Mal die Verbindung, und danach ginge es von
    // vorn los.
    test('EIN GROSSER RAHMEN BEKOMMT MEHR ZEIT, ein kleiner nicht', () async {
      antwort = (s, m) =>
          Timer(const Duration(milliseconds: 1500), () => bestaetige(s, m));
      await client.connect();
      await client.send('b' * 56, Uint8List.fromList(List.filled(4000, 1)));
      expect(client.isConnected, isTrue);
      await expectLater(schicke(), throwsA(isA<RelayException>()));
      expect(client.isConnected, isFalse);
    });

    test('LAHM IST NICHT TOT: kommt etwas anderes durch, bleibt die Leitung',
        () async {
      antwort = (s, m) => m['type'] == 'geraeus'
          ? bestaetige(s, m)
          : s.add(jsonEncode({'type': 'prekeys_low', 'remaining': 3}));
      await client.connect();
      await expectLater(schicke(), throwsA(isA<RelayException>()));
      await Future<void>.delayed(_kurz);
      expect(client.isConnected, isTrue);
      expect(abbrueche(), isEmpty);
    });

    test('DIE FRAGE: geht hinaus wie eine Nachricht, und die Antwort zaehlt',
        () async {
      await client.connect();
      expect(await client.lebt(), isTrue);
      expect(bekommen.single['type'], 'geraeus');
      // Eben erst etwas gehoert: nichts geht hinaus.
      expect(await client.lebt(hoechstensStill: const Duration(seconds: 30)),
          isTrue);
      expect(bekommen, hasLength(1));
      antwort = (_, _) {};
      // Zwei auf einmal: eine Frage genuegt.
      expect(await Future.wait([client.lebt(), client.lebt()]), [false, false]);
      await Future<void>.delayed(Duration.zero);
      expect(bekommen, hasLength(2));
      expect(client.isConnected, isFalse);
      expect(abbrueche().single.stillTot, isTrue);
    });

    test('EIN RELAY, DER DIE FRAGE NICHT KENNT, wird nicht gefragt und nicht '
        'gekappt', () async {
      fluechtig = false;
      antwort = (_, _) {};
      await client.connect();
      expect(await client.lebt(), isTrue);
      expect(bekommen, isEmpty);
      expect(client.isConnected, isTrue);
    });
  });

  test('DER AUFBAU HAENGT NICHT EWIG: angenommen, aber nie beantwortet',
      () async {
    final stumm = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(stumm.close);
    final offen = <Socket>[];
    stumm.listen(offen.add);
    addTearDown(() {
      for (final s in offen) {
        s.destroy();
      }
    });
    final c = RelayClient(
        baseUri: Uri.parse('http://127.0.0.1:${stumm.port}'),
        identity: SignalIdentityBridge.fromDerived(
            await KeyDerivation.fromMnemonic(Bip39.generate()),
            registrationId: SignalIdentityBridge.newRegistrationId()),
        aufbauFrist: _kurz);
    addTearDown(c.dispose);
    await expectLater(c.connect().timeout(const Duration(seconds: 5)),
        throwsA(isA<RelayException>()));
    await expectLater(c.fetchBundle('x').timeout(const Duration(seconds: 5)),
        throwsA(isA<RelayException>()));
  });

  // Die Anmeldung ist das Groesste, was die App hier hochlaedt. Eine feste
  // Frist haette sie auf einer gedrosselten Leitung nie fertig werden lassen.
  test('WER VIEL HOCHLAEDT, BEKOMMT MEHR ZEIT: die Anmeldung', () async {
    final langsam = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => langsam.close(force: true));
    langsam.listen((r) async {
      await r.drain<void>();
      if (r.uri.path == '/register') {
        await Future<void>.delayed(const Duration(seconds: 3));
      }
      r.response.write(jsonEncode({
        'nonce': base64.encode(List.filled(32, 7)),
        'one_time_prekeys': 100,
      }));
      await r.response.close();
    });
    final c = RelayClient(
        baseUri: Uri.parse('http://127.0.0.1:${langsam.port}'),
        identity: SignalIdentityBridge.fromDerived(
            await KeyDerivation.fromMnemonic(Bip39.generate()),
            registrationId: SignalIdentityBridge.newRegistrationId()),
        aufbauFrist: const Duration(seconds: 2));
    addTearDown(c.dispose);
    final buendel = RelayPreKeyBundle(
        userId: c.address,
        identityKey: 'aWQ=',
        registrationId: 7,
        signedPreKeyId: 1,
        signedPreKey: 'c3Br',
        signedPreKeySignature: 'c2ln',
        oneTimePreKeys: [
          for (var i = 0; i < 100; i++)
            RelayOneTimePreKey(keyId: i, publicKey: 'a' * 44),
        ]);
    expect(await c.register(buendel), 100);
  });

  group('Mit echtem Relay und einem Loch dazwischen', () {
    Relay? relay;
    late Directory tmp;
    late Loch loch;
    late RealMessengerCore anna;
    late Nutzer bob;

    setUpAll(() async => relay = await Relay.starten());
    tearDownAll(() async => relay?.beenden());

    setUp(() async {
      tmp = Directory.systemTemp.createTempSync('bitdm_leitung');
      loch = await Loch.vor(relay!.port);
      anna = RealMessengerCore(
        secretStore: InMemorySecretStore(),
        databasePath: '${tmp.path}/anna.db',
        relayUri: loch.uri,
        relayFactory: (uri, id) => RelayClient(
            baseUri: uri,
            identity: id,
            ackTimeout: const Duration(seconds: 2),
            aufbauFrist: const Duration(seconds: 5)),
      );
      await anna.initialize();
      bob = Nutzer('bob', '${tmp.path}/bob.db', relay!.uri);
      await bob.starten();
      await anna.createIdentity();
      await bob.core.createIdentity();
      await anna.connect();
      await bob.core.connect();
      await anna.addContact(bob.core.myId);
      expect(
          await Nutzer.warteBis(() => bob.kontaktEreignisse
              .any((e) => e.type == ContactEventType.incomingRequest)),
          isTrue);
      final angenommen = anna.contactEvents
          .firstWhere((e) => e.type == ContactEventType.requestAccepted);
      await bob.core.acceptRequest(anna.myId);
      await angenommen.timeout(const Duration(seconds: 20));
      // Was die Annahme noch nach sich zieht, soll durch sein.
      await Future<void>.delayed(const Duration(seconds: 1));
    });

    tearDown(() async {
      await anna.dispose();
      await bob.aufraeumen();
      await loch.schliesse();
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows gibt Handles verzoegert frei.
      }
    });

    Future<bool> getrennt() =>
        Nutzer.warteBis(() => anna.connectionState != ConnectionState.online,
            frist: const Duration(seconds: 15));

    /// Wie AppState: so lange, bis es klappt.
    Future<void> neuVerbinden() async {
      loch.auf();
      for (var i = 0; i < 20; i++) {
        await anna.connect();
        if (anna.connectionState == ConnectionState.online) return;
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      fail('kam nicht wieder herein: ${anna.connectionState}');
    }

    List<String> beiBob() => [for (final m in bob.eingang) m.text];

    test('GESCHICKT INS LOCH: die Leitung wird aufgegeben, danach geht die '
        'Nachricht hinaus', () async {
      loch.zu();
      final m = await anna.sendMessage(bob.core.myId, 'hoerst du mich');
      expect(await getrennt(), isTrue,
          reason: 'stand minutenlang auf verbunden');
      expect(beiBob(), isEmpty);
      final einmal = Stopwatch()..start();
      await neuVerbinden();
      final vorher = loch.verbindungen;
      // LANGE: der Relay wartet erst, bis er die alte Leitung aufgibt.
      expect(
          await Nutzer.warteBis(() => bob.eingang.isNotEmpty,
              frist: const Duration(seconds: 60)),
          isTrue);
      printOnFailure('nach ${einmal.elapsed}, $vorher/${loch.verbindungen}');
      expect(
          await Nutzer.warteBis(() =>
              anna.ablageFuerTest
                  .nachricht(bob.core.myId, anna.myId, m.id)!
                  .status
                  .istDraussen),
          isTrue);
      expect(anna.connectionState, ConnectionState.online,
          reason: 'die neue Leitung darf in der Zeit nicht fallen');
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(beiBob(), ['hoerst du mich']);
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('NUR DIE BESTAETIGUNG GING VERLOREN: Bob hat sie genau einmal',
        () async {
      loch.schlucktZurueck = true;
      await anna.sendMessage(bob.core.myId, 'einmal genuegt');
      expect(await Nutzer.warteBis(() => bob.eingang.isNotEmpty), isTrue);
      expect(await getrennt(), isTrue);
      await neuVerbinden();
      await Future<void>.delayed(const Duration(seconds: 3));
      expect(beiBob(), ['einmal genuegt']);
      expect(
          [for (final m in await bob.core.getMessages(anna.myId)) m.text],
          ['einmal genuegt']);
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('NIEMAND SCHICKT ETWAS: die Wache merkt es, wenn jemand hinsieht',
        () async {
      anna.leitungsfristenFuerTest(
          nachsehenAlle: _kurz,
          hoechstensStill: _kurz,
          frist: const Duration(seconds: 3));
      loch.zu();
      // Im Hintergrund fragt niemand (Akku).
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(anna.connectionState, ConnectionState.online);
      anna.leitungBeobachten = true;
      expect(await getrennt(), isTrue);
      // Und an einer guten Leitung stoert sie nicht.
      await neuVerbinden();
      final wechsel = <ConnectionState>[];
      final abo = anna.connectionStateChanges.listen(wechsel.add);
      await anna.leitungPruefen(
          hoechstensStill: Duration.zero, frist: const Duration(seconds: 40));
      await Future<void>.delayed(const Duration(seconds: 3));
      await abo.cancel();
      expect(wechsel.where((s) => s != ConnectionState.online), isEmpty);
      expect(anna.connectionState, ConnectionState.online,
          reason: 'der echte Relay muss die Frage beantworten');
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('"VERBINDUNG PRUEFEN" fragt wirklich', () async {
      Future<Schritt> relayZeile() async => (await Verbindungstest(
              anna.testUmgebung,
              imBrowser: true)
          .lauf())
          .schritte
          .firstWhere((s) => s.schluessel == 'pruefRelay');
      expect((await relayZeile()).befund, Befund.gut);
      loch.zu();
      expect((await relayZeile()).befund, Befund.schlecht,
          reason: 'meldete gruen, waehrend nichts durchkam');
      expect(await getrennt(), isTrue);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('Wachsende Pausen', () {
    late Directory ordner;
    late Relaylage lage;
    late RealMessengerCore kern;
    late ZaehlRelay relay;
    var schliessen = Duration.zero;

    setUp(() async {
      schliessen = Duration.zero;
      ordner = await Directory.systemTemp.createTemp('bitdm-pausen');
      lage = Relaylage();
      kern = RealMessengerCore(
        secretStore: SpeicherImKopf(),
        databasePath: '${ordner.path}${Platform.pathSeparator}t.db',
        relayUri: Uri.parse('http://127.0.0.1:1'),
        relayFactory: (uri, id) {
          final r = _ZaehesRelay(id, lage, () => schliessen);
          lage.gebaut.add(r);
          return relay = r;
        },
      );
    });

    tearDown(() async {
      try {
        await ordner.delete(recursive: true);
      } catch (_) {}
    });

    Future<bool> warte(bool Function() f, Duration frist) =>
        Nutzer.warteBis(f, frist: frist);

    // Wer hier drueckt, hat meist gerade eine tote Leitung. Es dauerte, bis
    // sie zu war, und so lange stand weiter "Verbunden" da. Wer deshalb noch
    // einmal drueckte, verband sich, und Sekunden spaeter riss das erste
    // Trennen die neue Leitung wieder mit.
    test('"NEU VERBINDEN" WARTET NICHT AUF DIE TOTE LEITUNG, und zweimal '
        'gedrueckt gibt es nur eine neue', () async {
      final st = AppState(kern)..updateBenachrichtigen = false;
      await st.boot();
      await st.identitaetAnlegen();
      bool online() => st.verbindung == ConnectionState.online;
      expect(await warte(online, const Duration(seconds: 5)), isTrue);
      final vorher = lage.gebaut.length;

      schliessen = const Duration(seconds: 2);
      unawaited(st.neuVerbinden());
      expect(
          await warte(
              () =>
                  lage.gebaut.length > vorher &&
                  kern.connectionState == ConnectionState.online,
              const Duration(seconds: 1)),
          isTrue);
      expect(lage.gebaut, hasLength(vorher + 1));

      unawaited(st.neuVerbinden());
      unawaited(st.neuVerbinden());
      await Future<void>.delayed(const Duration(seconds: 5));
      expect(online(), isTrue);
      expect(lage.gebaut, hasLength(vorher + 2));
      expect(lage.gebaut.where((r) => r.verbunden), hasLength(1),
          reason: 'eine vergessene Leitung meldet spaeter ihren Abbruch, und '
              'die App hielte ihn fuer den der neuen');
      st.dispose();
    }, timeout: const Timeout(Duration(minutes: 1)));

    // Daran haengt die Zeile im Chat (home/leitung.dart).
    test('SEIT WANN KEINE VERBINDUNG DA IST: ab dem Abbruch, bis sie wieder '
        'steht, und nie bei "nur in der Naehe"', () async {
      final st = AppState(kern)..updateBenachrichtigen = false;
      await st.boot();
      await st.identitaetAnlegen();
      bool online() => st.verbindung == ConnectionState.online;
      expect(await warte(online, const Duration(seconds: 5)), isTrue);
      expect(st.ohneNetzSeit, isNull);

      relay.herein(const RelayDisconnected(1006));
      expect(await warte(() => !online(), const Duration(seconds: 2)), isTrue);
      final seit = st.ohneNetzSeit;
      expect(seit, isNotNull);
      // Der Wiederaufbau zwischendurch ("verbindet") stellt sie nicht zurueck.
      expect(
          await warte(() {
            if (!online()) expect(st.ohneNetzSeit, seit);
            return online();
          }, const Duration(seconds: 5)),
          isTrue);
      expect(st.ohneNetzSeit, isNull);

      await st.setzeEinstellungen(
          st.einstellungen.copyWith(nurNahbereich: true));
      expect(await warte(() => !online(), const Duration(seconds: 5)), isTrue);
      expect(st.ohneNetzSeit, isNull);
      st.dispose();
    }, timeout: const Timeout(Duration(minutes: 1)));

    test('EIN TRENNEN, DAS LANGE DAUERT, reisst die naechste Leitung nicht mit',
        () async {
      await kern.initialize();
      await kern.createIdentity();
      await kern.connect();
      expect(kern.connectionState, ConnectionState.online);
      schliessen = const Duration(seconds: 1);
      final erstes = kern.disconnect();
      // In den Vordergrund und gleich wieder weg, dann noch einmal zurueck.
      await kern.disconnect();
      await kern.connect();
      expect(kern.connectionState, ConnectionState.online);
      await erstes;
      expect(kern.connectionState, ConnectionState.online);
      schliessen = Duration.zero;
      await kern.dispose();
    });

    test('EIN RELAY, DER HEREINLAESST UND DANN SCHWEIGT, wird nicht im Takt '
        'bestuermt', () async {
      final st = AppState(kern)..updateBenachrichtigen = false;
      await st.boot();
      await st.identitaetAnlegen();
      bool online() => st.verbindung == ConnectionState.online;
      expect(await warte(online, const Duration(seconds: 5)), isTrue);

      Future<Duration> pauseNach(RelayDisconnected e) async {
        final uhr = Stopwatch()..start();
        relay.herein(e);
        expect(await warte(() => !online(), const Duration(seconds: 2)), isTrue);
        expect(await warte(online, const Duration(seconds: 20)), isTrue);
        return uhr.elapsed;
      }

      const stumm =
          RelayDisconnected(null, stillTot: true, hatGeantwortet: false);
      // Stufe 1, 2: ohne den Zaehler waere jede Pause hoechstens 1,5 s.
      expect(await pauseNach(stumm), greaterThan(const Duration(seconds: 2)));
      expect(await pauseNach(stumm), greaterThan(const Duration(seconds: 4)));
      // Ein gewoehnlicher Abbruch danach: wieder von vorn.
      expect(await pauseNach(const RelayDisconnected(1006)),
          lessThan(const Duration(seconds: 2)));
      expect(kern.stillGestorben, 0);
      st.dispose();
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}
