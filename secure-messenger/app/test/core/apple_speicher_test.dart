// apple_speicher_test.dart — der Schluesselbund auf iPhone und Mac.
//
// Geprueft wird am Kanal des Pakets, was wirklich hinausgeht, und wann BitDM
// auf dem iPhone aufraeumt, was eine geloeschte Fassung im Schluesselbund
// hinterlassen hat. Dass der Schluesselbund selbst mitspielt, zeigt nur ein
// echter Lauf (integration_test/apple_zwei_test.dart).

import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/errors.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/geraetespeicher.dart';
import 'package:bitdm/core/messenger_core.dart' show ConnectionState;
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _kanal = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final aufrufe = <(String, Map<Object?, Object?>)>[];
  late Object? Function(String) antwort;
  late Directory ordner;

  setUp(() {
    aufrufe.clear();
    antwort = (_) => null;
    ordner = Directory.systemTemp.createTempSync('bitdm-apple');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_kanal, (c) async {
      aufrufe.add((c.method, ((c.arguments as Map)['options'] as Map).cast()));
      return antwort(c.method);
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_kanal, null);
    ordner.deleteSync(recursive: true);
  });

  for (final plattform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    test('${plattform.name}: nur dieses Geraet, nie iCloud, beide gleich', () async {
      debugDefaultTargetPlatformOverride = plattform;
      await DeviceSecretStore().read();
      await DeviceSecretStore().write(Uint8List(16));
      await GeraeteWalletAblage().lies();
      await GeraeteWalletAblage().schreibe('{}');
      expect(aufrufe, hasLength(4));
      for (final (_, o) in aufrufe) {
        // Ein anderer Name hiesse: die vorhandene Identitaet ist nicht zu finden.
        expect(o['accountName'], 'BitDM');
        expect(o['accessibility'], 'unlocked_this_device');
        expect(o['synchronizable'], 'false');
        expect(o, aufrufe.first.$2);
      }
    });
  }

  test('Mac: der Anmelde-Schluesselbund, der ohne Entwicklerkonto geht', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await DeviceSecretStore().read();
    expect(aufrufe.single.$2['usesDataProtectionKeychain'], 'false');
  });

  test('MAC FRAGT NICHT ZWEIMAL NACH DEM PASSWORT, das iPhone versucht es noch einmal',
      () async {
    antwort = (_) => throw PlatformException(code: 'zu');
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await expectLater(DeviceSecretStore().read(), throwsA(isA<SchluesselspeicherException>()));
    expect(aufrufe, hasLength(1));
    aufrufe.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await expectLater(DeviceSecretStore().read(), throwsA(isA<SchluesselspeicherException>()));
    expect(aufrufe, hasLength(2));
  });

  group('Reste einer geloeschten iPhone-App', () {
    String db() => '${ordner.path}/bitdm.db';

    test('LEERER ORDNER: der Schluesselbund wird einmal geleert, dann nie wieder', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await vergissVorigeInstallation(ordner.path, db());
      expect(aufrufe.map((a) => a.$1), ['deleteAll']);
      await vergissVorigeInstallation(ordner.path, db());
      expect(aufrufe, hasLength(1),
          reason: 'beim zweiten Start gibt es vielleicht schon eine Identitaet');
    });

    test('LIEGT EINE DATENBANK DA, WIRD NICHTS GELOESCHT', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      File(db()).writeAsBytesSync([1, 2, 3]);
      await vergissVorigeInstallation(ordner.path, db());
      expect(aufrufe, isEmpty);
    });

    test('ist der Schluesselbund zu, versucht es der naechste Start', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      antwort = (_) => throw PlatformException(code: 'zu');
      await vergissVorigeInstallation(ordner.path, db());
      antwort = (_) => null;
      await vergissVorigeInstallation(ordner.path, db());
      expect(aufrufe.map((a) => a.$1), ['deleteAll', 'deleteAll']);
    });

    test('ANDERSWO TUT ES NICHTS', () async {
      for (final p in TargetPlatform.values.where((p) => p != TargetPlatform.iOS)) {
        debugDefaultTargetPlatformOverride = p;
        await vergissVorigeInstallation(ordner.path, db());
      }
      expect(aufrufe, isEmpty);
      expect(ordner.listSync(), isEmpty);
    });
  });

  test('WEGGELEGT TRENNT DAS IPHONE, beim Zurueckkommen steht die Leitung wieder', () async {
    final st = AppState(FakeMessengerCore()..simulateExistingIdentity = true)
      ..trenntBeimWeglegen = true;
    addTearDown(st.dispose);
    Future<void> bis(ConnectionState z) async {
      for (var i = 0; i < 200 && st.verbindung != z; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(st.verbindung, z);
    }

    await st.boot();
    await bis(ConnectionState.online);
    st.vordergrund(false);
    await bis(ConnectionState.disconnected);
    st.vordergrund(true);
    await bis(ConnectionState.online);
  });
}
