// schluesselspeicher_optionen_test.dart — was die App dem Schluesselspeicher
// von Android mitgibt, und was sie bei einem Fehler tut.
//
// Die Vorgabe des Pakets (`resetOnError: true`) loescht bei jedem Lesefehler
// den Eintrag und meldet "nichts da" — bei der Identitaet und bei der Wallet
// (Nachttest vom 22.12.2026, g6-vertrauen Fund 2). Geprueft wird hier am Kanal
// des Pakets, was wirklich hinausgeht. Windows: windows_ablage_test.dart.
//
// UND OB ES AUF DER PLATTE STEHT: das Paket meldet Erfolg, sobald der Wert im
// Arbeitsspeicher ist (SpeicherKanal.kt). [_Android] macht es nach.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/errors.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/geraetespeicher.dart';
import 'package:bitdm/core/lock/unlock_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _kanal = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
const _fest = MethodChannel('bitdm/speicher');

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

/// Der Schluesselspeicher von Android, wie ihn das Paket benutzt: gelesen und
/// geschrieben wird im Arbeitsspeicher, auf die Platte kommt es nur mit Platz.
class _Android {
  Map<String, String> platte = {};
  Map<String, String> speicher = {};
  bool voll = false;

  void setzeEin() {
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(_kanal, (c) async {
      final k = (c.arguments as Map)['key'] as String?;
      switch (c.method) {
        case 'write':
          speicher[k!] = (c.arguments as Map)['value'] as String;
        case 'delete':
          speicher.remove(k);
        case 'deleteAll':
          speicher.clear();
        case 'read':
          return speicher[k];
      }
      schreibeSpaeter();
      return null;
    });
    bote.setMockMethodCallHandler(_fest, (c) async {
      final a = c.arguments as Map;
      final k = a['schluessel'] as String?, vorher = a['vorher'] as String?;
      if (c.method == 'stand') return speicher[k];
      schreibeSpaeter();
      if (voll && k != null) vorher == null ? speicher.remove(k) : speicher[k] = vorher;
      return !voll;
    });
  }

  /// `apply()`: ohne Platz geschieht nichts, und niemand sagt es.
  void schreibeSpaeter() {
    if (!voll) platte = {...speicher};
  }

