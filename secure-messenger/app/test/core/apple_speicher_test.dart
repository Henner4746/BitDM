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

  // Erst danach faellt der Vermerk fuer den naechsten Start. Ginge die Wallet
  // spaeter fuer sich, bliebe sie stehen, wenn BitDM dazwischen beendet wird.
  for (final p in [TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS]) {
    test('ALLES LOESCHEN heisst auch die Wallet, in einem Zug (${p.name})', () async {
      debugDefaultTargetPlatformOverride = p;
      await DeviceSecretStore().loescheRest(still: true);
      expect(aufrufe.map((a) => a.$1), ['delete', 'deleteAll']);
    });
  }

  test('scheitert die Identitaet, ist die Wallet trotzdem dran, und der Fehler kommt an',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    antwort = (m) => m == 'delete' ? throw PlatformException(code: 'zu') : null;
    await expectLater(DeviceSecretStore().loescheRest(still: false),
        throwsA(isA<SchluesselspeicherException>()));
    expect(aufrufe.last.$1, 'deleteAll');
  });

  test('ABMELDEN laesst die Wallet stehen', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await DeviceSecretStore().delete();
    expect(aufrufe.map((a) => a.$1), ['delete']);
  });

  group('MAC, NACH EINEM UPDATE: das Paket darf den Eintrag nicht mehr loeschen', () {
    const bund = MethodChannel('bitdm/schluesselbund');
    final geloescht = <Object?>[];
    late Object? Function() status;

    setUp(() {
      geloescht.clear();
      status = () => 0;
      antwort = (m) => m.startsWith('delete') ? throw PlatformException(code: '-25244') : null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(bund, (c) async {
        expect(c.method, 'loesche');
        geloescht.add(c.arguments);
        return status();
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(bund, null));

    test('dann loescht BitDM ihn selbst, Identitaet und Wallet', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      await DeviceSecretStore().delete();
      await GeraeteWalletAblage().loesche();
      await GeraeteWalletAblage(nurWallet: () async => true).loesche();
      expect(geloescht, [
        {'name': 'BitDM', 'konto': 'bitdm_identity_entropy_v1'},
        for (var i = 0; i < 2; i++) {'name': 'BitDM', 'konto': 'bitdm_wallet_v1'},
      ]);
    });

    test('„Alles loeschen“ nimmt in einem Zug auch die Wallet', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      await DeviceSecretStore().loescheRest(still: true);
      expect(geloescht, [
        {'name': 'BitDM', 'konto': 'bitdm_identity_entropy_v1'},
        {'name': 'BitDM'},
      ]);
    });

    test('geht auch das nicht, kommt der Fehler an', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      for (final s in <Object? Function()>[() => -25293, () => null, () => throw PlatformException(code: 'x')]) {
        status = s;
        await expectLater(DeviceSecretStore().delete(), throwsA(isA<SchluesselspeicherException>()));
      }
    });

    test('nur am Mac, und nur wenn das Paket scheitert', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await expectLater(DeviceSecretStore().delete(), throwsA(isA<SchluesselspeicherException>()));
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      antwort = (_) => null;
      await DeviceSecretStore().delete();
      expect(geloescht, isEmpty);
    });

    test('NIEMAND LOESCHT AM PAKET VORBEI', () {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart') || f.path.endsWith('geraetespeicher.dart')) continue;
        final text = f.readAsStringSync();
        if (!text.contains('flutter_secure_storage/')) continue;
        expect(text, isNot(matches(RegExp(r'\.delete(All)?\((key:|\))'))), reason: f.path);
      }
    });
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
