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

import '../core/glas.dart' show eigenesGlas;
import 'glas_ebene.dart';
import 'glas_eigen.dart';
import 'glas_guete.dart';

class GlasRand extends LeafRenderObjectWidget {
  const GlasRand({
    super.key,
    required this.formen,
    required this.kopf,
    required this.fuss,
    required this.grund,
    required this.dunkel,
    this.linie,
    this.unterGlas = true,
    this.amRandHier = amRand,
    this.weichHier = weichDaneben,
  });

  /// Aus, wo der Rand UEBER dem Glas liegt (glas_eigen.dart): unter den Kapseln tut er dann
  /// gar nichts, dort ist er nur ausgespart.
  final bool unterGlas;

  /// Abweichend von [amRand] und [weichDaneben]: unter dem Finger blendet Apple weniger aus.
  /// Weichheit 0 heisst: nur ausblenden, ganz ohne Filter ([GlasStufe.flach]).
  final double amRandHier, weichHier;

  /// So weit reicht er ueber Kopf und Schreibzeile hinaus. Was in Ruhe darunter steht,
  /// haelt mehr Abstand.
  static const auslauf = 10.0;

  /// So viel vom Inhalt nimmt er am Fensterrand weg, und so viel unter einer Kapsel.
  static const amRand = 0.85, unterGlasHell = 0.36, unterGlasDunkel = 0.64;

  /// Um so viel kraeftiger sind die Farben dort: gedaempft wird die Helligkeit, nicht das
  /// Bunte.
  static const buntHell = 1.25, buntDunkel = 1.8;

  /// So weich ist er neben den Kapseln, und ueber so viele Punkte faengt es an. MEHR FRANST
  /// AUS: mit sechs Punkten liefen die Streifen eines Fotos ueber seine Kante hinaus, und um
  /// eine blaue Blase lag ein blauer Hof (25.12.2026).
  static const weichDaneben = 3.0, uebergang = 18.0;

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
/// was er nicht tut: UNTER DEN KAPSELN ist der Inhalt gedaempft und in der Mitte ein wenig
/// weich, damit man die Schrift auf dem Glas lesen kann. Um sie herum blendet er zum Grund
/// aus ([GlasSchwund]).
///
/// EIN RING AM RAND JEDER KAPSEL BLEIBT SCHARF. Dort sitzt Apples Linse: sie biegt, was
/// darunter liegt, und aus Nebel kann sie nichts biegen. Ganz verwischt faerbte das Glas nur
/// noch (Pruefung vom 25.12.2026).
class GlasWeich extends LeafRenderObjectWidget {
  const GlasWeich(this.formen,
      {super.key, required this.grund, required this.dunkel, this.an = true});

  /// So weich ist die Mitte, und so breit der scharfe Ring darum.
  static const staerke = 2.6, ring = 9.0;

  /// Wie [GlasRand.unterGlasHell] und seine Nachbarn. HELL OHNE ZUSAETZLICHE FARBE: mit mehr
  /// wurde aus dem Blau einer Blase im Glas ein Tuerkis.
  static const wegHell = 0.28, wegDunkel = 0.57, buntHell = 1.0, buntDunkel = 1.6;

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
    final farbe = ColorFilter.matrix(unterGlas(_w.grund,
        dunkel: _w.dunkel,
        weg: _w.dunkel ? GlasWeich.wegDunkel : GlasWeich.wegHell,
        bunt: _w.dunkel ? GlasWeich.buntDunkel : GlasWeich.buntHell));
    // Oben und unten fuer sich, wie in [RenderGlasRand.paint]. Erst die Mitte weich, dann
    // alles gedaempft.
    for (final oben in const [true, false]) {
      final hier = [
        for (final k in _da)
          if ((k.center.dy < size.height / 2) == oben) k,
      ];
      for (final (formen, filter) in [
        (
          [
            for (final k in hier)
              if (math.min(k.width, k.height) > 2 * GlasWeich.ring + 4) k.deflate(GlasWeich.ring),
          ],
          RenderGlasRand._weich(GlasWeich.staerke)
        ),
        (hier, farbe),
      ]) {
        final weg = Path();
        formen.forEach(weg.addRSuperellipse);
        final b = weg.getBounds();
        if (b.isEmpty) continue;
        context.pushClipPath(true, offset, b, weg,
            (c, o) => c.pushLayer(BackdropFilterLayer(filter: filter), (_, _) {}, o));
      }
    }
  }
}

