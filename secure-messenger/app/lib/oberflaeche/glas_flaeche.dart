// glas_flaeche.dart — wo die Oberflaeche dem Glas Platz laesst (nur Mac, nur
// wenn eingeschaltet; siehe core/glas.dart).
//
// EIN LOCH UND EIN SCHLEIER. [GlasFlaeche] stanzt ein abgerundetes Fenster in
// alles, was Flutter darunter gezeichnet hat; dahinter liegt das echte Glas von
// macOS an genau derselben Stelle. Darueber kommt ein Schleier in der
// Grundfarbe des Themas, erst darauf der Inhalt.
//
// WARUM DER SCHLEIER. Was hinter dem Fenster liegt, weiss BitDM nicht: ein
// weisses Dokument, ein buntes Foto. Der Schleier laesst davon nur so viel
// durch, dass Schrift immer mindestens 4,5 : 1 hat, AUCH WENN DAHINTER REINES
// WEISS ODER SCHWARZ LIEGT. Gerechnet ist es ohne die Abdunklung, die das Glas
// selbst mitbringt, also zur sicheren Seite. test/oberflaeche/glas_test.dart
// rechnet es fuer jedes Thema nach.

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../core/glas.dart';
import '../data.dart';
import 'lesbar.dart';

/// Wie viel der Schleier zudeckt.
const double glasDeckung = 0.70;

/// So sieht der Grund unter Schrift im schlimmsten Fall aus: Schleier auf
/// Weiss, Schleier auf Schwarz.
List<Color> glasGruende(Color grund) => [
      for (final hinten in const [Color(0xFFFFFFFF), Color(0xFF000000)])
        Color.alphaBlend(grund.withValues(alpha: glasDeckung), hinten),
    ];

/// [p] mit Schrift, die auch auf dem Glas ueberall [mindestKontrast] hat.
/// Alles andere bleibt: Kaesten, Felder und Knoepfe mit eigener Farbe stehen
/// auf dem Glas genauso wie sonst.
Pal glasPalette(Pal p) {
  final gruende = [...glasGruende(p.bg), p.surf, p.surf2];
  Color auf(Color c) => hebeAn(c, gruende, mindestKontrast);
  return Pal(
    shell: p.shell,
    bg: p.bg,
    surf: p.surf,
    surf2: p.surf2,
    navbg: p.navbg,
    ink: auf(p.ink),
    muted: auf(p.muted),
    dim: auf(p.dim),
    line: hebeAn(p.line, glasGruende(p.bg), 1.6),
    lineSoft: p.lineSoft,
    accent: p.accent,
    accLight: auf(p.accLight),
    wash: p.wash,
    tint: p.tint,
    tintLine: p.tintLine,
    tintInk: p.tintInk,
    scrim: p.scrim,
    onAcc: p.onAcc,
    accHover: p.accHover,
  );
}

/// Ein Fenster zum Glas, mit [child] darauf.
///
/// MIT [aktiv] FALSE STEHT SIE DA UND TUT NICHTS. Am Mac liegt sie deshalb immer
/// um Kopf- und Eingabezeile: kaeme sie erst beim Einschalten dazwischen, baute
/// Flutter das Eingabefeld neu, und wer gerade tippte, tippte ins Leere.
class GlasFlaeche extends StatelessWidget {
  const GlasFlaeche({
    super.key,
    this.aktiv = true,
    required this.id,
    required this.grund,
    required this.child,
    this.rundung = 16,
    this.glas,
  });

  final bool aktiv;

  /// Unter diesem Namen kennt der Mac die Flaeche.
  final String id;

  /// Die Grundfarbe des Themas, fuer den Schleier.
  final Color grund;
  final double rundung;
  final Widget child;

  /// Nur fuer Tests.
  final Glas? glas;

  @override
  Widget build(BuildContext context) => _Stanze(
        aktiv: aktiv,
        id: id,
        grund: grund,
        rundung: rundung,
        glas: glas ?? Glas.instanz,
        // Eine Liste, die unter der Rundung durchlaeuft, soll dort enden.
        child: ClipRRect(
            clipBehavior: aktiv ? Clip.antiAlias : Clip.none,
            borderRadius: BorderRadius.circular(rundung),
            child: child),
      );
}

class _Stanze extends SingleChildRenderObjectWidget {
  const _Stanze({
    required this.aktiv,
    required this.id,
    required this.grund,
    required this.rundung,
    required this.glas,
    super.child,
  });

  final bool aktiv;
  final String id;
  final Color grund;
  final double rundung;
  final Glas glas;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderStanze(aktiv, id, grund, rundung, glas);

  @override
  void updateRenderObject(BuildContext context, _RenderStanze renderObject) {
    renderObject
      ..aktiv = aktiv
      ..id = id
      ..grund = grund
      ..rundung = rundung
      ..glas = glas;
  }
}

class _RenderStanze extends RenderProxyBox {
  _RenderStanze(this._aktiv, this._id, this._grund, this._rundung, this._glas);

  bool _aktiv;
  set aktiv(bool v) {
    if (v == _aktiv) return;
    _aktiv = v;
    if (!v) _glas.vergiss(_id);
    markNeedsPaint();
  }

  String _id;
  set id(String v) {
    if (v == _id) return;
    _glas.vergiss(_id);
    _id = v;
    markNeedsPaint();
  }

  Color _grund;
  set grund(Color v) {
    if (v == _grund) return;
    _grund = v;
    markNeedsPaint();
  }

  double _rundung;
  set rundung(double v) {
    if (v == _rundung) return;
    _rundung = v;
    markNeedsPaint();
  }

  Glas _glas;
  set glas(Glas v) => _glas = v;

  @override
  void detach() {
    _glas.vergiss(_id);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_aktiv) {
      super.paint(context, offset);
      return;
    }
    // GEMELDET WIRD BEIM ZEICHNEN: erst hier steht die Lage fest, und jede
    // Verschiebung fuehrt hierher.
    _glas.melde(_id, localToGlobal(Offset.zero) & size, _rundung);
    final form = RRect.fromRectAndRadius(offset & size, Radius.circular(_rundung));
    context.canvas
      ..drawRRect(form, Paint()..blendMode = BlendMode.clear)
      ..drawRRect(form, Paint()..color = _grund.withValues(alpha: glasDeckung));
    super.paint(context, offset);
  }
}
