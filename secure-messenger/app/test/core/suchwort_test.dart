// suchwort_test.dart — was die Suche in der Chatliste als gleich ansieht.

import 'package:bitdm/core/suchwort.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  bool drin(String gesucht, String text) => Suchwort(gesucht).stecktIn(text);

  test('GROSS/KLEIN UND UMLAUTE SIND EGAL, IN BEIDE RICHTUNGEN', () {
    for (final s in ['müller', 'MÜLLER', 'mueller', 'muller', 'Mu\u0308ller']) {
      expect(drin(s, 'Frau Müller'), isTrue, reason: s);
    }
    expect(drin('mueller', 'Frau Mueller'), isTrue);
    expect(drin('müller', 'Frau Mueller'), isTrue);
    expect(drin('strasse', 'Hauptstraße'), isTrue);
    expect(drin('rene', 'René'), isTrue);
    expect(drin('łukasz', 'Lukasz'), isTrue);
    for (final (ohne, mit) in const [
      ('capek', 'Čapek'), ('sahin', 'Şahin'), ('istanbul', 'İstanbul'),
      ('ionut', 'Ionuț'), ('zofia', 'Żofia'), ('soren', 'Søren'),
      ('gokce', 'Gökçe'), ('coeur', 'Cœur'),
    ]) {
      expect(drin(ohne, mit), isTrue, reason: mit);
    }
    expect(drin('meier', 'Frau Müller'), isFalse);
  });

  test('EIN TEXT IN ZERLEGTER SCHREIBWEISE (VON APPLE-GERAETEN) WIRD GEFUNDEN', () {
    expect(drin('grüße', 'Viele Gru\u0308ße'), isTrue);
    expect(drin('gruesse', 'Viele Gru\u0308ße'), isTrue);
  });

  test('ANDERE SCHRIFTEN GEHEN WEITER', () {
    expect(drin('привет', 'Ну привет!'), isTrue);
    expect(drin('你好', '你好,世界'), isTrue);
  });

  test('LEER FINDET NICHTS', () {
    expect(Suchwort('   ').leer, isTrue);
    expect(drin('  ', 'irgendwas'), isFalse);
  });

  group('ID', () {
    const id = 'ublf7qmd2ftv9sln4hrw6jyc8pzb5nkq3xka7qmd2ftv9sln4hrw5dr5';
    bool passt(String s) => Suchwort(s).passtZurId(id);

    test('der Anfang, mit oder ohne Striche', () {
      expect(passt('ublf'), isTrue);
      expect(passt('UBLF-7QMD-2F'), isTrue);
      expect(passt('ublf 7qmd'), isTrue);
      expect(passt('7qmd'), isFalse);
    });

    test('das Ende und die Kurzform aus der Liste', () {
      expect(passt('5DR5'), isTrue);
      expect(passt('UBLF…5DR5'), isTrue);
      expect(passt('UBLF...5DR5'), isTrue);
      expect(passt('UBLF…5DR4'), isFalse);
    });

    test('zwei Buchstaben sind noch keine ID', () {
      expect(passt('ub'), isFalse);
      expect(passt('dr5'), isFalse);
    });
  });
}
