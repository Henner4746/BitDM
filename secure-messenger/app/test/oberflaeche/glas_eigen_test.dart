// glas_eigen_test.dart — das Thema "Glas" auf Android, Windows, Linux und im Browser: was am
// eigenen Glas gerechnet und geschaltet wird. Laeuft auf Skia (flutter_tester): die
// Brechung nimmt hier also den Weg ueber das eigene Bild.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart';
import 'package:bitdm/oberflaeche/glas_ebene.dart';
import 'package:bitdm/oberflaeche/glas_eigen.dart';
import 'package:bitdm/oberflaeche/glas_guete.dart';
import 'package:bitdm/oberflaeche/glas_rand.dart';

double _l(double c) => c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
double hell(List<double> c) => 0.2126 * _l(c[0]) + 0.7152 * _l(c[1]) + 0.0722 * _l(c[2]);
double kontrast(List<double> a, List<double> b) {
  final x = hell(a), y = hell(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

List<double> ueber(double grau, double deckkraft, List<double> unten) =>
    [for (final u in unten) grau * deckkraft + u * (1 - deckkraft)];

/// Was auf einer einfarbigen Flaeche aus dem Glas wird, samt Schleier.
List<double> glas(GlasWerte v, List<double> c, {required bool brechend, required bool dunkel, required bool hand}) {
  final m = v.matrix(brechend: brechend);
  final nebel = [
    for (var z = 0; z < 3; z++)
      (m[z * 5] * c[0] + m[z * 5 + 1] * c[1] + m[z * 5 + 2] * c[2] + m[z * 5 + 4] / 255).clamp(0.0, 1.0)
  ];
  final g = brechend
      ? [for (var z = 0; z < 3; z++) nebel[z] * (1 - v.scharf) + c[z] * v.scharf]
      : nebel;
  return ueber(dunkel ? 0 : 1, farben(dunkel: dunkel, hand: hand).schleier.a, g);
}

/// Die Farben des Themas, wie sie in der App gelten.
AppleFarben farben({required bool dunkel, required bool hand}) {
  Glas.instanz.stand.value = GlasStand(moeglich: true, eigen: true, hand: hand, dunkel: dunkel);
  return AppleFarben(Glas.instanz.stand.value);
}

void main() {
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    GlasGuete.stufe.value = GlasStufe.brechend;
    Glas.instanz.stand.value = const GlasStand(moeglich: true, eigen: true, hand: true);
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    Glas.instanz.stand.value = const GlasStand();
  });

  test('KONTRAST AUF GLAS: vor jeder reinen Farbe mindestens 4,5 : 1', () {
    var schlecht = 99.0;
    for (final hand in [true, false]) {
      for (final dunkel in [true, false]) {
        final v = GlasWerte.fuer(dunkel: dunkel, hand: hand);
        for (final brechend in [true, false]) {
          for (var i = 0; i < 27; i++) {
            final c = [(i % 3) / 2, (i ~/ 3 % 3) / 2, (i ~/ 9) / 2];
            final g = glas(v, c, brechend: brechend, dunkel: dunkel, hand: hand);
            final t = dunkel ? 1.0 : 0.0;
            final k2 = kontrast(
                ueber(t, farben(dunkel: dunkel, hand: hand).glasText2.a, g), g);
            schlecht = math.min(schlecht, k2);
            expect(kontrast([t, t, t], g), greaterThanOrEqualTo(4.5), reason: '$hand $dunkel $brechend $c');
            expect(k2, greaterThanOrEqualTo(4.5),
                reason: 'gedaempft: hand $hand dunkel $dunkel brechend $brechend $c -> $g');
          }
        }
      }
    }
    debugPrint('schlechtester Fall, gedaempfte Schrift: ${schlecht.toStringAsFixed(2)} : 1');
  });

  test('beide Stufen haben auf einfarbigem Grund dieselbe Farbe', () {
    for (final dunkel in [true, false]) {
      final v = GlasWerte.fuer(dunkel: dunkel, hand: true);
      final a = glas(v, [.3, .5, .4], brechend: true, dunkel: dunkel, hand: true);
      final b = glas(v, [.3, .5, .4], brechend: false, dunkel: dunkel, hand: true);
      for (var i = 0; i < 3; i++) {
        expect(a[i], closeTo(b[i], 0.01));
      }
    }
  });

  group('Wache', () {
    (GlasWache, int Function()) neu() {
      var n = 0;
      return (GlasWache(() => n++), () => n);
    }

    void lauf(GlasWache w, int bilder, int Function(int) abstand, {int rechnen = 1000}) {
      var t = 1000000;
      for (var i = 0; i < bilder; i++) {
        t += abstand(i);
        w.bild(beginn: t, rechnen: rechnen, zeichnen: 4000, takt: 16667);
      }
    }

    test('fluessig bleibt schoen', () {
      final (w, n) = neu();
      lauf(w, 600, (_) => 16667);
      expect(n(), 0);
    });
    test('jedes vierte Bild zu spaet: einfache Fassung', () {
      final (w, n) = neu();
      lauf(w, 100, (i) => i % 4 == 0 ? 33333 : 16667);
      expect(n(), greaterThan(0));
    });
    test('einzelne Haenger und die blinkende Schreibmarke zaehlen nicht', () {
      final (w, n) = neu();
      lauf(w, 600, (i) => i % 40 == 0 ? 50000 : 16667);
      lauf(w, 200, (_) => 500000);
      expect(n(), 0);
    });
    test('ein sehr langsames Geraet (fuenf Bilder je Sekunde) gilt nicht als Ruhe', () {
      final (w, n) = neu();
      var z = 1000000;
      for (var i = 0; i < 12; i++) {
        z += 200000;
        w.bild(beginn: z, rechnen: 5000, zeichnen: 190000, takt: 16667);
      }
      expect(n(), greaterThan(0));
    });
    test('dem Schirm ein Bild voraus (lange Zeichenzeit, voller Takt) ist fluessig', () {
      final (w, n) = neu();
      var z = 1000000;
      for (var i = 0; i < 600; i++) {
        z += 16667;
        w.bild(beginn: z, rechnen: 1000, zeichnen: 17900, takt: 16667);
      }
      expect(n(), 0);
    });
    test('rechnet die App selbst zu lange, ist es nicht das Glas', () {
      final (w, n) = neu();
      lauf(w, 200, (_) => 40000, rechnen: 30000);
      expect(n(), 0);
    });
  });

  testWidgets('bricht: am Rand steht der Inhalt gespiegelt, in der Mitte gerade', (t) async {
    await t.runAsync(EigeneGlasEbene.lade);
    t.view.physicalSize = const Size(400, 300);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final formen = GlasFormen();
    final schluessel = GlobalKey();
    Future<ByteData> bild(GlasStufe s) async {
      GlasGuete.stufe.value = s;
      await t.pumpWidget(MaterialApp(
          home: RepaintBoundary(
              key: schluessel,
              child: Stack(children: [
                // Ein schwarzer Streifen, 11 bis 17 Punkt unter der Oberkante des Glases.
                const Positioned.fill(child: ColoredBox(color: Colors.white)),
                const Positioned(left: 0, right: 0, top: 111, height: 6, child: ColoredBox(color: Colors.black)),
                Positioned.fill(child: GlasEbene(formen)),
                Positioned(
                    left: 100, top: 100, width: 200, height: 60,
                    child: GlasForm(formen: formen, rundung: 30, child: const SizedBox.expand())),
              ]))));
      await t.pump();
      final r = schluessel.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final i = (await t.runAsync(() => r.toImage()))!;
      return (await t.runAsync(() => i.toByteData()))!;
    }

    int grau(ByteData d, int x, int y) => d.getUint8((y * 400 + x) * 4 + 1);
    final mit = await bild(GlasStufe.brechend), ohne = await bild(GlasStufe.einfach);
    // Der Unterschied der beiden Stufen ist genau die Linse. Einen Punkt unter der Kante zeigt
    // sie, was gut elf Punkt tief liegt (den Streifen), sechs Punkt tief dagegen, was acht tief
    // liegt (noch weiss).
    final kante = grau(mit, 200, 101) - grau(ohne, 200, 101);
    final davor = grau(mit, 200, 106) - grau(ohne, 200, 106);
    expect(kante, lessThan(davor - 8), reason: 'Kante $kante, davor $davor');
    expect(find.byType(EigeneGlasEbene), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('im Ruhezustand kein einziges Bild, auch mit weichem Rand darueber', (t) async {
    await t.runAsync(EigeneGlasEbene.lade);
    final formen = GlasFormen();
    await t.pumpWidget(MaterialApp(
        home: Stack(children: [
      const Positioned.fill(child: ColoredBox(color: Colors.white)),
      Positioned.fill(child: GlasEbene(formen)),
      Positioned.fill(
          child: GlasRand(formen: formen, kopf: 60, fuss: 60, grund: Colors.white, dunkel: false, unterGlas: false)),
      Positioned(
          left: 20, top: 8, width: 200, height: 44,
          child: GlasForm(formen: formen, child: const SizedBox.expand())),
    ])));
    await t.pumpAndSettle();
    expect(t.binding.hasScheduledFrame, isFalse);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('kommt und geht mit [GlasForm.sicht], ohne neu zu bauen', (t) async {
    await t.runAsync(EigeneGlasEbene.lade);
    final formen = GlasFormen();
    final c = AnimationController(vsync: t, duration: const Duration(milliseconds: 200));
    addTearDown(c.dispose);
    await t.pumpWidget(MaterialApp(
        home: Stack(children: [
      Positioned.fill(child: GlasEbene(formen)),
      Positioned(
          left: 20, top: 8, width: 200, height: 44,
          child: GlasForm(formen: formen, sicht: c, child: const SizedBox.expand())),
    ])));
    c.forward();
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final ebene = t.renderObject(find.byType(EigeneGlasEbene));
    expect(formen.lies(ebene).single.sicht, closeTo(0.5, 0.05));
    await t.pumpAndSettle();
    expect(formen.lies(ebene).single.sicht, 1);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('die flache Stufe hat keinen einzigen Filter', (t) async {
    await t.runAsync(EigeneGlasEbene.lade);
    GlasGuete.stufe.value = GlasStufe.flach;
    final formen = GlasFormen();
    await t.pumpWidget(MaterialApp(
        home: Stack(children: [
      Positioned.fill(child: GlasEbene(formen)),
      Positioned.fill(
          child: GlasRand(
              formen: formen, kopf: 60, fuss: 60, grund: Colors.white, dunkel: false,
              unterGlas: false, weichHier: 0)),
      Positioned(
          left: 20, top: 8, width: 200, height: 44,
          child: GlasForm(formen: formen, child: const SizedBox.expand())),
    ])));
    await t.pumpAndSettle();
    expect(t.layers.whereType<BackdropFilterLayer>(), isEmpty);
    debugDefaultTargetPlatformOverride = null;
  });

  test('gleiche Filter mit einer Nummer darf es nie geben', () {
    ui.ImageFilter f(int i) {
      final s = ungleich(14, i);
      return ui.ImageFilter.blur(sigmaX: s, sigmaY: s);
    }

    expect({for (var i = 0; i < 6; i++) f(i)}.length, 6);
  });
}
