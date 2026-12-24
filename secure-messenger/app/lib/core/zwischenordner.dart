// zwischenordner.dart — der Ordner fuer kurzlebige Dateien, und dass es ihn gibt.
//
// AM MAC GIBT ES IHN ZUERST NICHT (24.12.2026): path_provider nennt dort
// Library/Caches/com.bitdm.bitdm, legt ihn aber nicht an. Jede Datei, die BitDM
// kurz ablegen wollte, scheiterte: Fotos gingen nur mit Ort und Kamera hinaus
// ("Metadaten bleiben in der Datei"), und eine Sicherung liess sich nicht
// speichern. Deshalb fragt niemand mehr path_provider selbst.

import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<Directory> zwischenordner() async =>
    (await getTemporaryDirectory()).create(recursive: true);
