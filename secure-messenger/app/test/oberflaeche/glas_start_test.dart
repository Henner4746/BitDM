// glas_start_test.dart — Schrift, Zeichen und Brechung von "Glas" kommen, wenn jemand hinsieht, und
// dann vor dem ersten Bild. Android startet BitDM auch ohne Bildschirm.
//
// EIGENE DATEI: geladen wird einmal je Programm, und die anderen Tests laden gleich am Anfang.

import 'package:bitdm/core/glas.dart';
import 'package:bitdm/oberflaeche/app_thema.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/oberflaeche/glas_start.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/zeichen_finder.dart' show inRetro;

void main() {
  const glas = GlasStand(moeglich: true, eigen: true, hand: true);
  final da = find.byKey(const ValueKey('oberflaeche'));
  final ander = anzeigeThema.value;

  tearDown(() {
    anzeigeThema.value = ander;
    Glas.instanz.stand.value = const GlasStand();
  });

  Future<void> zeige(WidgetTester t) => t.pumpWidget(
      const GlasZuerst(child: SizedBox(key: ValueKey('oberflaeche'), width: 1, height: 1)));

  // Fuer die Tests in "Retro" laedt flutter_test_config.dart die Schrift gleich am Anfang.
  testWidgets('EIN ANDERES THEMA HOLT NICHTS und steht sofort da', skip: inRetro, (t) async {
    Glas.instanz.stand.value = glas;
    expect(glasVorDemBild(), isNull);
    await zeige(t);
    expect(da, findsOneWidget);
    expect(GlasSchriften.geladen, isFalse);
  });

  testWidgets('APPLES GLAS HOLT NICHTS', (t) async {
    Glas.instanz.stand.value = const GlasStand(moeglich: true);
    anzeigeThema.value = liquidGlassThema(const GlasStand(moeglich: true))!;
    expect(glasVorDemBild(), isNull);
  });

  testWidgets('GLAS: erst die Schrift, dann die Oberflaeche, und bis dahin der Grund', skip: inRetro, (t) async {
    Glas.instanz.stand.value = glas;
    anzeigeThema.value = liquidGlassThema(glas)!;
    await zeige(t);
    expect(da, findsNothing);
    expect(t.widget<ColoredBox>(find.byType(ColoredBox)).color, anzeigeThema.value.pal.bg);
    for (var i = 0; i < 40 && da.evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump();
    }
    expect(da, findsOneWidget);
    expect(GlasSchriften.geladen, isTrue);
    // Beim naechsten Oeffnen ohne Warten.
    await t.pumpWidget(const SizedBox());
    await zeige(t);
    expect(da, findsOneWidget);
  });
}
