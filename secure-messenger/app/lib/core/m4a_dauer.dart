// m4a_dauer.dart — wie lang eine Sprachnachricht ist, aus der Datei selbst.
//
// Die Anleitung eines Anhangs traegt nur Name und Groesse (rezept.dart). Die
// Laenge steht aber in jeder MPEG-4-Datei an fester Stelle: Atom 'moov',
// darin 'mvhd' mit Zeiteinheit und Dauer. Das zu lesen sind ein paar Zeilen
// und braucht weder einen Spieler noch ein neues Feld auf der Leitung.
//
// DIE DATEI KOMMT VON DRAUSSEN: jede Laenge darin kann gelogen sein. Hier
// wird deshalb nie ueber das Ende hinaus gelesen, und was nicht passt, ergibt
// null — dann steht eben keine Dauer da.

import 'dart:typed_data';

Duration? m4aDauer(Uint8List b) {
  final d = ByteData.sublistView(b);

  /// Beginn und Ende des Inhalts von Atom [art] zwischen [von] und [bis].
  (int, int)? suche(String art, int von, int bis) {
    var i = von;
    while (i + 8 <= bis) {
      var laenge = d.getUint32(i);
      var kopf = 8;
      if (laenge == 1) {
        if (i + 16 > bis) return null;
        // 64-Bit-Laenge. Die oberen 32 Bit muessen null sein — alles andere
        // passt ohnehin nicht in den Speicher (und JS kann es nicht rechnen).
        if (d.getUint32(i + 8) != 0) return null;
        laenge = d.getUint32(i + 12);
        kopf = 16;
      } else if (laenge == 0) {
        laenge = bis - i; // bis zum Dateiende
      }
      if (laenge < kopf || i + laenge > bis) return null;
      if (String.fromCharCodes(b, i + 4, i + 8) == art) return (i + kopf, i + laenge);
      i += laenge;
    }
    return null;
  }

  final moov = suche('moov', 0, b.length);
  if (moov == null) return null;
  final mvhd = suche('mvhd', moov.$1, moov.$2);
  if (mvhd == null) return null;
  final (von, bis) = mvhd;
  if (von >= bis) return null;

  final int einheit, dauer;
  if (b[von] == 1) {
    if (von + 32 > bis || d.getUint32(von + 24) != 0) return null;
    einheit = d.getUint32(von + 20);
    dauer = d.getUint32(von + 28);
  } else {
    if (von + 20 > bis) return null;
    einheit = d.getUint32(von + 12);
    dauer = d.getUint32(von + 16);
  }
  if (einheit == 0 || dauer == 0 || dauer == 0xFFFFFFFF) return null;
  final ms = dauer * 1000 ~/ einheit;
  // Mehr als ein Tag ist keine Sprachnachricht, sondern eine falsche Angabe.
  return ms > 86400000 ? null : Duration(milliseconds: ms);
}
