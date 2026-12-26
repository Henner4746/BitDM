// windows_ablage.dart — die eine Datei, in der BitDM unter Windows Identitaet und Wallet ablegt.
//
// DASSELBE FORMAT UND DERSELBE ORT wie flutter_secure_storage_windows 4.2.2, das jede Fassung bis
// 2.3.1 benutzt hat: ein JSON-Objekt, verschluesselt mit DPAPI, in flutter_secure_storage.dat. Ein
// Update und der Weg zurueck brauchen keinen Umzug.
//
// WARUM NICHT DAS PAKET SELBST (nachgelesen am 25.12.2026, `DpapiJsonFileMapStorage`):
//   - Geht die Datei einmal nicht auf, LOESCHT es sie und meldet den Fehler erst danach.
//   - Haelt ein anderes Programm sie gerade fest (Virenscanner, Sicherung), gilt sie als LEER. Der
//     naechste Schreibzugriff ersetzte sie dann durch den einen neuen Wert: wer in diesem
//     Augenblick eine Wallet anlegte, verlor die Identitaet, oder umgekehrt.
//   - Es schreibt in die Datei hinein. Endet BitDM dabei, bleibt eine halbe zurueck, die nie mehr
//     aufgeht.
//   - Laesst sie sich nicht beschreiben, versucht es das ohne Pause fuer immer.
//   - Laesst sie sich nicht loeschen, meldet es trotzdem Erfolg.
// (Die Sperren selbst sind an einem echten Windows nachgestellt: windows_ablage_test.dart.)
//
// HIER GILT: was sich nicht lesen laesst, ist ein FEHLER und nie "nichts da". Geschrieben wird
// daneben und dann getauscht. Geloescht wird nur auf Auftrag, und was liegen blieb, wird gemeldet.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:path_provider/path_provider.dart';

import 'windows_dpapi.dart';

/// Die Datei ist da und geht nicht auf. Traegt nie, was darin steht.
class AblageUnlesbar implements Exception {
  const AblageUnlesbar();
  @override
  String toString() => 'AblageUnlesbar';
}

/// Nimmt dem Paket unter Windows seinen Platz: alles, was ueber `FlutterSecureStorage` geht, landet
/// hier. NACHEINANDER RUFEN, das besorgt `ohneVerlust` (geraetespeicher.dart).
class WindowsAblage extends FlutterSecureStoragePlatform {
  WindowsAblage(
      {this.zu = dpapiZu, this.auf = dpapiAuf, this.geduld = const Duration(seconds: 2)});

  final Uint8List Function(Uint8List) zu, auf;

  /// So lange wird gewartet, wenn ein anderes Programm die Datei gerade festhaelt.
  final Duration geduld;

  static const name = 'flutter_secure_storage.dat';

  /// Einmal vor dem ersten Zugriff. Danach und in Tests aendert es nichts mehr.
  static void uebernimm() {
    if (FlutterSecureStoragePlatform.instance is! WindowsAblage) {
      FlutterSecureStoragePlatform.instance = WindowsAblage();
    }
  }

  Future<File> _datei() async => File('${(await getApplicationSupportDirectory()).path}/$name');

  /// Hier entsteht der neue Inhalt.
  File _neben(File datei) => File('${datei.path}.neu');

  Future<T> _geduldig<T>(Future<T> Function() tun) async {
    final uhr = Stopwatch()..start();
    for (var warte = 20;; warte = warte < 200 ? warte * 2 : warte) {
      try {
        return await tun();
      } on PathNotFoundException {
        rethrow;
      } on FileSystemException {
        if (uhr.elapsed >= geduld) rethrow;
      }
      await Future<void>.delayed(Duration(milliseconds: warte));
    }
  }

  Map<String, String> _entziffere(Uint8List geheim) {
    try {
      final klar = auf(geheim);
      final alles = jsonDecode(utf8.decode(klar)) as Map<String, Object?>;
      klar.fillRange(0, klar.length, 0);
      return {
        for (final MapEntry(:key, :value) in alles.entries)
          if (value is String) key: value,
      };
    } catch (_) {
      // OHNE DEN URSPRUENGLICHEN FEHLER: eine FormatException traegt den Text, an dem sie
      // scheiterte, und das waeren hier die Schluessel.
      throw const AblageUnlesbar();
    }
  }

  Future<Map<String, String>> _lade() async {
    final datei = await _datei(), neben = _neben(datei);
    final Uint8List geheim;
    try {
      geheim = await _geduldig(datei.readAsBytes);
    } on PathNotFoundException {
      return _ausDerNebendatei(datei, neben);
    }
    try {
      final alles = _entziffere(geheim);
      // Die Hauptdatei ist da und geht auf: dann braucht den Rest eines frueheren Laufs niemand mehr.
      _weg(neben);
      return alles;
    } on AblageUnlesbar {
      // Endete BitDM beim Hineinschreiben ([_schreibeHinein]), steht daneben die ganze.
      final Map<String, String> alles;
      try {
        alles = _entziffere(await _geduldig(neben.readAsBytes));
      } on Exception {
        // `rethrow` gaebe hier den Fehler der Nebendatei weiter.
        throw const AblageUnlesbar();
      }
      await _speichere(alles);
      return alles;
    }
  }

