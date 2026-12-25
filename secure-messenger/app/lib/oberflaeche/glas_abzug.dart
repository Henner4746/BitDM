// glas_abzug.dart — was unter einer Glasebene liegt, noch einmal auf eine eigene Leinwand
// gezeichnet. Gebraucht nur auf Skia (Windows, Linux, Browser): dort kann die Brechung den
// Hintergrund nicht selbst lesen (glas_eigen.dart).
//
// VON HAND DURCH DIE EBENEN, statt sie noch einmal in eine Szene zu haengen: im Browser merkt
// sich Flutter AN JEDER ZEICHNUNG, ob sie gerade zu sehen ist (canvaskit, `isCulled`). Steht
// sie zweimal im Bild, gilt die letzte Stelle fuer beide, und der Chat verschwindet.
//
// FERTIG SIND DIE EBENEN SCHON, wenn die Glasebene an die Reihe kommt: gezeichnet ist alles,
// und zusammengelegt wird von unten nach oben.
import 'package:flutter/rendering.dart';

/// Ob sich alles unter [ebene] zeichnen laesst. Fremde Ansichten (Karte, Video, HTML) stehen
/// nicht in Flutters Zeichnung und fehlten im Glas.
bool allesGezeichnet(Layer ebene) {
  for (Layer l = ebene; l.parent != null; l = l.parent!) {
    for (var v = l.previousSibling; v != null; v = v.previousSibling) {
      if (!v.supportsRasterization()) return false;
    }
  }
  return true;
}

/// Zeichnet auf [c], was unter [ebene] liegt, in Punkten des Fensters. Was ausserhalb von
/// dem liegt, worauf [c] gerade beschnitten ist, bleibt weg.
void maleDarunter(Canvas c, Layer ebene) {
  final weg = <Layer>[ebene];
  for (ContainerLayer? p = ebene.parent; p != null; p = p.parent) {
    weg.add(p);
  }
  c.save();
  // Auf jeder Stufe des Baums die Geschwister davor. Die Wurzel rechnet nur Punkte in
  // Bildpunkte um, das bleibt weg.
  for (var i = weg.length - 1; i > 0; i--) {
    final da = weg[i] as ContainerLayer, naechste = weg[i - 1];
    if (i < weg.length - 1) _verschiebe(c, da, naechste);
    for (var l = da.firstChild; l != null && l != naechste; l = l.nextSibling) {
      _male(c, l);
    }
  }
  c.restore();
}

void _verschiebe(Canvas c, ContainerLayer l, Layer kind) {
  final m = Matrix4.identity();
  l.applyTransform(kind, m);
  c.transform(m.storage);
}

void _kinder(Canvas c, ContainerLayer l) {
  for (var k = l.firstChild; k != null; k = k.nextSibling) {
    _male(c, k);
  }
}

void _male(Canvas c, Layer l) {
  if (l is PictureLayer) {
    // Schatten duerfen ueber den gemeldeten Rand hinausreichen.
    if (l.picture case final p? when c.getLocalClipBounds().overlaps(l.canvasBounds.inflate(24))) {
      c.drawPicture(p);
    }
    return;
  }
  if (l is! ContainerLayer || l.firstChild == null) return;
  c.save();
  switch (l) {
    case ClipRectLayer(clipRect: final r?):
      c.clipRect(r, doAntiAlias: l.clipBehavior != Clip.hardEdge);
    case ClipRRectLayer(clipRRect: final r?):
      c.clipRRect(r, doAntiAlias: l.clipBehavior != Clip.hardEdge);
    case ClipRSuperellipseLayer(clipRSuperellipse: final r?):
      c.clipRSuperellipse(r, doAntiAlias: l.clipBehavior != Clip.hardEdge);
    case ClipPathLayer(clipPath: final p?):
      c.clipPath(p, doAntiAlias: l.clipBehavior != Clip.hardEdge);
    default:
      _verschiebe(c, l, l.firstChild!);
  }
  final ebene = switch (l) {
    OpacityLayer(alpha: final a?) when a < 255 => Paint()..color = Color.fromARGB(a, 0, 0, 0),
    ImageFilterLayer(imageFilter: final f?) => Paint()..imageFilter = f,
    ColorFilterLayer(colorFilter: final f?) => Paint()..colorFilter = f,
    // Was darin mit dem Hintergrund rechnet (glas_rand.dart), rechnet hier mit nichts. Der
    // Weichzeichner selbst faellt weg.
    BackdropFilterLayer() || ShaderMaskLayer() => Paint(),
    _ => null,
  };
  if (ebene != null) c.saveLayer(null, ebene);
  _kinder(c, l);
  if (l case ShaderMaskLayer(shader: final s?, maskRect: final r?)) {
    c.drawRect(
        r,
        Paint()
          ..shader = s
          ..blendMode = l.blendMode ?? BlendMode.modulate);
  }
  if (ebene != null) c.restore();
  c.restore();
}
