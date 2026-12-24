// glas.dart — Liquid Glass am Mac: der Draht zu GlasKanal.swift.
//
// Hier steht nur, OB es Glas gibt und WO es liegt. Wie die Oberflaeche dafuer
// Platz laesst, steht in lib/oberflaeche/glas_flaeche.dart.
//
// AB WERK AUS (AppPreferences.glas). Auf anderen Plattformen und vor macOS 26
// ist [GlasStand.moeglich] false: dann gibt es keinen Schalter, und nichts von
// hier wird je benutzt.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

/// Was der Mac dazu sagt.
@immutable
class GlasStand {
  const GlasStand({this.moeglich = false, this.ausgesetzt = false, this.oben = 0});

  /// Ob es das Material auf diesem System ueberhaupt gibt (ab macOS 26).
  final bool moeglich;

  /// "Transparenz reduzieren" oder "Kontrast erhoehen" ist an. Dann bleibt
  /// alles deckend, gleich, was in BitDM eingestellt ist.
  final bool ausgesetzt;

  /// Hoehe der Titelleiste. Mit Glas reicht die Oberflaeche darunter durch.
  final double oben;

  @override
  bool operator ==(Object other) =>
      other is GlasStand &&
      other.moeglich == moeglich &&
      other.ausgesetzt == ausgesetzt &&
      other.oben == oben;

  @override
  int get hashCode => Object.hash(moeglich, ausgesetzt, oben);
}

class Glas {
  Glas({MethodChannel? kanal}) : _kanal = kanal ?? const MethodChannel('bitdm/glas');

  static Glas instanz = Glas();

  final MethodChannel _kanal;

  final ValueNotifier<GlasStand> stand = ValueNotifier(const GlasStand());

  bool _an = false;
  bool _dunkel = true;
  final Map<String, List<double>> _flaechen = {};
  bool _geplant = false;
  Map<String, Object?>? _zuletzt;

  /// Fragt den Mac und hoert danach zu, wenn sich die Bedienungshilfen aendern.
  /// Wirft nie: ohne die Gegenseite gibt es eben kein Glas.
  Future<void> frage() async {
    _kanal.setMethodCallHandler((aufruf) async {
      if (aufruf.method == 'stand') _nimm(aufruf.arguments);
      return null;
    });
    try {
      _nimm(await _kanal.invokeMethod<Object?>('stand'));
    } on MissingPluginException {
      // Kein Mac, oder ein Test.
    } on PlatformException {
      // Ebenso.
    }
  }

  void _nimm(Object? roh) {
    if (roh is! Map) return;
    stand.value = GlasStand(
      moeglich: roh['moeglich'] == true,
      ausgesetzt: roh['ausgesetzt'] == true,
      oben: (roh['oben'] as num?)?.toDouble() ?? 0,
    );
  }

  /// Ein und aus, und zu welchem Thema das Glas passen soll.
  void setze({required bool an, required bool dunkel}) {
    if (_an == an && _dunkel == dunkel) return;
    _an = an;
    _dunkel = dunkel;
    if (!an) _flaechen.clear();
    _plane();
  }

  /// Wo die Flaeche [id] im Fenster liegt, in logischen Pixeln von oben links.
  void melde(String id, Rect lage, double rundung) {
    final neu = [lage.left, lage.top, lage.width, lage.height, rundung];
    if (listEquals(_flaechen[id], neu)) return;
    _flaechen[id] = neu;
    _plane();
  }

  void vergiss(String id) {
    if (_flaechen.remove(id) != null) _plane();
  }

  /// EINMAL JE BILD, nicht je Flaeche: beim Ziehen am Fensterrand aendern sich
  /// alle drei zugleich, und halb umgestellt saehe man den Schreibtisch.
  void _plane() {
    if (_geplant) return;
    _geplant = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _geplant = false;
      unawaited(_schicke());
    });
    // Kommt gerade keins (Umschalten ohne Bewegung), eins anfordern.
    SchedulerBinding.instance.scheduleFrame();
  }

  Future<void> _schicke() async {
    final jetzt = <String, Object?>{
      'an': _an,
      'dunkel': _dunkel,
      'flaechen': {for (final e in _flaechen.entries) e.key: e.value},
    };
    // Nie eingeschaltet: dann erfaehrt der Mac auch nichts davon.
    if (_zuletzt == null && !_an) return;
    _zuletzt = jetzt;
    try {
      await _kanal.invokeMethod<void>('setze', jetzt);
    } on MissingPluginException {
      // Kein Mac, oder ein Test.
    } on PlatformException {
      // Dann bleibt es beim letzten Stand.
    }
  }
}