  /// Keine Hauptdatei. Steht eine ganze daneben, endete BitDM beim allerersten Schreiben im
  /// letzten Schritt.
  Future<Map<String, String>> _ausDerNebendatei(File datei, File neben) async {
    try {
      final alles = _entziffere(await _geduldig(neben.readAsBytes));
      await _geduldig(() => neben.rename(datei.path));
      return alles;
    } on PathNotFoundException {
      return {};
    } on AblageUnlesbar {
      _weg(neben);
      return {};
    }
  }

  static void _weg(File f) {
    try {
      if (f.existsSync()) f.deleteSync();
    } on FileSystemException {
      // Beim naechsten Mal.
    }
  }

  Future<void> _speichere(Map<String, String> alles) async {
    final datei = await _datei(), neben = _neben(datei);
    final klar = utf8.encode(jsonEncode(alles));
    final geheim = zu(klar);
    klar.fillRange(0, klar.length, 0);
    try {
      await _geduldig(() => neben.writeAsBytes(geheim, flush: true));
      // GEGENGELESEN, BEVOR DIE ALTE WEICHT. Danach gaebe es nichts mehr, woran man es merkt.
      if (!mapEquals(_entziffere(await _geduldig(neben.readAsBytes)), alles)) {
        throw const AblageUnlesbar();
      }
    } catch (_) {
      _weg(neben);
      rethrow;
    }
    try {
      await _geduldig(() => neben.rename(datei.path));
    } on FileSystemException {
      await _schreibeHinein(datei, neben, geheim);
    }
  }

  /// WINDOWS TAUSCHT KEINE DATEI AUS, DIE NOCH JEMAND OFFEN HAT, auch wenn der alles erlaubt
  /// (nachgemessen am 25.12.2026). Eine lange Sicherung hielte sonst jedes Speichern auf.
  /// [neben] bleibt liegen, bis die Hauptdatei steht: endet BitDM mittendrin, gilt sie ([_lade]).
  Future<void> _schreibeHinein(File datei, File neben, Uint8List geheim) async {
    final Uint8List vorher;
    try {
      vorher = await _geduldig(datei.readAsBytes);
    } catch (_) {
      _weg(neben);
      rethrow;
    }
    try {
      await _geduldig(() => datei.writeAsBytes(geheim, flush: true));
    } on FileSystemException {
      // Kam gar nichts an, gilt die alte. Sonst bleibt die Nebendatei fuer das naechste Lesen.
      if (listEquals(await _geduldig(datei.readAsBytes), vorher)) _weg(neben);
      rethrow;
    }
    if (listEquals(await _geduldig(datei.readAsBytes), geheim)) _weg(neben);
  }

  @override
  Future<String?> read({required String key, required Map<String, String> options}) async =>
      (await _lade())[key];

  @override
  Future<bool> containsKey({required String key, required Map<String, String> options}) async =>
      (await _lade()).containsKey(key);

  @override
  Future<Map<String, String>> readAll({required Map<String, String> options}) => _lade();

  @override
  Future<void> write(
      {required String key, required String value, required Map<String, String> options}) async {
    final alles = await _lade();
    alles[key] = value;
    await _speichere(alles);
  }

  @override
  Future<void> delete({required String key, required Map<String, String> options}) async {
    final alles = await _lade();
    if (alles.remove(key) == null) return;
    // Eine leere Ablage sagte noch, dass es hier einmal eine gab.
    alles.isEmpty ? await deleteAll(options: options) : await _speichere(alles);
  }

  /// OHNE VORHER ZU LESEN: das geht auch, wenn die Datei nicht mehr aufgeht.
  @override
  Future<void> deleteAll({required Map<String, String> options}) async {
    final datei = await _datei();
    FileSystemException? fehler;
    // Die Nebendatei zuerst: allein gaelte sie als Hauptdatei ([_ausDerNebendatei]).
    for (final f in [_neben(datei), datei]) {
      try {
        await _geduldig(f.delete);
      } on PathNotFoundException {
        // Schon weg.
      } on FileSystemException catch (e) {
        fehler = e;
        // Laesst sie sich nicht entfernen, dann vielleicht leeren.
        try {
          f.writeAsBytesSync(const [], flush: true);
        } on FileSystemException {
          // Dann sagt es der Fehler.
        }
      }
    }
    if (fehler != null) throw fehler;
  }
}
