// webseite_test.dart — geht unter Linux kein Browser auf, sagt Webseite.oeffne
// das auch (F-003, 25.12.2026).

import 'package:bitdm/core/webseite.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const kanal = MethodChannel('plugins.flutter.io/url_launcher');
  final ziel = Uri.parse('https://a.example/');
  late List<String> gerufen;
  late bool browserDa;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    gerufen = [];
    // So verhaelt sich GTK: "geoeffnet" kommt immer.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, (ruf) async {
      gerufen.add(ruf.method);
      return ruf.method == 'canLaunch' ? browserDa : true;
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, null);
  });

  test('LINUX OHNE BROWSER: false, und es wird nichts geoeffnet', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    browserDa = false;
    expect(await Webseite.oeffne(ziel), isFalse);
    expect(gerufen, ['canLaunch']);
  });

  test('Linux mit Browser: geoeffnet', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    browserDa = true;
    expect(await Webseite.oeffne(ziel), isTrue);
    expect(gerufen, ['canLaunch', 'launch']);
  });

  test('Android fragt nicht vorher: ohne Freigabe hiesse es dort immer nein', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    browserDa = false;
    expect(await Webseite.oeffne(ziel), isTrue);
    expect(gerufen, ['launch']);
  });
}
