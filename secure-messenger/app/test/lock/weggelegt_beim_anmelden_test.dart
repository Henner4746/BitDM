// weggelegt_beim_anmelden_test.dart — BitDM wird weggelegt oder das Fenster
// geschlossen, WAEHREND die Anmeldung noch laeuft. Danach gilt die Sperrfrist wie
// immer.
//
// Bis 25.12.2026 blieb es dann offen, bis es jemand von Hand sperrte: beim
// Weglegen war es noch gesperrt, also stellte niemand einen Wecker, und das
// Oeffnen loeschte den Zeitpunkt des Weglegens.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Ablage implements SchluesselAblage {
  final daten = <String, String>{};
  Completer<void>? gesicht;
  @override
  Future<String?> lies(String k) async {
    await gesicht?.future;
    return daten[k];
  }

  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pw = 'ein ziemlich langes Passwort 123';
  late Directory ordner;
  late _Ablage ablage;
  late VaultSecretStore tresor;
  late RealMessengerCore kern;
  late AppState st;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    ordner = Directory.systemTemp.createTempSync('bitdm_weg');
    ablage = _Ablage();
    tresor = VaultSecretStore(
        datei: vaultDateiIn(ordner.path), basis: InMemorySecretStore(), jetzt: () => 1);
    kern = RealMessengerCore(
        secretStore: tresor,
        databasePath: '${ordner.path}/t.db',
        relayUri: Uri.parse('http://127.0.0.1:1'));
    st = AppState(kern, tresor: tresor, ablagen: (_) => ablage)..verbindungImHintergrund = true;
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    st.dispose();
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<void> gesperrt({required bool passwort, required int frist}) async {
    await st.boot();
    await st.identitaetAnlegen();
    passwort ? await st.fuegePasswortHinzu(pw) : await st.fuegeBiometrieHinzu();
    await st.setzeSperrfrist(frist);
    await st.sperreWieder();
    expect(st.gesperrt, isTrue);
  }

  bool datenbankOffen() {
    try {
      kern.datenbankFuerTest.raw.select('SELECT 1');
      return true;
    } catch (_) {
      return false;
    }
  }

  for (final passwort in [true, false]) {
    for (final frist in [0, 1]) {
      test('${passwort ? 'Passwort' : 'Touch ID oder Face ID'}, Frist $frist s: '
          'danach ist es wieder zu', () async {
        await gesperrt(passwort: passwort, frist: frist);
        ablage.gesicht = Completer<void>();
        final auf = passwort ? st.entsperreMitPasswort(pw) : st.entsperreMitBiometrie();
        st.vordergrund(false);
        ablage.gesicht!.complete();
        await auf;
        await Future<void>.delayed(const Duration(milliseconds: 1600));
        expect(st.gesperrt, isTrue);
        expect(tresor.istOffen, isFalse);
        expect(datenbankOffen(), isFalse);
        st.vordergrund(true);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(st.gesperrt, isTrue);
      });
    }
  }

  test('ANDROID: kommt die App gleich nach der Anmeldung zurueck, bleibt sie offen',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await gesperrt(passwort: false, frist: 0);
    ablage.gesicht = Completer<void>();
    // Android legt seinen eigenen Dialog ueber die App und meldet das Ergebnis,
    // bevor sie wieder vorn ist.
    st.vordergrund(false);
    final auf = st.entsperreMitBiometrie();
    ablage.gesicht!.complete();
    expect(await auf, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    st.vordergrund(true);
    expect(st.gesperrt, isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(datenbankOffen(), isTrue);
  });

  test('ANDROID: kommt sie nicht zurueck, sperrt sie sich nach dem Nachlauf', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await gesperrt(passwort: false, frist: 0);
    st.vordergrund(false);
    expect(await st.entsperreMitBiometrie(), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 3400));
    expect(st.gesperrt, isTrue);
    expect(datenbankOffen(), isFalse);
  });

  test('IM VORDERGRUND aendert sich nichts', () async {
    await gesperrt(passwort: true, frist: 0);
    st.vordergrund(true);
    expect(await st.entsperreMitPasswort(pw), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(st.gesperrt, isFalse);
  });

  test('AM MAC GEHT BEIM SPERREN UND LOESCHEN auch die Datei zu, die ein anderes Programm '
      'unter einem zweiten Namen bekam', () async {
    final rufe = <String>[];
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const kanal = MethodChannel('bitdm/dateien');
    bote.setMockMethodCallHandler(kanal, (c) async {
      rufe.add(c.method);
      return null;
    });
    addTearDown(() => bote.setMockMethodCallHandler(kanal, null));
    await st.boot();
    await st.identitaetAnlegen();
    await st.fuegePasswortHinzu(pw);
    await st.sperreWieder();
    expect(rufe, contains('schliesse'));
    rufe.clear();
    await st.allesLoeschen();
    expect(rufe, contains('schliesse'));
  });
}
