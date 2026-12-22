import 'dart:typed_data';

/// Die 30 Ziffern einer Pruefnummer-Haelfte aus dem Hash [h]: sechsmal fuenf
/// Bytes, jede Gruppe modulo 100 000 — wie in Signals
/// NumericFingerprintGenerator.
///
/// MAL 256 STATT `<< 8`. Fuenf Bytes sind 40 Bit, und im Browser rechnet Dart
/// mit `<<` und `|` nur auf 32 Bit. Bis Dezember 2026 war die Pruefnummer dort
/// deshalb bei jedem Kontakt eine andere als am Telefon: Wer sorgfaeltig
/// verglich, musste glauben, dass jemand mitliest. Malnehmen ist bis 2^53 auf
/// beiden Seiten gleich, und auf der VM kommt dieselbe Zahl heraus wie immer.
String pruefziffern(Uint8List h) {
  final sb = StringBuffer();
  for (var i = 0; i < 30; i += 5) {
    var n = 0;
    for (var j = 0; j < 5; j++) {
      n = n * 256 + h[i + j];
    }
    sb.write((n % 100000).toString().padLeft(5, '0'));
  }
  return sb.toString();
}
