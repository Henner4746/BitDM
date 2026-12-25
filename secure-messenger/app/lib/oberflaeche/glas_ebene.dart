// glas_ebene.dart — wo Apples Glas liegt. Die Gegenseite ist GlasEbene.swift, eine in
// macos/Runner und eine in ios/Runner, und nur das Thema "Liquid Glass" benutzt sie.
//
// DREI SCHICHTEN IM STACK: unten der Inhalt, darueber [GlasEbene] (die eine Ansicht
// aus AppKit oder UIKit), darueber alles, was auf dem Glas steht. [GlasForm] sagt, wo ein
// Stueck Glas liegen soll.
//
// GEFRAGT WIRD NACH JEDEM BILD, nicht beim Zeichnen: verschiebt Flutter nur eine
// Ebene (Rollen, Transform), zeichnet es das Kind nicht neu, und das Glas bliebe
// stehen. Eigene Bilder loest das keine aus.
//
// AM MAC OHNE DURCHSICHT (Bedienungshilfen) steht derselbe Baum da; dann zeichnet
// [GlasForm] selbst eine deckende Flaeche, und Glas entsteht keins. iOS macht sein Glas
// dann selbst deckend.
//
// AUF DEM IPHONE IST ZWEIERLEI ANDERS, beides mit Grund:
//
//  1. KEIN UiKitView, sondern eine eigene Flaeche mit eigener [Layer]. Flutter setzt auf
//     iOS den Rahmen einer Ansicht NUR, wenn sich ihre Werte geaendert haben
//     (FlutterPlatformViewsController.mm), am Mac bei jedem Bild. Swift erfuehre also nie,
//     mit welchem Bild die neuen Formen gelten. Deshalb wird die Ansicht genau dann um
//     1/64 Punkt flacher oder wieder hoeher, wenn sich eine Form geaendert hat.
//  2. DIE LAGEN ZAEHLEN VOM RAND DER EBENE, nicht vom Schirm: faehrt eine ganze Seite zur
//     Seite, bewegt Flutter die Ansicht mit, und die Formen darin stehen still. Jede Seite,
//     die sich einzeln bewegt, hat dafuer ihre eigene Ebene ([GlasSeite]).

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/glas.dart';
import 'glas_eigen.dart';
import 'glas_zeichen.dart' show maleGlasZeichen;

/// Die Formen einer Ebene: eine fuer das Fenster, und je eine fuer jedes Blatt und
/// jeden Dialog darueber.
class GlasFormen {
  GlasFormen([this.ebene = 'haupt']);

  /// Mit einem Namen, den es sonst nicht gibt.
  GlasFormen.blatt() : ebene = 'blatt-${_naechste++}';

  static int _naechste = 0;

  /// Zaehlt die Meldungen: der Mac wirft weg, was von einer juengeren ueberholt wurde
  /// (GlasKanal.formen).
  static int _nr = 0;

  final String ebene;
  final Set<_RenderGlas> _da = {};

  /// Eigenes Glas: Nebel, Brechung und weicher Rand lesen denselben Hintergrund.
  final int hintergrund = NummerFilterLayer.naechste();

  /// Meldet nach dem Bild, dass sich ein Stueck bewegt hat.
  final ValueNotifier<int> bewegt = ValueNotifier(0);

  /// Wo gerade Glas liegt, in Punkten des Fensters: die Seitenleiste ([hinten]) oder alles
  /// darueber. Erst nach dem Anordnen fragen.
  List<RSuperellipse> stuecke({required bool hinten}) => [
        for (final f in _da)
          if (f.attached && f.hasSize && !f.size.isEmpty && f.deckend == null &&
              f.rest['kante'] == null &&
              (f.rest['rang'] == 0) == hinten)
            RSuperellipse.fromRectAndRadius(f.lage, Radius.circular(f._rund(f.lage.size))),
      ];
  Map<String, Object?> _zuletzt = const {};

  /// Eigenes Glas: alle Stuecke, gezaehlt vom Rand von [zu], das hinterste zuerst. Wie
  /// [stuecke] erst nach dem Anordnen fragen.
  List<GlasStueck> lies(RenderObject zu) => [
        for (final f in _da)
          if (f.attached && f.hasSize && !f.size.isEmpty && f.deckend == null &&
              f.rest['kante'] == null)
            f.stueck(zu),
      ]..sort((a, b) => a.rang != b.rang ? a.rang - b.rang : a.nr - b.nr);

  static final Set<GlasFormen> _alle = {};
  static bool _horcht = false;

