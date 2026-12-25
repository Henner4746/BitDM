// einst.dart — in den Einstellungen eine Gruppe oeffnen (home/einst_uebersicht.dart).
//
// Bis 25.12.2026 standen alle Einstellungen auf EINER Seite, und Tests rollten durch sie
// hindurch. Seitdem steht jede in einer Gruppe: erst "Einstellungen", dann die Gruppe.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Oeffnet die Gruppe [gruppe] ('sperre', 'privat' ... siehe `einstGruppen`) von der Uebersicht
/// aus. Ohne pumpAndSettle: in manchen Tests hoert eine Bewegung nie auf.
Future<void> oeffneGruppe(WidgetTester tester, String gruppe) async {
  final zeile = find.byKey(ValueKey('einst-$gruppe'));
  expect(zeile, findsOneWidget, reason: 'die Uebersicht der Einstellungen ist nicht offen');
  // IN DIE MITTE, nicht an den Rand: dort liegt in "Glas" die Leiste mit den Reitern darueber.
  await Scrollable.ensureVisible(tester.element(zeile), alignment: .5);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(zeile);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

/// Aus einer Gruppe zurueck zur Uebersicht.
Future<void> zurUebersicht(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  expect(find.byKey(const ValueKey('einst-uebersicht')), findsOneWidget);
}

/// Zeigt eine Meldung am unteren Rand, wie die App ueber `_hinweis`: wo sie steht, bestimmt das
/// Thema um das Geruest herum.
void zeigeMeldung(WidgetTester tester, Finder aufDerSeite) =>
    ScaffoldMessenger.of(tester.element(aufDerSeite.first))
        .showSnackBar(const SnackBar(content: Text('Meldung')));
