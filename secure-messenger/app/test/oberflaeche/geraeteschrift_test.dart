// Auf Android 17 kam jeder Text ohne eigene Schrift in einer Noto-Schrift mit nur einer Dicke:
// siehe `geraeteSchrift` (themen.dart).

import 'package:bitdm/oberflaeche/app_thema.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (art, name) in [
    (TargetPlatform.android, 'sans-serif'),
    (TargetPlatform.windows, null),
    (TargetPlatform.linux, null),
    (TargetPlatform.macOS, null),
    (TargetPlatform.iOS, null),
  ]) {
    test('${art.name}: die Schrift des Geraets heisst ${name ?? 'wie bisher'}', () {
      debugDefaultTargetPlatformOverride = art;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      expect(geraeteSchrift, name);
      final text = bitThema(bauThemen().first.pal).textTheme.bodyMedium!.fontFamily;
      if (name != null) expect(text, name);
    });
  }

  test('ein Thema mit eigener Schrift behaelt sie', () {
    expect(bitThema(bauThemen().first.pal, text: 'Chivo Mono').textTheme.bodyMedium!.fontFamily,
        'Chivo Mono');
  });
}
