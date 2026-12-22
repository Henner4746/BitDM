// kamera_foto_test.dart — "Foto aufnehmen" ohne Kamera (Paket "fotos").
//
// Ob am echten Telefon ein Bild entsteht, kann ein Widget-Test nicht sagen.
// Hier geht es um den Fall, den es auf jedem Geraet geben kann: keine Kamera,
// keine Berechtigung, kein Plugin. Dann steht ein Hinweis da, und Abbrechen
// gibt kein Foto zurueck — statt eines schwarzen Bildschirms oder Absturzes.

import 'package:bitdm/kamera_foto_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder textEgalWie(String teil) => find.byWidgetPredicate((w) =>
      w is Text && (w.data ?? '').toUpperCase().contains(teil.toUpperCase()));

  testWidgets('OHNE KAMERA: EIN HINWEIS STATT EINES ABSTURZES, ABBRECHEN GEHT',
      (tester) async {
    String? ergebnis = 'unberuehrt';
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => TextButton(
          onPressed: () async {
            ergebnis = await Navigator.of(ctx).push<String>(MaterialPageRoute(
              builder: (_) => const KameraFotoScreen(
                hinweis: 'Bleibt hier',
                keineKamera: 'Keine Kamera',
                streikt: 'Antwortet nicht',
                abbrechen: 'Abbrechen',
                ausloesen: 'Foto aufnehmen',
                wechseln: 'Wechseln',
              ),
            ));
          },
          child: const Text('los'),
        ),
      ),
    ));
    await tester.tap(find.text('los'));
    for (var i = 0; i < 20 && textEgalWie('Keine Kamera').evaluate().isEmpty; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    // Im Test gibt es kein Kamera-Plugin — wie auf einem Geraet ohne Kamera.
    expect(textEgalWie('Keine Kamera'), findsOneWidget);
    expect(find.text('Bleibt hier'), findsOneWidget);
    // Ohne Kamera gibt es nichts auszuloesen.
    final ausloeser = tester.widget<GestureDetector>(
        find.byKey(const ValueKey('kamera-ausloesen')));
    expect(ausloeser.onTap, isNull);
    await tester.tap(find.byKey(const ValueKey('kamera-abbrechen')));
    await tester.pumpAndSettle();
    expect(ergebnis, isNull, reason: 'abgebrochen heisst: kein Foto');
  });
}
