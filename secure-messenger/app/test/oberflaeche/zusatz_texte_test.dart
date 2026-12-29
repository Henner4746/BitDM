import 'package:bitdm/data.dart';
import 'package:bitdm/texte/alle.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Paket-Texte in lib/texte/: in beiden Sprachen dieselben Schluessel,
/// keiner doppelt, keiner leer, und textFuer() findet sie.
void main() {
  test('jede Paket-Tabelle hat in en und de dieselben Schluessel', () {
    for (final tabelle in zusatzTexte) {
      final en = tabelle['en']!.keys.toSet();
      final de = tabelle['de']!.keys.toSet();
      expect(en.difference(de), isEmpty, reason: 'nur in en');
      expect(de.difference(en), isEmpty, reason: 'nur in de');
    }
  });

  test('kein Schluessel doppelt, auch nicht gegenueber data.dart', () {
    final gesehen = <String>{...strings['en']!.keys};
    for (final tabelle in zusatzTexte) {
      for (final k in tabelle['en']!.keys) {
        expect(gesehen.add(k), isTrue, reason: 'doppelt: $k');
      }
    }
  });

  test('kein Text leer, und textFuer findet jeden', () {
    for (final tabelle in zusatzTexte) {
      for (final sprache in ['en', 'de']) {
        for (final MapEntry(key: k, value: text) in tabelle[sprache]!.entries) {
          expect(text.trim(), isNotEmpty, reason: '$sprache/$k');
          // Den Knopf der Startseite setzt textFuer ein.
          expect(textFuer(sprache, k, telefon: true),
              text.replaceAll('{restoreLink}', strings[sprache]!['restoreLink']!));
        }
      }
    }
  });
}
