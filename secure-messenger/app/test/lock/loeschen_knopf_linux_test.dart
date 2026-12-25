// loeschen_knopf_linux_test.dart — wer selbst "Alles loeschen" antippt, darf vom
// Schluesselbund gefragt werden und liest, was noch offen ist.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const paket = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  const eigener = MethodChannel('bitdm/schluesselbund');
  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test('GESPERRT: einmal mit Nachfrage, danach still, und es steht da, was fehlt', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    String? wert;
    var gesperrt = false;
    final still = <bool>[];
    bote
      ..setMockMethodCallHandler(paket, (c) async {
        final a = c.arguments as Map;
        if (c.method == 'write') wert = a['value'] as String;
        if (c.method == 'delete') wert = null;
        return c.method == 'read' ? wert : null;
      })
      ..setMockMethodCallHandler(eigener, (c) async {
        still.add((c.arguments as Map)['still'] as bool);
        if (gesperrt) return false;
        wert = null;
        return true;
      });
    final ordner = Directory.systemTemp.createTempSync('bitdm_knopf');
    final kern = RealMessengerCore(
        secretStore: DeviceSecretStore(),
        databasePath: '${ordner.path}/t.db',
        relayUri: Uri.parse('http://127.0.0.1:1'));
    final st = AppState(kern)..loeschPausen = const [Duration(milliseconds: 100)];
    addTearDown(() async {
      st.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      bote
        ..setMockMethodCallHandler(paket, null)
        ..setMockMethodCallHandler(eigener, null);
      debugDefaultTargetPlatformOverride = null;
      try {
        ordner.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows gibt Handles verzoegert frei.
      }
    });
    await st.boot();
    await st.identitaetAnlegen();
    expect(st.nurSchluesselbundOffen, isFalse);

    gesperrt = true;
    await expectLater(st.allesLoeschen(), throwsA(anything));
    expect(still, [false]);
    expect(st.nurSchluesselbundOffen, isTrue);
    expect(File(kern.databasePath).existsSync(), isFalse);

    gesperrt = false;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(still, [false, true]);
    expect(wert, isNull);
    expect(st.nurSchluesselbundOffen, isFalse);
  });
}
