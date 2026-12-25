// Bestaetigt und gesendet wird erst, wenn der eigene Stand einen Neustart
// uebersteht (RelayClient.erstFest). Nur der Browser setzt das; gemessen am
// 22.12.2026: Wer im Browser im falschen Augenblick neu lud, verlor
// Nachrichten, die beim Absender als zugestellt galten.
//
// Und uebersteht er ihn NICHT, geschieht nichts davon (Funktionstest vom
// 25.12.2026, B-001): bis dahin wartete das Senden nur und schickte dann
// trotzdem.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/crypto/signal_identity.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  late List<Map<String, Object?>> beimRelay;
  late SignalIdentity ich;

  setUp(() async {
    ich = SignalIdentityBridge.fromDerived(
        await KeyDerivation.fromMnemonic(Bip39.generate()),
        registrationId: SignalIdentityBridge.newRegistrationId());
    beimRelay = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final ws = await WebSocketTransformer.upgrade(req);
      ws.add(jsonEncode({
        'type': 'challenge',
        'nonce': base64.encode(List.filled(32, 1)),
      }));
      ws.listen((roh) {
        final m = (jsonDecode(roh as String) as Map).cast<String, Object?>();
        if (m.containsKey('signature')) {
          ws.add(jsonEncode({'type': 'auth_result', 'ok': true, 'fluechtig': true}));
          return;
        }
        beimRelay.add(m);
        if (m['type'] == 'message') ws.add(jsonEncode({'type': 'ack', 'id': m['id']}));
      });
    });
  });

  tearDown(() async => server.close(force: true));

  Future<RelayClient> verbunden(Future<bool> Function()? erstFest) async {
    final c = RelayClient(
        baseUri: Uri.parse('http://127.0.0.1:${server.port}'),
        identity: ich,
        erstFest: erstFest,
        handshakeTimeout: const Duration(seconds: 3));
    addTearDown(c.dispose);
    await c.connect();
    return c;
  }

  /// Genug fuer einen Rahmen ueber die eigene Leitung.
  Future<void> ruhe() => Future<void>.delayed(const Duration(milliseconds: 150));

  test('der Nachweis wartet, bis es feststeht', () async {
    final fest = Completer<bool>();
    final c = await verbunden(() => fest.future);
    c.bestaetigeEmpfang(41);
    await ruhe();
    expect(beimRelay, isEmpty, reason: 'der Relay loescht darauf seine Zeile');
    fest.complete(true);
    await ruhe();
    expect(beimRelay.single, {'type': 'empfangen', 'ids': [41]});
  });

  test('steht es nicht fest, geht kein Nachweis hinaus, spaeter aber alle', () async {
    var fest = false;
    final c = await verbunden(() async => fest);
    c.bestaetigeEmpfang(41);
    c.bestaetigeEmpfang(42);
    await ruhe();
    expect(beimRelay, isEmpty);
    fest = true;
    c.bestaetigeOffene();
    await ruhe();
    c.bestaetigeOffene();
    await ruhe();
    expect(beimRelay.map((m) => m['ids']), [[41], [42]], reason: 'jeder genau einmal');
  });

  test('STEHT ES NICHT FEST, GEHT NICHTS EIGENES HINAUS', () async {
    final c = await verbunden(() async => false);
    await expectLater(
        c.sendeAnGeraet('b' * 56, null, Uint8List(3)), throwsA(isA<SpeicherVoll>()));
    await expectLater(
        c.send('b' * 56, Uint8List(3)), throwsA(isA<SpeicherVoll>()));
    await expectLater(
        c.sendeFluechtig('b' * 56, null, Uint8List(3)), throwsA(isA<SpeicherVoll>()));
    await ruhe();
    expect(beimRelay, isEmpty);
    expect(const SpeicherVoll().nichtsHinaus, isTrue,
        reason: 'der Relay hat sie nicht: die Wegwahl darf sich nichts merken');
  });

  test('Eigenes geht erst hinaus, wenn der Ratchet feststeht', () async {
    final fest = Completer<bool>();
    final c = await verbunden(() => fest.future);
    final eins = c.sendeAnGeraet('b' * 56, null, Uint8List(3));
    final zwei = c.sendeFluechtig('b' * 56, null, Uint8List(3));
    await ruhe();
    expect(beimRelay, isEmpty);
    fest.complete(true);
    await Future.wait([eins, zwei]);
    expect(beimRelay.map((m) => m['type']), ['message', 'message']);
  });

  test('faellt die Leitung beim Warten, scheitert das Senden sauber', () async {
    final fest = Completer<bool>();
    final c = await verbunden(() => fest.future);
    final los = c.sendeAnGeraet('b' * 56, null, Uint8List(3));
    final erwartet = expectLater(los, throwsA(isA<RelayException>()));
    await c.close();
    fest.complete(true);
    await erwartet;
  });

  test('ohne erstFest geht beides sofort', () async {
    final c = await verbunden(null);
    c.bestaetigeEmpfang(7);
    await c.sendeAnGeraet('b' * 56, null, Uint8List(3));
    expect(beimRelay.map((m) => m['type']), ['empfangen', 'message']);
  });

  // Der Browserzweig laeuft in keinem Test dieses Ordners. Das hier haelt nur
  // fest, dass er angeschlossen ist.
  test('der Browser wartet, das Geraet nicht', () {
    final web = File('lib/core/store/sqlite_zugang_web.dart').readAsStringSync();
    final geraet = File('lib/core/store/sqlite_zugang_native.dart').readAsStringSync();
    final kern = File('lib/core/real_messenger_core.dart').readAsStringSync();
    expect(web, contains('_dateisystem?.bisJetzt()'));
    expect(geraet, contains('get bisAllesFest => null;'));
    expect(kern, contains('erstFest: speicherlage.bisAllesFest'));
    // Jeder Weg hinaus, der sich auf den eigenen Speicher verlaesst.
    final relay = File('lib/core/net/relay_client.dart').readAsStringSync();
    expect(RegExp(r'await _nurWennFest\(\);').allMatches(relay), hasLength(5));
  });
}
