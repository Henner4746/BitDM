// Die Ziffern der Pruefnummer muessen ueberall dieselben sein.
//
// Bis Dezember 2026 rechnete der Browser hier mit 32 statt 40 Bit und zeigte
// bei jedem Kontakt eine andere Nummer als das Telefon. Die Werte unten sind
// so gewaehlt, dass eine 32-Bit-Rechnung sichtbar etwas anderes ergibt; mit
// `flutter test --platform chrome` laeuft dieselbe Datei auch im Browser.
import 'dart:typed_data';

import 'package:bitdm/core/pruefziffern.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FUENF BYTES SIND 40 BIT, NICHT 32', () {
    // 2^40 - 1 = 1099511627775. Mit 32 Bit kaeme 67295 heraus.
    final voll = Uint8List.fromList(List.filled(64, 0xff));
    expect(pruefziffern(voll), '27775' * 6);
  });

  test('das oberste Byte zaehlt mit', () {
    // 1 * 2^32 = 4294967296. Mit 32 Bit waere es 0.
    final h = Uint8List(64)..[0] = 1;
    expect(pruefziffern(h), '67296${'00000' * 5}');
  });

  test('immer 30 Ziffern, auch mit fuehrenden Nullen', () {
    final h = Uint8List(64)..[4] = 7;
    expect(pruefziffern(h), '00007${'00000' * 5}');
  });
}
