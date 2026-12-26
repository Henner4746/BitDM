// update_einrichter.dart — was am System haengt: wo das Paket liegt, wie BitDM hier installiert
// ist, und wie eine gepruefte Datei zur neuen Fassung wird.
//
// JE SYSTEM EIN EINRICHTER, alle ueber denselben Kanal `bitdm/update`:
//   Linux    update_linux.dart, linux/runner/update_kanal.cc und update_tausch.cc
//   Windows  windows/runner/update_kanal.cpp, windows/bitdm.iss
//   Mac      macos/Runner/UpdateKanal.swift
//   Android  UpdateKanal.kt
//
// DIE REIHENFOLGE GILT UEBERALL: erst alles, was scheitern kann, dann [UpdateAuftrag.schliesse].
// Danach ist die Datenbank zu und die Oberflaeche tot, zurueck geht es dann nicht mehr.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'update_art.dart';
import 'update_liste.dart';
import 'update_linux.dart';

/// Mit diesen Argumenten startet BitDM nach einem Update: es ist die neue Fassung, oder wieder die
/// alte. Geschrieben werden sie in linux/runner/update_tausch.cc und windows/bitdm.iss.
const String nachUpdateArgument = '--nach-update';
const String updateMisslungenArgument = '--update-misslungen';

/// Eine gepruefte Datei, bereit zum Einrichten.
class UpdateAuftrag {
  const UpdateAuftrag({
    required this.paket,
    required this.soll,
    required this.fassung,
    required this.schliesse,
    required this.beende,
  });

  final File paket;

  /// Was darin stehen muss. GEPRUEFT WIRD HIER NOCH EINMAL, im selben Schritt, in dem die Datei
  /// weitergeht: dazwischen kann sie niemand tauschen.
  final UpdateDatei soll;
  final String fassung;

  /// Macht Verbindung, Schluessel und Datenbank zu (AppState.schliesseFuerUpdate).
  final Future<void> Function() schliesse;

  /// Beendet BitDM.
  final Future<void> Function() beende;
}

/// Das Einrichten hat nicht angefangen. BitDM laeuft weiter, wie es war.
class EinrichtenGescheitert implements Exception {
  const EinrichtenGescheitert(this.grund, {this.falscheDatei = false});
  final String grund;

  /// Die Datei ist nicht mehr die, die geprueft wurde.
  final bool falscheDatei;
  @override
  String toString() => 'EinrichtenGescheitert: $grund';
}

/// Der Mensch hat es sich anders ueberlegt. Kein Fehler.
class EinrichtenAbgelehnt implements Exception {
  const EinrichtenAbgelehnt();
}

abstract class UpdateEinrichter {
  /// Fuer dieses System, oder null, wo es keinen gibt (iPhone, Browser).
  static UpdateEinrichter? hier() => kIsWeb
      ? null
      : switch (defaultTargetPlatform) {
          TargetPlatform.linux => LinuxEinrichter(),
          TargetPlatform.windows => WindowsEinrichter(),
          TargetPlatform.macOS => MacEinrichter(),
          TargetPlatform.android => AndroidEinrichter(),
          _ => null,
        };

  static const MethodChannel kanal = MethodChannel('bitdm/update');

  /// Wie BitDM hier installiert ist. Im Zweifel [UpdateArt.hinweis].
  Future<UpdateArt> art();

  /// Richtet ein. Wirft [EinrichtenGescheitert] oder [EinrichtenAbgelehnt], solange BitDM noch
  /// laeuft wie vorher.
  Future<void> richteEin(UpdateAuftrag a);

  /// Gerufen, wenn es nach [richteEin] doch noch scheitert (nur Android: BitDM laeuft dort weiter,
  /// bis das System fertig ist).
  void Function()? beiFehlschlag;

  /// Raeumt weg, was ein frueherer Tausch liegen liess.
  Future<void> raeume() async {}

  /// Wo Pakete liegen: im eigenen Zwischenordner dieses Kontos. Nicht im Temp-Ordner, dort liegt
  /// Fremdes, und nicht neben der Datenbank, die in Firmennetzen mitwandert.
  Future<Directory> ordner() async => Directory(
      '${(await getApplicationCacheDirectory()).path}${Platform.pathSeparator}update');

  /// Legt [ordner] an.
  Future<Directory> bereiteOrdner() async => (await ordner()).create(recursive: true);

