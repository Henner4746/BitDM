// id_finden_test.dart — findet "Einfügen" die ID in dem, was Leute wirklich
// kopieren?
//
// Mit ECHTEN Adressen und der echten Pruefsumme (BitdmAddress.isValid), denn
// genau die entscheidet, ob aus einem Wort eine ID wird.

import 'dart:typed_data';

import 'package:bitdm/core/crypto/address.dart';
import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/id_finden.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final id = BitdmAddress.encode(
      Uint8List.fromList(List<int>.generate(32, (i) => i * 7 + 3)));
  final zweite = BitdmAddress.encode(
      Uint8List.fromList(List<int>.generate(32, (i) => 255 - i)));
  String? finde(String text) => findeId(text, gueltig: BitdmAddress.isValid);

  group('Was gefunden wird', () {
    test('die rohe ID, auch gross und in Vierergruppen', () {
      expect(finde(id), id);
      expect(finde(BitdmAddress.format(id).toUpperCase()), id);
      expect(finde(BitdmAddress.format(id, separator: ' ')), id);
      expect(finde('  $id\n'), id);
    });

    test('der Weblink und der App-Link', () {
      expect(finde(einladungsLink(id)), id);
      expect(finde(einladungsAppLink(id)), id);
    });

    test('eine ganze Einladung mit Link darin', () {
      final text = 'Hallo! Schreib mir auf BitDM: ${einladungsLink(id)}\n'
          'Die App gibt es unter https://bitdm.net/';
      expect(finde(text), id);
    });

    test('ein Link am Satzende oder in Klammern', () {
      expect(finde('Hier ist mein Link: ${einladungsLink(id)}.'), id);
      expect(finde('(${einladungsAppLink(id)})'), id);
      expect(finde('"${einladungsLink(id)}"!'), id);
    });

    test('ein Link mit Zusatz, allein und mitten im Satz', () {
      final link = '${einladungsLink(id)}&n=Lisa';
      expect(finde(link), id);
      expect(finde('Schreib mir: $link, bis dann!'), id);
      expect(finde('bitdm://add/%zz und dann ${einladungsLink(id)}'), id,
          reason: 'etwas Kaputtes davor darf nicht werfen');
    });

    test('eine ID mit Text davor, wie sie aus "ID kopieren" kommt', () {
      final formatiert = BitdmAddress.format(id).toUpperCase();
      expect(finde('Meine ID: $formatiert'), id);
      expect(finde('Meine BitDM-ID ist $formatiert, schreib mir!'), id);
    });

    test('bei zwei IDs die erste', () {
      expect(finde('$id oder $zweite'), id);
    });
  });

  group('Was NICHT gefunden wird', () {
    test('leerer Text und gewoehnliche Woerter', () {
      expect(finde(''), isNull);
      expect(finde('   '), isNull);
      expect(finde('Hallo du'), isNull,
          reason: 'sonst wuerde aus "Hallo du" die ID "hallodu"');
    });

    test('eine abgeschnittene ID oder ein Tippfehler', () {
      expect(finde(id.substring(0, 52)), isNull);
      final vertippt = '${id.substring(0, 10)}${id[10] == 'a' ? 'b' : 'a'}'
          '${id.substring(11)}';
      expect(finde(vertippt), isNull, reason: 'die Pruefsumme stimmt nicht');
    });

    test('fremde Links, auch mit einer gueltigen ID darin', () {
      expect(finde('https://example.com/add#$id'), isNull);
      expect(finde('https://bitdm.net.example.com/add#$id'), isNull);
      expect(finde('bitdm://loeschen/$id'), isNull);
    });
  });

  test('es zaehlt, was der Pruefer annimmt', () {
    // Der Uebungskern nimmt kuerzere IDs an als der echte. findeId fragt
    // deshalb den Kern und weiss selbst nichts ueber die Laenge.
    expect(findeId('Hallo du', gueltig: (_) => true), 'hallodu');
    expect(findeId(einladungsLink(id), gueltig: (_) => false), isNull);
  });
}
