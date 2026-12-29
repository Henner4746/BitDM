import 'package:flutter/material.dart';

import 'core/bit_hash.dart';
import 'oberflaeche/apple_stil.dart';
import 'oberflaeche/m3_stil.dart';
import 'oberflaeche/retro_stil.dart';

// 3x3 deterministic identicon
class Identicon extends StatelessWidget {
  final String id;
  final double size;
  final List<Color> pal;
  final double radius;
  const Identicon(this.id, this.size, this.pal, this.radius, {super.key});

  @override
  Widget build(BuildContext context) {
    final h = bitHash(id);
    // In "Liquid Glass" und "Material" rund, aus derselben Zahl.
    if (AppleStil.von(context) != null || M3Stil.von(context) != null) {
      return CustomPaint(size: Size.square(size), painter: _RundesBild(h));
    }
    final cells = <Widget>[];
    for (int i = 0; i < 9; i++) {
      final v = (h >> (i * 3)) % pal.length;
      cells.add(Container(color: pal[(v + i) % pal.length]));
    }
    final retro = RetroStil.von(context);
    final bild = ClipRRect(
      borderRadius: BorderRadius.circular(retro != null ? 0 : radius),
      child: SizedBox(
        width: size,
        height: size,
        child: GridView.count(
          crossAxisCount: 3,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: cells,
        ),
      ),
    );
    return retro == null
        ? bild
        : DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: RetroKasten(retro, RetroArt.zettel),
            child: bild);
  }
}

/// Dasselbe Muster aus drei mal drei Feldern auf einem farbigen Kreis: die Farbe und
/// jedes Feld haengen an der ganzen Adresse.
class _RundesBild extends CustomPainter {
  const _RundesBild(this.h);
  final int h;

  @override
  void paint(Canvas canvas, Size size) {
    final kreis = Offset.zero & size;
    final (oben, unten) = AppleFarben.kennungsfarbe(h ~/ 7);
    canvas
      ..save()
      ..clipPath(Path()..addOval(kreis))
      ..drawRect(
          kreis,
          Paint()
            ..shader = LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [oben, unten])
                .createShader(kreis));
    // Die Felder liegen IM Kreis: am Rand abgeschnitten, saehe man vier von neun nicht.
    final feld = size.width * 0.19, luft = size.width * 0.035;
    final weit = 3 * feld + 2 * luft;
    final ab = (size.width - weit) / 2;
    for (var i = 0; i < 9; i++) {
      final staerke = const [0.16, 0.42, 0.72, 1.0][(h >> (i * 3)) % 4];
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(ab + (i % 3) * (feld + luft), ab + (i ~/ 3) * (feld + luft), feld, feld),
              Radius.circular(feld * 0.3)),
          Paint()..color = Color.fromRGBO(255, 255, 255, staerke));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RundesBild alt) => alt.h != h;
}

// DER GEFAELSCHTE QR-CODE IST WEG.
//
// Hier stand ein `QrView` mit dem Kommentar "25x25 fake-but-deterministic QR":
// drei Ecken wie bei einem QR-Code und dazwischen Rauschen aus einem Hash der
// Adresse. Er sah ueberzeugend aus und enthielt nichts. Der Bildschirm "Meine
// ID" forderte damit zum Scannen auf, und jeder Versuch — mit BitDM oder mit
// einer beliebigen anderen App — musste scheitern.
//
// Ersetzt durch core/qr_bild.dart, das zxing2 zum Kodieren benutzt. Der Weg
// vom gezeichneten Bild zurueck zur Adresse ist in test/core/qr_gemalt_test
// nachgewiesen.

// 16-bar voice waveform
class WaveRow extends StatelessWidget {
  final String seed;
  final Color color;
  const WaveRow(this.seed, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    final h = bitHash(seed);
    final bars = <Widget>[];
    for (int i = 0; i < 16; i++) {
      final ht = 4 + ((h >> (i % 20)) % 12);
      bars.add(Padding(
        padding: const EdgeInsets.only(right: 2),
        child: Container(width: 2, height: ht.toDouble(), color: color),
      ));
    }
    return SizedBox(
      height: 16,
      child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: bars),
    );
  }
}
