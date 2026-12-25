// glas_zeichen.dart — die Zeichen des Themas "Glas" ausserhalb von Mac und iPhone.
//
// SF SYMBOLS DUERFEN DORT NICHT HIN, auch nicht nachgezeichnet. Die Formen kommen aus
// Phosphor Icons (MIT), als Schrift geschnitten von tool/schrift/glas_zeichen.py. Die
// Namen sind die, unter denen das Thema seine Zeichen ueberall nennt, und jedes nimmt
// genau so viel Platz ein wie am Mac: es verrutscht nichts.

import 'package:flutter/widgets.dart';

import '../core/glas.dart' show appleHand;
import 'glas_schrift.dart' show glasSymbole;
import 'glas_zeichen_tafel.dart';
import 'systemschrift.dart' show handGrad;

/// Das Bild zu einem Zeichen: Schriftzeichen und Groesse in Punkt, oder null, wenn es den
/// Namen nicht gibt. [gewicht] wie `Gewicht` in apple_zeichen.dart (0 bis 0,4).
({String text, Size groesse})? glasZeichenbild(String name, double groesse, double gewicht) {
  final eintrag = glasZeichenTafel[name];
  if (eintrag == null) return null;
  final (code, masse) = eintrag;
  final w = gewicht < 0.12 ? 0 : gewicht < 0.265 ? 1 : gewicht < 0.35 ? 2 : 3;
  // AppKit rundet das Bild auf ganze Punkte.
  double ganz(double em) => (em * groesse).roundToDouble().clamp(1, double.infinity);
  return (
    text: String.fromCharCode(code + w),
    groesse: Size(ganz(masse[2 * w]), ganz(masse[2 * w + 1])),
  );
}

/// Malt ein Zeichen mittig um [mitte]. Auch fuer die, die im Glas selbst liegen
/// (GlasForm.zeichen).
void maleGlasZeichen(Canvas canvas, Offset mitte, String name,
    {required double groesse, required Color farbe, double gewicht = 0}) {
  final bild = glasZeichenbild(name, groesse, gewicht);
  if (bild == null) return;
  final t = TextPainter(
    text: TextSpan(
        text: bild.text,
        style: TextStyle(
            inherit: false, fontFamily: glasSymbole, fontSize: groesse, height: null, color: farbe)),
    textDirection: TextDirection.ltr,
  )..layout();
  // Die Mitte des Bildes liegt auf der Grundlinie.
  final grund = t.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  t.paint(canvas, mitte - Offset(t.width / 2, grund));
  t.dispose();
}

/// Das Gegenstueck zu `Zeichen`, mit denselben Angaben. Sagt der Vorlesefunktion nichts:
/// den Namen traegt der Knopf.
class GlasZeichen extends StatelessWidget {
  const GlasZeichen(this.name,
      {super.key,
      this.groesse = 15,
      this.gewicht = 0,
      required Color this.farbe,
      this.genau = false});

  /// Das Zeichen von BitDM selbst, in seinen eigenen Farben.
  const GlasZeichen.derApp({super.key, required this.groesse})
      : name = 'bitdm.app',
        gewicht = 0,
        genau = true,
        farbe = null;

  final String name;
  final double groesse, gewicht;

  /// [groesse] so, wie sie dasteht. Sonst waechst sie unter dem Finger mit der Schrift.
  final bool genau;

  /// Null: in seinen eigenen Farben.
  final Color? farbe;

  @override
  Widget build(BuildContext context) {
    final g = appleHand && !genau ? handGrad(groesse) : groesse;
    final f = farbe;
    if (f == null) return _DerApp(g);
    final bild = glasZeichenbild(name, g, gewicht);
    // Wie am Mac, wo macOS einen Namen nicht kennt: Platz, aber kein Bild.
    if (bild == null) return SizedBox.square(dimension: g);
    return CustomPaint(
        size: bild.groesse, painter: _Maler(name, g, gewicht, f), isComplex: false);
  }
}

class _Maler extends CustomPainter {
  const _Maler(this.name, this.groesse, this.gewicht, this.farbe);
  final String name;
  final double groesse, gewicht;
  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) => maleGlasZeichen(canvas, size.center(Offset.zero), name,
      groesse: groesse, farbe: farbe, gewicht: gewicht);

  @override
  bool shouldRepaint(_Maler alt) =>
      alt.name != name || alt.groesse != groesse || alt.gewicht != gewicht || alt.farbe != farbe;
}

/// Unter dem Zeiger mit dem Rand, den ein Zeichen im Dock hat, unter dem Finger bis zur Kante.
class _DerApp extends StatelessWidget {
  const _DerApp(this.groesse);
  final double groesse;

  @override
  Widget build(BuildContext context) {
    final kante = appleHand ? groesse : groesse * 206 / 256;
    return SizedBox.square(
      dimension: groesse,
      child: Center(
        child: ClipRSuperellipse(
          borderRadius: BorderRadius.circular(kante * 0.2237),
          child: Image.asset('assets/zeichen/bitdm.png',
              width: kante,
              height: kante,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true),
        ),
      ),
    );
  }
}
