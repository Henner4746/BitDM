// glas_rand.dart — das Thema "Liquid Glass": wie der Inhalt unter Kopf und Schreibzeile
// aussieht. Liegt im Stack ueber dem Inhalt und unter dem Glas (glas_ebene.dart).
//
// NACH APPLES "SCROLL EDGE EFFECT" GEBAUT, WEIL ES DEN HIER NICHT GIBT: am Mac wirkt er
// nur auf das, was in Apples eigener Rollansicht steckt, und die Nachrichten zeichnet
// Flutter. Ausprobiert am 24.12.2026 auf macOS 27.3.1 mit einer leeren Rollansicht ueber
// fremdem Inhalt: es geschieht nichts (docs/APPLE.md). Abgemessen ist er an derselben
// Probe: der Inhalt blendet geradlinig zum Grund aus, von nichts zehn Punkt hinter der
// Leiste bis zu 85 Prozent am Fensterrand.
//
// ZWEI DINGE MACHT ER ANDERS. NEBEN DEN KAPSELN verschwimmt der Inhalt ausserdem, sonst
// staenden dort halbe Woerter. UNTER DEN KAPSELN bleibt er fast scharf: das Glas soll das
// Foto brechen und nicht seinen Nebel. Dort wird er nur so weit gedaempft, dass man die Schrift
// auf dem Glas auch vor einem weissen oder schwarzen Foto lesen kann.
//
// WO NICHTS LIEGT, SIEHT MAN NICHTS: ausgeblendet wird zur Farbe des Grunds.

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'glas_ebene.dart';

class GlasRand extends LeafRenderObjectWidget {
  const GlasRand({
    super.key,
    required this.formen,
    required this.kopf,
    required this.fuss,
    required this.links,
    required this.grund,
    required this.dunkel,
    this.linie,
  });

  /// So weit reicht er ueber Kopf und Schreibzeile hinaus. Was in Ruhe darunter steht,
  /// haelt mehr Abstand.
  static const auslauf = 10.0;

  /// So viel vom Inhalt nimmt er am Fensterrand weg, und so viel unter einer Kapsel.
  static const amRand = 0.85, unterGlasHell = 0.36, unterGlasDunkel = 0.62;

  /// Um so viel kraeftiger sind die Farben dort: gedaempft wird die Helligkeit, nicht das
  /// Bunte.
  static const buntHell = 1.25, buntDunkel = 1.8;

  /// Unter einer Kapsel nur so weich, dass keine Buchstaben darin stehen. Die Formen eines
  /// Fotos bleiben.
  static const weichUnterGlas = 3.5;

  final GlasFormen formen;

  /// So hoch sind Kopf und Fuss; 0, wo keiner ist oder nichts darunter rollt.
  final double kopf, fuss;

  /// Hier beginnt der Inhalt neben der Seitenleiste; 0 ohne eine.
  final double links;

  final Color grund;
  final bool dunkel;

  /// Gesetzt: ohne Durchsicht. Dann sind es deckende Balken mit dieser Linie, wie Apples
  /// Werkzeugleisten.
  final Color? linie;

  @override
  RenderGlasRand createRenderObject(BuildContext context) => RenderGlasRand(this);

  @override
  void updateRenderObject(BuildContext context, RenderGlasRand renderObject) =>
      renderObject.w = this;
}

/// Was mit einem Bildpunkt unter einer Kapsel geschieht, als Farbmatrix.
@visibleForTesting
List<double> unterGlas(Color grund, {required bool dunkel}) {
  final weg = dunkel ? GlasRand.unterGlasDunkel : GlasRand.unterGlasHell;
  final bunt = dunkel ? GlasRand.buntDunkel : GlasRand.buntHell;
  const grau = [0.2126, 0.7152, 0.0722];
  final g = [grund.r, grund.g, grund.b];
  return [
    for (var z = 0; z < 3; z++) ...[
      for (var s = 0; s < 3; s++) (1 - weg) * (grau[s] * (1 - bunt) + (z == s ? bunt : 0)),
      0,
      weg * g[z] * 255,
    ],
    0, 0, 0, 1, 0,
  ];
}

class RenderGlasRand extends RenderBox {
  RenderGlasRand(this._w);

  GlasRand _w;
  final _gemeinsam = BackdropKey();

  /// Unter welchen Kapseln zuletzt ausgespart wurde.
  @visibleForTesting
  List<RSuperellipse> kapseln = const [];

