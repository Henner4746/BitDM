// m3_schwarz.dart — das Thema "Material": Seiten, die ganz aus dem Kamerabild bestehen.
//
// EINE EIGENE DATEI wie m3_teile.dart: Scanner und Kamera sind eigene Seiten ausserhalb von Home.
//
// IMMER DUNKEL, auch im hellen Thema: gegen das Bild einer Kamera liest man helle Schrift auf
// dunklen Flaechen in jedem Licht, und so machen es die Kameras auf Android auch.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import 'm3_stil.dart';
import 'm3_teile.dart';

/// Die Farben dort, ganz gleich, welches Thema sonst gilt: das dunkle Farbschema dazu.
final _dunkel = M3Farben(m3Dunkel);

/// Eine Flaeche ueber dem Kamerabild.
const m3UeberBild = Color(0xB3141218);

class M3Schwarz extends StatelessWidget {
  const M3Schwarz({
    super.key,
    required this.schliessen,
    required this.child,
    this.zuKey,
    this.titel,
    this.unten,
  });

  /// Wie der Knopf zum Schliessen vorgelesen wird.
  final String schliessen;
  final Key? zuKey;
  final String? titel;
  final Widget? unten;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: M3Stil(
          farben: _dunkel,
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Stack(fit: StackFit.expand, children: [
              child,
              SafeArea(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 64),
                    child: Row(children: [
                      const SizedBox(width: 8),
                      M3Symbolknopf('xmark', schliessen, () => Navigator.of(context).pop(),
                          key: zuKey, grund: m3UeberBild, farbe: Colors.white),
                      const SizedBox(width: 12),
                      if (titel case final t?)
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: MediaQuery.withClampedTextScaling(
                              maxScaleFactor: 1.35,
                              child: Text(t,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: M3Schrift.titelGross(Colors.white).copyWith(
                                      shadows: const [Shadow(color: Color(0x99000000), blurRadius: 6)])),
                            ),
                          ),
                        ),
                      const SizedBox(width: 16),
                    ]),
                  ),
                  const Spacer(),
                  if (unten case final u?) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), child: u),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// Ein Satz auf einer Kapsel ueber dem Bild.
class M3BildSatz extends StatelessWidget {
  const M3BildSatz(this.text, {super.key, this.warnend = false});
  final String text;
  final bool warnend;

  @override
  Widget build(BuildContext context) {
    final s = _dunkel.s;
    return Center(
      heightFactor: 1,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
            color: warnend ? s.errorContainer : m3UeberBild, borderRadius: BorderRadius.circular(24)),
        child: Text(text,
            textAlign: TextAlign.center,
            style: M3Schrift.textMittel(warnend ? s.onErrorContainer : Colors.white)),
      ),
    );
  }
}

/// Statt des Bilds: es laedt, oder es gibt keine Kamera, und was man stattdessen tut.
class M3OhneBild extends StatelessWidget {
  const M3OhneBild({super.key, this.text});

  /// Null: es laedt noch.
  final String? text;

  @override
  Widget build(BuildContext context) {
    final s = _dunkel.s;
    return SafeArea(
      child: Center(
        child: text == null
            ? M3Ladeanzeige(groesse: 48, farbe: s.primary)
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(32, 72, 32, 32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ExcludeSemantics(
                    child: M3Keks(
                        groesse: 96,
                        farbe: s.secondaryContainer,
                        child: M3Zeichen('camera', kasten: 40, farbe: s.onSecondaryContainer)),
                  ),
                  const SizedBox(height: 24),
                  Semantics(
                    liveRegion: true,
                    child: Text(text!,
                        textAlign: TextAlign.center, style: M3Schrift.textGross(s.onSurface)),
                  ),
                ]),
              ),
      ),
    );
  }
}

/// Vier Ecken um die Stelle, an der der Code liegen soll, und ringsum dunkler.
class M3Suchrahmen extends StatelessWidget {
  const M3Suchrahmen({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(painter: _SuchMaler(_dunkel.s.primary), child: const SizedBox.expand()),
      );
}

class _SuchMaler extends CustomPainter {
  const _SuchMaler(this.farbe);
  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) {
    // Quer kleiner: sonst laege der Satz unten auf dem Rahmen.
    final kante = (size.shortestSide * (size.width > size.height ? .52 : .68)).clamp(120.0, 300.0);
    final feld = RRect.fromRectAndRadius(
        Rect.fromCenter(center: size.center(Offset.zero), width: kante, height: kante),
        const Radius.circular(M3Ecke.sehrGross));
    canvas.drawPath(
        Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), Path()..addRRect(feld)),
        Paint()..color = const Color(0x66000000));
    final stift = Paint()
      ..color = farbe
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    // Nur die Ecken: der ganze Umriss, durch vier Fenster gesehen.
    final weit = kante * .3;
    final b = feld.outerRect;
    for (final (x, y) in [(b.left, b.top), (b.right - weit, b.top), (b.left, b.bottom - weit), (b.right - weit, b.bottom - weit)]) {
      canvas
        ..save()
        ..clipRect(Rect.fromLTWH(x, y, weit, weit).inflate(4))
        ..drawRRect(feld, stift)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_SuchMaler alt) => alt.farbe != farbe;
}
