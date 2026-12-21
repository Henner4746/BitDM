// texte_en_test.dart — die englischen Texte sind fuer Laien geschrieben.
import 'package:bitdm/data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final en = strings['en']!;

  test('keine Fachwoerter wie "factor", "slot" oder "bits" in den englischen Texten', () {
    final treffer = RegExp(r'\b(factors?|slots?|bits|compartments?)\b', caseSensitive: false);
    for (final MapEntry(key: k, value: text) in en.entries) {
      expect(treffer.hasMatch(text), isFalse, reason: '$k: $text');
    }
  });

  test('b3 sagt, dass nur die 12 Woerter zurueckbringen', () {
    expect(en['b3'], 'No account. You can only get back in with your 12 words.');
  });

  test('phraseSub: Chats und Kontakte kommen nicht mit zurueck', () {
    expect(en['phraseSub'], contains('chats and contacts do not come back'.replaceFirst('chats', 'Your chats')));
    expect(textFuer('en', 'phraseSub', telefon: false), isNot(contains('phone')));
    // Beide Sprachen sagen dasselbe: zurueck kommen sie nur mit einer
    // Sicherung. Bis 21.12.2026 hiess es im Englischen, sie lebten nur auf dem
    // alten Telefon — das stimmt nicht (Sicherung, zweites Geraet).
    expect(en['phraseSub'], contains('only a backup brings them back'));
    expect(strings['de']!['phraseSub'], contains('nur mit einer Sicherung'));
  });

  test('noChats ist freundlich und nennt den Weg zum ersten Chat', () {
    expect(en['noChats'], startsWith('No chats yet.'));
    expect(en['noChats'], contains('share your ID'));
  });

  // Angezeigt wird im Verschluesselungs-Blatt schluessel_pruefung.protokoll
  // mit protokollDetail (verschluesselung.dart). 'verifyNote' gibt es nicht
  // mehr; bis 21.12.2026 hielt dieser Test nur noch den toten Eintrag fest.
  test('das Verschluesselungs-Blatt nennt das Protokoll sachlich', () {
    expect(textFuer('en', 'schluessel_pruefung.protokoll'), 'Signal Protocol');
    expect(textFuer('en', 'schluessel_pruefung.protokollDetail'),
        allOf(contains('libsignal'), contains('PQXDH (X25519 and Kyber-1024)'),
            contains('Double Ratchet')));
    expect(en.containsKey('verifyNote'), isFalse);
  });
}
