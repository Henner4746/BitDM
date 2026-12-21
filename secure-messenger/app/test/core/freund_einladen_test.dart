// freund_einladen_test.dart — der fertige Einladungstext.
import 'package:bitdm/core/crypto/address.dart';
import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/freund_einladen.dart';
import 'package:bitdm/texte/freund_einladen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const id = 'abcdefghijklmnopqrstuvwxyz0123456789abcdefghijklmnopqrst';

  for (final lang in ['de', 'en']) {
    test('Text ($lang) enthaelt Link, Download und ID', () {
      final text = einladungsText(id, lang);
      expect(text, contains(einladungsLink(id)));
      expect(text, contains('https://bitdm.net'));
      expect(text, contains(BitdmAddress.format(id)));
      expect(text, isNot(contains('{')), reason: 'Platzhalter uebrig');
    });

    test('Link im Text fuehrt zurueck zur ID ($lang)', () {
      final text = einladungsText(id, lang);
      final link =
          RegExp(r'https://bitdm\.net/add#\S+').firstMatch(text)!.group(0)!;
      expect(idAusEinladung(link), id);
    });
  }

  test('Texte gibt es in beiden Sprachen mit gleichen Schluesseln', () {
    expect(texteFreundEinladen['de']!.keys.toSet(),
        texteFreundEinladen['en']!.keys.toSet());
    for (final k in texteFreundEinladen['de']!.keys) {
      expect(k, startsWith('freund_einladen.'));
    }
  });

  test('Deutscher Text hat echte Umlaute und die englische Fassung nicht den deutschen',
      () {
    expect(einladungsText(id, 'de'), contains('Verschlüsselung'));
    expect(einladungsText(id, 'en'), contains('end-to-end'));
    expect(einladungsText(id, 'en'), isNot(contains('Verschlüsselung')));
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
