// fenster_fokus_native.dart — siehe fenster_fokus.dart.

import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';

class FensterFokus with WindowListener {
  FensterFokus(this._beiWechsel);

  final void Function(bool fokus) _beiWechsel;

  /// Ob es hier etwas zu hoeren gibt.
  static bool get hier => defaultTargetPlatform == TargetPlatform.linux;

  bool _hoert = false;

  void hoere() {
    if (!hier) return;
    _hoert = true;
    windowManager.addListener(this);
  }

  void schluss() {
    if (_hoert) windowManager.removeListener(this);
    _hoert = false;
  }

  /// Fragt nach, statt auf den naechsten Wechsel zu warten — wenn Flutter
  /// `inactive` meldet, obwohl das Fenster den Fokus vielleicht laengst hat.
  /// Ohne Antwort gilt, was Flutter sagt.
  Future<void> frage() async {
    bool fokus;
    try {
      fokus = await windowManager.isFocused();
    } catch (_) {
      fokus = false;
    }
    _beiWechsel(fokus);
  }

  @override
  void onWindowFocus() => _beiWechsel(true);

  @override
  void onWindowBlur() => _beiWechsel(false);
}
