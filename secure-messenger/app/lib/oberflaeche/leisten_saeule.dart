// leisten_saeule.dart — was ueber der Schreibzeile steht, und was davon bleibt, wenn es eng wird.
//
// QUER UND MIT OFFENER TASTATUR SIND ZWISCHEN KOPF UND TASTEN KEINE HUNDERT PUNKT. Bis 25.12.2026
// wuchs der Stapel dann in den Kopf hinein, und "3 geplante Nachrichten" stand quer ueber dem
// Namen. Jetzt gibt nach, was man gerade am wenigsten braucht, und das Feld zuletzt.

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Stapelt [children]; das letzte ist die Schreibzeile und bleibt immer.
///
/// [rang] nennt fuer jedes davor, wie leicht es weicht, das kleinste zuletzt. Bis 0 bekommt es
/// seinen Platz vor der Schreibzeile und muss selbst rollen koennen, darueber erst danach.
class LeistenSaeule extends MultiChildRenderObjectWidget {
  const LeistenSaeule(
      {super.key, required this.rang, required this.zeile, required super.children})
      : assert(rang.length == children.length - 1);

  final List<int> rang;

  /// So hoch ist die Schreibzeile mit einer Zeile Text.
  final double zeile;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSaeule(rang, zeile);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderSaeule).setze(rang, zeile);
}

class _Lage extends ContainerBoxParentData<RenderBox> {}

class _RenderSaeule extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Lage>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Lage> {
  _RenderSaeule(this._rang, this._zeile);

  List<int> _rang;
  double _zeile;

  void setze(List<int> rang, double zeile) {
    _rang = rang;
    _zeile = zeile;
    markNeedsLayout();
  }

  /// Weniger als eine Zeile Text ist kein Hinweis mehr, sondern ein Strich.
  static const _kleinstes = 34.0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Lage) child.parentData = _Lage();
  }

  @override
  void performLayout() {
    final kinder = getChildrenAsList(), breite = constraints.maxWidth, zeile = kinder.last;
    var rest = constraints.maxHeight;
    void lege(RenderBox k, double platz) {
      k.layout(
          BoxConstraints(
              minWidth: breite, maxWidth: breite, maxHeight: platz < _kleinstes ? 0 : platz),
          parentUsesSize: true);
      rest -= k.size.height;
    }

    // BEI GLEICHEM RANG VON UNTEN NACH OBEN: was am Feld liegt, gehoert zu dem, was man schreibt.
    final reihe = [for (var i = 0; i < _rang.length; i++) i]
      ..sort((a, b) => _rang[a] == _rang[b] ? b - a : _rang[a] - _rang[b]);
    for (final i in reihe) {
      if (_rang[i] <= 0) lege(kinder[i], rest - _zeile);
    }
    // OHNE GRENZE, SOLANGE SIE PASST: mit einer fuellte ihr Kasten den ganzen Platz.
    final platz = math.max(rest, _zeile);
    final frei = BoxConstraints(minWidth: breite, maxWidth: breite);
    zeile.layout(frei, parentUsesSize: true);
    if (zeile.size.height > platz) {
      zeile.layout(frei.copyWith(maxHeight: platz), parentUsesSize: true);
    }
    rest -= zeile.size.height;
    for (final i in reihe) {
      if (_rang[i] > 0) lege(kinder[i], rest);
    }

    size = constraints.constrain(Size(breite, kinder.fold(0, (s, k) => s + k.size.height)));
    var unten = size.height;
    for (final k in kinder.reversed) {
      unten -= k.size.height;
      (k.parentData! as _Lage).offset = Offset(0, unten);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Die Teile der Chatseite in allen Themen ausser Glas.
enum ChatTeil { kopf, angeheftet, verlauf, fuss }

/// Verteilt die Hoehe der Chatseite: erst der Fuss mit dem Schreibfeld, dann der Kopf, dann was
/// angeheftet ist; der Verlauf bekommt den Rest.
class ChatSeite extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final breit = BoxConstraints(minWidth: size.width, maxWidth: size.width);
    final unten = layoutChild(ChatTeil.fuss, breit.copyWith(maxHeight: size.height)).height;
    positionChild(ChatTeil.fuss, Offset(0, size.height - unten));
    var y = 0.0;
    double rest() => math.max(0, size.height - unten - y);
    for (final teil in [ChatTeil.kopf, ChatTeil.angeheftet]) {
      final h = layoutChild(teil, breit.copyWith(maxHeight: rest())).height;
      positionChild(teil, Offset(0, y));
      y += h;
    }
    layoutChild(ChatTeil.verlauf, BoxConstraints.tight(Size(size.width, rest())));
    positionChild(ChatTeil.verlauf, Offset(0, y));
  }

  @override
  bool shouldRelayout(ChatSeite oldDelegate) => false;
}

/// Steht ganz da oder gar nicht: eine halbe Zeile sagt niemandem etwas.
class GanzOderGar extends SingleChildRenderObjectWidget {
  const GanzOderGar({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGanzOderGar();
}

class _RenderGanzOderGar extends RenderProxyBox {
  bool _weg = false;

  @override
  void performLayout() {
    final k = child!..layout(constraints.copyWith(maxHeight: double.infinity), parentUsesSize: true);
    final weg = k.size.height > constraints.maxHeight;
    size = weg ? Size(k.size.width, 0) : k.size;
    if (weg == _weg) return;
    _weg = weg;
    markNeedsSemanticsUpdate();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_weg) super.paint(context, offset);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      !_weg && super.hitTest(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (!_weg) super.visitChildrenForSemantics(visitor);
  }
}
