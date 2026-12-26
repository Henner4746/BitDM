// apple_halten.dart — das Thema "Liquid Glass" auf dem iPhone: was beim Gedrueckthalten
// geschieht, gebaut wie Apples Kontextmenue.
//
// WAS MAN HAELT, BLEIBT STEHEN. Die Blase (oder die Zeile der Chatliste) hebt sich scharf ab,
// alles andere wird weich und dunkler, die Reaktionen liegen darueber und die Befehle
// darunter, an derselben Seite wie sie. Bis 25.12.2026 lag das Menue genau auf dem, wofuer es
// galt: "Blockieren" stand da, und man sah nicht mehr, wen.
//
// DAS WEICHE MACHT iOS, nicht Flutter: die Schrift im Kopf liegt in einer eigenen Flaeche
// ueber dem Glas, und ein Filter in Flutter erreichte sie nicht ([GlasForm.kante], 'grund').

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide showDialog;
import 'package:flutter/rendering.dart';

import '../bewegung.dart';
import '../core/glas.dart' show eigenesGlas;
import 'apple_stil.dart';
import 'apple_teile.dart';
import 'glas_bewegung.dart';
import 'glas_eigen.dart';
import 'glas_guete.dart';

/// Etwas, das man gedrueckt halten kann. [kennung] findet es wieder ([RenderAbzug.zu]).
class Abzug extends SingleChildRenderObjectWidget {
  const Abzug({super.key, required this.kennung, required super.child});

  final String kennung;

  /// In der Karte obenauf steht dieselbe Zeile noch einmal ([_Karte]). Gefunden werden soll
  /// weiter die in der Liste.
  String _fuer(BuildContext context) => _Karte.umgibt(context) ? '' : kennung;

  @override
  RenderAbzug createRenderObject(BuildContext context) => RenderAbzug(_fuer(context));

  @override
  void updateRenderObject(BuildContext context, RenderAbzug renderObject) =>
      renderObject.kennung = _fuer(context);
}

class RenderAbzug extends RenderRepaintBoundary {
  RenderAbzug(this._kennung);

  static final Map<String, RenderAbzug> _da = {};

  /// Das Stueck mit dieser Kennung, wenn es gerade zu sehen ist.
  static RenderAbzug? zu(String kennung) => switch (_da[kennung]) {
        final r? when r.attached && r.hasSize && !r.size.isEmpty => r,
        _ => null,
      };

  String _kennung;
  set kennung(String neu) {
    if (neu == _kennung) return;
    if (_da[_kennung] == this) _da.remove(_kennung);
    _kennung = neu;
    if (attached) _da[neu] = this;
  }

  /// Solange das Bild davon obenauf liegt, ist es an seiner Stelle weg.
  bool _verborgen = false;
  set verborgen(bool v) {
    if (v == _verborgen) return;
    _verborgen = v;
    if (attached) markNeedsPaint();
  }

  Rect get lage => MatrixUtils.transformRect(getTransformTo(null), Offset.zero & size);

  /// Ein Bild davon, ringsum [mehr] Punkt weiter: der Zipfel einer Blase reicht hinaus.
  ui.Image? bild(double dichte, double mehr) {
    final l = layer;
    return l is OffsetLayer
        ? l.toImageSync((Offset.zero & size).inflate(mehr), pixelRatio: dichte)
        : null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _da[_kennung] = this;
  }

  @override
  void detach() {
    if (_da[_kennung] == this) _da.remove(_kennung);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_verborgen) super.paint(context, offset);
  }
}

