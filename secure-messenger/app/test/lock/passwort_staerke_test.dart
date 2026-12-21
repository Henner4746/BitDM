// passwort_staerke_test.dart — Stufen der Anzeige und unveraenderte Mindestanforderung.

import 'package:bitdm/core/lock/passwort_staerke.dart';
import 'package:bitdm/core/lock/unlock_factor.dart';
import 'package:bitdm/data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Stufen-Zuordnung', () {
    test('leer und kurz ist schwach', () {
      expect(stufeFuerPasswort(''), PasswortStufe.schwach);
      expect(stufeFuerPasswort('1234'), PasswortStufe.schwach);
      expect(stufeFuerPasswort('123456'), PasswortStufe.schwach);
    });

    test('die Grenzen liegen bei Mindestanforderung und 80 Bit', () {
      const min = PassphraseFactor.minimumBitsOhneGeraet;
      expect(stufeFuerBits(min - 1), PasswortStufe.schwach);
      expect(stufeFuerBits(min), PasswortStufe.okay);
      expect(stufeFuerBits(starkAbBits - 1), PasswortStufe.okay);
      expect(stufeFuerBits(starkAbBits), PasswortStufe.stark);
    });

    test('vier Woerter sind mindestens okay, lange Saetze stark', () {
      expect(stufeFuerPasswort('tag rot mut ei'),
          isNot(PasswortStufe.schwach));
      expect(stufeFuerPasswort('korrekt-pferd-batterie-heftklammer'),
          PasswortStufe.stark);
    });

    test('schwach heisst genau: wird ohne Geraetebindung abgelehnt', () {
      for (final pw in ['', '1234', 'abc', 'Passwort1', 'zehnzeichen',
          'korrekt-pferd-batterie', 'tag rot mut ei']) {
        final f = PassphraseFactor(pw, geraeteGebunden: false);
        final abgelehnt = stufeFuerPasswort(pw) == PasswortStufe.schwach;
        if (abgelehnt) {
          expect(f.neueKdfParams, throwsA(isA<WeakPassphraseException>()),
              reason: pw);
        } else {
          expect(f.neueKdfParams(), isNotNull, reason: pw);
        }
      }
    });
  });

  test('die Mindestanforderung ist unveraendert 60 Bit', () {
    expect(PassphraseFactor.minimumBitsOhneGeraet, 60);
    expect(
        () => PassphraseFactor('123456', geraeteGebunden: false)
            .neueKdfParams(),
        throwsA(isA<WeakPassphraseException>()
            .having((e) => e.verlangteBits, 'verlangteBits', 60)));
  });

  test('alle Texte gibt es auf Englisch und Deutsch, ohne Bit-Rechnung', () {
    final schluessel = <String>{
      'passwort_staerke.titel',
      'passwort_staerke.zuSchwach',
      for (final s in PasswortStufe.values) ...[
        stufenSchluessel(s),
        tippSchluessel(s),
      ],
    };
    for (final lang in ['en', 'de']) {
      for (final k in schluessel) {
        final text = textFuer(lang, k);
        expect(text, isNot(k), reason: '$lang $k fehlt');
        expect(text.toLowerCase(), isNot(contains('bit')), reason: '$lang $k');
        expect(text, isNot(contains('{')), reason: '$lang $k');
      }
    }
    expect(textFuer('de', 'passwort_staerke.tipp_schwach'),
        contains('vier zufällige Wörter'));
  });
}
