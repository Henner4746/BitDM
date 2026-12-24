// zwischenordner.dart — der Ordner fuer kurzlebige Dateien, und dass es ihn gibt.
//
// AM MAC GIBT ES IHN ZUERST NICHT (24.12.2026): path_provider nennt dort
// Library/Caches/com.bitdm.bitdm, legt ihn aber nicht an. Jede Datei, die BitDM
// kurz ablegen wollte, scheiterte: Fotos gingen nur mit Ort und Kamera hinaus
// ("Metadaten bleiben in der Datei"), und eine Sicherung liess sich nicht
// speichern. Deshalb fragt niemand mehr path_provider selbst.

import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

///
/// IM BROWSER kennt path_provider keinen. Dort liegt alles unter `zwischen/` nur
/// im Arbeitsspeicher (core/browser/dateisystem.dart).
Future<Directory> zwischenordner() async =>
    (kIsWeb ? Directory('zwischen') : await getTemporaryDirectory())
        .create(recursive: true);

/// Was zwischen Ordner und Name steht. `Platform.pathSeparator` wirft im Browser.
final String pfadTrenner = kIsWeb ? '/' : Platform.pathSeparator;
