// glas_stand_eigen.dart — das Thema "Glas" auf Android, Windows, Linux und im Browser: wie das
// System gerade aussieht. Auf Mac und iPhone sagt das GlasKanal.swift (glas.dart).
//
// HELL ODER DUNKEL, KONTRAST UND DURCHSICHT kommen vom System, die Farben nicht: es sind die
// festen aus apple_stil.dart, auf jedem Geraet dieselben.
//
// WER WAS SAGT:
//  * hell und dunkel: Flutter, ueberall, auch im Lauf
//  * hoher Kontrast: Flutter unter Windows und Linux, MainActivity.kt unter Android (dort
//    kennt Flutter ihn nicht), der Browser selbst
//  * weniger Durchsicht: nur der Browser. Android, Windows und Linux nennen es niemandem, der
//    nur mit Flutter fragt.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'browser/glas_wunsch.dart';
import 'glas.dart';

class EigenerGlasStand with WidgetsBindingObserver {
  EigenerGlasStand._();

  static EigenerGlasStand? _da;

  /// Ob BitDM das Glas auf diesem System selbst zeichnet.
  static bool get hier =>
      kIsWeb ||
      switch (defaultTargetPlatform) {
        TargetPlatform.android || TargetPlatform.windows || TargetPlatform.linux => true,
        _ => false,
      };

  /// AM GERAET UND NICHT AN DER BREITE: unter dem Finger braucht es 44 Punkt, gleich, wie breit
  /// der Schirm ist. Ein schmales Fenster am Rechner hat seine eigene Anordnung.
  static bool get _hand => switch (defaultTargetPlatform) {
        TargetPlatform.android || TargetPlatform.iOS => true,
        _ => false,
      };

  /// Vor dem ersten Bild. Wirft nie.
  static Future<void> starte() async {
    if (!hier || _da != null) return;
    final da = _da = EigenerGlasStand._();
    Glas.instanz.eigen = da._baueUm;
    WidgetsBinding.instance.addObserver(da);
    if (kIsWeb) glasWunschHorche(da._lies);
    da._lies();
    await da._frageKontrast();
  }

  static const _kanal = MethodChannel('bitdm/fenster');

  bool _kontrast = false;

  Future<void> _frageKontrast() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      _kontrast = await _kanal.invokeMethod<bool>('hoherKontrast') ?? false;
    } on MissingPluginException {
      return; // Ein Start ohne Fenster (Empfangsdienst).
    } on PlatformException {
      return;
    }
    _lies();
  }

  void _lies() {
    final d = WidgetsBinding.instance.platformDispatcher;
    final wunsch = glasWunsch();
    Glas.instanz.stand.value = GlasStand(
      moeglich: true,
      eigen: true,
      hand: _hand,
      dunkel: d.platformBrightness == Brightness.dark,
      mehrKontrast: _kontrast || wunsch.mehrKontrast || d.accessibilityFeatures.highContrast,
      ohneTransparenz: wunsch.ohneTransparenz,
      // Unter dem Finger macht es die Glasebene selbst deckend, wie auf dem iPhone das System.
      systemDeckt: _hand,
      buendig: true,
    );
  }

  @override
  void didChangePlatformBrightness() => _lies();
  @override
  void didChangeAccessibilityFeatures() => _lies();

  /// Android meldet den Kontrast nicht von selbst: beim Zurueckkommen wird nachgesehen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_frageKontrast());
  }

  /// Android bis 14 legt die App sonst zwischen Uhr und Knopfleiste. Das Glas-Thema reicht
  /// darunter durch; alle anderen bekommen zurueck, was sie hatten.
  void _baueUm({required bool an}) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    unawaited(an
        ? SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)
        : SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values));
  }
}
