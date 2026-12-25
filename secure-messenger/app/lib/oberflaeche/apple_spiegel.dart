// apple_spiegel.dart — das Thema "Liquid Glass": ein Foto, unter die Seitenleiste
// verlaengert. Gespiegelt und ganz weich, wie Apples "Background Extension Effect".
//
// DAS WEICHE KOSTET NICHTS: gelesen wird das Foto nur vierundzwanzig Bildpunkte breit,
// und das Vergroessern verwischt es.
//
// AUF DER LEISTE STEHT KLEINE SCHRIFT, und die muss auch vor einem schwarzen oder
// weissen Foto 4,5 : 1 behalten. Deshalb kommt die Farbe an, die Helligkeit aber nur bis
// zu einer Grenze ([hellsteHelligkeit], [dunkelsteHelligkeit]). Wie viel davon hinter dem
// Glas uebrig bleibt, ist gemessen (docs/APPLE.md).

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/anhang/bild_masse.dart';
import '../core/glas.dart' show eigenesGlas;

/// Im Dunkeln wird es nicht heller, im Hellen nicht dunkler (relative Luminanz).
const hellsteHelligkeit = 0.033, dunkelsteHelligkeit = 0.27;

/// Macht aus den Bildpunkten eines Fotos seinen Widerschein auf [grund].
@visibleForTesting
Uint8List widerschein(Uint8List rgba,
    {required Color grund, required bool dunkel, bool enger = false}) {
  // UNTER EIGENEM GLAS ENGER: es hellt weniger auf als Apples, und eine Vorschau in der
  // Seitenleiste kam vor einem schwarzen Foto auf 4,2 : 1.
  final hellste = enger ? 0.027 : hellsteHelligkeit;
  final dunkelste = enger ? 0.34 : dunkelsteHelligkeit;
  double lin(double c) => c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  double hell(double r, double g, double b) => 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
  final aus = Uint8List(rgba.length);
  final g0 = [grund.r, grund.g, grund.b];
  for (var i = 0; i < rgba.length; i += 4) {
    final roh = [for (var k = 0; k < 3; k++) rgba[i + k] / 255];
    final grau = 0.2126 * roh[0] + 0.7152 * roh[1] + 0.0722 * roh[2];
    // Kraeftiger in der Farbe, und dann mit dem Grund gemischt.
    var c = [
      for (var k = 0; k < 3; k++)
        ((grau + (roh[k] - grau) * 1.35).clamp(0.0, 1.0)) * 0.62 + g0[k] * 0.38
    ];
    // Bis an die Grenze zum Grund hin, nicht zu Grau: der Farbton bleibt.
    bool geht(List<double> x) {
      final l = hell(x[0], x[1], x[2]);
      return dunkel ? l <= hellste : l >= dunkelste;
    }

    if (!geht(c)) {
      final ziel = dunkel ? 0.0 : 1.0;
      var lo = 0.0, hi = 1.0;
      List<double> bei(double m) => [for (final x in c) x + (ziel - x) * m];
      for (var s = 0; s < 8; s++) {
        final m = (lo + hi) / 2;
        geht(bei(m)) ? hi = m : lo = m;
      }
      c = bei(hi);
    }
    for (var k = 0; k < 3; k++) {
      aus[i + k] = (c[k] * 255).round();
    }
    aus[i + 3] = 255;
  }
  return aus;
}

/// [rgba] mit [r] Bildpunkten Luft ringsum, in die es auslaeuft. NEBEN DER LEISTE IST EIN
/// STREIFEN OHNE GLAS: dort endete das Spiegelbild sonst mit einer scharfen Kante.
@visibleForTesting
Uint8List mitAuslauf(Uint8List rgba, int w, int h, int r) {
  final b = w + 2 * r, aus = Uint8List(b * (h + 2 * r) * 4);
  for (var y = 0; y < h + 2 * r; y++) {
    for (var x = 0; x < b; x++) {
      final u = (x - r).clamp(0, w - 1), v = (y - r).clamp(0, h - 1);
      final weg = math.max((x - r - u).abs(), (y - r - v).abs());
      // Vormultipliziert, wie Flutter es erwartet.
      final deckt = 1 - weg / r;
      for (var k = 0; k < 4; k++) {
        aus[(y * b + x) * 4 + k] = (rgba[(v * w + u) * 4 + k] * deckt).round();
      }
    }
  }
  return aus;
}

/// Um [auslauf] Punkt groesser als das Foto, an jeder Seite.
class AppleSpiegel extends StatefulWidget {
  const AppleSpiegel(this.bild,
      {super.key, required this.foto, required this.grund, required this.dunkel});

  static const auslauf = 2 * _punkt;

  /// So gross ist einer der Bildpunkte, aus denen das Spiegelbild besteht.
  static const _punkt = 12.5;

  /// Das Foto, und wie gross es im Verlauf steht.
  final Uint8List bild;
  final Size foto;
  final Color grund;
  final bool dunkel;

  @override
  State<AppleSpiegel> createState() => _AppleSpiegelState();
}

class _AppleSpiegelState extends State<AppleSpiegel> {
  ui.Image? _da;

  @override
  void initState() {
    super.initState();
    unawaited(_lade());
  }

  @override
  void didUpdateWidget(AppleSpiegel alt) {
    super.didUpdateWidget(alt);
    if (!identical(alt.bild, widget.bild) || alt.dunkel != widget.dunkel || alt.grund != widget.grund) {
      unawaited(_lade());
    }
  }

  Future<void> _lade() async {
    final von = widget;
    // Wie in der Blase davor (geprueftes_bild.dart): was zu gross ist, wird nicht entpackt.
    if (!(BildMasse.lies(von.bild)?.zeigbar ?? false)) return;
    try {
      final w = (von.foto.width / AppleSpiegel._punkt).round();
      final h = (von.foto.height / AppleSpiegel._punkt).round();
      final codec = await ui.instantiateImageCodec(von.bild, targetWidth: w);
      final klein = await _ausschnitt((await codec.getNextFrame()).image, w, h);
      codec.dispose();
      final roh = await klein.toByteData();
      klein.dispose();
      if (roh == null || !mounted) return;
      final fertig = Completer<ui.Image>();
      ui.decodeImageFromPixels(
          mitAuslauf(
              widerschein(roh.buffer.asUint8List(),
                  grund: von.grund, dunkel: von.dunkel, enger: eigenesGlas),
              w, h, 2),
          w + 4, h + 4, ui.PixelFormat.rgba8888, fertig.complete);
      final neu = await fertig.future;
      if (!mounted || !identical(von.bild, widget.bild) || von.dunkel != widget.dunkel) {
        neu.dispose();
        return;
      }
      setState(() {
        _da?.dispose();
        _da = neu;
      });
    } catch (_) {
      // Unlesbar: dann steht das schon in der Blase selbst.
    }
  }

  /// Die Mitte von [bild] in diesem Mass, wie es in der Blase beschnitten ist.
  static Future<ui.Image> _ausschnitt(ui.Image bild, int w, int h) async {
    final r = ui.PictureRecorder();
    paintImage(
        canvas: Canvas(r),
        rect: Offset.zero & Size(w.toDouble(), h.toDouble()),
        image: bild,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium);
    final p = r.endRecording();
    final aus = await p.toImage(w, h);
    p.dispose();
    bild.dispose();
    return aus;
  }

  @override
  void dispose() {
    _da?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ExcludeSemantics(
          child: _da == null
              ? null
              : Transform.flip(
                  flipX: true,
                  child: RawImage(image: _da, fit: BoxFit.fill, filterQuality: FilterQuality.high),
                ),
        ),
      );
}
