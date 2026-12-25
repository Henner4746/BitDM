// glas_schrift.dart — die Schrift des Themas "Glas" ausserhalb von Mac und iPhone.
//
// SF PRO UND SF MONO DUERFEN DORT NICHT HIN. Hier stehen Inter und Geist Mono (beide SIL
// OFL 1.1), geschnitten von tool/schrift/glas_schriften.py: gleich hohe Grossbuchstaben und
// gleich hohe Zeilen wie SF bei demselben Schriftgrad. Masse und Grade des Apple-Themas
// gelten deshalb unveraendert.
//
// Die Laufweiten sind auf macOS 27.3.1 gemessen: 700 Zeilen aus BitDM (deutsch und
// englisch) in SF Pro gegen dieselben in dieser Inter. Im Mittel laufen beide gleich breit,
// 93 von 100 Zeilen auf ein Prozent genau. Geist Mono ist je Zeichen genau so breit wie SF
// Mono und braucht nichts davon.

import 'dart:async';

import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter/widgets.dart';

import '../core/glas.dart' show appleHand;
import 'systemschrift.dart' show handGrad;

const glasText = 'BitDM Glas Text';
const glasFest = 'BitDM Glas Fest';
const glasSymbole = 'BitDM Glas Zeichen';

/// Die drei Schriften, geladen erst, wenn sie jemand sieht.
///
/// NICHT UNTER `fonts:` IN DER pubspec.yaml: was dort steht, holt der Browser bei jedem Start,
/// auch fuer alle, die ein anderes Thema haben (285 KB). So kommen sie mit den Einstellungen, in
/// denen die Themenauswahl steht, oder vor dem ersten Bild, wenn das Thema gewaehlt ist.
abstract final class GlasSchriften {
  static const dateien = {
    glasText: 'assets/fonts/Inter-BitDM.ttf',
    glasFest: 'assets/fonts/GeistMono-BitDM.ttf',
    glasSymbole: 'assets/fonts/PhosphorIcons-BitDM.ttf',
  };

  static Future<void>? _laedt;
  static bool _geladen = false;
  static Future<bool>? _laedtZeichen;

  /// Ob alle drei schon da sind.
  static bool get geladen => _geladen;

  /// Nur die Zeichen (72 KB): sie stehen in jedem Thema vor den Menuepunkten und in den
  /// Einstellungen. Sagt, ob sie jetzt da sind. Wirft nie.
  static Future<bool> ladeZeichen() => _laedtZeichen ??= () async {
        try {
          await (FontLoader(glasSymbole)..addFont(rootBundle.load(dateien[glasSymbole]!))).load();
          return true;
        } catch (e) {
          debugPrint('Zeichen fuer die Menues fehlen: $e');
          _laedtZeichen = null;
          return false;
        }
      }();

  /// Wirft nie. Fehlt eine, steht die Schrift des Systems da, und der naechste Aufruf versucht
  /// es noch einmal (im Browser kann kurz das Netz fehlen).
  static Future<void> lade() => _laedt ??= () async {
        try {
          await Future.wait([
            ladeZeichen().then((da) => da ? null : throw StateError(glasSymbole)),
            for (final MapEntry(key: name, value: datei) in dateien.entries)
              if (name != glasSymbole)
                (FontLoader(name)..addFont(rootBundle.load(datei))).load(),
          ]);
          _geladen = true;
        } catch (e) {
          debugPrint('Schriften fuer das Thema Glas fehlen: $e');
          _laedt = null;
        }
      }();
}

/// Schriftgrad, dann die Laufweite in 400, 500, 600 und 700.
const _laufweite = <(double, List<double>)>[
  (9, [.286, .345, .378, .438]),
  (10, [.249, .315, .352, .418]),
  (11, [.210, .282, .323, .395]),
  (12, [.159, .238, .282, .361]),
  (13, [.096, .181, .229, .315]),
  (14, [.035, .127, .178, .271]),
  (15, [-.036, .063, .118, .217]),
  (16, [-.101, .005, .063, .169]),
  (17, [-.207, -.095, -.033, .080]),
  (18, [-.197, -.080, -.020, .097]),
  (19, [-.185, -.066, -.005, .113]),
  (20, [-.293, -.165, -.104, .025]),
  (21, [-.315, -.182, -.119, .016]),
  (22, [-.340, -.200, -.133, .008]),
  (23, [-.321, -.176, -.107, .042]),
  (24, [-.301, -.144, -.075, .081]),
  (25, [-.246, -.088, -.021, .138]),
  (26, [-.173, -.015, .052, .212]),
  (28, [-.127, .044, .113, .283]),
  (30, [-.151, .033, .106, .288]),
  (34, [-.237, -.029, .054, .260]),
];

/// Wie weit Inter bei [g] Punkt laeuft, damit der Text so breit wird wie in SF Pro.
double glasLaufweite(double g, [FontWeight gewicht = FontWeight.w400]) {
  final i = ((gewicht.value - 400) ~/ 100).clamp(0, 3);
  if (g <= _laufweite.first.$1) return _laufweite.first.$2[i];
  for (var n = 1; n < _laufweite.length; n++) {
    final (g1, l1) = _laufweite[n];
    if (g <= g1) {
      final (g0, l0) = _laufweite[n - 1];
      return l0[i] + (l1[i] - l0[i]) * (g - g0) / (g1 - g0);
    }
  }
  return _laufweite.last.$2[i];
}

/// Die optische Groesse. Inters Kleinbuchstaben sind dann so hoch wie die von SF, das mit
/// dem Schriftgrad in die Titelform uebergeht.
double glasOpsz(double g) => (14 + (g - 17) * 4 / 3).clamp(14.0, 27.0);

/// Das Gegenstueck zu `systemschrift`, mit denselben Angaben.
TextStyle glasSchrift(double grad,
    {FontWeight gewicht = FontWeight.w400,
    Color? farbe,
    double? hoehe,
    bool fest = false,
    bool genau = false}) {
  final g = appleHand && !genau ? handGrad(grad) : grad;
  final achse = FontVariation('wght', gewicht.value.clamp(400, 700).toDouble());
  return TextStyle(
    fontFamily: fest ? glasFest : glasText,
    fontSize: g,
    fontWeight: gewicht,
    letterSpacing: fest ? 0 : glasLaufweite(g, gewicht),
    fontVariations: fest ? [achse] : [FontVariation('opsz', glasOpsz(g)), achse],
    color: farbe,
    height: hoehe,
  );
}

/// [stil] in der Festbreite, fuer IDs und Pruefnummern (`_alsKennung`). ANDERS ALS SF MONO
/// folgt Geist Mono dem Gewicht nur ueber die Achse.
TextStyle glasKennung(TextStyle stil) => stil.copyWith(
      fontFamily: glasFest,
      letterSpacing: 0,
      fontVariations: [
        FontVariation('wght', (stil.fontWeight ?? FontWeight.w400).value.clamp(400, 700).toDouble()),
      ],
    );
