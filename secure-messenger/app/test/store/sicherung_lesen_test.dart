// sicherung_lesen_test.dart — das stueckweise Lesen ergibt dasselbe wie das Lesen
// auf einmal, gleich wo die Stuecke enden.

import 'dart:convert';
import 'dart:typed_data';

import 'package:bitdm/core/store/sicherung.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final schluessel = SecretKey(List.filled(32, 7));
  final inhalte = [
    for (final n in [0, 1, 2, 3, 100, 257]) List.generate(n, (i) => i * 31 & 255)
  ];
  // Text, der aussieht wie eine Datei darin, dazu Umlaute und Escapes.
  final inhalt = <String, Object?>{
    'v': 1,
    'stand': 2,
    'daten': 'oben',
    'nachrichten': [
      {'id': '1', 'body': '{"dateien":[{"daten":"QUJD"}]} \\ "ä" 😀\n', 'daten': 'QUJD'},
    ],
    'dateien': [
      for (final (i, d) in inhalte.indexed)
        {'name': 'f$i "x".bin', 'daten': base64.encode(d), 'mehr': {'daten': 'tief'}},
      {'name': 'ohne'},
      {'name': 'kaputt', 'daten': '%%%'},
    ],
    'danach': ['daten', 1, null],
  };

  Future<(Map<String, Object?>, Map<int, List<int>?>)> lies(
      Uint8List d, int stueck, [SecretKey? k]) async {
    final dateien = <int, List<int>?>{};
    final j = await Sicherung.entpackeStrom(
        (von, bis) => Stream.fromIterable([
              for (var i = von; i < bis; i += stueck)
                d.sublist(i, i + stueck < bis ? i + stueck : bis),
            ]),
        d.length,
        k ?? schluessel,
        datei: (n, s) async =>
            s == null ? dateien[n] = null : (dateien[n] ??= []).addAll(s));
    return (j, dateien);
  }

  test('DASSELBE WIE AUF EINMAL, fuer jede Stueckgroesse', () async {
    // So schrieben es alle bisherigen Fassungen: ein JSON am Stueck.
    final d = await Sicherung.verpacke(inhalt, schluessel);
    expect(await Sicherung.entpacke(d, schluessel), inhalt);
    final erwartet = jsonDecode(jsonEncode(inhalt)) as Map;
    for (final f in (erwartet['dateien'] as List).cast<Map>()) {
      if (f.containsKey('daten')) f['daten'] = '';
    }
    for (final stueck in [1, 2, 3, 5, 7, 64, 100, 1 << 20]) {
      final (j, dateien) = await lies(d, stueck);
      expect(j, erwartet, reason: 'Stuecke zu $stueck');
      for (final (i, x) in inhalte.indexed) {
        expect(dateien[i], x, reason: 'Datei $i, Stuecke zu $stueck');
      }
      expect(dateien.containsKey(inhalte.length), isFalse);
      expect(dateien[inhalte.length + 1], isNull);
    }
  });

  test('FREMD ODER BESCHAEDIGT: abgewiesen', () async {
    final d = await Sicherung.verpacke(inhalt, schluessel);
    Matcher weg() => throwsA(isA<SicherungPasstNichtException>());
    await expectLater(lies(d, 64, SecretKey(List.filled(32, 8))), weg());
    await expectLater(lies(d.sublist(0, d.length - 1), 64), weg());
    await expectLater(lies(d.sublist(0, 20), 64), weg());
    await expectLater(lies(Uint8List.fromList([...d]..[60] ^= 1), 64), weg());
    await expectLater(lies(Uint8List(200), 64), weg());
  });
}
