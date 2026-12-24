// sende_reste.dart — unverschluesselte Kopien, die ein frueherer Lauf im
// Zwischenspeicher liegen liess.
//
// Sie entstehen kurz vor dem Senden (die bereinigte Fassung eines Fotos oder
// Videos, AppState) und gehen danach wieder weg — ausser BitDM wird
// dazwischen beendet. Dann lagen sie dort bis zum naechsten Aufraeumen durch
// das System, im Nachttest vom 22.12.2026 ueber mehrere Neustarts.
//
// Die uebrigen Kopien raeumt die Plattformseite beim Start weg:
// Anhangkopien.kt (gewaehlte Dateien) und TeilenKanal.kt (geteilte).

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// So beginnt jede bereinigte Kopie.
const bereinigteKopie = 'bitdm-rein-';

/// So heissen Aufnahmen der Kamera (siehe kamera_foto_screen.dart). Nur unter
/// Android: am PC ist der Zwischenspeicher der des ganzen Systems, und ein
/// "CAP12.jpg" dort gehoert vielleicht jemand anderem.
final _aufnahme = RegExp(r'^CAP-?\d+\.jpg$');

/// Loescht sie. Nur aufrufen, solange nichts hinausgeht. Wirft nie.
/// Rueckgabe: wie viele es waren.
Future<int> raeumeSendeResteAuf([Directory? ordner]) async {
  if (kIsWeb) return 0;
  var weg = 0;
  // Auf dem iPhone gehoert der Ordner der Kamera ganz BitDM
  // (kamera_foto_screen.dart, iphoneKameraOrdner).
  if (ordner == null && defaultTargetPlatform == TargetPlatform.iOS) {
    try {
      await Directory('${Directory.systemTemp.path}/camera').delete(recursive: true);
    } catch (_) {
      // Gibt es nicht: dann liegt auch nichts herum.
    }
  }
  try {
    final d = ordner ?? await getTemporaryDirectory();
    final android = defaultTargetPlatform == TargetPlatform.android;
    await for (final e in d.list(followLinks: false)) {
      if (e is! File) continue;
      final name = e.uri.pathSegments.last;
      if (!name.startsWith(bereinigteKopie) && !(android && _aufnahme.hasMatch(name))) {
        continue;
      }
      try {
        await e.delete();
        weg++;
      } catch (_) {
        // Liegt fest — beim naechsten Start.
      }
    }
  } catch (_) {
    // Kein Zwischenspeicher, kein Zugriff: dann gibt es nichts zu tun.
  }
  return weg;
}