  /// iPhone: ob die Ansicht gerade um [_anstoss] flacher ist.
  bool _flacher = false;

  /// UNTER 1/500 PUNKT UEBERGEHT UIKit DIE AENDERUNG (gemessen: 1/1024 kommt nicht an,
  /// 1/256 schon).
  static const _anstoss = 1 / 64;

  /// Eine neue Ansicht weiss noch nichts: dann geht alles noch einmal hinaus.
  void _vergiss() => _zuletzt = const {};

  /// iPhone: laeuft am Ende jedes Bildes, wenn Flutter die Ebenen zusammenlegt. Gelegt ist
  /// dann alles, und die Nachricht an Swift geht VOR dem Bild hinaus. Gibt zurueck, um wie
  /// viel die Ansicht in diesem Bild flacher sein soll.
  double _siehHand(RenderObject ebeneDa) {
    final jetzt = <String, Object?>{
      for (final f in _da)
        if (f.attached && f.hasSize && !f.size.isEmpty) '${f.nr}': f.form(ebeneDa),
    };
    if (!_gleich(jetzt, _zuletzt)) {
      _zuletzt = jetzt;
      _flacher = !_flacher;
      SchedulerBinding.instance.addPostFrameCallback((_) => bewegt.value++);
      unawaited(Glas.instanz.ruf('formen', {'ebene': ebene, 'nr': ++_nr, 'formen': jetzt}));
    }
    return _flacher ? _anstoss : 0;
  }

  void _dazu(_RenderGlas f) {
    _da.add(f);
    if (appleHand) return;
    _alle.add(this);
    if (_horcht) return;
    _horcht = true;
    // Laeuft nach dem Zeichnen jedes Bildes, das ohnehin entsteht.
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      for (final g in _alle.toList()) {
        g._sieh();
      }
    });
  }

  void _weg(_RenderGlas f) {
    _da.remove(f);
    // Das letzte Bild mit dieser Form ist schon weg; das naechste meldet es.
    SchedulerBinding.instance.scheduleFrame();
  }

  void _sieh() {
    final jetzt = <String, Object?>{
      for (final f in _da)
        if (f.attached && f.hasSize && !f.size.isEmpty) '${f.nr}': f.form(),
    };
    if (_da.isEmpty) _alle.remove(this);
    if (_gleich(jetzt, _zuletzt)) return;
    _zuletzt = jetzt;
    SchedulerBinding.instance.addPostFrameCallback((_) => bewegt.value++);
    if (eigenesGlas) return; // Hier gibt es keine Gegenseite; der Rand horcht auf [bewegt].
    unawaited(Glas.instanz.ruf('formen', {'ebene': ebene, 'nr': ++_nr, 'formen': jetzt}));
  }

  static bool _gleich(Map<String, Object?> a, Map<String, Object?> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      final x = e.value! as Map<String, Object?>, y = b[e.key] as Map<String, Object?>?;
      if (y == null || x.length != y.length) return false;
      for (final k in x.entries) {
        final v = k.value, w = y[k.key];
        if (v is List<double> ? !(w is List<double> && listEquals(v, w)) : v != w) return false;
      }
    }
    return true;
  }
}

/// Die Ansicht aus AppKit oder UIKit. Im Stack NACH dem Inhalt, VOR allem, was auf dem Glas
/// steht. Fuer Flutter ist sie Luft: kein Klick, kein Fokus, nichts zum Vorlesen.
class GlasEbene extends StatelessWidget {
  const GlasEbene(this.formen, {super.key});

  final GlasFormen formen;

  @override
  Widget build(BuildContext context) => eigenesGlas
      ? EigeneGlasEbene(formen)
      : appleHand
      ? _HandEbene(formen, key: ValueKey('glas-${formen.ebene}'))
      // Im Widget-Test und vor macOS 26 gibt es die Gegenseite nicht.
      : defaultTargetPlatform != TargetPlatform.macOS || !Glas.instanz.stand.value.moeglich
          ? const SizedBox.expand()
          : ExcludeFocus(
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: AppKitView(
                    key: ValueKey('glas-${formen.ebene}'),
                    viewType: 'bitdm/glasebene',
                    creationParams: {'ebene': formen.ebene},
                    creationParamsCodec: const StandardMessageCodec(),
                    hitTestBehavior: PlatformViewHitTestBehavior.transparent,
                  ),
                ),
              ),
            );
}

/// Dasselbe auf dem iPhone: eine Ansicht aus UIKit in einer eigenen Flaeche.
class _HandEbene extends StatefulWidget {
  const _HandEbene(this.formen, {super.key});
  final GlasFormen formen;

