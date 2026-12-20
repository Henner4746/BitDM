// qr_png.dart — eine echte PNG-Datei mit einem QR-Code darin, fuer die Tests
// von "QR-Bild öffnen".
//
// Gezeichnet mit dart:ui und als PNG kodiert, also genau die Art Datei, die
// ein Bildschirmfoto ergibt. Die Matrix kommt aus dem Kodierer der App
// (QrBild.matrixVon) — derselbe, der den Code auf "Meine ID" zeichnet.
//
// IN EINEM WIDGET-TEST NUR IN tester.runAsync aufrufen: toImage und
// toByteData werden von der echten Ereignisschleife erfuellt
// (qr_gemalt_test.dart).

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:bitdm/core/qr_bild.dart';

/// Zeichnet [inhalt] als QR-Code und gibt die PNG-Bytes zurueck.
///
/// [modul] Bildpunkte je Modul, [rand] Ruhezone in Modulen. [hinten] null
/// heisst: durchsichtiger Grund. [breite]/[hoehe] machen das Bild groesser
/// als den Code, der dann bei [links]/[oben] steht.
Future<Uint8List> qrPng(
  String inhalt, {
  int modul = 6,
  int rand = 4,
  ui.Color vorne = const ui.Color(0xFF0B0B10),
  ui.Color? hinten = const ui.Color(0xFFF2F2F2),
  int? breite,
  int? hoehe,
  int links = 0,
  int oben = 0,
}) async {
  final feld = QrBild.matrixVon(inhalt)!;
  final kante = (feld.length + 2 * rand) * modul;
  final b = breite ?? kante;
  final h = hoehe ?? kante;
  final aufnahme = ui.PictureRecorder();
  final leinwand = ui.Canvas(aufnahme);
  if (hinten != null) {
    leinwand.drawRect(ui.Rect.fromLTWH(0, 0, b.toDouble(), h.toDouble()),
        ui.Paint()..color = hinten);
  }
  final farbe = ui.Paint()..color = vorne;
  for (var y = 0; y < feld.length; y++) {
    for (var x = 0; x < feld.length; x++) {
      if (!feld[y][x]) continue;
      leinwand.drawRect(
          ui.Rect.fromLTWH(
              (links + (x + rand) * modul).toDouble(),
              (oben + (y + rand) * modul).toDouble(),
              modul.toDouble(),
              modul.toDouble()),
          farbe);
    }
  }
  return _alsPng(aufnahme.endRecording(), b, h);
}

/// Ein Bild ganz in [farbe], ohne Code.
Future<Uint8List> leeresPng(int breite, int hoehe,
    {ui.Color farbe = const ui.Color(0xFFFFFFFF)}) async {
  final aufnahme = ui.PictureRecorder();
  ui.Canvas(aufnahme).drawRect(
      ui.Rect.fromLTWH(0, 0, breite.toDouble(), hoehe.toDouble()),
      ui.Paint()..color = farbe);
  return _alsPng(aufnahme.endRecording(), breite, hoehe);
}

Future<Uint8List> _alsPng(ui.Picture bild, int breite, int hoehe) async {
  final gemalt = await bild.toImage(breite, hoehe);
  bild.dispose();
  try {
    final daten = await gemalt.toByteData(format: ui.ImageByteFormat.png);
    return daten!.buffer.asUint8List(daten.offsetInBytes, daten.lengthInBytes);
  } finally {
    gemalt.dispose();
  }
}
