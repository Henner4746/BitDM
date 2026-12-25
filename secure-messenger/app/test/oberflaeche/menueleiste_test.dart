// Mac: Fenster zu heisst nicht beendet. Hier nur die Dart-Seite; dass das
// Fenster wirklich verschwindet und weiter empfangen wird, prueft
// tools/apple_lauf.sh mit BITDM_PHASEN=hand.

import 'package:bitdm/core/fenster.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const kanal = MethodChannel('bitdm/fenster');
  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final rufe = <Object?>[];

  setUp(() {
    rufe.clear();
    Fenster.vergissLeiste();
    bote.setMockMethodCallHandler(kanal, (c) async {
      if (c.method == 'menueleiste') rufe.add(c.arguments);
      return null;
    });
  });
  tearDown(() => bote.setMockMethodCallHandler(kanal, null));

  Future<void> setze(bool an, [String oeffnen = 'auf']) =>
      Fenster.menueleiste(an: an, oeffnen: oeffnen, beenden: 'zu');

  test('nie eingeschaltet: der Mac erfaehrt nichts', () async {
    await setze(false);
    expect(rufe, isEmpty);
  });

  test('geschickt wird nur, was neu ist, auch eine andere Sprache', () async {
    await setze(true);
    await setze(true);
    expect(rufe.single, {
      'an': true, 'oeffnen': 'auf', 'beenden': 'zu', 'gesperrt': false, 'hinweis': null,
    });
    await setze(true, 'open');
    await setze(false, 'open');
    expect(rufe, hasLength(3));
    expect((rufe.last! as Map)['an'], isFalse);
  });

  test('gesperrt bleibt das Zeichen, wie es war', () async {
    Future<void> gesperrt() => Fenster.menueleiste(
        an: null, oeffnen: 'auf', beenden: 'zu', gesperrt: true, hinweis: 'Gesperrt');
    await gesperrt();
    expect(rufe, isEmpty, reason: 'es stand noch gar keines da');
    await setze(true);
    await gesperrt();
    expect(rufe.last, containsPair('an', true));
    expect(rufe.last, containsPair('gesperrt', true));
    await setze(false);
    await gesperrt();
    expect(rufe.last, containsPair('an', false));
  });

  test('ohne Gegenseite passiert nichts', () async {
    bote.setMockMethodCallHandler(kanal, null);
    await setze(true);
  });
}