/// Zeigt [menue] zu [was]. False, wenn es davon kein Bild gibt; dann soll der Aufrufer es
/// anders zeigen.
///
/// [oben] steht darueber (die Reaktionen). [rechts]: an der rechten Kante ausgerichtet.
/// [karte]: eine Zeile der Liste. Sie bekommt einen eigenen Grund, weil sie selbst keinen hat,
/// und wird NEU GEBAUT statt als Bild gezeigt: neben dem Menue ist nur die halbe Breite, und
/// verkleinert waere sie nicht mehr zu lesen. [ansage] liest die Vorlesefunktion dafuer.
bool zeigeGehalten(
  BuildContext context, {
  required RenderAbzug? was,
  required Widget Function(BuildContext ctx, StateSetter neu) menue,
  Widget Function(BuildContext ctx, StateSetter neu)? oben,
  required bool rechts,
  required double breite,
  required String ansage,
  Widget Function()? karte,
}) {
  const mehr = 8.0;
  final bild = was?.bild(View.of(context).devicePixelRatio, karte == null ? mehr : 0);
  if (was == null || bild == null) return false;
  final lage = was.lage;
  showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.transparent,
    transitionDuration: Duration(milliseconds: Bewegung.aus(context) ? 1 : 300),
    transitionBuilder: (_, _, _, kind) => kind,
    pageBuilder: (_, auf, _) => _Gehalten(
      key: const ValueKey('maus-menue'),
      auf: auf,
      was: was,
      bild: bild,
      lage: lage,
      mehr: mehr,
      karte: karte,
      menue: menue,
      oben: oben,
      rechts: rechts,
      breite: breite,
      ansage: ansage,
    ),
  );
  return true;
}

class _Gehalten extends StatefulWidget {
  const _Gehalten({
    super.key,
    required this.auf,
    required this.was,
    required this.bild,
    required this.lage,
    required this.mehr,
    required this.karte,
    required this.menue,
    required this.oben,
    required this.rechts,
    required this.breite,
    required this.ansage,
  });

  final Animation<double> auf;
  final RenderAbzug was;
  final ui.Image bild;
  final Rect lage;
  final double mehr, breite;
  final Widget Function()? karte;
  final Widget Function(BuildContext ctx, StateSetter neu) menue;
  final Widget Function(BuildContext ctx, StateSetter neu)? oben;
  final bool rechts;
  final String ansage;

  @override
  State<_Gehalten> createState() => _GehaltenState();
}

class _GehaltenState extends State<_Gehalten> {
  late final _weg = CurvedAnimation(
      parent: widget.auf, curve: const Cubic(.2, .9, .3, 1), reverseCurve: Curves.easeInOutCubic);

  @override
  void initState() {
    super.initState();
    widget.was.verborgen = true;
    widget.auf.addStatusListener(_wiederDa);
  }

  /// MIT DEM LETZTEN BILD ist die Zeile darunter wieder da. Erst beim Abbauen waere sie ein
  /// Bild lang ganz weg.
  void _wiederDa(AnimationStatus s) {
    if (s == AnimationStatus.dismissed) widget.was.verborgen = false;
  }

  @override
  void dispose() {
    widget.auf.removeStatusListener(_wiederDa);
    _weg.dispose();
    widget.was.verborgen = false;
    widget.bild.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = AppleStil.fest(context);
    final mq = MediaQuery.of(context);
    final rand = EdgeInsets.fromLTRB(
        math.max(12, mq.viewPadding.left), mq.viewPadding.top + 6, math.max(12, mq.viewPadding.right),
        math.max(mq.viewPadding.bottom, mq.viewInsets.bottom) + 8);
    final breite = math.min(
        mq.size.width - rand.horizontal,
        widget.breite * (MediaQuery.textScalerOf(context).scale(17) / 17).clamp(1.0, 1.6));
    Widget tafel(double rundung, Widget kind, Alignment ecke) => ScaleTransition(
          alignment: ecke,
          scale: Tween(begin: Bewegung.aus(context) ? 1.0 : .55, end: 1.0).animate(_weg),
          child: GlasTafel(rundung: rundung, menue: true, auf: widget.auf, child: kind),
        );
    final karte = widget.karte;
    final blatt = GlasBlatt(
      child: MediaQuery.removePadding(
        context: context,
        removeTop: true, removeBottom: true, removeLeft: true, removeRight: true,
        child: StatefulBuilder(
          builder: (ctx, neu) => Stack(fit: StackFit.expand, children: [
            if (!eigenesGlas) IgnorePointer(child: GlasGrund(auf: widget.auf)),
            CustomMultiChildLayout(
              delegate: _Anordnung(
                  auf: _weg, lage: widget.lage, rand: rand, rechts: widget.rechts, karte: karte != null),
              children: [
                LayoutId(
                  id: _Teil.bild,
                  child: Semantics(
                    container: true,
                    label: widget.ansage,
                    child: karte == null
                        ? CustomPaint(painter: _Bild(widget.bild, widget.mehr, widget.lage.size))
                        : _Karte(grund: f.dunkel ? f.gruppe : f.grund, child: karte()),
                  ),
                ),
                if (widget.oben case final oben?)
                  LayoutId(
                    id: _Teil.oben,
                    child: tafel(26, oben(ctx, neu),
                        widget.rechts ? Alignment.bottomRight : Alignment.bottomLeft),
                  ),
                LayoutId(
                  id: _Teil.menue,
                  child: tafel(
                      28,
                      SizedBox(
                          width: breite,
                          child: RolltMitRand(
                              child: Padding(
                                  padding: const EdgeInsets.all(8), child: widget.menue(ctx, neu)))),
                      widget.rechts ? Alignment.topRight : Alignment.topLeft),
                ),
              ],
            ),
          ]),
        ),
      ),
    );
    if (!eigenesGlas) return blatt;
    return Stack(fit: StackFit.expand, children: [
      GlasNebelgrund(
          auf: widget.auf,
          dunkel: f.dunkel,
          weich: !GlasWerte.deckt && GlasGuete.stufe.value != GlasStufe.flach),
      blatt,
    ]);
  }
}

