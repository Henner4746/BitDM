// grosses_png.dart — ein gueltiges PNG mit beliebigen Massen in wenigen KB:
// einfarbig, ein Bit je Bildpunkt.

import 'dart:io';
import 'dart:typed_data';

int _crc(List<int> b) {
  var c = 0xFFFFFFFF;
  for (final x in b) {
    c ^= x;
    for (var i = 0; i < 8; i++) {
      c = c & 1 == 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
  }
  return c ^ 0xFFFFFFFF;
}

List<int> _vier(int n) => [n >> 24 & 255, n >> 16 & 255, n >> 8 & 255, n & 255];

List<int> pngStueck(String name, List<int> daten) {
  final mitName = [...name.codeUnits, ...daten];
  return [..._vier(daten.length), ...mitName, ..._vier(_crc(mitName))];
}

const pngAnfang = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

List<int> ihdr(int breite, int hoehe) =>
    pngStueck('IHDR', [..._vier(breite), ..._vier(hoehe), 1, 0, 0, 0, 0]);

Uint8List grossesPng(int breite, int hoehe) => Uint8List.fromList([
      ...pngAnfang,
      ...ihdr(breite, hoehe),
      ...pngStueck('IDAT', zlib.encode(Uint8List((1 + (breite + 7) ~/ 8) * hoehe))),
      ...pngStueck('IEND', const []),
    ]);
