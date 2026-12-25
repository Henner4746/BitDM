// glas_bewegung.dart — was Apples Glas von selbst tut und eigenes Glas (glas_eigen.dart)
// nachmachen muss: auf den Druck antworten, weich kommen und gehen, und alles unter einem
// Menue weich und dunkler machen.
//
// AUF MAC UND IPHONE GEBEN ALLE DREI IHR KIND ZURUECK UND SONST NICHTS.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart' show PaintingContextCallback;
import 'package:flutter/widgets.dart';

import '../bewegung.dart';
import '../core/glas.dart';

/// So hoch ist die Leiste mit den drei Knoepfen von Android, wo sie ueber dem Inhalt liegt.
/// DARUNTER LAEUFT ER ZUM GRUND AUS, sonst staenden sie mitten in einer Zeile. Der Strich fuer
/// die Wischgesten ist schmal, unter ihm darf Text stehen, wie auf dem iPhone.
double unterKnoepfen(BuildContext context) {
  if (!eigenesGlas) return 0;
  final mq = MediaQuery.of(context);
  final unten = mq.viewPadding.bottom;
  return unten > 32 && mq.viewInsets.bottom == 0 ? unten : 0;
}

/// Ein Knopf aus Glas wird unter dem Finger ein wenig groesser und federt zurueck.
class GlasDruck extends StatelessWidget {
  const GlasDruck({super.key, required this.druck, required this.child});
  final bool druck;
  final Widget child;

  @override
  Widget build(BuildContext context) => !eigenesGlas
      ? child
      : AnimatedScale(
          scale: druck && !Bewegung.aus(context) ? mass(1.06, 1.1) : 1,
          duration: Duration(milliseconds: druck ? 110 : 340),
          curve: druck ? Curves.easeOut : const Cubic(.3, 1.7, .5, 1),
          child: child);
}

/// Eine Seite, die gerade faehrt ([an]), als EIN Bild: verschoben wird dann nur noch das.
///
/// OHNE DAS rechnete jedes Glas darauf bei jedem Bild neu, und weil am Rand des Schirms jedes Mal
/// ein Stueck mehr herausragt, brauchte jedes eine neue, anders grosse Zwischenebene (gemessen
/// ueber 1 GB Grafikspeicher nach drei Seitenwechseln).
///
/// IM BROWSER NICHT: CanvasKit liest so ein Bild von der Grafikkarte zurueck und laedt es wieder
/// hinauf, das haengt laenger als die Bewegung selbst.
class GlasAbbild extends StatefulWidget {
  const GlasAbbild({super.key, required this.an, this.sicht, required this.child});
  final bool an;
  final Widget child;

  /// Blendet das Bild ein und aus, ohne die Zwischenebene, die [FadeTransition] braucht.
  final Animation<double>? sicht;

  @override
  State<GlasAbbild> createState() => _GlasAbbildState();
}

class _GlasAbbildState extends State<GlasAbbild> {
  late final _wann = SnapshotController(allowSnapshotting: widget.an);

  @override
  void didUpdateWidget(GlasAbbild alt) {
    super.didUpdateWidget(alt);
    _wann.allowSnapshotting = widget.an;
    // BEIM SCHLIESSEN IST ES JEDES MAL EINE ANDERE ([GlasTafel]). Mit der ersten blieb die Schrift
    // stehen, als ihr Glas schon weg war.
    _malt.sicht = widget.sicht ?? kAlwaysCompleteAnimation;
  }

  late final _malt = _Deckkraft(widget.sicht ?? kAlwaysCompleteAnimation);

  @override
  void dispose() {
    _wann.dispose();
    _malt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => kIsWeb || !eigenesGlas
      ? switch (widget.sicht) {
          null => widget.child,
          final s => FadeTransition(opacity: s, child: widget.child),
        }
      : SnapshotWidget(
          controller: _wann, mode: SnapshotMode.permissive, painter: _malt, child: widget.child);
}

class _Deckkraft extends SnapshotPainter {
  _Deckkraft(this._sicht) {
    _sicht.addListener(notifyListeners);
  }

  Animation<double> _sicht;
  Animation<double> get sicht => _sicht;
  set sicht(Animation<double> neu) {
    if (neu == _sicht) return;
    _sicht.removeListener(notifyListeners);
    _sicht = neu..addListener(notifyListeners);
    notifyListeners();
  }

  @override
  void paint(PaintingContext context, Offset offset, Size size, PaintingContextCallback painter) =>
      painter(context, offset);

  @override
  void paintSnapshot(PaintingContext context, Offset offset, Size size, ui.Image image,
          Size sourceSize, double pixelRatio) =>
      context.canvas.drawImageRect(
          image,
          Offset.zero & sourceSize,
          offset & size,
          Paint()
            ..color = Color.fromRGBO(0, 0, 0, sicht.value.clamp(0, 1))
            ..filterQuality = FilterQuality.low);

  @override
  void dispose() {
    sicht.removeListener(notifyListeners);
    super.dispose();
  }