/// Eine Zeile der Liste als Karte, in Originalgroesse auf der Breite, die da ist.
class _Karte extends InheritedWidget {
  _Karte({required Color grund, required Widget child})
      : super(
            child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(22),
                child: Material(
                    color: grund,
                    child: IgnorePointer(child: ExcludeSemantics(child: child)))));

  static bool umgibt(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_Karte>() != null;

  @override
  bool updateShouldNotify(_Karte alt) => false;
}

/// Das Gehaltene, so gross, wie es angeordnet wird.
class _Bild extends CustomPainter {
  const _Bild(this.bild, this.mehr, this.ganz);

  final ui.Image bild;
  final double mehr;
  final Size ganz;

  @override
  void paint(Canvas canvas, Size size) {
    final massstab = size.width / ganz.width;
    canvas.drawImageRect(
        bild,
        Rect.fromLTWH(0, 0, bild.width.toDouble(), bild.height.toDouble()),
        (Offset.zero & size).inflate(mehr * massstab),
        Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_Bild alt) => alt.bild != bild;
}

enum _Teil { bild, oben, menue }

/// Wohin alles kommt. Was gehalten wird, bleibt, wo es war, und rueckt nur so weit, dass
/// Reaktionen und Befehle Platz haben. Reicht die Hoehe nicht, stehen die Befehle im Querformat
/// daneben, und hochkant rollen sie: dort ist daneben kein Platz.
class _Anordnung extends MultiChildLayoutDelegate {
  _Anordnung(
      {required this.auf, required this.lage, required this.rand, required this.rechts, required this.karte})
      : super(relayout: auf);

  final Animation<double> auf;
  final Rect lage;
  final EdgeInsets rand;
  final bool rechts, karte;

  static const _luft = 8.0;

  /// Kleiner wird etwas Langes nur bis hierhin, bevor die Befehle daneben ruecken.
  static const _mindestens = 64.0;

  /// So viel sieht man von den Befehlen immer: zwei und den Anfang des dritten.
  static const _menueMindestens = 120.0;

