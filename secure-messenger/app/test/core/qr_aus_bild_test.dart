// qr_aus_bild_test.dart — "QR-Bild öffnen" am PC und im Browser: liest die App
// den Code aus einer echten Bilddatei?
//
// Der ganze Weg, wie am PC: PNG-Bytes, wie sie auf der Platte liegen ->
// Engine entpackt -> verkleinert -> Graustufen -> zxing2 -> Text -> ID.
// JPG laeuft durch dieselbe Engine; eine JPG-Datei laesst sich hier aber
// nicht erzeugen (dart:ui kodiert nur PNG), deshalb steht es nicht als
// eigener Fall da.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:bitdm/core/crypto/address.dart';
import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/id_finden.dart';
import 'package:bitdm/core/qr_aus_bild.dart';
import 'package:bitdm/core/qr_bild.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/qr_png.dart';

/// Die Matrix als deckende RGBA-Bildpunkte, ohne Umweg ueber eine Datei.
({Uint8List rgba, int kante}) rgbaVon(String inhalt,
    {int modul = 5, int rand = 4}) {
  final feld = QrBild.matrixVon(inhalt)!;
  final kante = (feld.length + 2 * rand) * modul;
  final rgba = Uint8List(kante * kante * 4)..fillRange(0, kante * kante * 4, 255);
  for (var y = 0; y < kante; y++) {
    for (var x = 0; x < kante; x++) {
      final fy = y ~/ modul - rand, fx = x ~/ modul - rand;
      final dunkel = fy >= 0 &&
          fx >= 0 &&
          fy < feld.length &&
          fx < feld.length &&
          feld[fy][fx];
      if (!dunkel) continue;
      final i = (y * kante + x) * 4;
      rgba[i] = rgba[i + 1] = rgba[i + 2] = 10;
    }
  }
  return (rgba: rgba, kante: kante);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final id = BitdmAddress.encode(
      Uint8List.fromList(List<int>.generate(32, (i) => i * 7 + 3)));
  final link = einladungsLink(id);

  group('Gelesen wird', () {
    test('ein Bildschirmfoto mit dem Einladungslink — bis zur ID', () async {
      final erg = await qrAusBildDatei(await qrPng(link));
      expect(erg.fehler, isNull);
      expect(erg.inhalt, link);
      expect(findeId(erg.inhalt!, gueltig: BitdmAddress.isValid), id);
    });

    test('ein Code mit der rohen ID, wie "Meine ID" ihn zeigt', () async {
      final erg = await qrAusBildDatei(await qrPng(id));
      expect(erg.inhalt, id);
    });

    test('DURCHSICHTIGER GRUND zaehlt als Weiss', () async {
      // Schwarze Module auf nichts. Ohne Weiss darunter waere das Schwarz auf
      // Schwarz — ein PNG aus einem Grafikprogramm sieht oft so aus.
      final erg = await qrAusBildDatei(await qrPng(link, hinten: null));
      expect(erg.inhalt, link);
    });

    test('HELL AUF DUNKEL, wie im dunklen Thema einer fremden App', () async {
      // Der Kamera-Scanner liest das nicht (qr_rundlauf_test.dart); beim
      // Standbild gibt es einen zweiten Versuch mit umgekehrten Farben.
      final erg = await qrAusBildDatei(await qrPng(link,
          vorne: const ui.Color(0xFFE8E8F0),
          hinten: const ui.Color(0xFF14141C)));
      expect(erg.inhalt, link);
    });

    test('ein kleiner Code in einem grossen Bild, das verkleinert wird',
        () async {
      // 2600 x 1800 ist groesser als die Grenze von 2000 Bildpunkten: das
      // Bild wird vor dem Suchen verkleinert, der Code steht abseits der
      // Mitte, wie auf einem Bildschirmfoto des ganzen Bildschirms.
      final erg = await qrAusBildDatei(await qrPng(link,
          modul: 8,
          breite: 2600,
          hoehe: 1800,
          links: 1900,
          oben: 1100,
          hinten: const ui.Color(0xFFFFFFFF)));
      expect(erg.inhalt, link);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('Ehrlich, wenn es nicht geht', () {
    test('ein Bild ohne Code: keinCode', () async {
      final erg = await qrAusBildDatei(await leeresPng(300, 200));
      expect(erg.inhalt, isNull);
      expect(erg.fehler, QrBildFehler.keinCode);
    });

    test('keine Bilddatei: unlesbar, ohne Ausnahme', () async {
      final muell =
          Uint8List.fromList(List<int>.generate(2000, (i) => (i * 31) % 251));
      expect((await qrAusBildDatei(muell)).fehler, QrBildFehler.unlesbar);
      expect((await qrAusBildDatei(Uint8List(0))).fehler,
          QrBildFehler.unlesbar);
    });

    test('ueber 20 MB: zuGross, ohne es erst zu entpacken', () async {
      final riesig = Uint8List(qrBildHoechstens + 1);
      expect((await qrAusBildDatei(riesig)).fehler, QrBildFehler.zuGross);
    });
  });

  group('qrAusRgba', () {
    test('liest deckende Bildpunkte', () {
      final b = rgbaVon(link);
      expect(qrAusRgba(b.rgba, b.kante, b.kante), link);
    });

    test('zu wenig Bytes oder keine Flaeche: null statt eines Absturzes', () {
      final b = rgbaVon(link);
      expect(qrAusRgba(b.rgba, b.kante + 1, b.kante), isNull);
      expect(qrAusRgba(Uint8List(0), 0, 0), isNull);
    });
  });
}
