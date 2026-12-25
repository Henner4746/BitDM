// qr_aus_bild.dart — einen QR-Code aus einer Bilddatei lesen (PNG, JPG).
//
// WOFUER
// Den Kamera-Scanner gibt es nur auf Android (kontakt_neu.dart, Begruendung
// dort). Am PC und im Browser bekommt man einen QR-Code aber oft als BILD:
// ein Bildschirmfoto vom Telefon des anderen, ein Bild in einer Mail. Dann
// oeffnet man das Bild, und die App liest den Code darin.
//
// KEINE NEUE ABHAENGIGKEIT
// Das Entpacken der Datei (PNG, JPG, auch WebP, GIF, BMP) macht die
// Flutter-Engine selbst, mit denselben Decodern, die im Chat Bilder zeigen
// (dart:ui). Das Lesen macht zxing2, das fuer den Kamera-Scanner ohnehin drin
// ist (qr_leser.dart). Nichts davon geht ins Netz: das Bild wird nur auf
// diesem Geraet gelesen und nirgends abgelegt.
//
// WAS ANDERS IST ALS BEIM KAMERABILD
//   * Ein Foto vom Telefon hat schnell 12 Millionen Bildpunkte. Es wird vor
//     dem Suchen auf hoechstens [_laengsteKante] verkleinert; ein QR-Code, der
//     ueberhaupt erkennbar im Bild ist, bleibt dabei lesbar.
//   * Ein PNG kann durchsichtig sein: schwarze Module auf NICHTS. Ohne
//     Hintergrund waere das Schwarz auf Schwarz. Durchsichtiges zaehlt
//     deshalb als Weiss, wie auf Papier.
//   * Hell auf Dunkel (ein QR-Code im dunklen Thema einer fremden App) liest
//     ZXing nicht von sich aus (qr_rundlauf_test.dart). Beim Standbild kostet
//     ein zweiter Versuch mit umgekehrten Farben fast nichts.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;

import 'anhang/bild_masse.dart';
import 'qr_leser.dart';

/// Groesser darf die Datei nicht sein. Ein QR-Code braucht keine 20 MB, und
/// so bleibt ein versehentlich gewaehltes Riesenbild nicht im Speicher liegen.
const qrBildHoechstens = 20 * 1000 * 1000;

/// Die laengste Bildkante, auf die vor dem Suchen verkleinert wird.
const _laengsteKante = 2000;

/// Warum in einem Bild kein Code gefunden wurde.
enum QrBildFehler {
  /// Groesser als [qrBildHoechstens].
  zuGross,

  /// Kein Bild, das sich hier entpacken laesst (kaputt oder fremdes Format).
  unlesbar,

  /// Ein Bild, aber kein lesbarer QR-Code darin.
  keinCode,
}

/// Was beim Lesen eines Bildes herauskam: der Text im Code, oder warum nicht.
class QrBildErgebnis {
  const QrBildErgebnis.gefunden(String this.inhalt) : fehler = null;
  const QrBildErgebnis.fehler(QrBildFehler this.fehler) : inhalt = null;

  /// Der Text im QR-Code, genau so, wie er darin steht.
  final String? inhalt;

  final QrBildFehler? fehler;
}

/// Liest den QR-Code aus einer Bilddatei (die Bytes der Datei, wie sie auf
/// der Platte liegt).
///
/// Wirft nicht: jedes Scheitern kommt als [QrBildErgebnis.fehler] zurueck.
Future<QrBildErgebnis> qrAusBildDatei(Uint8List datei) async {
  if (datei.length > qrBildHoechstens) {
    return const QrBildErgebnis.fehler(QrBildFehler.zuGross);
  }
  final bild = await _entpacke(datei);
  if (bild == null) return const QrBildErgebnis.fehler(QrBildFehler.unlesbar);
  // Das Suchen in einem eigenen Isolate: bei zwei Millionen Bildpunkten sind
  // das spuerbare Augenblicke, und so friert die Oberflaeche nicht ein. Im
  // Browser laeuft compute im selben Faden weiter — dort geht es nicht anders.
  final inhalt = await compute(_sucheImBild, bild);
  return inhalt == null
      ? const QrBildErgebnis.fehler(QrBildFehler.keinCode)
      : QrBildErgebnis.gefunden(inhalt);
}

typedef _Rgba = ({Uint8List rgba, int breite, int hoehe});

String? _sucheImBild(_Rgba b) => qrAusRgba(b.rgba, b.breite, b.hoehe);

/// Entpackt [datei] zu RGBA-Bildpunkten, verkleinert auf [_laengsteKante].
/// Null, wenn es kein Bild ist, das die Engine kennt.
Future<_Rgba?> _entpacke(Uint8List datei) async {
  if (!(BildMasse.lies(datei)?.zeigbar ?? false)) return null;
  ui.Codec? codec;
  ui.Image? bild;
  try {
    final puffer = await ui.ImmutableBuffer.fromUint8List(datei);
    codec = await ui.instantiateImageCodecWithSize(puffer,
        getTargetSize: _zielgroesse);
    bild = (await codec.getNextFrame()).image;
    final daten = await bild.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (daten == null) return null;
    return (
      rgba: daten.buffer.asUint8List(daten.offsetInBytes, daten.lengthInBytes),
      breite: bild.width,
      hoehe: bild.height,
    );
  } catch (_) {
    // "Invalid image data" und Verwandte: kein Bild, oder eins in einem
    // Format, das diese Engine nicht kennt (HEIC unter Windows).
    return null;
  } finally {
    bild?.dispose();
    codec?.dispose();
  }
}

/// Seitenverhaeltnis bleibt: nur EINE Kante wird vorgegeben.
ui.TargetImageSize _zielgroesse(int breite, int hoehe) {
  if (breite <= _laengsteKante && hoehe <= _laengsteKante) {
    return const ui.TargetImageSize();
  }
  return breite >= hoehe
      ? const ui.TargetImageSize(width: _laengsteKante)
      : const ui.TargetImageSize(height: _laengsteKante);
}

/// Sucht einen QR-Code in RGBA-Bildpunkten (4 Byte je Punkt, Zeile fuer
/// Zeile, ohne Auffuellung). Null, wenn keiner lesbar ist.
///
/// Erwartet VORMULTIPLIZIERTE Farben, so wie `ImageByteFormat.rawRgba` sie
/// liefert: ein halb durchsichtiges Schwarz ist dort (0, 0, 0, 128). Auf
/// Weiss gelegt ergibt das Helligkeit + (255 - Deckkraft). Fuer deckende
/// Bilder ist das einfach die Helligkeit.
String? qrAusRgba(Uint8List rgba, int breite, int hoehe) {
  if (breite <= 0 || hoehe <= 0) return null;
  final n = breite * hoehe;
  if (rgba.length < n * 4) return null;
  final grau = Uint8List(n);
  for (var i = 0, j = 0; i < n; i++, j += 4) {
    // Gewichtung nach Rec. 601, wie im Test zum gemalten Code.
    final y = (rgba[j] * 299 + rgba[j + 1] * 587 + rgba[j + 2] * 114) ~/ 1000 +
        (255 - rgba[j + 3]);
    grau[i] = y > 255 ? 255 : y;
  }
  final leser = QrLeser();
  final gerade = leser.lies(grau, breite, breite, hoehe, gruendlich: true);
  if (gerade != null) return gerade;
  for (var i = 0; i < n; i++) {
    grau[i] = 255 - grau[i];
  }
  return leser.lies(grau, breite, breite, hoehe, gruendlich: true);
}
