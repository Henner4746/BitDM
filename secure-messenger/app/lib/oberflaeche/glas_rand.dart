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

import 'dart:math' as math;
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
    required this.grund,
    required this.dunkel,
    this.linie,
  });

  /// So weit reicht er ueber Kopf und Schreibzeile hinaus. Was in Ruhe darunter steht,
  /// haelt mehr Abstand.
  static const auslauf = 10.0;

  /// So viel vom Inhalt nimmt er am Fensterrand weg, und so viel unter einer Kapsel.
  static const amRand = 0.85, unterGlasHell = 0.36, unterGlasDunkel = 0.64;

  /// Um so viel kraeftiger sind die Farben dort: gedaempft wird die Helligkeit, nicht das
  /// Bunte.
  static const buntHell = 1.25, buntDunkel = 1.8;

  /// So weich ist er neben den Kapseln, und ueber so viele Punkte faengt es an.
  static const weichDaneben = 6.0, uebergang = 18.0;

  /// Unter einer Kapsel nur so weich, dass keine Buchstaben darin stehen. Die Formen eines
  /// Fotos bleiben.
  static const weichUnterGlas = 3.5;

  final GlasFormen formen;

  /// So hoch sind Kopf und Fuss; 0, wo keiner ist oder nichts darunter rollt.
  final double kopf, fuss;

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

/// Auf dem iPhone VERWISCHT Apple den Rand selbst (ios/Runner/GlasEbene.swift). Hier bleibt,
/// was er nicht tut: DIREKT UNTER DEN KAPSELN ist der Inhalt weich, so viel, dass keine
/// Buchstaben im Glas stehen, und so wenig, dass man ein Foto darin noch erkennt. Und er
/// blendet zum Grund aus ([GlasSchwund]).
class GlasWeich extends LeafRenderObjectWidget {
  const GlasWeich(this.formen,
      {super.key, required this.grund, required this.dunkel, this.an = true});

  /// Mehr als am Mac: die Schrift ist auf dem iPhone groesser, und ein Buchstabe
  /// verschwindet erst, wenn er breiter verwischt als seine Striche auseinanderliegen.
  static const staerke = 6.5;

  /// Wie [GlasRand.unterGlasHell] und seine Nachbarn, nur sanfter: einen Teil nimmt hier
  /// schon [GlasSchwund].
  static const wegHell = 0.12, wegDunkel = 0.42, buntHell = 1.45, buntDunkel = 2.0;

  final GlasFormen formen;
  final Color grund;
  final bool dunkel;

  /// Aus, wo iOS das Glas ohnehin deckend macht.
  final bool an;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWeich(this);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderWeich).w = this;
}

class _RenderWeich extends RenderBox {
  _RenderWeich(this._w);

  GlasWeich _w;
  List<RSuperellipse> _da = const [];

  set w(GlasWeich neu) {
    final alt = _w;
    _w = neu;
    if (alt.formen != neu.formen && attached) {
      alt.formen.bewegt.removeListener(_sieh);
      neu.formen.bewegt.addListener(_sieh);
    }
    if (alt.formen != neu.formen || alt.an != neu.an || alt.grund != neu.grund ||
        alt.dunkel != neu.dunkel) {
      markNeedsPaint();
    }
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
    if (hasSize && !listEquals(_jetzt(), _da)) markNeedsPaint();
  }

  /// Gezaehlt vom eigenen Rand: faehrt die Seite, bleibt alles, wo es ist.
  List<RSuperellipse> _jetzt() {
    if (!_w.an) return const [];
    final hier = -localToGlobal(Offset.zero);
    return [for (final f in _w.formen.stuecke(hinten: false)) f.shift(hier)];
  }

  @override
  bool get alwaysNeedsCompositing => true;
  @override
  bool get sizedByParent => true;
  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;
  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    _da = _jetzt();
    // Oben und unten fuer sich, wie in [RenderGlasRand.paint].
    for (final oben in const [true, false]) {
      final hier = Path();
      for (final k in _da) {
        if ((k.center.dy < size.height / 2) == oben) hier.addRSuperellipse(k);
      }
      final b = hier.getBounds();
      if (b.isEmpty) continue;
      context.pushClipPath(true, offset, b, hier, (c, o) {
        c.pushLayer(
            BackdropFilterLayer(
                filter: ui.ImageFilter.compose(
                    outer: ColorFilter.matrix(unterGlas(_w.grund,
                        dunkel: _w.dunkel,
                        weg: _w.dunkel ? GlasWeich.wegDunkel : GlasWeich.wegHell,
                        bunt: _w.dunkel ? GlasWeich.buntDunkel : GlasWeich.buntHell)),
                    inner: RenderGlasRand._weich(GlasWeich.staerke))),
            (_, _) {},
            o);
      });
    }
  }
}

