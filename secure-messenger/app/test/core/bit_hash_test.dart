// bit_hash_test.dart — das Kontaktmuster sieht am Handy und im Browser gleich
// aus.
//
// Im Browser rechnet Dart mit Kommazahlen, die nur bis 2^53 genau sind. Die
// alte Rechnung lief dort darueber, und derselbe Mensch hatte zwei Muster
// (Nachttest 22.12.2026, k1-5). Diese Tests laufen auf der VM; sie rechnen
// deshalb zusaetzlich so nach, wie der Browser es tut. Mit dart2js uebersetzt
// und in node gelaufen kommen dieselben Zahlen heraus (Bericht "lesbar").

import 'package:bitdm/core/bit_hash.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Rechnung bis 22.12.2026 — auf dem Handy richtig, und so soll jedes
/// Muster dort bleiben.
int _alt(String s) {
  var h = 2166136261;
  for (var i = 0; i < s.length; i++) {
    h ^= s.codeUnitAt(i);
    h = (h * 16777619) & 0xFFFFFFFF;
  }
  return h;
}

/// Ganze Zahlen ueber 2^53 gibt es im Browser nicht genau.
const _genauBis = 9007199254740992;

const _ids = <String, int>{
  'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567ABCDEFGHIJKLMNOPQRSTUVWX': 393841949,
  'UBLF7Q2K9XW3M5TAZ4CENH6JRPVYDSG2UBLF7Q2K9XW3M5TAZ4CE5DR5': 3836598880,
  'a': 3826002220,
  '': 2166136261,
  'Jörg 👋': 3156101894,
};

void main() {
  test('feste IDs geben feste Zahlen', () {
    _ids.forEach((id, zahl) => expect(bitHash(id), zahl, reason: id));
  });

  test('am Handy bleibt jedes Muster, wie es war', () {
    for (var n = 0; n < 5000; n++) {
      final s = 'ID$n-${n * 7919}-${String.fromCharCode(0x20 + n % 0x2000)}';
      expect(bitHash(s), _alt(s), reason: s);
    }
  });

  test('kein Zwischenergebnis wird fuer den Browser zu gross', () {
    // Der groesste Wert, den h zwischen zwei Zeichen haben kann.
    const h = 0xFFFFFFFF;
    expect(h * 0x193 + ((h & 0xFF) << 24), lessThan(_genauBis));
    // Zur Gegenprobe: am Stueck war er es.
    expect(h * 16777619, greaterThan(_genauBis));
  });
}
