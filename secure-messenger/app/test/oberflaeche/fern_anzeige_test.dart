// fern_anzeige_test.dart — der Balken der Fernloeschung zeigt nie laenger als
// einen Augenblick eine Minute zu viel (Nachpruefung vom 22.12.2026).

import 'package:bitdm/oberflaeche/home.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('die angezeigte Minute stimmt ueber die ganze Frist', () {
    int minute(int ms) => ((ms / 1000).ceil() / 60).ceil();
    for (final start in [600000, 599999, 599300, 541001, 240300, 180001, 62000]) {
      var rest = start;
      while (rest > 61000) {
        final gezeigt = minute(rest);
        final bis = rest -
            naechsteFernAnzeige(Duration(milliseconds: rest)).inMilliseconds;
        // 50 ms vor dem naechsten Zeichnen steht noch das Richtige da.
        expect(minute(bis + 50 < rest ? bis + 50 : rest), gezeigt,
            reason: 'ab $start ms, bei $rest ms');
        rest = bis;
      }
      expect(rest, greaterThan(58000), reason: 'die Sekunden kaemen zu spaet');
    }
  });
}