  @override
  bool shouldRepaint(_Deckkraft alt) => alt.sicht != sicht;
}

/// Laesst Glas weich entstehen ([an]) und mit [weg] vergehen, wie [GlasForm.blende] auf dem
/// iPhone. [bau] bekommt, wie weit es da ist, oder null: dann ist es einfach da.
class GlasKommt extends StatefulWidget {
  const GlasKommt({super.key, required this.an, required this.weg, required this.bau});
  final bool an, weg;
  final Widget Function(Animation<double>? sicht) bau;

  @override
  State<GlasKommt> createState() => _GlasKommtState();
}

class _GlasKommtState extends State<GlasKommt> with SingleTickerProviderStateMixin {
  AnimationController? _da;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_da != null || !widget.an || !eigenesGlas) return;
    final da = _da = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 180),
        reverseDuration: const Duration(milliseconds: 160));
    Bewegung.aus(context) ? da.value = 1 : unawaited(da.forward());
  }

  @override
  void didUpdateWidget(GlasKommt alt) {
    super.didUpdateWidget(alt);
    if (alt.weg != widget.weg) unawaited(widget.weg ? _da?.reverse() : _da?.forward());
  }

  @override
  void dispose() {
    _da?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.bau(_da);
}

/// Sagt den Tafeln darin, wie weit sie da sind, wo keine Route darum liegt. EINE Opacity DARUM
/// GEHT NICHT: ihre Zwischenebene ist fuer das Glas ein leerer Hintergrund (glas_eigen.dart).
class GlasAuf extends InheritedWidget {
  const GlasAuf({super.key, required this.auf, required super.child});
  final Animation<double> auf;

  static Animation<double>? von(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlasAuf>()?.auf;

  @override
  bool updateShouldNotify(GlasAuf alt) => alt.auf != auf;
}

/// Ein Blatt, das in Home obenauf liegt (`scrim`), mit eigenem Glas: der Grund blendet, und das
/// Glas darin kommt ueber [GlasAuf].
class GlasUeberlager extends StatefulWidget {
  const GlasUeberlager({super.key, required this.grund, required this.zu, required this.child});
  final Color grund;
  final VoidCallback? zu;
  final Widget child;

  @override
  State<GlasUeberlager> createState() => _GlasUeberlagerState();
}

class _GlasUeberlagerState extends State<GlasUeberlager> with SingleTickerProviderStateMixin {
  late final _auf =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 160));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_auf.isDismissed) return;
    Bewegung.aus(context) ? _auf.value = 1 : unawaited(_auf.forward());
  }

  @override
  void dispose() {
    _auf.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: widget.zu,
            child: FadeTransition(opacity: _auf, child: ColoredBox(color: widget.grund))),
        GlasAuf(auf: _auf, child: widget.child),
      ]);
}

/// Unter dem Finger, beim Gedrueckthalten: alles darunter wird weich und dunkler, samt Kopf und
/// Glas der Seite. Auf dem iPhone macht das `UIBlurEffect` ([GlasGrund]). LIEGT UNTER DEM GLAS
/// DES MENUES, sonst machte es das auch weich.
class GlasNebelgrund extends StatelessWidget {
  const GlasNebelgrund({super.key, required this.auf, required this.dunkel, required this.weich});
  final Animation<double> auf;
  final bool dunkel;

  /// Aus, wo das Geraet keine Filter schafft (GlasStufe.flach).
  final bool weich;

  static final _filter = ui.ImageFilter.blur(sigmaX: 11, sigmaY: 11, tileMode: TileMode.mirror);

  /// DIE UNSCHAERFE BLEIBT GLEICH und blendet sich darueber: wuechse sie, waeren es bei jedem Bild
  /// anders grosse Zwischenbilder ueber den ganzen Schirm.
  @override
  Widget build(BuildContext context) {
    final maler = CustomPaint(
        size: Size.infinite, willChange: true, painter: _Nebelmaler(auf, dunkel: dunkel, weich: weich));
    return IgnorePointer(child: weich ? BackdropFilter(filter: _filter, child: maler) : maler);
  }
}

class _Nebelmaler extends CustomPainter {
  _Nebelmaler(this.auf, {required this.dunkel, required this.weich}) : super(repaint: auf);
  final Animation<double> auf;
  final bool dunkel, weich;

  @override
  void paint(Canvas canvas, Size size) {
    final w = Curves.easeOut.transform(auf.value.clamp(0.0, 1.0)), dicht = dunkel ? .42 : .2;
    final alles = Offset.zero & size;
    if (!weich) {
      canvas.drawRect(alles, Paint()..color = Color.fromRGBO(0, 0, 0, dicht * 1.3 * w));
      return;
    }
    canvas
      ..drawRect(alles, Paint()..color = Color.fromRGBO(0, 0, 0, dicht))
      ..drawRect(
          alles,
          Paint()
            ..blendMode = BlendMode.dstIn
            ..color = Color.fromRGBO(0, 0, 0, w));
  }

  @override
  bool shouldRepaint(_Nebelmaler alt) =>
      alt.auf != auf || alt.dunkel != dunkel || alt.weich != weich;
}
