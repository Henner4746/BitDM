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
import 'package:bitdm/oberflaeche/glas_ebene.dart';
import 'package:bitdm/oberflaeche/glas_eigen.dart';
import 'package:bitdm/oberflaeche/glas_guete.dart';
import 'package:bitdm/oberflaeche/glas_bewegung.dart';
import 'package:bitdm/oberflaeche/glas_rand.dart';

import '../support/glas_kontrast.dart';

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

  test('KONTRAST DER REITER: das gewaehlte Wort ist farbig und trotzdem zu lesen', () {
    for (final hand in [true, false]) {
      for (final dunkel in [true, false]) {
        final v = GlasWerte.fuer(dunkel: dunkel, hand: hand), f = farben(dunkel: dunkel, hand: hand);
        for (var i = 0; i < 27; i++) {
          final c = [(i % 3) / 2, (i ~/ 3 % 3) / 2, (i ~/ 9) / 2];
          final m = v.matrix(brechend: false);
          final glas = [
            for (var z = 0; z < 3; z++)
              (m[z * 5] * c[0] + m[z * 5 + 1] * c[1] + m[z * 5 + 2] * c[2] + m[z * 5 + 4] / 255).clamp(0.0, 1.0)
          ];
          final grau = dunkel ? 0.0 : 1.0, wahl = dunkel ? 1.0 : 0.0;
          final unten = ueber(wahl, f.fuellWahl.a, ueber(grau, f.schleierReiter.a, glas));
          final wort = [f.wahlZeichen.r, f.wahlZeichen.g, f.wahlZeichen.b];
          expect(kontrast(wort, unten), greaterThanOrEqualTo(4.5),
              reason: 'hand $hand dunkel $dunkel $c -> $unten');
        }
      }
    }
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
    /// Laesst [n] Bilder laufen und gibt zurueck, was gemeldet wurde.
    List<double> lauf(int n, int Function(int) abstand, {int rechnen = 3000, int? zeichnen}) {
      final aus = <double>[];
      final w = GlasWache(aus.add);
      var z = 1000000;
      for (var i = 0; i < n; i++) {
        z += abstand(i);
        w.bild(beginn: z, rechnen: rechnen, zeichnen: zeichnen ?? 4000, takt: 16667);
      }
      return aus;
    }

    test('im Takt', () => expect(lauf(600, (_) => 16667), everyElement(closeTo(1, .01))));
    test('jedes dritte Bild faellt aus', () {
      expect(lauf(600, (i) => i % 2 == 0 ? 33333 : 16667), everyElement(closeTo(1.5, .05)));
    });
    test('einzelne Haenger und die blinkende Schreibmarke zaehlen nicht', () {
      expect(lauf(600, (i) => i % 40 == 0 ? 50000 : 16667), everyElement(lessThan(1.1)));
      expect(lauf(200, (_) => 500000), isEmpty);
    });
    test('ein sehr langsames Geraet (fuenf Bilder je Sekunde) gilt nicht als Ruhe', () {
      expect(lauf(12, (_) => 200000, rechnen: 5000, zeichnen: 190000), [closeTo(12, .1)]);
    });
    test('dem Schirm ein Bild voraus (lange Zeichenzeit, voller Takt) ist fluessig', () {
      expect(lauf(600, (_) => 16667, zeichnen: 17900), everyElement(closeTo(1, .01)));
    });
    test('rechnet die App selbst zu lange, ist es nicht das Glas', () {
      expect(lauf(200, (_) => 40000, rechnen: 30000), isEmpty);
    });
    test('zeichnet es noch viel laenger, als die App rechnet, dann doch', () {
      expect(lauf(12, (_) => 800000, rechnen: 30000, zeichnen: 750000), isNotEmpty);
    });
    test('ein Bild je Sekunde: nach wenigen Sekunden steht das Urteil', () {
      // So gemessen im Browser ohne Grafikkarte, beim Tippen im Chat.
      final u = GlasUrteil();
      var s = GlasStufe.brechend, z = 1000000;
      int? um;
      final w = GlasWache((l) {
        s = u.fenster(l, s).$1 ?? s;
        if (s == GlasStufe.flach) um ??= z;
      });
      for (var i = 0; i < 20 && um == null; i++) {
        z += 789000;
        w.bild(beginn: z, rechnen: 12000, zeichnen: 747000, takt: 16667);
      }
      expect(um, isNotNull);
      expect((um! - 1000000) / 1e6, lessThan(8));
    });
    test('war nichts zu sehen, faengt das Zaehlen von vorn an', () {
      final aus = <double>[];
      final w = GlasWache(aus.add);
      var z = 1000000;
      for (var i = 0; i < 30; i++) {
        z += 789000;
        w.bild(beginn: z, rechnen: 12000, zeichnen: 747000, takt: 16667);
        if (i.isOdd) w.pause(z + 760000);
      }
      expect(aus, isEmpty);
    });
  });

  group('Urteil', () {
    /// Spielt Fenster ab: wie langsam es je Stufe ist. Gibt die letzte Stufe und das Gemerkte.
    (GlasStufe, List<GlasStufe>, GlasUrteil) spiele(Map<GlasStufe, double> wie, {int fenster = 20}) {
      final u = GlasUrteil(), gemerkt = <GlasStufe>[];
      var s = GlasStufe.brechend;
      for (var i = 0; i < fenster; i++) {
        final (neu, merken) = u.fenster(wie[s]!, s);
        s = neu ?? s;
        if (merken) gemerkt.add(s);
      }
      return (s, gemerkt, u);
    }

    test('fluessig bleibt schoen', () {
      final (s, m, _) = spiele({GlasStufe.brechend: 1.1});
      expect('$s $m', '${GlasStufe.brechend} []');
    });
    test('einmal stocken genuegt nicht', () {
      final u = GlasUrteil();
      for (var i = 0; i < 20; i++) {
        expect(u.fenster(i.isEven ? 2 : 1, GlasStufe.brechend), (null, false));
      }
    });
    test('hilft die einfache Fassung, bleibt sie und wird gemerkt', () {
      final (s, m, u) = spiele({GlasStufe.brechend: 1.8, GlasStufe.einfach: 1.1});
      expect('$s $m ${u.fertig}', '${GlasStufe.einfach} [${GlasStufe.einfach}] false');
    });
    test('hilft erst die flache, dann die', () {
      final (s, m, u) =
          spiele({GlasStufe.brechend: 30, GlasStufe.einfach: 29, GlasStufe.flach: 4});
      expect('$s $m ${u.fertig}', '${GlasStufe.flach} [${GlasStufe.flach}] true');
    });
    test('ist es hoffnungslos langsam, wird die mittlere gar nicht erst versucht', () {
      final gesehen = <GlasStufe>{};
      final u = GlasUrteil();
      var s = GlasStufe.brechend;
      for (var i = 0; i < 8; i++) {
        s = u.fenster(s == GlasStufe.flach ? 8 : 46, s).$1 ?? s;
        gesehen.add(s);
      }
      expect(gesehen, {GlasStufe.brechend, GlasStufe.flach});
      expect('$s ${u.fertig}', '${GlasStufe.flach} true');
    });
    test('hilft auch dann die flache nicht, kommt die schoene zurueck', () {
      final (s, m, u) = spiele({GlasStufe.brechend: 46, GlasStufe.flach: 45});
      expect('$s $m ${u.fertig}', '${GlasStufe.brechend} [] true');
    });
    test('HILFT KEINE, WAR ES NICHT DAS GLAS: zurueck, und nichts wird gemerkt', () {
      final (s, m, u) =
          spiele({GlasStufe.brechend: 1.5, GlasStufe.einfach: 1.5, GlasStufe.flach: 1.45});
      expect('$s $m ${u.fertig}', '${GlasStufe.brechend} [] true');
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

  testWidgets('BEIM SCHLIESSEN GEHT DIE SCHRIFT MIT DEM GLAS, auch wenn die Animation wechselt',
      (t) async {
    t.view.physicalSize = const Size(100, 100);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final schluessel = GlobalKey();
    Future<int> rot(Animation<double> sicht) async {
      await t.pumpWidget(Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
              key: schluessel,
              child: ColoredBox(
                  color: Colors.white,
                  child: GlasAbbild(
                      an: true, sicht: sicht, child: const ColoredBox(color: Colors.black))))));
      await t.pump();
      final r = schluessel.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final i = (await t.runAsync(() => r.toImage()))!;
      return (await t.runAsync(() => i.toByteData()))!.getUint8((50 * 100 + 50) * 4);
    }

    expect(await rot(const AlwaysStoppedAnimation(1)), 0);
    expect(await rot(const AlwaysStoppedAnimation(.5)), closeTo(128, 3));
    expect(await rot(const AlwaysStoppedAnimation(0)), 255);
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
