// relay_absage_test.dart — sagt die App, WARUM der Relay sie nicht hereinlaesst?
//
// Bis 22.12.2026 las sie nur den Status: jedes 507 hiess "zu viele Geraete",
// auch wenn der Relay selbst voll war, und eine Bremse, eine Sperre oder ein
// ausgelasteter Relay sahen aus wie ein Funkloch. Hier antwortet ein echter
// HTTP- und WebSocket-Server auf 127.0.0.1 so, wie relay_server.py (neu und
// alt) und nginx es tun.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/crypto/signal_identity.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/absender.dart';
import '../support/relay_attrappe.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Die Testumgebung von Flutter beantwortet sonst jede Anfrage selbst.
  HttpOverrides.global = null;
  setUp(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
          const MethodChannel('bitdm/fenster'), (_) async => true));

  group('Der Client liest die Absage', () {
    late HttpServer server;
    late RelayClient client;
    late Future<void> Function(HttpRequest) antwort;

    setUp(() async {
      final ich = SignalIdentityBridge.fromDerived(
          await KeyDerivation.fromMnemonic(Bip39.generate()),
          registrationId: SignalIdentityBridge.newRegistrationId());
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) => antwort(req));
      client = RelayClient(
          baseUri: Uri.parse('http://127.0.0.1:${server.port}'), identity: ich);
    });

    tearDown(() async {
      await client.dispose();
      await server.close(force: true);
    });

    Future<RelayException> http(int status, Object? rumpf) async {
      antwort = (req) async {
        req.response.statusCode = status;
        req.response.write(rumpf is String ? rumpf : jsonEncode(rumpf));
        await req.response.close();
      };
      try {
        await client.fetchBundle('x');
      } on RelayException catch (e) {
        return e;
      }
      return fail('keine Absage');
    }

    test('NEUER RELAY: das Kennwort entscheidet, die Wartezeit kommt mit',
        () async {
      final voll = await http(503, {
        'detail': 'Dieser Relay nimmt keine neuen Adressen mehr auf',
        'code': 'relay_voll'
      });
      expect(voll.absage, RelayAbsage.relayVoll);
      expect(voll.warten, isNull);
      final bremse = await http(429,
          {'detail': 'zu viele Anfragen', 'code': 'gebremst', 'retry_after': 5});
      expect(bremse.absage, RelayAbsage.gebremst);
      expect(bremse.warten, const Duration(seconds: 5));
      expect(
          (await http(429, {'detail': 'x', 'code': 'neue_adressen'})).absage,
          RelayAbsage.neueKonten);
      expect((await http(423, {'detail': 'x', 'code': 'gesperrt'})).absage,
          RelayAbsage.gesperrt);
      expect((await http(507, {'detail': 'x', 'code': 'geraete_voll'})).absage,
          RelayAbsage.geraeteVoll);
      expect((await http(503, {'detail': 'x', 'code': 'ueberlastet'})).absage,
          RelayAbsage.ueberlastet);
    });

    test('RELAY BIS 2.2.0: Status und Wortlaut muessen reichen', () async {
      expect(
          (await http(507, {
            'detail': 'Dieser Relay nimmt keine neuen Adressen mehr auf'
          }))
              .absage,
          RelayAbsage.relayVoll,
          reason: 'das stand bisher als "zu viele Geraete" da');
      expect(
          (await http(507, {'detail': 'Diese Adresse hat schon 5 Geraete'}))
              .absage,
          RelayAbsage.geraeteVoll);
      expect(
          (await http(429, {
            'detail': 'zu viele neue Adressen von hier, bitte spaeter erneut'
          }))
              .absage,
          RelayAbsage.neueKonten);
      expect((await http(429, {'detail': 'zu viele Anfragen'})).absage,
          RelayAbsage.gebremst);
      expect((await http(423, {'detail': 'Adresse gesperrt'})).absage,
          RelayAbsage.gesperrt);
    });

    test('NGINX OHNE JSON und ein unbekanntes Kennwort', () async {
      expect((await http(429, '<html>429</html>')).absage, RelayAbsage.gebremst);
      expect((await http(502, '<html>502</html>')).absage,
          RelayAbsage.ueberlastet);
      expect((await http(404, {'detail': 'weg'})).absage, isNull);
      expect((await http(500, 'kaputt')).absage, isNull);
      // Ein neues Kennwort eines spaeteren Relays: dann zaehlt der Status.
      expect((await http(429, {'detail': 'x', 'code': 'neuartig'})).absage,
          RelayAbsage.gebremst);
      // Unsinn in der Wartezeit wirft nicht und wartet nicht.
      for (final w in ['bald', -3, 0, null]) {
        expect(
            (await http(429, {'detail': 'x', 'code': 'gebremst', 'retry_after': w}))
                .warten,
            isNull);
      }
      expect(
          (await http(429, {'detail': 'x', 'retry_after': 1e12})).warten,
          const Duration(days: 1));
    });

    Future<RelayException> ws(
        void Function(WebSocket) nachUnterschrift) async {
      antwort = (req) async {
        final s = await WebSocketTransformer.upgrade(req);
        s.add(jsonEncode({
          'type': 'challenge',
          'nonce': base64.encode(List.filled(32, 7))
        }));
        s.listen((_) => nachUnterschrift(s));
      };
      try {
        await client.connect();
      } on RelayException catch (e) {
        return e;
      }
      return fail('kam herein');
    }

    test('BEI DER ANMELDUNG gesperrt', () async {
      final e = await ws((s) {
        s.add(jsonEncode({
          'type': 'auth_result',
          'ok': false,
          'reason': 'gesperrt',
          'code': 'gesperrt'
        }));
        s.close(4423);
      });
      expect(e.absage, RelayAbsage.gesperrt);
    });

    test('BEI DER ANMELDUNG ausgelastet, mit Wartezeit', () async {
      final e = await ws((s) {
        s.add(jsonEncode({
          'type': 'auth_result',
          'ok': false,
          'code': 'ueberlastet',
          'retry_after': 42
        }));
        // Der Relay schliesst mit 1013; ein Dart-Server darf den Code nicht
        // senden.
        s.close();
      });
      expect(e.absage, RelayAbsage.ueberlastet);
      expect(e.warten, const Duration(seconds: 42));
    });

    test('NUR DER SCHLUSSCODE (Relay bis 2.2.0 bei einer Sperre)', () async {
      expect((await ws((s) => s.close(4423))).absage, RelayAbsage.gesperrt);
    });

    test('NGINX LEHNT DIE WEBSOCKET AB', () async {
      antwort = (req) async {
        req.response.statusCode = 429;
        await req.response.close();
      };
      await expectLater(
          client.connect(),
          throwsA(isA<RelayException>()
              .having((e) => e.absage, 'absage', RelayAbsage.gebremst)));
    });
  });

  group('Der Kern und das Wiederverbinden', () {
    late Directory ordner;
    late Relaylage lage;
    late RealMessengerCore kern;
    late ZaehlRelay relay;

    setUp(() async {
      ordner = await Directory.systemTemp.createTemp('bitdm-absage');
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
    });

    tearDown(() async {
      try {
        await ordner.delete(recursive: true);
      } catch (_) {}
    });

    test('ENDGUELTIG ODER NICHT, und wie lange gewartet wird', () async {
      await kern.initialize();
      await kern.createIdentity();

      Future<void> mit(RelayException? e) async {
        lage.anmeldeFehler = e;
        await kern.connect();
      }

      await mit(const RelayException('x', statusCode: 503, code: 'relay_voll'));
      expect(kern.relayAbsage, RelayAbsage.relayVoll);
      expect(kern.abgewiesen, isFalse,
          reason: 'der Relay bekommt wieder Platz — die App soll nachsehen');
      expect(kern.relayWarten, RealMessengerCore.relayWartenHoechstens);

      await mit(const RelayException('x', statusCode: 423));
      expect(kern.relayAbsage, RelayAbsage.gesperrt);
      expect(kern.abgewiesen, isTrue);

      // Die Bremse gegen neue Konten rechnet in Tagen; laenger als eine Stunde
      // wartet die App trotzdem nicht.
      await mit(const RelayException('x',
          statusCode: 429,
          code: 'neue_adressen',
          warten: Duration(hours: 20)));
      expect(kern.relayWarten, const Duration(hours: 1));

      await mit(const RelayException('Relay nicht erreichbar'));
      expect(kern.relayAbsage, isNull);
      expect(kern.relayWarten, isNull);

      await mit(const RelayException('x', statusCode: 423));
      await mit(null);
      expect(kern.connectionState, ConnectionState.online);
      expect(kern.relayAbsage, isNull);

      // MITTEN IN DER VERBINDUNG gesperrt.
      relay.herein(const RelayDisconnected(4423));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(kern.connectionState, ConnectionState.error);
      expect(kern.relayAbsage, RelayAbsage.gesperrt);
      expect(kern.abgewiesen, isTrue);
      await kern.dispose();
    });

    test('DIE APP KLOPFT NICHT FRUEHER, als der Relay bittet', () async {
      lage.anmeldeFehler = const RelayException('zu viele Anfragen',
          statusCode: 429, code: 'gebremst', warten: Duration(seconds: 5));
      final st = AppState(kern)..updateBenachrichtigen = false;
      await st.boot();
      await st.identitaetAnlegen();
      final ende = DateTime.now().add(const Duration(seconds: 5));
      while (st.verbindung != ConnectionState.error &&
          DateTime.now().isBefore(ende)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(st.relayAbsage, RelayAbsage.gebremst);
      final vorher = lage.gebaut.length;
      // Ohne die Wartezeit kaeme der naechste Versuch nach hoechstens 1,5 s.
      await Future<void>.delayed(const Duration(milliseconds: 2500));
      expect(lage.gebaut.length, vorher);
      // Und dann kommt er von selbst.
      lage.anmeldeFehler = null;
      final bis = DateTime.now().add(const Duration(seconds: 8));
      while (st.verbindung != ConnectionState.online &&
          DateTime.now().isBefore(bis)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(st.verbindung, ConnectionState.online);
      expect(st.relayAbsage, isNull);
      expect(st.naechsterVersuch, isNull);
      st.dispose();
    });
  });
}
