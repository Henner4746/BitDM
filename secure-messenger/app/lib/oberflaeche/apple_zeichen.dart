// apple_zeichen.dart — Zeichen aus SF Symbols, vom System gezeichnet. Nur fuer das Thema
// "Liquid Glass".
//
// DIE SCHRIFT VON SF SYMBOLS DARF NICHT IN DIE APP, das System zeichnet sie aber jedem
// Programm. GlasKanal.swift malt ein Zeichen in der Aufloesung des Schirms, weiss auf
// durchsichtig; Flutter gibt ihm hier die Farbe.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/widgets.dart';

import '../core/glas.dart';
import 'glas_zeichen.dart';
import 'systemschrift.dart' show handGrad;

typedef _Wunsch = ({String name, double groesse, double gewicht, double massstab});

/// Apples Schriftgewichte (NSFont.Weight).
abstract final class Gewicht {
  static const normal = 0.0, mittel = 0.23, halbfett = 0.3, fett = 0.4;
}

abstract final class _Lager {
  static final Map<_Wunsch, ui.Image?> da = {};
  static final Map<_Wunsch, Completer<void>> _offen = {};
  static bool _geplant = false;

  /// Alle Wuensche eines Bildes gehen zusammen hinaus.
  static Future<void> hole(_Wunsch w) {
    final schon = _offen[w];
    if (schon != null) return schon.future;
    final c = _offen[w] = Completer<void>();
    if (!_geplant) {
      _geplant = true;
      scheduleMicrotask(_schicke);
    }
    return c.future;
  }

  static Future<void> _schicke() async {
    _geplant = false;
    final jetzt = {..._offen};
    _offen.clear();
    final antwort = await Glas.instanz.ruf<List<Object?>>('zeichen', {
      'zeichen': [
        for (final w in jetzt.keys)
          {'name': w.name, 'groesse': w.groesse, 'gewicht': w.gewicht, 'massstab': w.massstab},
      ],
    });
    var i = 0;
    for (final MapEntry(key: w, value: c) in jetzt.entries) {
      final roh = antwort != null && i < antwort.length ? antwort[i] : null;
      i++;
      if (roh is Map && roh['punkte'] is Uint8List) {
        final fertig = Completer<ui.Image>();
        ui.decodeImageFromPixels(roh['punkte']! as Uint8List, roh['b']! as int, roh['h']! as int,
            ui.PixelFormat.rgba8888, fertig.complete);
        da[w] = await fertig.future;
      } else {
        // Kein Mac, oder ein Name, den dieses macOS nicht kennt.
        da[w] = null;
      }
      c.complete();
    }
  }
}

/// Ein Zeichen. Sagt der Vorlesefunktion nichts: den Namen traegt der Knopf.
class Zeichen extends StatefulWidget {
  const Zeichen(this.name,
      {super.key,
      this.groesse = 15,
      this.gewicht = Gewicht.normal,
      required Color this.farbe,
      this.genau = false});

  /// Das Zeichen von BitDM selbst, in seinen eigenen Farben, wie im Dock.
  const Zeichen.derApp({super.key, required this.groesse})
      : name = 'bitdm.app',
        gewicht = Gewicht.normal,
        genau = true,
        farbe = null;

  final String name;
  final double groesse, gewicht;

  /// [groesse] so, wie sie dasteht. Sonst waechst sie unter dem Finger mit der Schrift
  /// daneben ([handGrad]).
  final bool genau;

  /// Null: in seinen eigenen Farben.
  final Color? farbe;

  @override
  State<Zeichen> createState() => _ZeichenState();
}

class _ZeichenState extends State<Zeichen> {
  _Wunsch? _wunsch;

  double get _groesse => appleHand && !widget.genau ? handGrad(widget.groesse) : widget.groesse;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pruefe();
  }

  @override
  void didUpdateWidget(Zeichen alt) {
    super.didUpdateWidget(alt);
    _pruefe();
  }

  void _pruefe() {
    if (eigenesGlas) return; // Gemalt aus einer Schrift, da gibt es nichts zu holen.
    final w = _wunsch = (
      name: widget.name,
      groesse: _groesse,
      gewicht: widget.gewicht,
      massstab: MediaQuery.devicePixelRatioOf(context),
    );
    if (_Lager.da.containsKey(w)) return;
    unawaited(_Lager.hole(w).then((_) => mounted && _wunsch == w ? setState(() {}) : null));
  }

  @override
  Widget build(BuildContext context) {
    if (eigenesGlas) {
      return switch (widget.farbe) {
        null => GlasZeichen.derApp(groesse: widget.groesse),
        final f => GlasZeichen(widget.name,
            groesse: widget.groesse, gewicht: widget.gewicht, farbe: f, genau: widget.genau),
      };
    }
    final w = _wunsch!;
    final bild = _Lager.da[w];
    if (bild == null) return SizedBox.square(dimension: _groesse);
    final roh = RawImage(
        image: bild,
        scale: w.massstab,
        color: widget.farbe,
        filterQuality: FilterQuality.none);
    return appleHand ? _AmRaster(w.massstab, child: roh) : roh;
  }
}

/// Setzt ein Zeichen auf ganze Bildpunkte. MITTIG LIEGT ES OFT AUF EINEM HALBEN: dann
/// springt jede zweite Zeile, und schraege Striche werden zackig.
class _AmRaster extends SingleChildRenderObjectWidget {
  const _AmRaster(this.dichte, {super.child});
  final double dichte;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAmRaster(dichte);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderAmRaster).dichte = dichte;
}

class _RenderAmRaster extends RenderProxyBox {
  _RenderAmRaster(this.dichte);
  double dichte;

  @override
  void paint(PaintingContext context, Offset offset) {
    double ganz(double v) => (v * dichte).roundToDouble() / dichte;
    super.paint(context, Offset(ganz(offset.dx), ganz(offset.dy)));
  }
}
