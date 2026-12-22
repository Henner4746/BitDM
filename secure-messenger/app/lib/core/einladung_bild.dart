// einladung_bild.dart — die Einladung als Bild: der QR-Code mit dem Link und
// ein Satz darunter ("Freund einladen", home/einladen_blatt.dart).
//
// Zum Ausdrucken, Aufhaengen oder Weiterschicken. Im Bild steht nur, was der
// QR-Code ohnehin enthaelt; Name und ID stehen nicht als Text darauf.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'qr_bild.dart';

/// Das Bild als PNG, oder null, wenn es sich nicht erzeugen laesst.
///
/// IMMER DUNKEL AUF WEISS, egal welches Thema: so liest es jede Kamera, und
/// gedruckt verbraucht es keine schwarze Flaeche.
Future<Uint8List?> einladungAlsPng(
  String link, {
  required String zeile,
  String? schrift,
}) async {
  final feld = QrBild.matrixVon(link);
  if (feld == null) return null;

  const breite = 1080.0;
  // Vier Module Ruhezone gehoeren zum Code (qr_bild.dart), und ein Modul ist
  // eine ganze Zahl Bildpunkte, sonst franst der Rand aus.
  final module = feld.length + 8;
  final modul = (breite / module).floorToDouble();
  final kante = modul * module;
  final links = ((breite - kante) / 2).floorToDouble();

  final text = TextPainter(
    text: TextSpan(
      text: zeile,
      style: TextStyle(
        color: const Color(0xFF0B0B10),
        fontFamily: schrift,
        fontSize: 40,
        height: 1.4,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: breite - 160);
  final hoehe = (kante + text.height + 80).ceilToDouble();

  final schreiber = ui.PictureRecorder();
  final flaeche = ui.Canvas(schreiber);
  flaeche.drawRect(Rect.fromLTWH(0, 0, breite, hoehe),
      Paint()..color = const Color(0xFFFFFFFF));
  final dunkel = Paint()
    ..color = const Color(0xFF0B0B10)
    ..isAntiAlias = false;
  for (var y = 0; y < feld.length; y++) {
    for (var x = 0; x < feld.length; x++) {
      if (!feld[y][x]) continue;
      flaeche.drawRect(
          Rect.fromLTWH(
              links + (x + 4) * modul, (y + 4) * modul, modul, modul),
          dunkel);
    }
  }
  text.paint(flaeche, Offset((breite - text.width) / 2, kante));
  text.dispose();

  final bild =
      await schreiber.endRecording().toImage(breite.toInt(), hoehe.toInt());
  try {
    final daten = await bild.toByteData(format: ui.ImageByteFormat.png);
    return daten?.buffer.asUint8List();
  } finally {
    bild.dispose();
  }
}
