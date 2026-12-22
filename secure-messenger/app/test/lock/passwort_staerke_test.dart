// passwort_staerke_test.dart — Stufen der Anzeige und unveraenderte Mindestanforderung.

import 'dart:typed_data';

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

  group('Was niemand zu raten braucht, zaehlt fast nicht', () {
    test('Wiederholungen, Reihen, haeufige Passwoerter und Jahreszahlen', () {
      for (final pw in [
        'aaaaaaaaaaaaaaaaaaaaaaaa',
        'abcabcabcabcabcabcabc',
        '12345678901234567890',
        'abcdefghijklmnopqrstuvwxyz',
        'qwertzuiopasdfghjkl',
        'Passwort123456',
        'P4ssw0rt!P4ssw0rt!',
        'Sommer2026Sommer2026',
        'Hallo1234Hallo1234',
        'IchLiebeDich2026!',
        'Januar2026Februar2026',
        '1qay2wsx3edc4rfv',
        'BitDM-Passwort-2026!',
        // Mit Umlaut getippt wie ausgeschrieben.
        'Frühling2026!',
        'München2026München',
        'Fußball1234!',
        'März2026April2026',
        'Tschüss2026!',
      ]) {
        expect(stufeFuerPasswort(pw), PasswortStufe.schwach, reason: pw);
      }
    });

    // Bis 22.12.2026 nahm BitDM sein eigenes Beispiel an und nannte es "Stark".
    test('DAS BEISPIEL AUS DEN TIPPS ist schwach, und der Tipp sagt warum', () {
      for (final pw in [
        'Baum Lampe Fluss Wolke',
        'baumlampeflusswolke',
        'Baum-Lampe-Fluss-Wolke-2026',
        'Wolke Fluss Lampe Baum!',
        'B4um L4mpe Flu55 W0lke',
        'Baum1Lampe2Fluss3Wolke4',
        'tree lamp river cloud',
        'TreeLampRiverCloud1',
      ]) {
        expect(stufeFuerPasswort(pw), PasswortStufe.schwach, reason: pw);
        expect(tippFuerPasswort(pw), 'passwort_staerke.beispiel', reason: pw);
        expect(ablehnungFuerPasswort(pw), 'passwort_staerke.beispiel', reason: pw);
        expect(PassphraseFactor(pw, geraeteGebunden: false).neueKdfParams,
            throwsA(isA<WeakPassphraseException>()),
            reason: pw);
      }
      // Die Beispiele in den Texten sind genau die gesperrten.
      expect(PassphraseFactor.enthaeltBeispiel(
          textFuer('de', 'passwort_staerke.tipp_schwach')), isTrue);
      expect(PassphraseFactor.enthaeltBeispiel(
          textFuer('en', 'passwort_staerke.tipp_schwach')), isTrue);
      // Ein einzelnes Wort daraus schadet nicht.
      expect(tippFuerPasswort('Baum'), 'passwort_staerke.tipp_schwach');
      expect(stufeFuerPasswort('Kupfer Baum Ofen Lampe'),
          isNot(PasswortStufe.schwach));
    });

    test('vier zufaellige Woerter gehen weiter', () {
      for (final pw in [
        'Schwert Erste Garten Wert',
        'Kupfer-Regen-Turm-Zaun-9042',
        'x7Kq!pR2vLm9',
      ]) {
        expect(stufeFuerPasswort(pw), isNot(PasswortStufe.schwach), reason: pw);
      }
    });

    test('ein Muster macht ein gutes Passwort nicht schlecht', () {
      expect(stufeFuerPasswort('Schwert Erste Garten Wert 2026'),
          isNot(PasswortStufe.schwach));
      // Und nie gewinnt es durch ein Muster dazu.
      expect(PassphraseFactor.schaetzeBits('1234'), lessThan(14));
    });

    test('EIN ALTES, SCHWACHES PASSWORT ENTSPERRT WEITER', () async {
      // Angelegt, als es noch angenommen wurde (hier: ohne Staerkeprobe).
      final geheimnis = Uint8List.fromList(List.generate(16, (i) => i));
      const alt = 'Passwort123456';
      final slot = await PassphraseFactor(alt,
              geraeteGebunden: false, ohneStaerkeProbe: true)
          .createSlot(geheimnis, createdAt: 1000);
      expect(PassphraseFactor(alt, geraeteGebunden: false).neueKdfParams,
          throwsA(isA<WeakPassphraseException>()));
      expect(
          await PassphraseFactor(alt, geraeteGebunden: false).unlock(slot), geheimnis);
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
      'passwort_staerke.beispiel',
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
