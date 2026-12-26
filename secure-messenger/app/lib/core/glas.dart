// glas.dart — das Thema "Liquid Glass" auf Mac und iPhone: der Draht zu
// GlasKanal.swift (macos/Runner und ios/Runner).
//
// Hier steht, OB es Apples Material gibt und wie das System gerade aussieht:
// hell oder dunkel, seine Farben, die Bedienungshilfen, die Titelzone. Wo Glas
// liegt, sagt lib/oberflaeche/glas_ebene.dart; wie das Thema daraus wird,
// lib/oberflaeche/apple_stil.dart.
//
// Vor macOS 26 und vor iOS 26 ist [GlasStand.moeglich] false: dann gibt es das Thema
// nicht, und nichts von hier wird je benutzt.
//
// AUF ANDROID, WINDOWS, LINUX UND IM BROWSER heisst dasselbe Thema "Glas". Dort gibt es keine
// Gegenseite: BitDM zeichnet das Glas selbst (oberflaeche/glas_eigen.dart), und den Stand
// fuellt core/glas_stand_eigen.dart ([GlasStand.eigen]).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Ein iPhone, mit Apples eigenem Glas aus UIKit.
bool get _iphone => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// DIE EINE WEICHE ZWISCHEN DEN ZWEI FASSUNGEN: unter dem Finger (iPhone, Android, Browser auf
/// dem Handy) oder unter dem Zeiger (Mac, Windows, Linux, Browser am Rechner). Unter dem Finger
/// ist alles groesser, Seiten fahren herein, und die Reiter stehen unten.
///
/// GILT NUR IN DIESEM THEMA. Wer ausserhalb davon fragt, prueft vorher, ob es gilt.
bool get appleHand => _iphone || Glas.instanz.stand.value.eigenHand;

/// Ob BitDM das Glas selbst zeichnet (oberflaeche/glas_eigen.dart). Auf Mac und iPhone nie.
bool get eigenesGlas => Glas.instanz.stand.value.eigen;

/// Ein Mass am Mac und dasselbe unter dem Finger.
double mass(double mac, double hand) => appleHand ? hand : mac;

/// Was das System dazu sagt.
@immutable
class GlasStand {
  const GlasStand({
    this.moeglich = false,
    this.dunkel = false,
    this.farben = const {},
    this.ohneTransparenz = false,
    this.mehrKontrast = false,
    this.systemDeckt = false,
    this.aktiv = true,
    this.oben = 0,
    this.ecke = 16,
    this.buendig = false,
    this.eigen = false,
    this.hand = false,
  });

  /// Ob es das Material auf diesem System ueberhaupt gibt (ab macOS 26 und iOS 26).
  final bool moeglich;

  /// Ob das System dunkel gestellt ist.
  final bool dunkel;

  /// Die Farben des Systems in seinem jetzigen Aussehen, unter unseren Namen
  /// (GlasKanal.farben). Durchscheinende bleiben durchscheinend.
  final Map<String, int> farben;

  /// "Transparenz reduzieren" ist an.
  final bool ohneTransparenz;

  /// "Kontrast erhoehen" ist an.
  final bool mehrKontrast;

  /// iOS macht sein Glas dann von selbst deckend. Am Mac tut es BitDM.
  final bool systemDeckt;

  /// Dann bleibt alles deckend: dasselbe Thema, nur ohne Glas.
  bool get deckend => !systemDeckt && (ohneTransparenz || mehrKontrast);

  /// Ob das Fenster vorn liegt. Dahinter ist die Auswahl grau, wie ueberall.
  final bool aktiv;

  /// Hoehe der Titelzone. Die Oberflaeche reicht darunter durch.
  final double oben;

  /// Wie rund die Ecken des Fensters sind.
  final double ecke;

  /// Mac: ob eine Seitenleiste bis an den Rand des Fensters reicht (ab macOS 27) oder mit
  /// Abstand darin schwebt (macOS 26).
  final bool buendig;

  /// Kein Material des Systems, sondern unseres ([eigenesGlas]), und ob es dort unter dem
  /// Finger liegt.
  final bool eigen, hand;
  bool get eigenHand => eigen && hand;

  static GlasStand aus(Map<Object?, Object?> roh) => GlasStand(
        moeglich: roh['moeglich'] == true,
        dunkel: roh['dunkel'] == true,
        farben: {
          if (roh['farben'] case final Map<Object?, Object?> f)
            for (final e in f.entries)
              if (e.value case final int farbe) '${e.key}': farbe,
        },
        ohneTransparenz: roh['ohneTransparenz'] == true,
        mehrKontrast: roh['mehrKontrast'] == true,
        systemDeckt: roh['systemDeckt'] == true,
        aktiv: roh['aktiv'] != false,
        oben: (roh['oben'] as num?)?.toDouble() ?? 0,
        ecke: (roh['ecke'] as num?)?.toDouble() ?? 16,
        buendig: roh['buendig'] == true,
      );

  /// Ob die Farben dieselben sind — sonst waere jeder Fensterwechsel ein neues
  /// Thema.
  bool gleicheFarben(GlasStand o) =>
      o.moeglich == moeglich &&
      o.dunkel == dunkel &&
      o.mehrKontrast == mehrKontrast &&
      o.eigen == eigen &&
      o.hand == hand &&
      mapEquals(o.farben, farben);

  @override
  bool operator ==(Object other) =>
      other is GlasStand &&
      gleicheFarben(other) &&
      other.ohneTransparenz == ohneTransparenz &&
      other.systemDeckt == systemDeckt &&
      other.aktiv == aktiv &&
      other.oben == oben &&
      other.ecke == ecke &&
      other.buendig == buendig;

  @override
  int get hashCode => Object.hash(
      moeglich, dunkel, ohneTransparenz, mehrKontrast, aktiv, oben, ecke, farben.length);
}

class Glas {
  Glas({MethodChannel? kanal}) : _kanal = kanal ?? const MethodChannel('bitdm/glas');

  static Glas instanz = Glas();

  final MethodChannel _kanal;

  /// Wer das Fenster umbaut, wo BitDM das Glas selbst zeichnet (core/glas_stand_eigen.dart).
  void Function({required bool an})? eigen;

  final ValueNotifier<GlasStand> stand = ValueNotifier(const GlasStand());

  bool _an = false;

  /// Fragt den Mac und hoert danach zu. Wirft nie: ohne die Gegenseite gibt es das
  /// Thema eben nicht.
  Future<void> frage() async {
    _kanal.setMethodCallHandler((aufruf) async {
      if (aufruf.method == 'stand') _nimm(aufruf.arguments);
      return null;
    });
    _nimm(await ruf('stand'));
  }

  void _nimm(Object? roh) {
    if (roh is Map) stand.value = GlasStand.aus(roh);
  }

  /// Baut das Fenster fuer das Thema um, oder wieder zurueck. Vorher und danach
  /// meldet der Mac von sich aus nichts.
  void setze({required bool an}) {
    if (_an == an) return;
    _an = an;
    if (eigen case final eigen?) return eigen(an: an);
    unawaited(ruf('setze', {'an': an}).then(_nimm));
  }

  /// Null, wo es den Kanal nicht gibt oder etwas schiefging.
  Future<T?> ruf<T>(String was, [Object? womit]) async {
    try {
      return await _kanal.invokeMethod<T>(was, womit);
    } on MissingPluginException {
      return null; // Weder Mac noch iPhone, oder ein Test.
    } on PlatformException {
      return null; // Dann bleibt es beim letzten Stand.
    }
  }
}
