// texte_de_b_test.dart — echte Umlaute in den deutschen Texten 'autoScrollSub',
// 'addContact' und 'removeAsk' (vorher "waehrend", "hinzufuegen", "laesst").

import 'package:bitdm/data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('deutsche Texte mit echten Umlauten', () {
    final de = strings['de']!;
    expect(de['autoScrollSub'], contains('während'));
    expect(de['addContact'], 'Kontakt hinzufügen');
    expect(de['removeAsk'], contains('lässt sich nicht rückgängig'));
    for (final k in ['autoScrollSub', 'addContact', 'removeAsk']) {
      expect(de[k], isNot(matches(RegExp('waehrend|fuegen|laesst|rueck'))));
    }
  });
}
