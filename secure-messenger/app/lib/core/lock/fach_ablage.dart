// fach_ablage.dart — wo die Fachdatei liegt.
//
// Bis 25.09.2026 war das fest eine Datei (dart:io File) neben der Datenbank.
// Im Browser gibt es keine Dateien: `File.existsSync()` wirft dort
// UnsupportedError (dart-sdk/lib/_internal/js_runtime/lib/io_patch.dart), und
// damit ging im Browser weder eine Sperre einzurichten noch — schlimmer —
// ueberhaupt eine Identitaet anzulegen, denn `VaultSecretStore.write` fragt
// zuerst nach den Faechern.
//
// Diese Schnittstelle ist deshalb so schmal wie das, was VaultSecretStore
// tatsaechlich mit der Datei tut: nachsehen, lesen, als Ganzes ersetzen,
// loeschen. Die Browser-Fassung steht in core/browser/browser_zugang_web.dart
// (localStorage).

import 'dart:io';

import '../store/merkzettel.dart';

abstract class FachAblage {
  /// Ob es die Fachdatei gibt.
  bool existiert();

  /// Der ganze Inhalt.
  Future<String> lies();

  /// Ersetzt den Inhalt als Ganzes. Ein Abbruch mittendrin darf KEINEN halben
  /// Inhalt zuruecklassen — sonst ein Tresor, den niemand mehr oeffnet.
  Future<void> schreibe(String inhalt);

  /// Entfernt sie. Wirft nicht, wenn es sie nicht gibt — aber wenn sie danach
  /// noch da ist.
  void loesche();
}

/// Der Vermerk neben [datei], dass ein Loeschen noch nicht zu Ende ist. DER NAME
/// SAGT NICHT, WOVON: sonst verriete gerade er, was hier war.
File restVermerk(File datei) {
  var h = 0x811C9DC5; // FNV-1a ueber den Dateinamen
  for (final z in datei.uri.pathSegments.last.codeUnits) {
    h = ((h ^ z) * 0x01000193) & 0xFFFFFFFF;
  }
  return File('${datei.parent.path}${Platform.pathSeparator}'
      'rest-${h.toRadixString(16).padLeft(8, '0')}');
}

/// Die Fachdatei auf der Platte — das Verhalten von vor der Schnittstelle.
class DateiFachAblage implements FachAblage {
  DateiFachAblage(this.datei);

  final File datei;

  /// Hier entsteht der neue Inhalt, siehe [schreibe].
  late final File _neben = File('${datei.path}.neu');

  /// Ob dieses Objekt schon geschrieben hat. Bis dahin ist eine Nebendatei der
  /// Rest eines frueheren Laufs.
  bool _hatGeschrieben = false;

  /// Steht da, solange ein Loeschen nicht zu Ende ist (unter Windows haelt ein
  /// anderes Programm die Datei offen).
  late final File _angefangen = restVermerk(datei);

  /// EIN ANGEFANGENES LOESCHEN GEHT VOR: was noch daliegt, gilt als weg, und
  /// der Versuch geht weiter.
  @override
  bool existiert() {
    if (_angefangen.existsSync()) {
      try {
        loesche();
      } on FileSystemException {
        return false;
      }
    }
    return datei.existsSync();
  }

  @override
  Future<String> lies() async {
    final inhalt = await datei.readAsString();
    // Die Hauptdatei ist da und lesbar: dann braucht den Rest niemand mehr.
    if (!_hatGeschrieben && inhalt.isNotEmpty) {
      try {
        if (_neben.existsSync()) _neben.deleteSync();
      } on FileSystemException {
        // Die naechste Aenderung ersetzt sie, [loesche] nimmt sie mit.
      }
    }
    return inhalt;
  }

  @override
  Future<void> schreibe(String inhalt) async {
    // Ueber eine Nebendatei und dann umbenennen: ein Absturz mitten im
    // Schreiben liesse sonst eine halbe Datei zurueck — und damit einen
    // Tresor, den niemand mehr oeffnet.
    _hatGeschrieben = true;
    await _neben.writeAsString(inhalt, flush: true);
    // VOR dem Umbenennen: der Vermerk gilt der alten Datei. Bliebe er stehen,
    // loeschte der naechste Start die neue. Geht er nicht weg, scheitert das
    // Schreiben.
    final war = _angefangen.existsSync();
    if (war) _angefangen.deleteSync();
    try {
      await _neben.rename(datei.path);
    } on FileSystemException {
      if (war) _angefangen.writeAsBytesSync(const [], flush: true);
      rethrow;
    }
  }

  @override
  void loesche() {
    FileSystemException? fehler;
    // Auch die Nebendatei: dort steht dasselbe.
    for (final f in [datei, _neben]) {
      try {
        if (f.existsSync()) f.deleteSync();
        if (f.existsSync()) throw FileSystemException('noch da', f.path);
      } on FileSystemException catch (e) {
        fehler = e;
        // Laesst sie sich nicht entfernen, dann vielleicht leeren.
        try {
          f.writeAsBytesSync(const [], flush: true);
        } on FileSystemException {
          // Dann eben spaeter.
        }
      }
    }
    if (fehler != null) {
      try {
        _angefangen.writeAsBytesSync(const [], flush: true);
      } on FileSystemException {
        // Dann weiss der naechste Start nichts davon; gemeldet wird es jetzt.
      }
      throw fehler;
    }
    if (_angefangen.existsSync()) _angefangen.deleteSync();
  }
}

/// Die Fachdatei als ein Eintrag im Browser (core/browser/browser_zugang_web.dart).
class EintragFachAblage implements FachAblage {
  EintragFachAblage(
      {required this.hole, required this.setze, required this.entferne, required this.zettel});

  final String? Function() hole;
  final void Function(String wert) setze;
  final void Function() entferne;

  /// Steht da, wenn sich der Eintrag nicht loeschen liess.
  final Merkzettel zettel;

  /// EIN ANGEFANGENES LOESCHEN GEHT VOR, wie in [DateiFachAblage.existiert]. Ein leerer
  /// Eintrag ist einer, der sich nur leeren liess.
  @override
  bool existiert() {
    final da = hole();
    if (da == null) {
      if (zettel.lies() != null) zettel.leere();
      return false;
    }
    if (da.isNotEmpty && zettel.lies() != _marke(da)) return true;
    try {
      loesche();
    } on StateError {
      // Er gilt trotzdem als weg.
    }
    return false;
  }

  @override
  Future<String> lies() async {
    final wert = hole();
    if (wert == null || wert.isEmpty) throw StateError('keine Fachdatei im Browser');
    return wert;
  }

  @override
  Future<void> schreibe(String inhalt) async => setze(inhalt);

  @override
  void loesche() {
    final war = hole();
    // Entfernen, und wo das nicht geht, wenigstens leeren.
    for (final weg in [entferne, () => setze('')]) {
      try {
        weg();
      } catch (_) {
        // Was wirklich dasteht, sagt [hole].
      }
      if (hole()?.isEmpty ?? true) return zettel.leere();
    }
    zettel.schreibe(_marke(war!));
    throw StateError('der Eintrag laesst sich nicht loeschen');
  }

  /// Welcher Inhalt weg soll. Ein spaeterer hat andere Zufallszahlen und eine andere
  /// Marke, der Zettel trifft ihn nicht.
  static String _marke(String inhalt) {
    var h = 0x811C9DC5; // FNV-1a, wie [restVermerk]
    for (final z in inhalt.codeUnits) {
      h = ((h ^ z) * 0x01000193) & 0xFFFFFFFF;
    }
    return '${inhalt.length}-${h.toRadixString(16)}';
  }
}