  void neustart() => speicher = {...platte};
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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_fest, null);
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

  // FUNKTIONSTEST 25.12.2026: bei vollem Geraet sah eine neue Wallet fertig
  // aus, samt Adresse, und war nach dem Neustart weg. "Geloescht" war sie
  // danach wieder da.
  group('GERAET VOLL', () {
    late _Android geraet;
    late FakeMessengerCore kern;

    setUp(() async {
      geraet = _Android()..setzeEin();
      kern = FakeMessengerCore();
      await kern.createIdentity();
    });

    Future<AppState> starte() async {
      geraet.neustart();
      final st = AppState(kern)..walletAblage = GeraeteWalletAblage();
      addTearDown(st.dispose);
      await st.ladeWallet();
      return st;
    }

    test('WALLET ANLEGEN: erst fertig, wenn sie auf der Platte steht', () async {
      var st = await starte();
      geraet.voll = true;
      await expectLater(
          st.legeWalletAn(BitcoinNetz.signet), throwsA(isA<NichtFestgeschrieben>()));
      expect(st.wallet, isNull, reason: 'sonst zeigte sie eine Adresse zum Empfangen');

      // Danach ist wieder Platz, und irgendetwas anderes wird gespeichert. Das
      // darf die Wallet nicht nachtraeglich mitnehmen, die es nicht gibt.
      geraet.voll = false;
      await DeviceSecretStore().write(Uint8List(16));
      expect((await starte()).wallet, isNull);

      st = await starte();
      final woerter = await st.legeWalletAn(BitcoinNetz.signet);
      expect((await starte()).walletWoerter, woerter);
    });

    test('WALLET LOESCHEN: erst weg, wenn sie von der Platte ist', () async {
      var st = await starte();
      final woerter = await st.legeWalletAn(BitcoinNetz.signet);
      geraet.voll = true;
      await expectLater(st.loescheWallet(), throwsA(isA<NichtFestgeschrieben>()));
      expect(st.walletWoerter, woerter);

      geraet.voll = false;
      await DeviceSecretStore().write(Uint8List(16));
      st = await starte();
      expect(st.walletWoerter, woerter, reason: '"ist noch da" muss auch stimmen');
      await st.loescheWallet();
      expect((await starte()).wallet, isNull);
    });

    test('ZWEI ZUGLEICH: das Zuruecknehmen des einen laesst den anderen in Ruhe', () async {
      final wallet = GeraeteWalletAblage();
      await wallet.schreibe('alt');
      geraet.voll = true;
      final zuerst = expectLater(wallet.schreibe('eins'), throwsA(isA<NichtFestgeschrieben>()));
      final danach = expectLater(wallet.schreibe('zwei'), throwsA(isA<NichtFestgeschrieben>()));
      await Future.wait([zuerst, danach]);
      expect(await wallet.lies(), 'alt');
      geraet.voll = false;
      await Future.wait([wallet.schreibe('drei'), DeviceSecretStore().write(Uint8List(16))]);
      geraet.neustart();
      expect(await wallet.lies(), 'drei');
      expect(await DeviceSecretStore().read(), Uint8List(16));
    });

    test('MIT APP-SPERRE wirft es dabei nicht den ganzen Speicher weg', () async {
      final st = AppState(FakeMessengerCore(), tresor: _Tresor(true));
      addTearDown(st.dispose);
      geraet.speicher['etwas'] = 'anderes';
      geraet.voll = true;
      await expectLater(st.loescheWallet(), throwsA(isA<NichtFestgeschrieben>()));
      expect(geraet.speicher, {'etwas': 'anderes'});
    });

    test('EINE WALLET VON 2.1.0 geht auch dann auf, wenn sie sich nicht '
        'verschliessen laesst', () async {
      final st = AppState(kern)..walletAblage = SpeicherWalletAblage();
      addTearDown(st.dispose);
      final woerter = await st.legeWalletAn(BitcoinNetz.signet);
      geraet.platte = {'bitdm_wallet_v1': st.wallet!.daten.alsJson()};
      geraet.voll = true;
      final danach = await starte();
      expect(danach.walletWoerter, woerter);
      expect(danach.walletUnlesbar, isFalse);
    });

    test('DIE IDENTITAET ebenso: geschrieben und geloescht erst auf der Platte', () async {
      final speicher = DeviceSecretStore();
      geraet.voll = true;
      await expectLater(
          speicher.write(Uint8List(16)), throwsA(isA<SchluesselspeicherException>()));
      expect(await speicher.read(), isNull);
      geraet.voll = false;
      await speicher.write(Uint8List(16));
      geraet.voll = true;
      await expectLater(speicher.delete(), throwsA(isA<SchluesselspeicherException>()));
      geraet.neustart();
      expect(await speicher.read(), Uint8List(16));
      // "ALLES LOESCHEN" nimmt nichts zurueck: der Vermerk fuer den naechsten
      // Start bleibt, und was bis dahin geschrieben wird, loescht es schon.
      await expectLater(
          speicher.loescheRest(still: false), throwsA(isA<SchluesselspeicherException>()));
      expect(geraet.speicher, isEmpty);
      geraet
        ..voll = false
        ..schreibeSpaeter();
      expect(geraet.platte, isEmpty);
    });

    test('DIE ERSTE SPERRE: bleibt der Schluessel im Speicher liegen, gibt es '
        'keine, und danach geht es', () async {
      final ordner = Directory.systemTemp.createTempSync('bitdm-voll');
      addTearDown(() => ordner.deleteSync(recursive: true));
      final tresor = VaultSecretStore(
          datei: File('${ordner.path}/f.json'),
          basis: DeviceSecretStore(),
          jetzt: () => 1000);
      await tresor.write(Uint8List.fromList(List.filled(16, 9)));
      PassphraseFactor passwort() => PassphraseFactor('Ein sehr langes Passwort 42',
          geraeteGebunden: false, label: 'Passwort');

      geraet.voll = true;
      await expectLater(tresor.fuegeHinzu(passwort()),
          throwsA(isA<SchluesselspeicherException>()));
      expect(await tresor.hatFaecher(), isFalse,
          reason: 'eine Sperre, neben der der Schluessel offen liegt, ist keine');
      expect(await tresor.read(), List.filled(16, 9));

      geraet.voll = false;
      await tresor.fuegeHinzu(passwort());
      expect(await tresor.hatFaecher(), isTrue);
      expect(geraet.platte, isEmpty);
    });
  });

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
