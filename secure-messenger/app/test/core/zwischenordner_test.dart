// Am Mac nennt path_provider einen Ordner, den es noch nicht gibt. BitDM muss
// ihn anlegen, sonst scheitert jede Datei, die dort kurz liegen soll.

import 'dart:io';

import 'package:bitdm/core/zwischenordner.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('der Ordner ist danach da, auch beim zweiten Mal', () async {
    final basis = await Directory.systemTemp.createTemp('bitdm-zwischen');
    addTearDown(() => basis.delete(recursive: true));
    final fehlt = '${basis.path}/Caches/com.bitdm.bitdm';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (c) async => c.method == 'getTemporaryDirectory' ? fehlt : null);

    final d = await zwischenordner();
    expect(d.path, fehlt);
    expect(await d.exists(), isTrue);
    await File('${d.path}/a').writeAsString('x');
    await zwischenordner();
    expect(await File('${d.path}/a').exists(), isTrue);
  });
}
