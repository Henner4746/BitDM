// glas_kontrast.dart — was auf dem eigenen Glas aus einer Farbe darunter wird, und wie gut man
// Schrift darauf liest.
import 'dart:math' as math;

import 'package:bitdm/core/glas.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart';
import 'package:bitdm/oberflaeche/glas_eigen.dart';

double _l(double c) => c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
double hell(List<double> c) => 0.2126 * _l(c[0]) + 0.7152 * _l(c[1]) + 0.0722 * _l(c[2]);
double kontrast(List<double> a, List<double> b) {
  final x = hell(a), y = hell(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

List<double> ueber(double grau, double deckkraft, List<double> unten) =>
    [for (final u in unten) grau * deckkraft + u * (1 - deckkraft)];

/// Was auf einer einfarbigen Flaeche aus dem Glas wird, samt Schleier.
List<double> glas(GlasWerte v, List<double> c, {required bool brechend, required bool dunkel, required bool hand}) {
  final m = v.matrix(brechend: brechend);
  final nebel = [
    for (var z = 0; z < 3; z++)
      (m[z * 5] * c[0] + m[z * 5 + 1] * c[1] + m[z * 5 + 2] * c[2] + m[z * 5 + 4] / 255).clamp(0.0, 1.0)
  ];
  final g = brechend
      ? [for (var z = 0; z < 3; z++) nebel[z] * (1 - v.scharf) + c[z] * v.scharf]
      : nebel;
  return ueber(dunkel ? 0 : 1, farben(dunkel: dunkel, hand: hand).schleier.a, g);
}

/// Die Farben des Themas, wie sie in der App gelten.
AppleFarben farben({required bool dunkel, required bool hand}) {
  Glas.instanz.stand.value = GlasStand(moeglich: true, eigen: true, hand: hand, dunkel: dunkel);
  return AppleFarben(Glas.instanz.stand.value);
}

/// Der schlechteste Kontrast von [schrift] auf Glas, vor jeder der 27 reinen Farben.
double schlechtester(int schrift, {required bool dunkel, required bool hand}) {
  final v = GlasWerte.fuer(dunkel: dunkel, hand: hand);
  final deckt = (schrift >> 24 & 255) / 255;
  final rgb = [(schrift >> 16 & 255) / 255, (schrift >> 8 & 255) / 255, (schrift & 255) / 255];
  var wert = 99.0;
  for (final brechend in [true, false]) {
    for (var i = 0; i < 27; i++) {
      final c = [(i % 3) / 2, (i ~/ 3 % 3) / 2, (i ~/ 9) / 2];
      final g = glas(v, c, brechend: brechend, dunkel: dunkel, hand: hand);
      final wort = [for (var z = 0; z < 3; z++) rgb[z] * deckt + g[z] * (1 - deckt)];
      wert = math.min(wert, kontrast(wort, g));
    }
  }
  return wert;
}
