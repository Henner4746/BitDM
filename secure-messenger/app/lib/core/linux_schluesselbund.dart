// linux_schluesselbund.dart — den Eintrag von BitDM im Schluesselbund unter Linux
// entfernen, ohne dass die Oberflaeche steht. Gegenstelle:
// linux/runner/schluesselbund.cc.
//
// WARUM NICHT UEBER DAS PAKET (nachgelesen in flutter_secure_storage_linux 3.0.3,
// linux/include/Secret.hpp):
//   - Es ruft libsecret im Hauptfaden und wartet dort. Dart laeuft im selben
//     Faden; bis der Schluesselbund antwortet, laeuft auch keine Frist ab.
//   - Es oeffnet einen gesperrten Schluesselbund vor JEDEM Zugriff, also mit
//     einem Fenster des Systems.
//   - Alle Werte liegen in EINEM Eintrag als JSON. Beim Loeschen schreibt es
//     den Rest zurueck, zuletzt ein leeres `{}`.
//
// Was in dem Eintrag steht, weiss diese Datei nicht: Identitaet und Wallet
// benutzen sie beide.

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Der Schluesselbund ist gesperrt, oder das Entsperren wurde abgelehnt.
class SchluesselbundGesperrt implements Exception {
  const SchluesselbundGesperrt();
  @override
  String toString() => 'SchluesselbundGesperrt';
}

class LinuxSchluesselbund {
  LinuxSchluesselbund._();

  static const _kanal = MethodChannel('bitdm/schluesselbund');

  /// Ob es ihn hier gibt.
  static bool get gibtEs => !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

  static Future<void> _reihe = Future<void>.value();

  /// EINER NACH DEM ANDEREN. Das Paket liest den ganzen Eintrag und schreibt
  /// ihn wieder; ein Loeschen dazwischen naehme einen neuen Wert mit.
  static Future<T> nacheinander<T>(Future<T> Function() zugriff) {
    final lauf = _reihe.then((_) => zugriff());
    _reihe = lauf.then((_) {}, onError: (_) {});
    return lauf;
  }

  /// Entfernt den ganzen Eintrag, mit allem darin.
  ///
  /// [still]: ohne Nachfrage. Ist der Schluesselbund gesperrt, bleibt alles, wie
  /// es ist. Sonst darf das System nach dem Passwort fragen; BitDM laeuft
  /// dabei weiter. Beide Male [SchluesselbundGesperrt], wenn er zu bleibt.
  static Future<void> loescheGanz({required bool still}) =>
      nacheinander(() => _loesche(still: still));

  static Future<void> _loesche({required bool still}) async {
    final weg = await _kanal.invokeMethod<bool>('loesche', {'still': still});
    if (weg != true) throw const SchluesselbundGesperrt();
  }

  /// Nach dem Loeschen EINES Wertes: steht sonst nichts mehr darin, geht auch
  /// der Eintrag. Wirft nie, der Wert selbst ist da schon weg.
  ///
  /// NUR AUS [nacheinander] HERAUS rufen (geraetespeicher.dart, loescheEintrag):
  /// sonst ginge ein Schreiben dazwischen verloren.
  static Future<void> raeumeLeeren(FlutterSecureStorage speicher) async {
    try {
      if ((await speicher.readAll()).isEmpty) await _loesche(still: true);
    } catch (_) {
      // Dann beim naechsten Mal.
    }
  }
}
