// material_farben.dart — das Thema "Material": welche Farben das System gerade hat und ob es
// hell oder dunkel gestellt ist.
//
// AB ANDROID 12 leitet das System seine Farben aus dem Hintergrundbild ab. BitDM fragt sie selbst
// (MaterialFarben.kt), ohne ein Paket dafuer: es sind Farbressourcen, die jede App lesen darf.
// Ueberall sonst gibt es sie nicht, dann gilt Googles veroeffentlichte Grundfarbe
// (oberflaeche/m3_stil.dart).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Was das System dazu sagt.
@immutable
class MaterialStand {
  const MaterialStand({this.dunkel = false, this.farben = const {}});

  /// Ob das System dunkel gestellt ist. Gilt fuer den Eintrag, der dem System folgt.
  final bool dunkel;

  /// Die Farben des Systems unter ihren Namen aus `android.R.color`, ohne "system_":
  /// 'accent1_600', 'neutral2_100', ab Android 14 auch 'primary_light', 'surface_container_dark'.
  /// Leer, wo es keine gibt.
  final Map<String, int> farben;

  MaterialStand copyWith({bool? dunkel, Map<String, int>? farben}) =>
      MaterialStand(dunkel: dunkel ?? this.dunkel, farben: farben ?? this.farben);

  @override
  bool operator ==(Object other) =>
      other is MaterialStand && other.dunkel == dunkel && mapEquals(other.farben, farben);

  @override
  int get hashCode => Object.hash(dunkel, farben.length, farben['accent1_600']);
}

class MaterialFarben with WidgetsBindingObserver {
  MaterialFarben({MethodChannel? kanal}) : _kanal = kanal ?? const MethodChannel('bitdm/farben');

  static MaterialFarben instanz = MaterialFarben();

  final MethodChannel _kanal;
  final ValueNotifier<MaterialStand> stand = ValueNotifier(const MaterialStand());
  bool _horcht = false;

  /// Vor dem ersten Bild, und noch einmal mit dem Fenster. Wirft nie.
  Future<void> starte() async {
    if (!_horcht) {
      _horcht = true;
      WidgetsBinding.instance.addObserver(this);
    }
    didChangePlatformBrightness();
    await frage();
  }

  /// Nur Android kennt den Kanal; ein Test und jeder Rechner nicht.
  Future<void> frage() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final Map<Object?, Object?>? roh;
    try {
      roh = await _kanal.invokeMethod<Map<Object?, Object?>>('farben');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
    stand.value = stand.value.copyWith(farben: {
      for (final MapEntry(key: k, value: v) in (roh ?? const {}).entries)
        if (k is String && v is int) k: v,
    });
  }

  @override
  void didChangePlatformBrightness() => stand.value = stand.value.copyWith(
      dunkel: WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark);

  /// ANDERES HINTERGRUNDBILD, ANDERE FARBEN: Android sagt es keiner App im Lauf, die sich nicht
  /// neu aufbauen laesst. Beim Zurueckkommen wird deshalb nachgesehen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(frage());
  }
}
