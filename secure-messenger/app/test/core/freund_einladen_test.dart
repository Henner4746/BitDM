// freund_einladen_test.dart — der fertige Einladungstext.
import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/freund_einladen.dart';
import 'package:bitdm/core/id_finden.dart';
import 'package:bitdm/texte/freund_einladen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const id = 'abcdefghijklmnopqrstuvwxyz0123456789abcdefghijklmnopqrst';

  for (final lang in ['de', 'en']) {
    // Bis 22.12.2026 standen zwei Links und dazu die ID darin.
    test('Text ($lang): ein Satz, ein Link, keine zweite ID', () {
      final text = einladungsText(id, lang);
      expect(text, endsWith(einladungsLink(id)));
      expect('https://'.allMatches(text), hasLength(1));
      expect(id.allMatches(text.replaceAll('-', '').toLowerCase()),
          hasLength(1));
      expect(text, isNot(contains('\n')));
      expect(text, isNot(contains('{')), reason: 'Platzhalter uebrig');
      expect(text.length, lessThan(160));
    });

    test('Link im Text fuehrt zurueck zur ID ($lang)', () {
      final text = einladungsText(id, lang);
      final link =
          RegExp(r'https://bitdm\.net/add#\S+').firstMatch(text)!.group(0)!;
      expect(idAusEinladung(link), id);
      // Und so liest "Einfügen" den ganzen Satz.
      expect(findeId(text, gueltig: (s) => s == id), id);
    });
  }

  test('Texte gibt es in beiden Sprachen mit gleichen Schluesseln', () {
    expect(texteFreundEinladen['de']!.keys.toSet(),
        texteFreundEinladen['en']!.keys.toSet());
    for (final k in texteFreundEinladen['de']!.keys) {
      expect(k, startsWith('freund_einladen.'));
    }
  });

  test('jede Sprache hat ihren eigenen Satz', () {
    expect(einladungsText(id, 'de'), contains('ohne Telefonnummer'));
    expect(einladungsText(id, 'en'), contains('no phone number'));
  });

  test('mailto hat nur Betreff und Text, keinen Empfaenger', () {
    for (final lang in ['de', 'en']) {
      final u = einladungsMailto(id, lang);
      expect(u.scheme, 'mailto');
      expect(u.path, isEmpty);
      expect(u.queryParameters.keys.toSet(), {'subject', 'body'});
      expect(u.queryParameters['subject'], einladungsBetreff(lang));
      expect(u.queryParameters['body'], einladungsText(id, lang));
      expect(u.toString(), isNot(contains('+')),
          reason: 'Leerzeichen muessen %20 sein, nicht +');
    }
  });
}
