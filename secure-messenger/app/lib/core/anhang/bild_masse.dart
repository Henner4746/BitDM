// bild_masse.dart — wie gross wird ein Bild, wenn man es entpackt?
//
// Entpackt sind es vier Byte je Bildpunkt, gleich, wie klein die Datei ist,
// und die meisten Decoder legen das ganze Bild an, bevor sie es verkleinern.
// Deshalb liest BitDM die Masse selbst aus dem Dateikopf und entscheidet VOR
// dem Entpacken.
//
// NICHT UEBER DIE ENGINE GEFRAGT: auf Android entpackt sie HEIC und AVIF
// schon, um die Masse nennen zu koennen.
//
// WAS HIER NICHT ZU LESEN IST, WIRD NICHT GEZEIGT. Das Format steht im
// Inhalt, nicht im Dateinamen. Speichern und anderswo oeffnen geht weiter.

import 'dart:typed_data';

class BildMasse {
  const BildMasse(this.breite, this.hoehe,
      {this.bewegt = false, this.verkleinertBeimLesen = false});

  final int breite;
  final int hoehe;

  /// Mehrere Einzelbilder: die kommen immer in voller Groesse.
  final bool bewegt;

  /// Gewoehnliches JPEG: der Decoder kann gleich kleiner entpacken.
  final bool verkleinertBeimLesen;

  int get punkte => breite * hoehe;

  /// Fotos bis 64 Megapixel, entpackt rund 260 MB.
  static const int hoechstens = 65 * 1000 * 1000;

  /// Fotos mit 108 und 200 Megapixeln gibt es, und die sind JPEG.
  static const int hoechstensJpeg = 210 * 1000 * 1000;

  static const int hoechstensBewegt = 16 * 1000 * 1000;

  /// Ob BitDM das Bild entpackt.
  bool get zeigbar =>
      breite > 0 &&
      hoehe > 0 &&
      punkte <=
          (bewegt
              ? hoechstensBewegt
              : verkleinertBeimLesen
                  ? hoechstensJpeg
                  : hoechstens);

  /// Liest die Masse aus dem Anfang einer Bilddatei. Null: kein bekanntes
  /// Format, oder der Kopf ist unvollstaendig.
  static BildMasse? lies(Uint8List b) {
    try {
      final d = ByteData.sublistView(b);
      if (_steht(b, 0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
        return _png(b, d);
      }
      if (_text(b, 0, 'GIF8')) {
        return BildMasse(d.getUint16(6, Endian.little), d.getUint16(8, Endian.little),
            bewegt: true);
      }
      if (_text(b, 0, 'RIFF') && _text(b, 8, 'WEBP')) return _webp(b, d);
      if (_steht(b, 0, const [0xFF, 0xD8, 0xFF])) return _jpeg(b, d);
      if (_text(b, 0, 'BM')) return _bmp(d);
      if (_text(b, 4, 'ftyp')) return _heif(b, d);
    } on RangeError {
      // Der Kopf hoert mittendrin auf.
    }
    return null;
  }

  static bool _steht(Uint8List b, int ab, List<int> was) {
    if (b.length < ab + was.length) return false;
    for (var i = 0; i < was.length; i++) {
      if (b[ab + i] != was[i]) return false;
    }
    return true;
  }

  static bool _text(Uint8List b, int ab, String was) => _steht(b, ab, was.codeUnits);

  static BildMasse? _png(Uint8List b, ByteData d) {
    if (!_text(b, 12, 'IHDR')) return null;
    final breite = d.getUint32(16), hoehe = d.getUint32(20);
    // Ein bewegtes PNG sagt es vor den Bilddaten.
    for (var i = 8; i + 8 <= b.length; i += 12 + d.getUint32(i)) {
      if (_text(b, i + 4, 'acTL')) return BildMasse(breite, hoehe, bewegt: true);
      if (_text(b, i + 4, 'IDAT')) return BildMasse(breite, hoehe);
    }
    return null;
  }

  static BildMasse? _webp(Uint8List b, ByteData d) {
    if (_text(b, 12, 'VP8X')) {
      return BildMasse(1 + (d.getUint32(24, Endian.little) & 0xFFFFFF),
          1 + (d.getUint16(27, Endian.little) | b[29] << 16),
          bewegt: b[20] & 0x02 != 0);
    }
    if (_text(b, 12, 'VP8L')) {
      final n = d.getUint32(21, Endian.little);
      return BildMasse(1 + (n & 0x3FFF), 1 + ((n >> 14) & 0x3FFF));
    }
    if (_text(b, 12, 'VP8 ')) {
      return BildMasse(d.getUint16(26, Endian.little) & 0x3FFF,
          d.getUint16(28, Endian.little) & 0x3FFF);
    }
    return null;
  }

  static BildMasse? _jpeg(Uint8List b, ByteData d) {
    var i = 2;
    while (true) {
      if (b[i] != 0xFF) return null;
      final m = b[i + 1];
      if (m == 0xFF) {
        i++; // Fuellbyte
        continue;
      }
      if (m == 0x01 || (m >= 0xD0 && m <= 0xD7)) {
        i += 2;
        continue;
      }
      // SOF0 bis SOF15; C4, C8 und CC sind etwas anderes.
      if (m >= 0xC0 && m <= 0xCF && m != 0xC4 && m != 0xC8 && m != 0xCC) {
        // STUFENWEISE GESPEICHERT haelt der Decoder das ganze Bild im
        // Speicher, auch wenn er kleiner ausgibt.
        final stufenweise = const [0xC2, 0xC6, 0xCA, 0xCE].contains(m);
        return BildMasse(d.getUint16(i + 7), d.getUint16(i + 5),
            verkleinertBeimLesen: !stufenweise);
      }
      if (m == 0xD9 || m == 0xDA) return null;
      final laenge = d.getUint16(i + 2);
      if (laenge < 2) return null;
      i += 2 + laenge;
    }
  }

  static BildMasse? _bmp(ByteData d) => d.getUint32(14, Endian.little) == 12
      ? BildMasse(d.getUint16(18, Endian.little), d.getUint16(20, Endian.little))
      : BildMasse(d.getInt32(18, Endian.little).abs(), d.getInt32(22, Endian.little).abs());

  /// HEIC und AVIF: Kaesten aus Laenge und Name. Die Masse jedes Teilbilds
  /// stehen als `ispe` im Kasten `meta`; es zaehlt das groesste.
  static BildMasse? _heif(Uint8List b, ByteData d) {
    // Bildfolgen haben keine Masse fuer das Ganze.
    if (const ['msf1', 'hevc', 'hevx', 'avis'].any((m) => _text(b, 8, m))) return null;
    BildMasse? groesste;
    for (var i = 0; i + 8 <= b.length;) {
      final kurz = d.getUint32(i);
      final int laenge;
      if (kurz == 0) {
        laenge = b.length - i;
      } else if (kurz == 1) {
        // Zweimal 32 Bit statt getUint64: das gibt es im Browser nicht.
        laenge = d.getUint32(i + 8) * 0x100000000 + d.getUint32(i + 12);
      } else {
        laenge = kurz;
      }
      if (laenge < 8) return null;
      if (_text(b, i + 4, 'meta')) {
        if (i + laenge > b.length) return null;
        for (var j = i + 8; j + 16 <= i + laenge; j++) {
          if (!_text(b, j, 'ispe')) continue;
          final m = BildMasse(d.getUint32(j + 8), d.getUint32(j + 12));
          if (groesste == null || m.punkte > groesste.punkte) groesste = m;
        }
      }
      i += laenge;
    }
    return groesste;
  }
}
