// qr_kamera.dart — QR-Codes mit der Kamera des Macs, ueber QrKamera.swift.
//
// Auf Android und dem iPhone liest lib/qr_scan_screen.dart. Windows und Linux
// haben beides nicht; dort bleibt "QR-Bild öffnen".

import 'package:flutter/services.dart';

/// Warum die Kamera nicht aufging.
enum QrKameraHindernis { keineKamera, keinZugriff }

class QrKamera {
  static const _kanal = MethodChannel('bitdm/qr');

  /// Oeffnet das Kamerafenster und wartet auf einen Code, den [passt] annimmt.
  /// `code` ist null, wenn abgebrochen wurde oder es ein [QrKameraHindernis]
  /// gab. Wirft nie.
  static Future<({String? code, QrKameraHindernis? hindernis})> scanne({
    required String titel,
    required String hinweis,
    required String abbrechen,
    required String fremderCode,
    required bool Function(String) passt,
  }) async {
    _kanal.setMethodCallHandler(
        (c) async => c.method == 'gelesen' && passt(c.arguments as String));
    try {
      final code = await _kanal.invokeMethod<String>('scanne', {
        'titel': titel,
        'hinweis': hinweis,
        'abbrechen': abbrechen,
        'fremderCode': fremderCode,
      });
      return (code: code, hindernis: null);
    } on PlatformException catch (e) {
      return (
        code: null,
        hindernis: switch (e.code) {
          'RECHTE' => QrKameraHindernis.keinZugriff,
          'KEINE_KAMERA' => QrKameraHindernis.keineKamera,
          _ => null, // laeuft schon
        }
      );
    } on MissingPluginException {
      return (code: null, hindernis: QrKameraHindernis.keineKamera);
    } finally {
      _kanal.setMethodCallHandler(null);
    }
  }

  /// Schliesst das Fenster, etwa beim Sperren. Wirft nie.
  static Future<void> schliesse() async {
    try {
      await _kanal.invokeMethod<void>('schliesse');
    } on MissingPluginException {
      // Kein Mac.
    } on PlatformException {
      // Schon zu.
    }
  }
}