  set w(GlasRand neu) {
    final alt = _w;
    _w = neu;
    if (alt.formen != neu.formen && attached) {
      alt.formen.bewegt.removeListener(_sieh);
      neu.formen.bewegt.addListener(_sieh);
    }
    if ((alt.linie == null) != (neu.linie == null)) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _w.formen.bewegt.addListener(_sieh);
  }

  @override
  void detach() {
    _w.formen.bewegt.removeListener(_sieh);
    super.detach();
  }

  void _sieh() {
    if (_w.linie == null && !listEquals(_jetzt(), kapseln)) markNeedsPaint();
  }

  /// Was auf der Seitenleiste liegt, hat keinen Inhalt unter sich.
  List<RSuperellipse> _jetzt() => [
        for (final f in _w.formen.kapseln)
          if (f.right > _w.links) f.shift(-localToGlobal(Offset.zero)),
      ];

  @override
  bool get alwaysNeedsCompositing => _w.linie == null;
  @override
  bool get sizedByParent => true;
  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;
  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_w.linie case final linie?) return _deckend(context.canvas, offset, linie);
    kapseln = _jetzt();
    final frei = Path();
    for (final k in kapseln) {
      frei.addRSuperellipse(k);
    }
    for (final (hoch, oben) in [(_w.kopf, true), (_w.fuss, false)]) {
      if (hoch > 0) _rand(context, offset, hoch, oben, frei);
    }
    if (kapseln.isNotEmpty) {
      _filter(
          context,
          offset,
          frei,
          ui.ImageFilter.compose(
              outer: ColorFilter.matrix(unterGlas(_w.grund, dunkel: _w.dunkel)),
              inner: _weich(GlasRand.weichUnterGlas)));
    }
  }

  void _rand(PaintingContext context, Offset offset, double hoch, bool oben, Path frei) {
    // Von [von] bis [bis] Punkt vom Fensterrand weg. Neben der Seitenleiste ganz; ueber
    // und unter ihr ist nur der schmale Streifen am Rand frei.
    Path streifen(double von, double bis) {
      Rect r(double links, double rechts, double a, double b) => oben
          ? Rect.fromLTRB(links, a, rechts, b)
          : Rect.fromLTRB(links, size.height - b, rechts, size.height - a);
      final ab = _w.links == 0 ? 0.0 : _w.links - 10;
      final p = Path()..addRect(r(ab, size.width, von, bis));
      if (ab > 0 && von < 8) p.addRect(r(0, ab, von, 8));
      return Path.combine(PathOperation.difference, p, frei);
    }

    final ende = hoch + GlasRand.auslauf;
    // ZUM RAND HIN IMMER WEICHER, in kleinen Stufen: eine grosse saehe man als Schnitt durch
    // die Zeile, unter der sie anfaengt.
    var bis = ende;
    for (final weich in const [0.5, 1.1, 1.8, 2.6, 3.6, 4.8]) {
      _filter(context, offset, streifen(bis - 3, bis), _weich(weich));
      bis -= 3;
    }
    _filter(context, offset, streifen(0, bis), _weich(6));
    final r = offset & size;
    final (rand, innen) = oben
        ? (r.topCenter, r.topCenter + Offset(0, ende))
        : (r.bottomCenter, r.bottomCenter - Offset(0, ende));
    context.canvas.drawPath(
        streifen(0, ende).shift(offset),
        Paint()
          ..shader = ui.Gradient.linear(rand, innen,
              [_w.grund.withValues(alpha: GlasRand.amRand), _w.grund.withValues(alpha: 0)]));
  }

  static ui.ImageFilter _weich(double staerke) =>
      ui.ImageFilter.blur(sigmaX: staerke, sigmaY: staerke, tileMode: TileMode.mirror);

  void _filter(PaintingContext context, Offset offset, Path wo, ui.ImageFilter was) {
    context.pushClipPath(true, offset, wo.getBounds(), wo, (c, o) {
      c.pushLayer(
          BackdropFilterLayer(filter: was)..backdropKey = _gemeinsam, (_, _) {}, o);
    });
  }

  void _deckend(Canvas canvas, Offset offset, Color linie) {
    final r = offset & size;
    for (final (hoch, oben) in [(_w.kopf, true), (_w.fuss, false)]) {
      if (hoch == 0) continue;
      final y = oben ? r.top + hoch + 4 : r.bottom - hoch - 4;
      canvas
        ..drawRect(Rect.fromLTRB(r.left, oben ? r.top : y, r.right, oben ? y : r.bottom),
            Paint()..color = _w.grund)
        ..drawLine(
            Offset(r.left, y),
            Offset(r.right, y),
            Paint()
              ..color = linie
              ..strokeWidth = 1);
    }
  }
}
