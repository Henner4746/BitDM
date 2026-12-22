// texte_test.dart — die Texte des Pakets "meldungen".

import 'package:bitdm/core/lock/key_vault.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/texte/hilfe.dart';
import 'package:bitdm/texte/n_meldungen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hilfen.dart';
import 'package:bitdm/oberflaeche/meldetexte.dart';
import 'package:bitdm/core/empfangswecker.dart';

void main() {
  final en = texteMeldungen['en']!;
  final de = texteMeldungen['de']!;

  test('gleiche Schluessel, alle mit Praefix und erreichbar', () {
    expect(en.keys.toSet(), de.keys.toSet());
    for (final k in en.keys) {
      expect(k, startsWith('n_meldungen.'));
      expect(textFuer('de', k), de[k]);
      expect(textFuer('en', k), en[k]);
    }
  });

  test('kein "Telefon", weil vieles auch am PC steht', () {
    for (final t in [...en.values, ...de.values]) {
      expect(t.toLowerCase(), isNot(contains('telefon')));
      expect(t.toLowerCase(), isNot(contains('phone')));
    }
  });

  test('die Hilfe sagt, was ab Werk gilt', () {
    expect(KeyVault.empfangsTaktAbWerk, 15);
    final de = texteHilfe['de']!['hilfe.hintergrund.antwort']!;
    expect(de, contains('alle 15 Minuten nach neuen Nachrichten'));
    expect(de, isNot(contains('nur, wenn du die App öffnest')));
    expect(texteHilfe['en']!['hilfe.hintergrund.antwort'],
        isNot(contains('only receives when you open the app')));
  });

  test('ohne Oberflaeche gilt die Sprache vom Merkzettel', () async {
    final a = await Aufbau.neu();
    a.wecker.zettel = const Merkzettel(sprache: 'de');
    await setzeMeldetexteVomMerkzettel(a.st);
    expect(a.st.meldetexte.vielleicht, de['n_meldungen.vielleicht']);
    expect(a.st.einNeuText, 'Neue Nachricht');
    a.wecker.zettel = const Merkzettel(sprache: 'en');
    await setzeMeldetexteVomMerkzettel(a.st);
    expect(a.st.meldetexte.imTakt(15), en['n_meldungen.alle15']);
    expect(a.st.meldetexte.imTakt(60), en['n_meldungen.alle60']);
    a.raeumeAuf();
  });
}
