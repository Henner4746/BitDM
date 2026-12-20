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

  test('der Weblink traegt die ID nur nach dem #', () {
    final link = einladungsLink(roh);
    expect(link.startsWith('https://bitdm.net/add#'), isTrue);
    expect(Uri.parse(link).path, '/add');
  });
}