/// iPhone: DER INHALT GEHT UNTER KOPF UND FUSS ZUM GRUND UEBER. Apples Rand verwischt, was
/// Flutter zeichnet, nimmt ihm aber kaum etwas: die schwarze Uhr stand auf einem dunklen
/// Foto, und neben dem kleinen Titel liefen Namen durch.
///
/// NEBEN DEN KAPSELN BLEIBT KEIN BUCHSTABE STEHEN: bis an ihre Kante ist fast alles weg, und
/// auf den Punkten davor geht es schnell. Unter ihnen ([formen]) ist es ausgespart, dort soll
/// das Glas etwas zu brechen haben.
///
/// Auf den Seiten ohne Chat ([gerollt] gesetzt) steht oben ein Titel OHNE EIGENES GLAS, wie in
/// Apples Apps. Darunter laeuft es laenger aus, im Dunkeln noch laenger: die weisse Karte mit
/// dem QR-Code riss sonst an einem schwarzen Balken ab. In Ruhe ist davon nichts zu sehen,
/// sonst laege es auf der grossen Ueberschrift.
class GlasSchwund extends CustomPainter {
  GlasSchwund({
    required this.grund,
    required this.kopf,
    required this.fuss,
    this.bogen = false,
    this.tastatur = 0,
    this.gerollt,
    this.deckend = false,
    this.dunkel = false,
    this.formen,
    this.wo,
  }) : super(repaint: Listenable.merge([gerollt, formen?.bewegt]));

  /// So viel deckt er hinter dem kleinen Titel, am Rand des Schirms und an der Kante der
  /// Kapseln. Von schwarzer Schrift auf Weiss bleiben bei 0,86 noch 1,4 : 1.
  static const hinterTitel = 0.95, amRand = 0.95, anKapsel = 0.86;

  final bool dunkel;

  /// Der Kopf eines Blatts ueber die ganze Hoehe (apple_bogen.dart).
  final bool bogen;

  /// Unter diesen Formen nicht; [wo] sagt, wo dieser Maler gerade liegt.
  final GlasFormen? formen;
  final RenderBox? Function()? wo;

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
  static List<(double, double)> oben(double kopf,
      {double? gerollt, bool dunkel = false, bool bogen = false}) {
    // Die letzten acht Punkt des Kopfs sind Luft unter den Kapseln, und so viel darunter
    // beginnt in Ruhe die erste Nachricht.
    if (gerollt == null) return [(0, amRand), (math.max(0, kopf - 8), anKapsel), (kopf + 8, 0)];
    final an = (gerollt / 20).clamp(0.0, 1.0);
    final lang = dunkel ? 1.6 : 1.0;
    // IM BLATT IST DIE KANTE OBEN SICHTBAR, und darunter sitzt der Griff: dort steht gar
    // nichts mehr. Bis unter die Knoepfe bleiben hoechstens 4 %, ihre Kante liegt acht Punkt
    // ueber dem Ende des Kopfs.
    if (bogen) {
      return [
        (0, an),
        (16, an),
        (kopf - 2, .96 * an),
        (kopf + 8, .6 * an),
        (kopf + 18 * lang, .22 * an),
        (kopf + 30 * lang, 0),
      ];
    }
    return [
      (0, .97 * an),
      (math.max(0, kopf - 12), hinterTitel * an),
      (kopf + 4 * lang, .66 * an),
      (kopf + 14 * lang, .24 * an),
      (kopf + 28 * lang, 0),
    ];
  }

  /// Dasselbe unten, gezaehlt vom unteren Rand (oder der Tastatur).
  @visibleForTesting
  static List<(double, double)> unten(double hoch) =>
      [(0, amRand), (math.max(0, hoch - 4), anKapsel), (hoch + 10, 0)];

  /// EIGENES GLAS OHNE APPLES WEICHZEICHNER: ohne ihn liessen sich fuenf Prozent Schrift hinter dem
  /// Titel noch lesen. Wo der Rand fast deckt, deckt er dort noch mehr.
  static List<(double, double)> _dichter(List<(double, double)> kurve) => !eigenesGlas
      ? kurve
      : [for (final (y, a) in kurve) (y, a >= anKapsel ? 1 - (1 - a) * 0.35 : a)];

