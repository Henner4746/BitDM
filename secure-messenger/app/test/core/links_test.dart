// links_test.dart — Adressen in Nachrichten: was eine ist, wo sie aufhoert,
// und wohin sie wirklich fuehrt.

import 'package:bitdm/core/links.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> links(String s) => [for (final l in findeLinks(s)) s.substring(l.von, l.bis)];

void main() {
  group('was gefunden wird', () {
    test('http, https, www', () {
      expect(links('siehe https://bitdm.net und http://a.example/x?y=1#z sowie www.bitdm.net'),
          ['https://bitdm.net', 'http://a.example/x?y=1#z', 'www.bitdm.net']);
    });

    test('Satzzeichen am Ende gehoeren nicht dazu', () {
      expect(links('Kennst du https://bitdm.net/faq?'), ['https://bitdm.net/faq']);
      expect(links('Lies https://bitdm.net/faq.'), ['https://bitdm.net/faq']);
      expect(links('(https://bitdm.net/faq)'), ['https://bitdm.net/faq']);
      expect(links('„https://bitdm.net“ …'), ['https://bitdm.net']);
      expect(links('https://bitdm.net/a, https://bitdm.net/b; fertig'),
          ['https://bitdm.net/a', 'https://bitdm.net/b']);
    });

    test('eine Klammer, die in der Adresse aufgeht, schon', () {
      expect(links('https://de.wikipedia.org/wiki/Signal_(Begriff)'),
          ['https://de.wikipedia.org/wiki/Signal_(Begriff)']);
      expect(links('(siehe https://de.wikipedia.org/wiki/Signal_(Begriff))'),
          ['https://de.wikipedia.org/wiki/Signal_(Begriff)']);
    });

    test('ein Sinnbild dahinter gehoert nicht dazu', () {
      expect(links('https://bitdm.net👍'), ['https://bitdm.net']);
      expect(links('https://bitdm.net/x✅'), ['https://bitdm.net/x']);
    });

    test('Unsichtbares und Richtungsumschalter beenden sie', () {
      for (final z in ['\u200b', '\u202e', '\u2066', '\u00ad', '\u0000', '\u00a0']) {
        expect(links('https://bitdm.net/a${z}b'), ['https://bitdm.net/a'],
            reason: 'U+${z.codeUnitAt(0).toRadixString(16)}');
      }
    });

    test('ein Einladungslink der App', () {
      final id = 'a' * 56;
      expect(links('Fuege mich hinzu: bitdm://add/$id.'), ['bitdm://add/$id']);
      final z = liesLink('bitdm://add/$id')!;
      expect(z.einladung, isTrue);
      expect(liesLink('https://bitdm.net/add#$id')!.einladung, isTrue);
      expect(liesLink('https://bitdm.net/faq')!.einladung, isFalse);
      // Sieht nur so aus.
      expect(liesLink('https://bitdm.net.boese.example/add#$id')!.einladung, isFalse);
    });
  });

  group('was KEIN Link ist', () {
    for (final s in [
      'bitdm.net ohne Anfang',
      'https:// allein',
      'www. und weiter',
      'www.haus',
      'xhttps://bitdm.net',
      'jemand@www.beispiel.de',
      'javascript:alert(1)',
      'file:///etc/passwd',
      'intent://x#Intent;end',
      'bitdm://loeschen/alles',
      'bitdm://add/',
    ]) {
      test(s, () => expect(links(s), isEmpty));
    }
  });

  group('wohin sie wirklich fuehrt', () {
    test('eine gewoehnliche: nichts zu warnen', () {
      final z = liesLink('https://BitDM.net/FAQ?x=1#oben')!;
      expect(z.seite, 'bitdm.net');
      expect(z.uri.toString(), 'https://bitdm.net/FAQ?x=1#oben');
      expect(z.benutzername || z.fremdeZeichen || z.offen || z.einladung, isFalse);
    });

    test('www. geht verschluesselt hinaus', () {
      expect(liesLink('www.bitdm.net/x')!.uri.toString(), 'https://www.bitdm.net/x');
    });

    test('ALLES VOR DEM @ IST NUR EIN NAME', () {
      for (final s in [
        'https://sparkasse.de@boese.example/login',
        'https://sparkasse.de:443@boese.example/login',
        'https://sparkasse.de%2Flogin@boese.example/',
      ]) {
        final z = liesLink(s)!;
        expect(z.seite, 'boese.example', reason: s);
        expect(z.uri.host, 'boese.example', reason: s);
        expect(z.benutzername, isTrue, reason: s);
      }
      // Hinter dem Schraegstrich ist ein @ harmlos.
      final z = liesLink('https://medium.com/@jemand')!;
      expect(z.seite, 'medium.com');
      expect(z.benutzername, isFalse);
    });

    test('ANDERE SCHRIFTZEICHEN WERDEN ALS DAS GEZEIGT, WAS SIE SIND', () {
      final z = liesLink('https://\u0430pple.com/id')!; // kyrillisches а
      expect(z.seite, 'xn--pple-43d.com');
      expect(z.uri.host, 'xn--pple-43d.com');
      expect(z.fremdeZeichen, isTrue);
      expect(liesLink('https://bücher.example')!.seite, 'xn--bcher-kva.example');
      expect(liesLink('https://xn--pple-43d.com')!.fremdeZeichen, isTrue);
    });

    test('verschleierte Namen sind keine', () {
      expect(liesLink('https://%61pple.com'), isNull);
      expect(liesLink('https://a..b'), isNull);
      expect(liesLink('https://${'a' * 64}.com'), isNull);
    });

    test('unverschluesselt, mit Port, als Zahl', () {
      final z = liesLink('http://192.168.178.1:8080/x')!;
      expect(z.offen, isTrue);
      expect(z.seite, '192.168.178.1:8080');
      expect(liesLink('https://[::1]:8443/')!.seite, '[::1]:8443');
    });
  });

  test('Punycode: Pruefwerte aus RFC 3492', () {
    // 7.1 (B) Chinesisch vereinfacht, (L) Japanisch mit Ziffern, dazu Gaengiges.
    expect(punycode('他们为什么不说中文'), 'ihqwcrb4cv8a8dqg056pqjye');
    expect(punycode('3年b組金八先生'), '3b-ww4c5e180e575a65lsy2b');
    expect(punycode('münchen'), 'mnchen-3ya');
    expect(punycode('ü'), 'tda');
  });

  test('tausend Adressen und wirre Texte werfen nichts', () {
    expect(links('https://a.example/x ' * 1000), hasLength(1000));
    expect(() => findeLinks('https://' * 2000), returnsNormally);
    final uhr = Stopwatch()..start();
    expect(links('https://a.example/${')' * 200000}'), ['https://a.example/']);
    expect(uhr.elapsedMilliseconds, lessThan(2000), reason: 'quadratisch');
    expect(() => findeLinks('https://%zz%'), returnsNormally);
    expect(() => findeLinks('https://a.example/%zz%'), returnsNormally);
  });
}