  @override
  State<_HandEbene> createState() => _HandEbeneState();
}

class _HandEbeneState extends State<_HandEbene> {
  UiKitViewController? _ansicht;
  bool _weg = false;

  @override
  void initState() {
    super.initState();
    widget.formen._vergiss();
    if (Glas.instanz.stand.value.moeglich) unawaited(_hole());
  }

  Future<void> _hole() async {
    final a = await PlatformViewsService.initUiKitView(
      id: platformViewsRegistry.getNextPlatformViewId(),
      viewType: 'bitdm/glasebene',
      layoutDirection: TextDirection.ltr,
      creationParams: {'ebene': widget.formen.ebene},
      creationParamsCodec: const StandardMessageCodec(),
    );
    if (_weg) return unawaited(a.dispose());
    setState(() => _ansicht = a);
  }

  @override
  void dispose() {
    _weg = true;
    final a = _ansicht;
    // ERST NACH DEM BILD: das letzte mit der Ansicht liegt noch auf dem Schirm.
    if (a != null) SchedulerBinding.instance.addPostFrameCallback((_) => unawaited(a.dispose()));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (_ansicht) {
        null => const SizedBox.expand(),
        final a => _HandFlaeche(formen: widget.formen, id: a.id),
      };
}

class _HandFlaeche extends LeafRenderObjectWidget {
  const _HandFlaeche({required this.formen, required this.id});
  final GlasFormen formen;
  final int id;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHandEbene(formen, id);
}

class _RenderHandEbene extends RenderBox {
  _RenderHandEbene(this.formen, this.id);

  final GlasFormen formen;
  final int id;
  final _halt = LayerHandle<_HandLayer>();

  @override
  bool get sizedByParent => true;
  @override
  bool get alwaysNeedsCompositing => true;
  @override
  bool get isRepaintBoundary => true;
  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;
  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    context.addLayer((_halt.layer ??= _HandLayer(this))..flaeche = offset & size);
  }

  @override
  void dispose() {
    _halt.layer = null;
    super.dispose();
  }
}

/// Wird bei JEDEM Bild neu eingesetzt, nicht nur, wenn hier etwas neu gezeichnet ist.
class _HandLayer extends Layer {
  _HandLayer(this.render);

  final _RenderHandEbene render;
  Rect flaeche = Rect.zero;

  @override
  bool get alwaysNeedsAddToScene => true;
  @override
  bool supportsRasterization() => false;

  @override
  void addToScene(ui.SceneBuilder builder) {
    final flacher = render.attached ? render.formen._siehHand(render) : 0.0;
    builder.addPlatformView(render.id,
        offset: flaeche.topLeft, width: flaeche.width, height: flaeche.height - flacher);
  }

  @override
  bool findAnnotations<S extends Object>(AnnotationResult<S> result, Offset localPosition,
          {required bool onlyFirst}) =>
      false;
}

/// iPhone: eine Seite mit eigener Ebene. Was darin Glas ist, gehoert zu ihr, gleich, welche
/// Formen es selbst nennt.
class GlasSeite extends StatefulWidget {
  const GlasSeite({super.key, required this.child});
  final Widget child;

