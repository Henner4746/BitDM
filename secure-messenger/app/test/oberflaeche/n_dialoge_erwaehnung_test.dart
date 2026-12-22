// n_dialoge_erwaehnung_test.dart — "@" findet auch vergebene Namen (Fund t13-29
// der Nacht 2026-12-22).

import 'package:bitdm/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';

void main() {
  aufPlattform('@NAME SCHLAEGT DEN KONTAKT VOR, GESCHRIEBEN WIRD DIE ID', (tester) async {
    final st = await starteApp(tester);
    final anna = st.aktiveKontakte.firstWhere((k) => !st.istNotizen(k.id)).id;
    final andere = st.aktiveKontakte
        .where((k) => !st.istNotizen(k.id) && k.id != anna)
        .map((k) => k.id)
        .toList();
    await tester.runAsync(() async {
      await st.setzeSpitzname(anna, 'Anna Maier');
      await st.legeGruppeAn('Wanderung', [anna, ...andere]);
    });
    await warte(tester);
    await tester.tap(find.text('Wanderung').first);
    await warte(tester);

    final vorschlagAnna = find.byKey(ValueKey('erwaehne-${AppState.erwaehnungVon(anna)}'));
    final vorschlagAndere =
        find.byKey(ValueKey('erwaehne-${AppState.erwaehnungVon(andere.first)}'));

    // Beide Teile des Namens, auch klein und mit Leerzeichen.
    for (final teil in ['@anna', '@maier', '@Anna M']) {
      await tester.enterText(schreibzeile, 'Hallo $teil');
      await tester.pump();
      expect(vorschlagAnna, findsOneWidget, reason: teil);
      expect(vorschlagAndere, findsNothing, reason: teil);
    }
    expect(find.text('Anna Maier · ${AppState.erwaehnungVon(anna)}'), findsOneWidget);
    // Mitten im Wort zaehlt nicht, und nach dem Namen ist Schluss.
    for (final teil in ['@nna', '@Anna kommst du']) {
      await tester.enterText(schreibzeile, 'Hallo $teil');
      await tester.pump();
      expect(vorschlagAnna, findsNothing, reason: teil);
    }
    // Ein leeres "@" zeigt weiter alle.
    await tester.enterText(schreibzeile, 'Hallo @');
    await tester.pump();
    expect(vorschlagAnna, findsOneWidget);
    expect(vorschlagAndere, findsOneWidget);

    await tester.enterText(schreibzeile, 'Hallo @Anna M');
    await tester.pump();
    await tester.tap(vorschlagAnna);
    await tester.pump();
    final text = tester.widget<TextField>(schreibzeile).controller!.text;
    expect(text, 'Hallo ${AppState.erwaehnungVon(anna)} ');
    expect(text, isNot(contains('Anna')), reason: 'der Name verlaesst das Geraet nie');
    expect(vorschlagAnna, findsNothing);
  });
}