  Path? _loecher() {
    final hier = wo?.call();
    if (formen == null || hier == null || !hier.attached) return null;
    final weg = -hier.localToGlobal(Offset.zero);
    final p = Path();
    for (final f in formen!.stuecke(hinten: false)) {
      p.addRSuperellipse(f.shift(weg));
    }
    return p;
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
    final loecher = _loecher();
    void band(double rand, double richtung, List<(double, double)> kurve) {
      final ende = kurve.last.$1;
      if (ende <= 0 || kurve.every((k) => k.$2 == 0)) return;
      final flaeche =
          Rect.fromLTRB(0, math.min(rand, rand + richtung * ende), size.width,
              math.max(rand, rand + richtung * ende));
      // EIGENES GLAS: beschnitten statt mit einer Zwischenebene, die auf dem Handy teurer ist als
      // der ganze Verlauf.
      final knapp = eigenesGlas && loecher != null;
      if (knapp) {
        canvas
          ..save()
          ..clipPath(Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(flaeche)
            ..addPath(loecher, Offset.zero));
      }
      final aus = !knapp && loecher != null && loecher.getBounds().overlaps(flaeche);
      if (aus) canvas.saveLayer(flaeche, Paint());
      canvas.drawRect(
          flaeche,
          Paint()
            ..shader = ui.Gradient.linear(
                Offset(0, rand),
                Offset(0, rand + richtung * ende),
                [for (final k in kurve) grund.withValues(alpha: k.$2)],
                [for (final k in kurve) k.$1 / ende]));
      if (knapp) canvas.restore();
      if (!aus) return;
      canvas
        ..drawPath(loecher, Paint()..blendMode = BlendMode.dstOut)
        ..restore();
    }

    band(0, 1, _dichter(oben(kopf, gerollt: gerollt?.value, dunkel: dunkel, bogen: bogen)));
    final hoch = fuss - tastatur;
    if (hoch > 0) band(size.height - tastatur, -1, _dichter(unten(hoch)));
  }

  @override
  bool shouldRepaint(GlasSchwund alt) =>
      alt.grund != grund || alt.kopf != kopf || alt.fuss != fuss || alt.tastatur != tastatur ||
      alt.gerollt != gerollt || alt.deckend != deckend || alt.dunkel != dunkel || alt.formen != formen;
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
    if (!_w.unterGlas) return;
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
    // WO NICHTS SCHWEBT, NUR AUSBLENDEN (Einstellungen neben der Seitenleiste): verwischt saehe
    // man einen Streifen Nebel ohne Grund.
    if (!kapseln.any((k) => k.outerRect.overlaps(flaeche))) {
      final r = flaeche.shift(offset);
      final (rand, innen) = oben ? (r.topCenter, r.bottomCenter) : (r.bottomCenter, r.topCenter);
      final frei = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(r);
      for (final l in _leiste) {
        frei.addRSuperellipse(l.shift(offset));
      }
      context.canvas
        ..save()
        ..clipPath(frei)
        ..drawRect(
            r,
            Paint()
              ..shader = ui.Gradient.linear(rand, innen,
                  [_w.grund.withValues(alpha: GlasRand.amRand), _w.grund.withValues(alpha: 0)]))
        ..restore();
      return;
    }
    // EIN FILTER FUER ALLES: in seiner eigenen Ebene bekommt das Verschwommene eine
    // Deckkraft und Loecher. Streifen mit wachsender Unschaerfe saehen fast gleich aus und
    // kosteten fast das Dreifache (nachgemessen).
    context.pushClipRect(true, offset, flaeche, (c, o) {
      final ebene = _w.unterGlas
          ? BackdropFilterLayer(filter: _weich(_w.weichHier))
          : _w.weichHier == 0
          ? OffsetLayer()
          : NummerFilterLayer(
              nummer: GlasGuete.teilen ? _w.formen.hintergrund : null,
              filter: _weich(ungleich(_w.weichHier, oben ? 0 : 1)));
      c.pushLayer(ebene, (c, o) {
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
        if (_w.weichHier == 0) c.canvas.saveLayer(r, Paint());
        c.canvas
          ..drawRect(
              r,
              Paint()
                ..blendMode = _w.weichHier == 0 ? BlendMode.src : BlendMode.srcATop
                ..shader = ui.Gradient.linear(rand, innen,
                    [_w.grund.withValues(alpha: _w.amRandHier), _w.grund.withValues(alpha: 0)]))
          ..drawRect(
              r,
              Paint()
                ..blendMode = BlendMode.dstIn
                ..shader = ui.Gradient.linear(rand, innen,
                    const [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)], [0, voll, 1]))
          ..drawPath(loecher, Paint()..blendMode = BlendMode.dstOut);
        if (_w.weichHier == 0) c.canvas.restore();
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