  static GlasFormen? von(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_GlasVon>()?.formen;

  /// Wie weit der Inhalt der Seite gerollt ist: danach richtet sich der kleine Titel.
  static ValueNotifier<double>? gerollt(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_GlasVon>()?.gerollt;

  @override
  State<GlasSeite> createState() => _GlasSeiteState();
}

class _GlasSeiteState extends State<GlasSeite> {
  final _formen = GlasFormen.blatt();
  final _gerollt = ValueNotifier(0.0);

  @override
  void dispose() {
    _gerollt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _GlasVon(formen: _formen, gerollt: _gerollt, child: widget.child);
}

class _GlasVon extends InheritedWidget {
  const _GlasVon({required this.formen, required this.gerollt, required super.child});
  final GlasFormen formen;
  final ValueNotifier<double> gerollt;

  @override
  bool updateShouldNotify(_GlasVon alt) => alt.formen != formen;
}

/// iPhone: die Ebene der [GlasSeite] darum.
class GlasEbeneHier extends StatelessWidget {
  const GlasEbeneHier({super.key});

  @override
  Widget build(BuildContext context) => GlasEbene(GlasSeite.von(context)!);
}

/// Ein Stueck Glas unter [child].
class GlasForm extends SingleChildRenderObjectWidget {
  const GlasForm({
    super.key,
    required this.formen,
    this.rundung,
    this.rang = 1,
    this.ton,
    this.lebendig = false,
    this.zeichen,
    this.zeichenGroesse = 15,
    this.zeichenGewicht = 0,
    this.zeichenFarbe,
    this.griff = false,
    this.buendig = false,
    this.deckend,
    this.linie,
    this.schleier,
    this.kante,
    this.blende = false,
    this.weg = false,
    this.sicht,
    this.dunkel,
    super.child,
  });

  final GlasFormen formen;

  /// Null: Kapsel.
  final double? rundung;

  /// Was weiter hinten liegt, hat die kleinere Zahl.
  final int rang;

  /// Faerbt das Glas.
  final Color? ton;

  /// Antwortet auf den Druck, wie Apples Knoepfe. [zeichen] liegt dann im Glas
  /// selbst, und Flutter zeichnet an der Stelle nichts.
  final bool lebendig;
  final String? zeichen;
  final double zeichenGroesse, zeichenGewicht;
  final Color? zeichenFarbe;

  /// Liegt in der Titelzone und will geklickt werden.
  final bool griff;

  /// Nur Mac: schliesst rechts buendig an den Inhalt an und wirft dorthin keinen Schatten.
  final bool buendig;

  /// Gesetzt: kein Glas, sondern diese Flaeche, mit [linie] als Rand.
  final Color? deckend, linie;

  /// Ein Hauch ueber dem Glas, unter der Schrift: Apples Material wird vor einem
  /// weissen Foto so hell, dass weisse Schrift darauf nicht mehr zu lesen ist.
  final Color? schleier;

  /// Nur iPhone: 'oben' oder 'unten'. Kein Glas, sondern Apples weicher Rand
  /// (`UIScrollEdgeEffect`). Am Mac macht ihn glas_rand.dart. 'grund': alles darunter weich und
  /// dunkler (`UIBlurEffect`, apple_halten.dart).
  final String? kante;

  /// Nur iPhone: das Glas entsteht weich, und mit [weg] vergeht es so.
  final bool blende, weg;

  /// Nur eigenes Glas: wie weit es da ist. Gelesen wird bei jedem Bild, gebaut dafuer nichts.
  final Animation<double>? sicht;

  /// Nur unter dem Finger: haelt das Glas hell oder dunkel fest, gleich, wie das iPhone steht. Auf
  /// einer schwarzen Seite (Kamera, Bild).
  final bool? dunkel;

  GlasFormen _wo(BuildContext context) =>
      (appleHand ? GlasSeite.von(context) : null) ?? formen;

  Map<String, Object?> get _rest => {
        'rang': rang,
        'ton': ton?.toARGB32(),
        'lebendig': lebendig,
        'griff': griff,
        if (buendig) 'buendig': true,
        'zeichen': zeichen,
        'zeichenGroesse': zeichenGroesse,
        'zeichenGewicht': zeichenGewicht,
        'zeichenFarbe': zeichenFarbe?.toARGB32(),
        'ohneGlas': deckend != null,
        if (appleHand) ...{
          'schleier': schleier?.toARGB32(),
          'kante': kante,
          'blende': blende,
          'weg': weg,
          'dunkelFest': dunkel,
        },
      };

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGlas(_wo(context), rundung, _rest, deckend, linie, schleier)
        ..eigen(sicht, eigenesGlas ? MediaQuery.devicePixelRatioOf(context) : 1);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    final r = renderObject as _RenderGlas, formen = _wo(context);
    if (r.formen != formen) {
      r.formen._weg(r);
      formen._dazu(r);
    }
    final rest = _rest;
    // Was bei Apple die Gegenseite malt (Ton, Zeichen), malt eigenes Glas selbst.
    if (eigenesGlas && !mapEquals(rest, r.rest)) r.markNeedsPaint();
    r
      ..formen = formen
      ..rest = rest
      ..eigen(sicht, eigenesGlas ? MediaQuery.devicePixelRatioOf(context) : 1)
      ..male(rundung, deckend, linie, schleier);
  }
}

class _RenderGlas extends RenderProxyBox {
  _RenderGlas(this.formen, this.rundung, this.rest, this.deckend, this.linie, this.schleier);

  static int _naechste = 0;
  final int nr = _naechste++;

  GlasFormen formen;
  double? rundung;
  Map<String, Object?> rest;
  Color? deckend, linie, schleier;
  // Nur eigenes Glas.
  Animation<double>? sicht;
  double _dichte = 1;

  void eigen(Animation<double>? s, double d) {
    if (s == sicht && d == _dichte) return;
    if (attached) {
      sicht?.removeListener(markNeedsPaint);
      s?.addListener(markNeedsPaint);
    }
    sicht = s;
    _dichte = d;
    markNeedsPaint();
  }

  GlasStueck stueck(RenderObject zu) {
    final l = MatrixUtils.transformRect(getTransformTo(zu), Offset.zero & size);
    return GlasStueck(
      nr: nr,
      lage: l,
      rund: _rund(size) * l.width / size.width,
      rang: rest['rang']! as int,
      ton: switch (rest['ton']) { final int f => Color(f), _ => null },
      sicht: sicht?.value ?? 1,
      dunkel: rest['dunkelFest'] as bool?,
      linse: (schleier?.a ?? 0) < 0.55,
    );
  }

  void male(double? r, Color? d, Color? l, Color? s) {
    if (r == rundung && d == deckend && l == linie && s == schleier) return;
    rundung = r;
    deckend = d;
    linie = l;
    schleier = s;
    markNeedsPaint();
  }

  double _rund(Size s) => rundung ?? s.shortestSide / 2;

  Rect get lage => MatrixUtils.transformRect(getTransformTo(null), Offset.zero & size);

  /// [zu]: gezaehlt vom Rand dieser Ebene statt vom Fenster.
  Map<String, Object?> form([RenderObject? zu]) {
    final l = zu == null
        ? lage
        : MatrixUtils.transformRect(getTransformTo(zu), Offset.zero & size);
    return {
      ...rest,
      // SO, WIE ES GERADE IST, nicht wie beim Bauen: ein offenes Blatt baut sich beim Wechsel
      // auf dunkel nicht von selbst neu.
      if (zu != null)
        'dunkel': rest['dunkelFest'] as bool? ?? Glas.instanz.stand.value.dunkel,
      'lage': <double>[l.left, l.top, l.width, l.height, _rund(l.size)],
    };
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    formen._dazu(this);
    if (!eigenesGlas) return;
    // Hell, dunkel und Kontrast gelten auch fuer ein Blatt, das sich nicht neu baut.
    Glas.instanz.stand.addListener(markNeedsPaint);
    sicht?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    formen._weg(this);
    Glas.instanz.stand.removeListener(markNeedsPaint);
    sicht?.removeListener(markNeedsPaint);
    super.detach();
  }

  /// EIGENES GLAS: Kante, Ton, Schleier und das Zeichen, das bei Apple im Glas selbst liegt.
  /// Den Inhalt darunter bricht die Ebene (glas_eigen.dart).
  void _maleEigen(Canvas canvas, Offset offset, GlasWerte w) {
    final da = sicht?.value ?? 1;
    if (da <= 0) return;
    final form = RSuperellipse.fromRectAndRadius(offset & size, Radius.circular(_rund(size)));
    maleKante(canvas, form,
        werte: w,
        dichte: _dichte,
        // Glas ohne Rundung reicht bis an den Rand des Fensters: dort gibt es keine Kante.
        nurFlaeche: _rund(size) == 0,
        ton: switch (rest['ton']) { final int f => Color(f), _ => null },
        sicht: da);
    if (schleier case final farbe? when farbe.a > 0) {
      canvas.drawRSuperellipse(form, Paint()..color = farbe.withValues(alpha: farbe.a * da));
    }
    if (rest['zeichen'] case final String name) {
      final farbe = Color(rest['zeichenFarbe'] as int? ?? 0xFF000000);
      maleGlasZeichen(canvas, (offset & size).center, name,
          groesse: rest['zeichenGroesse']! as double,
          gewicht: rest['zeichenGewicht']! as double,
          farbe: farbe.withValues(alpha: farbe.a * da));
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (eigenesGlas && deckend == null) {
      if (!size.isEmpty && rest['kante'] == null) {
        _maleEigen(context.canvas, offset, GlasWerte.hier(dunkel: rest['dunkelFest'] as bool?));
      }
    } else if (deckend case final farbe? when !size.isEmpty) {
      final flaeche = offset & size;
      final strich = Paint()
        ..color = linie ?? const Color(0x00000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      final form = RSuperellipse.fromRectAndRadius(flaeche, Radius.circular(_rund(size)));
      context.canvas
        ..drawRSuperellipse(form, Paint()..color = farbe)
        ..drawRSuperellipse(form.deflate(0.5), strich);
    } else if (schleier case final farbe? when !size.isEmpty && !appleHand) {
      context.canvas.drawRSuperellipse(
          RSuperellipse.fromRectAndRadius(offset & size, Radius.circular(_rund(size))),
          Paint()..color = farbe);
    }
    super.paint(context, offset);
  }
}
