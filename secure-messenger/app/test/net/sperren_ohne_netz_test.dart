// sperren_ohne_netz_test.dart — Sperren und Loeschen warten nie auf das Netz.
//
// Ob eine Leitung zugeht, entscheidet auch die Gegenseite. Schluessel und
// Datenbank duerfen davon nicht abhaengen: hier schliesst der Relay nie.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/lock/unlock_factor.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/relay_attrappe.dart';

class _SchliesstNie extends RelayAttrappe {
  _SchliesstNie(super.identity, super.lage);

  @override
  Future<void> dispose() => Completer<void>().future;
}

/// Ein Kern, dessen Sperren nicht fertig wird.
class _ZaeherKern extends FakeMessengerCore {
  @override
  Future<void> lock() => Completer<void>().future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const frist = Duration(seconds: 5);
  late Directory ordner;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    ordner = Directory.systemTemp.createTempSync('bitdm_ohne_netz');
  });
  tearDown(() {
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  group('Der Relay schliesst nie', () {
    late RealMessengerCore kern;
    late SpeicherImKopf speicher;
    late File datenbank;

    setUp(() async {
      speicher = SpeicherImKopf();
      datenbank = File('${ordner.path}${Platform.pathSeparator}t.db');
      final lage = Relaylage()
        ..liste = []
        ..kenntListen = true;
      kern = RealMessengerCore(
        secretStore: speicher,
        databasePath: datenbank.path,
        relayUri: Uri.parse('http://127.0.0.1:1'),
        relayFactory: (uri, id) => _SchliesstNie(id, lage),
      );
      await kern.initialize();
      await kern.createIdentity();
      await kern.connect();
      expect(kern.connectionState, ConnectionState.online);
    });

    test('SPERREN: Datenbank und Schluessel sind zu, ohne zu warten', () async {
      final db = kern.datenbankFuerTest;
      final sperren = kern.lock();
      expect(kern.isInitialized, isFalse, reason: 'noch vor dem ersten Warten');
      expect(() => db.raw.select('SELECT 1'), throwsA(anything));
      await sperren.timeout(frist);
      expect(kern.connectionState, ConnectionState.disconnected);
    });

    test('ALLES LOESCHEN: Schluessel und Datenbank sind weg', () async {
      await kern.wipeEverything().timeout(frist);
      expect(await speicher.read(), isNull);
      expect(datenbank.existsSync(), isFalse);
      expect(kern.connectionState, ConnectionState.disconnected);
    });

    test('ABMELDEN: Schluessel weg und Datenbank zu, ohne zu warten', () async {
      final db = kern.datenbankFuerTest;
      await kern.meldeDiesesGeraetAb().timeout(frist);
      expect(kern.geraeteStand, ListenStand.abgemeldet);
      expect(await speicher.read(), isNull);
      expect(() => db.raw.select('SELECT 1'), throwsA(anything));
      expect(datenbank.existsSync(), isTrue,
          reason: 'verschluesselt bleibt sie fuer den Besitzer liegen');
    });
  });

  test('DIE OBERFLAECHE vergisst den Klartext, bevor der Kern fertig ist',
      () async {
    final kern = _ZaeherKern()..simulateExistingIdentity = true;
    final tresor = VaultSecretStore(
        datei: vaultDateiIn(ordner.path),
        basis: InMemorySecretStore(),
        jetzt: () => 1);
    await tresor.write(Uint8List.fromList(List.generate(16, (i) => i)));
    await tresor.fuegeHinzu(PassphraseFactor('ein ziemlich langes Passwort 123',
        geraeteGebunden: false, label: 'Passwort'));
    final st = AppState(kern, tresor: tresor);
    addTearDown(st.dispose);
    await st.boot();
    await st.entsperreMitPasswort('ein ziemlich langes Passwort 123');
    expect(st.kontakte, isNotEmpty);
    var gemeldetMitSperre = false;
    st.addListener(() => gemeldetMitSperre |= st.gesperrt && st.kontakte.isEmpty);

    unawaited(st.sperreWieder());
    await Future<void>.delayed(Duration.zero);
    expect(st.gesperrt, isTrue);
    expect(st.kontakte, isEmpty);
    expect(st.verlaeufe, isEmpty);
    expect(st.meineAdresse, isEmpty);
    expect(gemeldetMitSperre, isTrue, reason: 'sonst bleibt das alte Bild stehen');
  });
}
