import 'package:bitdm/core/crypto/address.dart';
import 'package:bitdm/core/einladung.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const roh = 'abcd1234efgh5678';

  test('Weblink und App-Link fuehren zur selben ID zurueck', () {
    expect(idAusEinladung(einladungsLink(roh)), roh);
    expect(idAusEinladung(einladungsAppLink(roh)), roh);
  });

  test('roher Text mit Bindestrichen und Leerzeichen', () {
    expect(idAusEinladung(' ABCD-1234 EFGH-5678 '), roh);
  });

  test('fremde Links und leerer Text ergeben null', () {
    expect(idAusEinladung(''), isNull);
    expect(idAusEinladung('https://example.com/add#$roh'), isNull);
    expect(idAusEinladung('https://bitdm.net/app/'), isNull);
    expect(idAusEinladung('bitdm://loeschen/$roh'), isNull);
  });

  // Bis 22.12.2026 ergab jeder dieser Links null: ein Name oder ein
  // Einmal-Code hinter der ID haette die ganze Einladung unlesbar gemacht.
  test('Zusaetze hinter der ID stoeren nicht', () {
    for (final link in [
      '${einladungsLink(roh)}&n=Lisa',
      '${einladungsLink(roh)}?n=Lisa&e=abc123',
      '${einladungsLink(roh)}&n=J%C3%BCrgen%20M.',
      '${einladungsAppLink(roh)}?n=Lisa',
      '${einladungsAppLink(roh)}/?n=Lisa',
      '${einladungsAppLink(roh)}&e=1&n=/x#y',
    ]) {
      expect(idAusEinladung(link), roh, reason: link);
    }
  });

  test('auch was eine App vor dem # anhaengt, stoert nicht', () {
    expect(idAusEinladung('https://bitdm.net/add?fbclid=IwAR0_x-1#$roh'), roh);
  });

  test('ein kaputter oder leerer Zusatz nimmt die ID nicht mit', () {
    expect(idAusEinladung('${einladungsLink(roh)}&n=%zz'), roh);
    expect(idAusEinladung('${einladungsLink(roh)}&'), roh);
    expect(idAusEinladung('${einladungsLink(roh)}?'), roh);
  });

  test('Unsinn und Taeuschung: keine ID, und nie ein Wurf', () {
    for (final text in [
      'https://bitdm.net/add#',
      'https://bitdm.net/add#&n=Lisa',
      'https://bitdm.net/add#?$roh',
      'https://bitdm.net/add#%zz',
      'bitdm://add/%zz',
      'bitdm://add/?id=$roh',
      // Die ID vor dem # ginge an den Server: so einen Link gibt es nicht.
      'https://bitdm.net/add?id=$roh',
      // Sieht aus wie bitdm.net, ist es nicht.
      'https://bitdm.net@example.com/add#$roh',
      'https://bitdm.net.example.com/add#$roh',
      'https://example.com/?u=https://bitdm.net/add#$roh',
      'https://bitdm.net/address#$roh',
      // Kyrillisches „а" und ein Umkehrzeichen in der ID.
      'https://bitdm.net/add#\u0430bcd1234',
      'https://bitdm.net/add#\u202e$roh',
      // Roher Text bleibt streng, der Zusatz gilt nur fuer Links.
      '$roh&n=Lisa',
    ]) {
      expect(idAusEinladung(text), isNull, reason: text);
    }
  });

  test('zwei IDs in einem Link: es gilt die erste, die auch die Seite zeigt',
      () {
    expect(idAusEinladung('${einladungsLink(roh)}&add=zzzz9999zzzz9999'), roh);
  });

  test('der Weblink ist kurz: ohne Striche, 78 Zeichen', () {
    const lang = 'abcdefghijklmnopqrstuvwxyz234567abcdefghijklmnopqrstuvwx';
    expect(einladungsLink(BitdmAddress.format(lang)),
        'https://bitdm.net/add#$lang');
    expect(einladungsLink(lang).length, 78);
  });

  test('ein Link mit Strichen aus einer aelteren Fassung geht weiter', () {
    expect(
        idAusEinladung('https://bitdm.net/add#${BitdmAddress.format(roh)}'),
        roh);
  });

  test('der Weblink traegt die ID nur nach dem #', () {
    final link = einladungsLink(roh);
    expect(link.startsWith('https://bitdm.net/add#'), isTrue);
    expect(Uri.parse(link).path, '/add');
  });
}