/// iPhone: DER INHALT GEHT UNTER KOPF UND FUSS ZUM GRUND UEBER. Apples Rand verwischt, was
/// Flutter zeichnet, nimmt ihm aber kaum etwas: die schwarze Uhr stand auf einem dunklen
/// Foto, und neben dem kleinen Titel liefen Namen durch.
///
/// Im Chat dieselbe Gerade wie am Mac, von 85 Prozent am Rand auf nichts. Auf den anderen
/// Seiten ([gerollt] gesetzt) steht oben ein Titel OHNE EIGENES GLAS, wie in Apples Apps:
/// dort bleibt bis unter seine Zeile fast nichts uebrig, und danach geht es schnell. In
/// Ruhe ist davon nichts zu sehen, sonst laege es auf der grossen Ueberschrift.
class GlasSchwund extends CustomPainter {
  GlasSchwund({
    required this.grund,
    required this.kopf,
    required this.fuss,
    this.tastatur = 0,
    this.gerollt,
    this.deckend = false,
  }) : super(repaint: gerollt);

  /// So viel deckt er hinter dem kleinen Titel.
  static const hinterTitel = 0.95;

  final Color grund;

  /// So hoch sind Kopf und Fuss, der Fuss mit der Tastatur.
  final double kopf, fuss, tastatur;
  final ValueListenable<double>? gerollt;

  /// "Transparenz reduzieren": ein deckender Balken statt des Uebergangs. Die Haarlinie
  /// dazu zieht Apples Rand; er selbst bleibt durchscheinend, und die Uhr stand schwarz auf
  /// einem dunklen Foto.
  final bool deckend;

  /// Wie stark er bei [y] deckt, gezaehlt vom Rand des Schirms.
  @visibleForTesting
  static List<(double, double)> oben(double kopf, {double? gerollt}) {
    final ende = kopf + (gerollt == null ? GlasRand.auslauf : 16);
    if (gerollt == null) return [(0, GlasRand.amRand), (ende, 0)];
    final an = (gerollt / 20).clamp(0.0, 1.0);
    return [
      (0, .97 * an),
      (math.max(0, kopf - 16), hinterTitel * an),
      (kopf + 2, .42 * an),
      (ende, 0),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (deckend) {
      final farbe = Paint()..color = grund;
      if (gerollt == null || gerollt!.value > 0) {
        canvas.drawRect(Rect.fromLTWH(0, 0, size.width, kopf + 1), farbe);
      }
      if (fuss > 0) {
        canvas.drawRect(Rect.fromLTWH(0, size.height - fuss - 1, size.width, fuss + 1), farbe);
      }
      return;
    }
    void band(double rand, double richtung, List<(double, double)> kurve) {
      final ende = kurve.last.$1;
      if (ende <= 0 || kurve.every((k) => k.$2 == 0)) return;
      final flaeche =
          Rect.fromLTRB(0, math.min(rand, rand + richtung * ende), size.width,
              math.max(rand, rand + richtung * ende));
      canvas.drawRect(
          flaeche,
          Paint()
            ..shader = ui.Gradient.linear(
                Offset(0, rand),
                Offset(0, rand + richtung * ende),
                [for (final k in kurve) grund.withValues(alpha: k.$2)],
                [for (final k in kurve) k.$1 / ende]));
    }

    band(0, 1, oben(kopf, gerollt: gerollt?.value));
    final hoch = fuss - tastatur;
    if (hoch > 0) {
      band(size.height - tastatur, -1, [(0, GlasRand.amRand), (hoch + GlasRand.auslauf, 0)]);
    }
  }

  @override
  bool shouldRepaint(GlasSchwund alt) =>
      alt.grund != grund || alt.kopf != kopf || alt.fuss != fuss || alt.tastatur != tastatur ||
      alt.gerollt != gerollt || alt.deckend != deckend;
}

/// Was mit einem Bildpunkt unter einer Kapsel geschieht, als Farbmatrix.
@visibleForTesting
List<double> unterGlas(Color grund, {required bool dunkel, double? weg, double? bunt}) {
  weg ??= dunkel ? GlasRand.unterGlasDunkel : GlasRand.unterGlasHell;
  bunt ??= dunkel ? GlasRand.buntDunkel : GlasRand.buntHell;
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

  /// Unter welchen Kapseln zuletzt ausgespart wurde.
  @visibleForTesting
  List<RSuperellipse> kapseln = const [];
  List<RSuperellipse> _leiste = const [];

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
    if (_w.linie != null) return;
    final (k, l) = _jetzt();
    if (!listEquals(k, kapseln) || !listEquals(l, _leiste)) markNeedsPaint();
  }

