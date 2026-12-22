// nichts_vor_der_anmeldung_test.dart — der erste Rahmen auf einer neuen
// Leitung ist die Unterschrift, und nichts anderes.
//
// Gefunden am 22.12.2026, weil "eine Nachricht im Offline-Zustand geht spaeter
// raus" unter Last in 3 von 60 Laeufen scheiterte: der Versand lief noch,
// waehrend neu verbunden wurde, und seine Nachricht kam vor der Unterschrift
// beim Relay an. Der las sie als Antwort auf seine Frage und warf die
// Verbindung mit 4403 hinaus.
//
// Der Relay hier laesst sich mit der Frage Zeit. So ist das Fenster offen,
// ohne dass der Test auf Glueck angewiesen ist.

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
  test('VOR DER ANMELDUNG GEHT NICHTS HINAUS, danach alles', () async {
    final vomClient = <Map<String, Object?>>[];
    final steht = Completer<void>();
    final frage = Completer<void>();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((req) async {
      final ws = await WebSocketTransformer.upgrade(req);
      ws.listen((roh) {
        final m = (jsonDecode(roh as String) as Map).cast<String, Object?>();
        vomClient.add(m);
        // Wie der echte Relay: der erste Rahmen MUSS die Unterschrift sein.
        if (vomClient.length == 1) {
          ws.add(jsonEncode(
              {'type': 'auth_result', 'ok': m.containsKey('signature')}));
        } else if (m['type'] == 'message') {
          ws.add(jsonEncode({'type': 'ack', 'id': m['id'], 'to': m['to']}));
        }
      });
      steht.complete();
      await frage.future;
      ws.add(jsonEncode({
        'type': 'challenge',
        'nonce': base64.encode(List.filled(32, 7)),
      }));
    });

    final ich = SignalIdentityBridge.fromDerived(
        await KeyDerivation.fromMnemonic(Bip39.generate()),
        registrationId: SignalIdentityBridge.newRegistrationId());
    final c = RelayClient(
        baseUri: Uri.parse('http://127.0.0.1:${server.port}'),
        identity: ich,
        ackTimeout: const Duration(seconds: 2));
    addTearDown(c.dispose);

    final verbindet = c.connect();
    await steht.future;
    // Der Handschlag ist durch, die Leitung steht auch hier.
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(c.isConnected, isFalse, reason: 'eine Leitung ohne Anmeldung');
    final umschlag = Uint8List.fromList([1, 2, 3]);
    await expectLater(
        c.send(ich.address, umschlag), throwsA(isA<RelayException>()));
    await expectLater(c.sendeFluechtig(ich.address, null, umschlag),
        throwsA(isA<RelayException>()));
    expect(() => c.setzePushEndpunkt(null), throwsA(isA<RelayException>()));
    c
      ..sendeGeraeusch()
      ..bestaetigeEmpfang(1);

    frage.complete();
    await verbindet;
    expect(c.isConnected, isTrue);
    expect(vomClient.single.containsKey('signature'), isTrue,
        reason: 'genau ein Rahmen, und der traegt die Unterschrift');

    await c.send(ich.address, umschlag);
    expect(vomClient.last['type'], 'message');
  });
}
