// glas_ebene.dart — wo Apples Glas liegt. Die Gegenseite ist
// macos/Runner/GlasEbene.swift, und nur das Thema "Liquid Glass" benutzt es.
//
// DREI SCHICHTEN IM STACK: unten der Inhalt, darueber [GlasEbene] (die eine Ansicht
// aus AppKit), darueber alles, was auf dem Glas steht. [GlasForm] sagt, wo ein Stueck
// Glas liegen soll.
//
// GEFRAGT WIRD NACH JEDEM BILD, nicht beim Zeichnen: verschiebt Flutter nur eine
// Ebene (Rollen, Transform), zeichnet es das Kind nicht neu, und das Glas bliebe
// stehen. Eigene Bilder loest das keine aus.
//
// OHNE DURCHSICHT (Bedienungshilfen) steht derselbe Baum da; dann zeichnet
// [GlasForm] selbst eine deckende Flaeche, und Glas entsteht keins.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/glas.dart';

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

  /// Meldet nach dem Bild, dass sich ein Stueck bewegt hat.
  final ValueNotifier<int> bewegt = ValueNotifier(0);

  /// Die Stuecke, die ueber dem Inhalt schweben, in Punkten des Fensters. Erst nach dem
  /// Anordnen fragen.
  Iterable<RSuperellipse> get kapseln => [
        for (final f in _da)
          if (f.attached && f.hasSize && !f.size.isEmpty && f.schwebt)
            RSuperellipse.fromRectAndRadius(f.lage, Radius.circular(f._rund(f.lage.size))),
      ];
  Map<String, Object?> _zuletzt = const {};

  static final Set<GlasFormen> _alle = {};
  static bool _horcht = false;

  void _dazu(_RenderGlas f) {
    _da.add(f);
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

/// Die Ansicht aus AppKit. Im Stack NACH dem Inhalt, VOR allem, was auf dem Glas
/// steht. Fuer Flutter ist sie Luft: kein Klick, kein Fokus, nichts zum Vorlesen.
class GlasEbene extends StatelessWidget {
  const GlasEbene(this.formen, {super.key});

  final GlasFormen formen;

  @override
  Widget build(BuildContext context) =>
      // Im Widget-Test und vor macOS 26 gibt es die Gegenseite nicht.
      defaultTargetPlatform != TargetPlatform.macOS || !Glas.instanz.stand.value.moeglich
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
    this.deckend,
    this.linie,
    this.schleier,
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

  /// Gesetzt: kein Glas, sondern diese Flaeche, mit [linie] als Rand.
  final Color? deckend, linie;

  /// Ein Hauch ueber dem Glas, unter der Schrift: Apples Material wird vor einem
  /// weissen Foto so hell, dass weisse Schrift darauf nicht mehr zu lesen ist.
  final Color? schleier;

  Map<String, Object?> get _rest => {
        'rang': rang,
        'ton': ton?.toARGB32(),
        'lebendig': lebendig,
        'griff': griff,
        'zeichen': zeichen,
        'zeichenGroesse': zeichenGroesse,
        'zeichenGewicht': zeichenGewicht,
        'zeichenFarbe': zeichenFarbe?.toARGB32(),
        'ohneGlas': deckend != null,
      };

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGlas(formen, rundung, _rest, deckend, linie, schleier);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    final r = renderObject as _RenderGlas;
    if (r.formen != formen) {
      r.formen._weg(r);
      formen._dazu(r);
    }
    r
      ..formen = formen
      ..rest = _rest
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

  void male(double? r, Color? d, Color? l, Color? s) {
    if (r == rundung && d == deckend && l == linie && s == schleier) return;
    rundung = r;
    deckend = d;
    linie = l;
    schleier = s;
    markNeedsPaint();
  }

  double _rund(Size s) => rundung ?? s.shortestSide / 2;

  /// Aus Glas, und nicht die Seitenleiste.
  bool get schwebt => deckend == null && rest['rang'] != 0;

  Rect get lage => MatrixUtils.transformRect(getTransformTo(null), Offset.zero & size);

  Map<String, Object?> form() {
    final l = lage;
    return {
      ...rest,
      'lage': <double>[l.left, l.top, l.width, l.height, _rund(l.size)],
    };
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    formen._dazu(this);
  }

  @override
  void detach() {
    formen._weg(this);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (deckend case final farbe? when !size.isEmpty) {
      final flaeche = offset & size;
      final strich = Paint()
        ..color = linie ?? const Color(0x00000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      final form = RSuperellipse.fromRectAndRadius(flaeche, Radius.circular(_rund(size)));
      context.canvas
        ..drawRSuperellipse(form, Paint()..color = farbe)
        ..drawRSuperellipse(form.deflate(0.5), strich);
    } else if (schleier case final farbe? when !size.isEmpty) {
      context.canvas.drawRSuperellipse(
          RSuperellipse.fromRectAndRadius(offset & size, Radius.circular(_rund(size))),
          Paint()..color = farbe);
    }
    super.paint(context, offset);
  }
}
