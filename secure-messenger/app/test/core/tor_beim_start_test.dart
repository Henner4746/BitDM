// tor_beim_start_test.dart — Tor vor der ersten Verbindung, mit echtem Kern.
//
// Gezaehlt wird am Relay selbst: ein ServerSocket, der jede Verbindung sieht.
// Auf dem Tor-Port antwortet hier niemand, also darf NICHTS ankommen — ein
// Rueckfall auf den direkten Weg waere genau der Fehler.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/net/netzweg.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory ordner;
  late ServerSocket relay;
  late RealMessengerCore kern;
  late AppState st;
  var angeklopft = 0;

  setUp(() async {
    // flutter_test antwortet sonst selbst auf jede Anfrage.
    HttpOverrides.global = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    angeklopft = 0;
    relay = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    relay.listen((s) {
      angeklopft++;
      s.destroy();
    });
    ordner = await Directory.systemTemp.createTemp('bitdm-tor-start');
    kern = RealMessengerCore(
      secretStore: InMemorySecretStore(),
      databasePath: '${ordner.path}${Platform.pathSeparator}b.db',
      relayUri: Uri.parse('http://127.0.0.1:${relay.port}'),
    );
    st = AppState(kern);
    await st.boot();
  });

  tearDown(() async {
    st.dispose();
    await kern.dispose();
    await relay.close();
    Netzweg.proxy = null;
    try {
      await ordner.delete(recursive: true);
    } catch (_) {}
  });

  /// Wartet, bis der erste Versuch vorbei ist.
  Future<void> ersterVersuch() async {
    for (var i = 0; i < 100; i++) {
      if (kern.connectionState != ConnectionState.connecting) return;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  test('mit Haken kommt beim Relay direkt nichts an', () async {
    st.waehleTorBeimStart(true);
    await st.identitaetAnlegen();
    await ersterVersuch();
    expect(angeklopft, 0);
    expect(Netzweg.proxy, isNotNull);
    expect((await kern.getPreferences()).tor, isTrue, reason: 'gespeichert');
  });

  test('ohne Haken schon (sonst zeigte der Test darueber nichts)', () async {
    await st.identitaetAnlegen();
    await ersterVersuch();
    expect(angeklopft, greaterThan(0));
    expect(Netzweg.proxy, isNull);
  });
}
