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

  test('Schritt 2 sagt, dass nur die zwoelf Woerter zurueckbringen', () {
    expect(textFuer('en', 'n_einstieg.s2Satz'), contains('only they bring your identity back'));
    expect(textFuer('de', 'n_einstieg.s2Satz'), contains('Nur sie bringen deine Identität zurück'));
  });

  test('Chats und Kontakte kommen mit den Woertern nicht zurueck', () {
    // Beide Sprachen sagen dasselbe: zurueck bringt sie nur eine Sicherung.
    expect(textFuer('en', 'hilfe.woerter.antwort'), contains('do not bring back chats and contacts, only a backup does'));
    expect(textFuer('de', 'hilfe.woerter.antwort'), contains('das kann nur eine Sicherung'));
  });

  test('noChats ist freundlich und nennt den Weg zum ersten Chat', () {
    expect(en['noChats'], startsWith('No chats yet.'));
    expect(en['noChats'], contains('share your ID'));
  });

  // Im Verschluesselungs-Blatt steht der Name des Protokolls, die Bausteine stehen in der Hilfe.
  test('das Protokoll ist sachlich benannt', () {
    expect(textFuer('en', 'schluessel_pruefung.protokoll'), 'Signal Protocol');
    expect(textFuer('en', 'hilfe.pruefnummer.antwort'),
        allOf(contains('libsignal'), contains('PQXDH (X25519 and Kyber-1024)'),
            contains('Double Ratchet')));
    expect(en.containsKey('verifyNote'), isFalse);
  });
}
