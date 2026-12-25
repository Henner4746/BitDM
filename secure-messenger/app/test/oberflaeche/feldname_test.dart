// Ein ausgefuelltes Textfeld heisst fuer die Vorlesehilfe weiter so, wie es leer
// hiess (Funktionstest vom 25.12.2026, B-004).

import 'dart:io';

import 'package:bitdm/masse.dart';
import 'package:bitdm/oberflaeche/feldname.dart';
import 'package:bitdm/oberflaeche/geheim_feld.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Der Name, den der Knoten des Eingabefelds traegt.
  String name(WidgetTester tester) => tester
      .getSemantics(find.byType(EditableText))
      .getSemanticsData()
      .label;

  testWidgets('LEER UND AUSGEFUELLT DERSELBE NAME, und nie doppelt', (tester) async {
    final griff = tester.ensureSemantics();
    final ctl = TextEditingController();
    addTearDown(ctl.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Feldname(
                'Nachricht',
                TextField(
                    controller: ctl,
                    decoration: const InputDecoration.collapsed(hintText: 'Nachricht'))))));
    expect(name(tester), 'Nachricht');
    await tester.enterText(find.byType(TextField), 'hallo');
    await tester.pumpAndSettle();
    expect(name(tester), 'Nachricht');
    expect(tester.getSemantics(find.byType(EditableText)).getSemanticsData().value, 'hallo');
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(name(tester), 'Nachricht');
    griff.dispose();
  });

  testWidgets('das Passwortfeld auch', (tester) async {
    final griff = tester.ensureSemantics();
    final ctl = TextEditingController();
    addTearDown(ctl.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Padding(
                padding: const EdgeInsets.all(Masse.innen),
                child: GeheimFeld(
                    controller: ctl,
                    hinweis: 'Passwort',
                    schrift: const TextStyle(),
                    hinweisSchrift: const TextStyle(),
                    augeFarbe: Colors.black,
                    zeigenText: 'Anzeigen',
                    verbergenText: 'Verbergen')))));
    expect(name(tester), 'Passwort');
    await tester.enterText(find.byType(TextField), 'geheim');
    await tester.pumpAndSettle();
    expect(name(tester), 'Passwort');
    griff.dispose();
  });

  test('kein Feld, dessen Name nur im Hinweis steht', () {
    final ohne = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      final p = f.path.replaceAll(r'\', '/');
      if (!p.endsWith('.dart')) continue;
      final zeilen = f.readAsLinesSync();
      for (var i = 0; i < zeilen.length; i++) {
        if (!zeilen[i].contains('TextField(') || zeilen[i].trimLeft().startsWith('//')) continue;
        // Bis zum naechsten Feld: hat es einen Hinweis, aber keinen Namen?
        var ende = i + 1;
        while (ende < zeilen.length && ende < i + 75 && !zeilen[ende].contains('TextField(')) {
          ende++;
        }
        final feld = zeilen.sublist(i, ende).join('\n');
        final davor = zeilen.sublist(i < 4 ? 0 : i - 4, i + 1).join('\n');
        if (feld.contains(RegExp(r'hintText: (?!null|hintText)|decoration: feld\(')) &&
            !feld.contains('labelText:') &&
            !davor.contains(RegExp(r'Feldname\(|mitFeldnamen\(|label: '))) {
          ohne.add('$p:${i + 1}');
        }
      }
    }
    // Die Suche in "Liquid Glass" gehoert zum Umbau fuer Mac und iPhone.
    ohne.removeWhere((f) => f.contains('/apple_'));
    expect(ohne, isEmpty);
  });
}
