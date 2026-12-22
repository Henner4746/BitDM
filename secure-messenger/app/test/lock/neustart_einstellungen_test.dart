// neustart_einstellungen_test.dart — was in der Fachdatei steht, gilt nach
// Neustart UND Entsperren wieder.
//
// DER FEHLER, DEN DAS ABFAENGT: bei zugem Tresor heisst "nie sperren" mit
// Absicht "sofort" (die Pruefsumme laesst sich erst nach dem Entsperren
// rechnen). Gelesen wurde aber nur davor. Nach jedem Neustart des Handys stand
// die App damit auf "sofort", und im Hintergrund kam nichts mehr an.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/empfang.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/key_vault.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeBasis implements SecretStore {
  Uint8List? inhalt = Uint8List.fromList(List.generate(16, (i) => i + 3));
  @override
  Future<Uint8List?> read() async => inhalt;
  @override
  Future<void> write(Uint8List e) async => inhalt = e;
  @override
  Future<void> delete() async => inhalt = null;
}

class FakeAblage implements SchluesselAblage {
  final Map<String, String> daten = {};
  @override
  Future<String?> lies(String k) async => daten[k];
  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

void main() {
  late Directory verzeichnis;
  late FakeBasis basis;
  late FakeAblage ablage;
  final offene = <AppState>[];

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => null);
  });

  /// Ein Start der App: neuer Tresor, neuer Zustand, dieselben Dateien.
  Future<AppState> starte() async {
    final st = AppState(
      FakeMessengerCore()..simulateExistingIdentity = true,
      tresor: VaultSecretStore(
          datei: vaultDateiIn(verzeichnis.path), basis: basis, jetzt: () => 1000),
      ablagen: (_) => ablage,
    );
    offene.add(st);
    await st.boot();
    return st;
  }

  setUp(() {
    verzeichnis = Directory.systemTemp.createTempSync('bitdm-neustart');
    basis = FakeBasis();
    ablage = FakeAblage();
  });

  tearDown(() {
    for (final s in offene) {
      s.dispose();
    }
    offene.clear();
    try {
      verzeichnis.deleteSync(recursive: true);
    } catch (_) {}
  });

  for (final wahl in [-1, 60, 300, 0]) {
    test('SPERRFRIST $wahl GILT NACH NEUSTART UND ENTSPERREN WIEDER', () async {
      final vorher = await starte();
      await vorher.fuegeBiometrieHinzu();
      await vorher.setzeSperrfrist(wahl);
      await vorher.setzeEmpfangsTakt(EmpfangsTakt.staendig);
      expect(vorher.empfangMoeglich, wahl != 0);

      final nachher = await starte();
      expect(nachher.sperrfristAlsZahl, wahl < 0 ? 0 : wahl,
          reason: 'bei zugem Tresor gilt "nie" noch nicht');
      expect(await nachher.entsperreMitBiometrie(), isTrue);
      expect(nachher.sperrfristAlsZahl, wahl);
      expect(nachher.empfangsTakt, EmpfangsTakt.staendig);
      expect(nachher.empfangMoeglich, wahl != 0);
    });
  }

  test('"NIE" UEBERLEBT AUCH DEN DRITTEN START, und die App bleibt beim Weglegen offen', () async {
    final erster = await starte();
    await erster.fuegeBiometrieHinzu();
    await erster.setzeSperrfrist(-1);
    for (var i = 0; i < 2; i++) {
      final st = await starte();
      expect(await st.entsperreMitBiometrie(), isTrue);
      expect(st.sperrfristAlsZahl, -1);
      st.vordergrund(false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(st.gesperrt, isFalse);
    }
  });

  test('NACH DEM ENTSPERREN STEHT KEIN ZWEITES PASSWORT IN DER LISTE', () async {
    // Der Platzhalter neben Fingerabdruck und Co. ist bei zugem Tresor nicht
    // zu erkennen. In den Einstellungen hat er nichts zu suchen: dort hiesse
    // er "App-Passwort", und niemand kennt eins.
    final vorher = await starte();
    await vorher.fuegeBiometrieHinzu();
    final arten = [for (final s in vorher.sichtbareFaktoren) s.kind];

    final nachher = await starte();
    expect(await nachher.entsperreMitBiometrie(), isTrue);
    expect([for (final s in nachher.sichtbareFaktoren) s.kind], arten);
    expect(arten.where((k) => k == UnlockFactorKind.biometric), hasLength(1));
  });
}
