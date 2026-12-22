// markierbar_test.dart — Codes und IDs sind im Browser fuer ein
// Vorleseprogramm nicht leer (Nachpruefung vom 22.12.2026).

import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/oberflaeche/markierbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => imBrowserFuerTests = null);

  for (final web in [true, false]) {
    testWidgets('der Code wird genau einmal vorgelesen (Browser: $web)',
        (tester) async {
      imBrowserFuerTests = web;
      final griff = tester.ensureSemantics();
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: markierbar('ABCD-EFGH', key: const Key('code')))));
      expect(find.byKey(const Key('code')), findsOneWidget);
      var mit = 0;
      void zaehle(SemanticsNode n) {
        if (n.label == 'ABCD-EFGH' || n.value == 'ABCD-EFGH') mit++;
        n.visitChildren((k) {
          zaehle(k);
          return true;
        });
      }

      zaehle(tester.getSemantics(find.byType(Scaffold)));
      expect(mit, 1);
      if (web) {
        expect(find.bySemanticsLabel('ABCD-EFGH'), findsOneWidget);
      }
      griff.dispose();
    });
  }
}