  @override
  void performLayout(Size size) {
    final platz = rand.deflateRect(Offset.zero & size);
    final lose = BoxConstraints.loose(platz.size);
    final o = hasChild(_Teil.oben) ? layoutChild(_Teil.oben, lose) : Size.zero;
    final obenHoch = o.isEmpty ? 0.0 : o.height + _luft;
    final hochkant = platz.width < 520;
    final wenigstens = karte ? lage.height : math.min(lage.height, _mindestens);
    final unterOben = math.max(0.0, platz.height - obenHoch - _luft);
    // HOCHKANT IST DANEBEN KEIN PLATZ, auch nicht fuer eine Blase: auf einem kleinen Handy stand
    // das ganze Menue links ausserhalb des Bildes. Quer darf es nur so breit werden, dass die
    // Reaktionen daneben passen.
    final m = layoutChild(
        _Teil.menue,
        hochkant
            ? lose.copyWith(
                maxHeight: math.max(unterOben - wenigstens, math.min(unterOben, _menueMindestens)))
            : lose.copyWith(maxWidth: math.max(platz.width / 3, platz.width - o.width - 12)));
    final frei = math.max(0.0, unterOben - m.height);
    final daneben = !hochkant && frei < wenigstens;
    // Eine Zeile reicht von Rand zu Rand; angehoben ist sie eine Karte mit Luft darum. SIE
    // WIRD SCHMALER, NICHT KLEINER: der Name bleibt so gross, wie er war.
    Size gross(double breit, double hoch) => karte
        ? Size(math.min(lage.width, breit), math.min(lage.height, hoch))
        : lage.size * [1.0, breit / lage.width, hoch / lage.height].reduce(math.min);
    final Rect ziel;
    if (!daneben) {
      final g = gross(platz.width, frei);
      ziel = _kante(platz, g,
          _zwischen(lage.top, platz.top + obenHoch, platz.bottom - m.height - _luft - g.height));
    } else {
      final g = gross(math.max(0.0, platz.width - m.width - 12), math.max(0.0, platz.height - obenHoch));
      final roh =
          _kante(platz, g, _zwischen(lage.top, platz.top + obenHoch, platz.bottom - g.height));
      // Steht die Blase nicht am Rand, rueckt sie so weit, dass die Befehle neben sie passen.
      final braucht = math.max(g.width, o.width) + 12 + m.width;
      ziel = roh.translate(
          rechts
              ? math.max(0.0, platz.left + braucht - roh.right)
              : math.min(0.0, platz.right - braucht - roh.left),
          0);
    }
    final t = auf.value;
    final jetzt = Rect.lerp(lage, ziel, t)!;
    layoutChild(_Teil.bild, BoxConstraints.tight(jetzt.size));
    positionChild(_Teil.bild, jetzt.topLeft);
    double quer(double breite) =>
        _zwischen(rechts ? ziel.right - breite : ziel.left, platz.left, platz.right - breite);
    if (!o.isEmpty) {
      positionChild(_Teil.oben, Offset(quer(o.width), ziel.top - _luft - o.height));
    }
    // Daneben heisst neben beidem: die Reaktionen sind oft breiter als die Blase.
    final block = math.max(ziel.width, o.width);
    positionChild(
        _Teil.menue,
        daneben
            ? Offset(rechts ? ziel.right - block - 12 - m.width : ziel.left + block + 12,
                _zwischen(ziel.top - obenHoch, platz.top, platz.bottom - m.height))
            : Offset(quer(m.width), ziel.bottom + _luft));
  }

  /// `clamp`, das auch gilt, wenn der Platz auf den Punkt genau oder gar nicht reicht.
  static double _zwischen(double x, double von, double bis) => x.clamp(von, math.max(von, bis));

  /// An der Seite, an der es stand.
  Rect _kante(Rect platz, Size g, double y) {
    final x = karte && g.width >= platz.width - 1
        ? platz.left
        : rechts
            ? math.min(lage.right, platz.right) - g.width
            : math.max(lage.left, platz.left);
    return Offset(x, y) & g;
  }

  @override
  bool shouldRelayout(_Anordnung alt) =>
      alt.lage != lage || alt.rand != rand || alt.rechts != rechts || alt.auf != auf;
}

/// Ein Menue, das rollt, wenn es nicht passt, und das man ihm ansieht: unten laeuft es dann
/// aus, statt glatt nach einer Zeile aufzuhoeren.
class RolltMitRand extends StatefulWidget {
  const RolltMitRand({super.key, required this.child});
  final Widget child;

  @override
  State<RolltMitRand> createState() => _RolltMitRandState();
}

class _RolltMitRandState extends State<RolltMitRand> {
  bool _davor = false, _danach = false;

  bool _sieh(ScrollMetrics m) {
    final davor = m.extentBefore > 1, danach = m.extentAfter > 1;
    if (davor != _davor || danach != _danach) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _davor = davor;
          _danach = danach;
        });
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _sieh(n.metrics),
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) => _sieh(n.metrics),
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) {
              final h = math.max(1.0, r.height), w = math.min(.4, 46 / h);
              return ui.Gradient.linear(r.topCenter, r.bottomCenter, [
                Color(_davor ? 0x00000000 : 0xFF000000), const Color(0xFF000000),
                const Color(0xFF000000), Color(_danach ? 0x10000000 : 0xFF000000),
              ], [0, w, 1 - w, 1]);
            },
            child: widget.child,
          ),
        ),
      );
}