  (List<RSuperellipse>, List<RSuperellipse>) _jetzt() {
    final hier = -localToGlobal(Offset.zero);
    final leiste = [for (final f in _w.formen.stuecke(hinten: true)) f.shift(hier)];
    return (
      [
        for (final f in _w.formen.stuecke(hinten: false))
          // Was auf der Seitenleiste liegt, hat keinen Inhalt unter sich.
          if (!leiste.any((l) => l.outerRect.contains(f.center + hier))) f.shift(hier),
      ],
      leiste
    );
  }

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
    final (k, l) = _jetzt();
    kapseln = k;
    _leiste = l;
    for (final (hoch, oben) in [(_w.kopf, true), (_w.fuss, false)]) {
      if (hoch > 0) _rand(context, offset, hoch, oben);
    }
    // OBEN UND UNTEN FUER SICH: sonst rechnete der Filter ueber die ganze Flaeche dazwischen.
    for (final oben in const [true, false]) {
      final hier = Path();
      for (final k in kapseln) {
        if ((k.center.dy < size.height / 2) == oben) hier.addRSuperellipse(k);
      }
      final b = hier.getBounds();
      if (b.isEmpty) continue;
      context.pushClipPath(true, offset, b, hier, (c, o) {
        c.pushLayer(
            BackdropFilterLayer(
                filter: ui.ImageFilter.compose(
                    outer: ColorFilter.matrix(unterGlas(_w.grund, dunkel: _w.dunkel)),
                    inner: _weich(GlasRand.weichUnterGlas))),
            (_, _) {},
            o);
      });
    }
  }

  void _rand(PaintingContext context, Offset offset, double hoch, bool oben) {
    final ende = hoch + GlasRand.auslauf;
    final flaeche = Rect.fromLTWH(0, oben ? 0 : size.height - ende, size.width, ende);
    // EIN FILTER FUER ALLES: in seiner eigenen Ebene bekommt das Verschwommene eine
    // Deckkraft und Loecher. Streifen mit wachsender Unschaerfe saehen fast gleich aus und
    // kosteten fast das Dreifache (nachgemessen).
    context.pushClipRect(true, offset, flaeche, (c, o) {
      c.pushLayer(BackdropFilterLayer(filter: _weich(GlasRand.weichDaneben)), (c, o) {
        // NICHT AUFHEBEN: was still steht, zeichnet Flutter sonst einmal in ein Bild fuer
        // sich, und was hier mit dem Verschwommenen darunter rechnet, rechnete mit nichts.
        c.setWillChangeHint();
        final r = flaeche.shift(o);
        final (rand, innen) =
            oben ? (r.topCenter, r.bottomCenter) : (r.bottomCenter, r.topCenter);
        final voll = math.max(0.0, 1 - GlasRand.uebergang / ende);
        final loecher = Path();
        // UNTER DER SEITENLEISTE NICHT, er naehme ihr die Farbe. Um sie herum schon.
        for (final k in [...kapseln, ..._leiste]) {
          if (k.outerRect.overlaps(flaeche)) loecher.addRSuperellipse(k.shift(o));
        }
        c.canvas
          ..drawRect(
              r,
              Paint()
                ..blendMode = BlendMode.srcATop
                ..shader = ui.Gradient.linear(rand, innen,
                    [_w.grund.withValues(alpha: GlasRand.amRand), _w.grund.withValues(alpha: 0)]))
          ..drawRect(
              r,
              Paint()
                ..blendMode = BlendMode.dstIn
                ..shader = ui.Gradient.linear(rand, innen,
                    const [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)], [0, voll, 1]))
          ..drawPath(loecher, Paint()..blendMode = BlendMode.dstOut);
      }, o);
    });
  }

  static ui.ImageFilter _weich(double staerke) =>
      ui.ImageFilter.blur(sigmaX: staerke, sigmaY: staerke, tileMode: TileMode.mirror);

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
