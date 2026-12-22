// m4a_dauer_test.dart — die Laenge einer Sprachnachricht aus der Datei
// (lib/core/m4a_dauer.dart). Die Datei kommt von der Gegenstelle: jede Laenge
// darin kann gelogen sein.

import 'dart:typed_data';

import 'package:bitdm/core/m4a_dauer.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List u32(int n) => (ByteData(4)..setUint32(0, n)).buffer.asUint8List();
Uint8List atom(String art, List<int> inhalt, {int? laenge}) => Uint8List.fromList(
    [...u32(laenge ?? inhalt.length + 8), ...art.codeUnits, ...inhalt]);

/// mvhd Fassung 0: Fassung+Flaggen, angelegt, geaendert, Einheit, Dauer.
Uint8List mvhd0(int einheit, int dauer) => atom('mvhd', [
      ...u32(0), ...u32(0), ...u32(0), ...u32(einheit), ...u32(dauer),
      ...List.filled(80, 0),
    ]);

Uint8List mvhd1(int einheit, int dauer) => atom('mvhd', [
      1, 0, 0, 0, ...List.filled(16, 0), ...u32(einheit), ...u32(0), ...u32(dauer),
      ...List.filled(80, 0),
    ]);

void main() {
  final kopf = atom('ftyp', 'M4A isom'.codeUnits);

  test('wie Android sie schreibt: erst die Daten, dann das Verzeichnis', () {
    final b = Uint8List.fromList([
      ...kopf,
      ...atom('mdat', List.filled(500, 0xAB)),
      ...atom('moov', [...mvhd0(1000, 67250), ...atom('trak', List.filled(40, 0))]),
    ]);
    expect(m4aDauer(b), const Duration(milliseconds: 67250));
  });

  test('Fassung 1 mit 64-Bit-Zeiten', () {
    final b = Uint8List.fromList([...kopf, ...atom('moov', mvhd1(48000, 96000))]);
    expect(m4aDauer(b), const Duration(seconds: 2));
  });

  test('64-Bit-Laenge eines Atoms', () {
    final daten = List.filled(20, 0);
    final gross = Uint8List.fromList(
        [...u32(1), ...'mdat'.codeUnits, ...u32(0), ...u32(16 + 20), ...daten]);
    final b = Uint8List.fromList([...kopf, ...gross, ...atom('moov', mvhd0(1, 5))]);
    expect(m4aDauer(b), const Duration(seconds: 5));
  });

  group('KEINE DAUER STATT EINES ABSTURZES', () {
    test('leer, Text, abgeschnitten an jeder Stelle', () {
      expect(m4aDauer(Uint8List(0)), isNull);
      expect(m4aDauer(Uint8List.fromList('kein Ton'.codeUnits)), isNull);
      final ganz = Uint8List.fromList([...kopf, ...atom('moov', mvhd0(1000, 5000))]);
      for (var n = 0; n < ganz.length; n++) {
        expect(m4aDauer(Uint8List.sublistView(ganz, 0, n)), isNull, reason: '$n Byte');
      }
    });

    test('gelogene Laengen, Einheit null, unbekannte Dauer, hundert Jahre', () {
      expect(m4aDauer(atom('moov', mvhd0(1000, 5), laenge: 0xFFFFFFFF)), isNull);
      expect(m4aDauer(atom('free', const [], laenge: 3)), isNull,
          reason: 'eine Laenge unter acht darf nicht endlos kreisen');
      expect(m4aDauer(atom('moov', mvhd0(0, 5000))), isNull);
      expect(m4aDauer(atom('moov', mvhd0(1000, 0xFFFFFFFF))), isNull);
      expect(m4aDauer(atom('moov', mvhd0(1, 3000000000))), isNull);
      expect(m4aDauer(atom('moov', atom('mvhd', const []))), isNull);
    });
  });
}
