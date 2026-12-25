// wallet_epoche_test.dart — was waehrend des Ladens gesperrt oder geloescht
// wird, kommt danach nicht mehr in den Speicher.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/errors.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/unlock_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/wallet.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Eine Ablage, deren Lesen der Test anhaelt.
class _Ablage extends SpeicherWalletAblage {
  Completer<void>? halt;

  /// Fertig, sobald das Lesen angehalten ist.
  final angehalten = Completer<void>();

  @override
  Future<String?> lies() async {
    final da = await super.lies();
    if (halt != null && !angehalten.isCompleted) angehalten.complete();
    await halt?.future;
    return da;
  }
}

/// Gibt den Ablageschluessel auch nach dem Sperren noch heraus, und auf Wunsch
/// erst spaeter: nur so kommt das Laden ueber diese Stelle hinaus.
class _Kern extends FakeMessengerCore {
  Completer<void>? halt;
  @override
  Future<Uint8List?> walletAblageSchluessel() async {
    await halt?.future;
    return Uint8List.fromList(List.filled(32, 0x42));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const passwort = 'ein ziemlich langes Passwort 123';
  late Directory ordner;
  late _Kern kern;
  late _Ablage ablage;
  late AppState st;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    ordner = Directory.systemTemp.createTempSync('bitdm_epoche');
    kern = _Kern()..simulateExistingIdentity = true;
    ablage = _Ablage();
    final tresor = VaultSecretStore(
        datei: vaultDateiIn(ordner.path), basis: InMemorySecretStore(), jetzt: () => 1);
    await tresor.write(Uint8List.fromList(List.generate(16, (i) => i)));
    await tresor.fuegeHinzu(
        PassphraseFactor(passwort, geraeteGebunden: false, label: 'Passwort'));
    st = AppState(kern, tresor: tresor)..walletAblage = ablage;
    await st.boot();
    expect(await st.entsperreMitPasswort(passwort), isTrue);
  });
  tearDown(() {
    st.dispose();
    ordner.deleteSync(recursive: true);
  });

  test('GESPERRT, waehrend sie laedt: sie bleibt draussen', () async {
    await st.legeWalletAn(BitcoinNetz.regtest);
    final neu = AppState(kern, tresor: st.tresor)
      ..walletAblage = ablage
      ..faktoren = st.faktoren;
    addTearDown(neu.dispose);
    ablage.halt = Completer();
    final laedt = neu.ladeWallet();
    await ablage.angehalten.future;
    await neu.sperreWieder();
    ablage.halt!.complete();
    await laedt;
    expect(neu.gesperrt, isTrue);
    expect(neu.wallet, isNull);
    expect(neu.walletUnlesbar, isFalse);
  });

  test('GELOESCHT, waehrend sie laedt: auch dann', () async {
    await st.legeWalletAn(BitcoinNetz.regtest);
    final neu = AppState(kern)..walletAblage = ablage;
    addTearDown(neu.dispose);
    ablage.halt = Completer();
    final laedt = neu.ladeWallet();
    await ablage.angehalten.future;
    await neu.loescheWallet();
    ablage.halt!.complete();
    await laedt;
    expect(neu.wallet, isNull);
    ablage.halt = null;
    expect(await ablage.lies(), isNull);
  });

  test('GESPERRT vor dem Ablegen einer neuen: nichts wird geschrieben', () async {
    kern.halt = Completer();
    final legt = expectLater(
        st.legeWalletAn(BitcoinNetz.regtest), throwsA(isA<NotInitializedException>()));
    await st.sperreWieder();
    kern.halt!.complete();
    await legt;
    expect(st.wallet, isNull);
    expect(await ablage.lies(), isNull);
  });

  test('ohne Sperre laedt sie wie immer', () async {
    final woerter = await st.legeWalletAn(BitcoinNetz.regtest);
    final neu = AppState(kern)..walletAblage = ablage;
    addTearDown(neu.dispose);
    await neu.ladeWallet();
    expect(neu.walletWoerter, woerter);
    expect(neu.wallet, isA<Wallet>());
  });
}