  static Map<String, Object?> angaben(UpdateAuftrag a) => {
        'pfad': a.paket.path,
        'groesse': a.soll.groesse,
        'sha256': a.soll.sha256,
      };

  /// Fragt den Kanal. Ohne Gegenseite, oder wenn sie wirft: null.
  static Future<T?> frage<T>(String was, [Object? angaben]) async {
    try {
      return await kanal.invokeMethod<T>(was, angaben);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

/// Das Setup, still ausgefuehrt. Alles Weitere, auch der Rueckweg, steht in windows/bitdm.iss.
class WindowsEinrichter extends UpdateEinrichter {
  @override
  Future<UpdateArt> art() async =>
      Platform.version.contains('windows_x64') &&
              await UpdateEinrichter.frage<bool>('mitSetup') == true
          ? UpdateArt.windowsSetup
          : UpdateArt.hinweis;

  @override
  Future<void> richteEin(UpdateAuftrag a) async {
    // Prueft und startet in einem Zug (update_kanal.cpp) und antwortet erst, wenn das Setup zwei
    // Sekunden laeuft. Es wartet dann darauf, dass BitDM zu ist.
    switch (await UpdateEinrichter.frage<String>(
        'starteSetup', UpdateEinrichter.angaben(a))) {
      case 'laeuft':
        await a.schliesse();
        await a.beende();
      case 'falscheDatei':
        throw const EinrichtenGescheitert('andere Datei', falscheDatei: true);
      case final grund:
        throw EinrichtenGescheitert('Setup: $grund');
    }
  }
}

/// BitDM oeffnet das Paket, ersetzen muss es der Mensch. Warum nicht mehr: docs/APPLE.md.
class MacEinrichter extends UpdateEinrichter {
  @override
  Future<UpdateArt> art() async => UpdateArt.macPaket;

  @override
  Future<void> richteEin(UpdateAuftrag a) async {
    switch (await UpdateEinrichter.frage<String>(
        'oeffnePaket', UpdateEinrichter.angaben(a))) {
      case 'offen':
        // Der Finder ersetzt kein laufendes Programm.
        await a.schliesse();
        await a.beende();
      case 'falscheDatei':
        throw const EinrichtenGescheitert('andere Datei', falscheDatei: true);
      case 'gehtNichtAuf':
        // Dann legt der Mensch es sich selbst hin und oeffnet es dort (DateiKanal.swift). BitDM
        // bleibt dabei offen, und die Schritte stehen weiter da.
        final Object? wo;
        try {
          wo = await const MethodChannel('bitdm/dateien')
              .invokeMethod<Object>('speichern', {'pfad': a.paket.path, 'name': a.soll.name});
        } on Exception {
          throw const EinrichtenGescheitert('Paket: sichern');
        }
        if (wo == null) throw const EinrichtenAbgelehnt();
      case final grund:
        throw EinrichtenGescheitert('Paket: $grund');
    }
  }
}

/// Die APK geht an den Paketinstallierer von Android, und der fragt selbst noch einmal.
///
/// BitDM SCHLIESST HIER NICHTS: ob und wann jemand auf "Installieren" tippt, erfaehrt es nicht,
/// und Android beendet BitDM dann selbst, wie bei jedem Update aus einem Store.
class AndroidEinrichter extends UpdateEinrichter {
  AndroidEinrichter() {
    UpdateEinrichter.kanal.setMethodCallHandler((aufruf) async {
      if (aufruf.method == 'gescheitert') beiFehlschlag?.call();
    });
  }

  @override
  Future<UpdateArt> art() async =>
      await UpdateEinrichter.frage<bool>('selbstInstalliert') == true
          ? UpdateArt.androidPaket
          : UpdateArt.hinweis;

  @override
  Future<void> richteEin(UpdateAuftrag a) async {
    switch (await UpdateEinrichter.frage<String>(
        'installiere', UpdateEinrichter.angaben(a))) {
      case 'uebergeben':
        return;
      // "Unbekannte Apps installieren" fehlt oder wurde eben erst erteilt; Android zeigt die
      // Einstellung dazu. Oder jemand hat bei der Frage "Abbrechen" getippt.
      case 'abgelehnt':
        throw const EinrichtenAbgelehnt();
      case 'falscheDatei':
        throw const EinrichtenGescheitert('andere Datei', falscheDatei: true);
      case final grund:
        throw EinrichtenGescheitert('Android: $grund');
    }
  }
}
