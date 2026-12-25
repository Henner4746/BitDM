// schluesselspeicher_optionen_test.dart — was die App dem Schluesselspeicher
// von Android mitgibt, und was sie bei einem Fehler tut.
//
// Die Vorgabe des Pakets (`resetOnError: true`) loescht bei jedem Lesefehler
// den Eintrag und meldet "nichts da" — bei der Identitaet und bei der Wallet
// (Nachttest vom 22.12.2026, g6-vertrauen Fund 2). Geprueft wird hier am Kanal
// des Pakets, was wirklich hinausgeht. Windows: windows_ablage_test.dart.

import 'dart:convert';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/errors.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _kanal = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

/// Eine Wallet-Ablage, die beim Lesen wirft, bis [zu] false wird.
class _ZueAblage implements WalletAblage {
  _ZueAblage(this.wert);
  String? wert;
  bool zu = true;
  int geschrieben = 0;
  @override
  Future<String?> lies() async {
    if (zu) throw PlatformException(code: 'Exception');
    return wert;
  }

  @override
  Future<void> schreibe(String json) async {
    geschrieben++;
    wert = json;
  }

  @override
  Future<void> loesche() async => wert = null;
}

/// Ein Tresor, von dem hier nur zaehlt, ob es eine App-Sperre gibt.
class _Tresor extends Fake implements VaultSecretStore {
  _Tresor(this.gesperrt);
  final bool gesperrt;
  @override
  Future<bool> hatFaecher() async => gesperrt;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final aufrufe = <(String, Map<Object?, Object?>)>[];
  late Object? Function(String methode, Map<Object?, Object?> optionen) antwort;

  setUp(() {
    aufrufe.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_kanal, (c) async {
      final o = ((c.arguments as Map)['options'] as Map).cast<Object?, Object?>();
      aufrufe.add((c.method, o));
      return antwort(c.method, o);
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_kanal, null);
  });

  void pruefeOptionen(Map<Object?, Object?> o) {
    expect(o['resetOnError'], 'false', reason: 'sonst loescht ein Lesefehler den Eintrag');
    expect(o['migrateWithBackup'], 'false',
        reason: 'dieser Weg loescht ohne Sicherung, wenn nur der Schluessel stolpert');
    expect(o['migrateOnAlgorithmChange'], 'true');
    expect(o['keyCipherAlgorithm'], 'RSA_ECB_OAEPwithSHA_256andMGF1Padding');
    expect(o['storageCipherAlgorithm'], 'AES_GCM_NoPadding');
    // Ein anderer Ort hiesse: die vorhandene Identitaet ist nicht zu finden.
    expect(o['sharedPreferencesName'], '');
    expect(o['preferencesKeyPrefix'], '');
    expect(o['storageNamespace'], '');
  }

  test('IDENTITAET UND WALLET geben dasselbe mit, und nichts davon loescht', () async {
    antwort = (_, _) => null;
    await DeviceSecretStore().read();
    await DeviceSecretStore().write(Uint8List(16));
    await GeraeteWalletAblage().lies();
    await GeraeteWalletAblage().schreibe('{}');
    expect(aufrufe, hasLength(4));
    for (final (_, o) in aufrufe) {
      pruefeOptionen(o);
      expect(o, aufrufe.first.$2, reason: 'beide teilen sich einen Speicher');
    }
  });

  test('EIN STOLPERN BEIM LESEN wird einmal wiederholt, ohne zu loeschen', () async {
    var erster = true;
    antwort = (m, _) {
      if (m == 'read' && erster) {
        erster = false;
        throw PlatformException(code: 'Exception');
      }
      return base64.encode(List.filled(16, 7));
    };
    expect(await DeviceSecretStore().read(), List.filled(16, 7));
    expect([for (final (m, _) in aufrufe) m], ['read', 'read']);
  });

  test('BLEIBT ES DABEI, kommt der Fehler an — nie "nichts da"', () async {
    antwort = (_, _) => throw PlatformException(code: 'Exception');
    await expectLater(
        DeviceSecretStore().read(), throwsA(isA<SchluesselspeicherException>()));
    expect([for (final (m, _) in aufrufe) m], everyElement('read'));
  });

  test('UNTER LINUX fragt jeder Versuch nach dem Schluesselbund: nur einer', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    antwort = (_, _) => throw PlatformException(code: 'KeyringLocked');
    await expectLater(
        DeviceSecretStore().read(), throwsA(isA<SchluesselspeicherException>()));
    expect(aufrufe, hasLength(1));
  });

  test('LOESCHEN geht auch, wenn der Speicher nicht mehr aufgeht', () async {
    antwort = (_, o) {
      if (o['resetOnError'] != 'true') throw PlatformException(code: 'Exception');
      return null;
    };
    await DeviceSecretStore().delete();
    expect([for (final (m, o) in aufrufe) (m, o['resetOnError'])],
        [('delete', 'false'), ('delete', 'true')]);
  });

  // Mit App-Sperre kommt die Identitaet aus der Fachdatei, die App laeuft also
  // auch, wenn der Schluesselspeicher nicht mehr aufgeht. Ohne das
  // Zuruecksetzen liesse sich dann nie wieder eine Wallet anlegen.
  for (final mitSperre in [true, false]) {
    test('WALLET LOESCHEN bei unlesbarem Speicher, ${mitSperre ? 'mit' : 'ohne'} App-Sperre',
        () async {
      antwort = (_, o) {
        if (o['resetOnError'] != 'true') throw PlatformException(code: 'Exception');
        return null;
      };
      final st = AppState(FakeMessengerCore(), tresor: _Tresor(mitSperre));
      addTearDown(st.dispose);
      if (mitSperre) {
        await st.loescheWallet();
      } else {
        await expectLater(st.loescheWallet(), throwsA(isA<PlatformException>()));
      }
      expect([for (final (_, o) in aufrufe) o['resetOnError']],
          mitSperre ? ['false', 'true'] : ['false'],
          reason: 'ohne App-Sperre liegt hier auch die Identitaet');
    });
  }

  group('WALLET NICHT LESBAR', () {
    test('sieht nicht aus wie "keine Wallet", und nichts wird ueberschrieben', () async {
      final kern = FakeMessengerCore();
      await kern.createIdentity();
      final vorher = AppState(kern)..walletAblage = SpeicherWalletAblage();
      final woerter = await vorher.legeWalletAn(BitcoinNetz.signet);
      final ablage = _ZueAblage(await vorher.walletAblage.lies());

      final st = AppState(kern)..walletAblage = ablage;
      addTearDown(st.dispose);
      await st.ladeWallet();
      expect(st.wallet, isNull);
      expect(st.walletUnlesbar, isTrue);
      await expectLater(st.legeWalletAn(BitcoinNetz.signet), throwsStateError);
      expect(ablage.geschrieben, 0);

      // Der Speicher antwortet wieder: dieselbe Wallet wie vorher.
      ablage.zu = false;
      await st.ladeWallet();
      expect(st.walletWoerter, woerter);
      expect(st.walletUnlesbar, isFalse);
      expect(st.walletFehler, isNull);
    });

    test('Loeschen macht den Platz frei', () async {
      final kern = FakeMessengerCore();
      await kern.createIdentity();
      final st = AppState(kern)..walletAblage = (SpeicherWalletAblage()..schreibe('unlesbar'));
      addTearDown(st.dispose);
      await st.ladeWallet();
      expect(st.walletUnlesbar, isTrue);
      await st.loescheWallet();
      expect(st.walletUnlesbar, isFalse);
      await st.legeWalletAn(BitcoinNetz.signet);
      expect(st.wallet, isNotNull);
    });
  });
}
