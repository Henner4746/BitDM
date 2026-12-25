// glas_guete.dart — welche Fassung vom eigenen Glas dieses Geraet schafft.
//
// GEMESSEN STATT GERATEN: eine Liste von Geraeten waere am Tag darauf alt. Angefangen wird
// mit der schoenen Fassung, und solange sich etwas bewegt, wird auf den Takt gesehen. Kommt
// jedes achte Bild zu spaet, gilt ab dem naechsten Bild die naechsteinfachere, und dabei
// bleibt es (die App merkt sich das). Hinauf geht es nicht von selbst: das spraenge hin und her.
//
// DER TAKT UND NICHT DIE ZEICHENZEIT: die nennt Flutter zwar, aber nur, was der Prozessor
// braucht. Ist die Grafik zu langsam, sieht man das nur daran, dass Bilder ausbleiben.

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

enum GlasStufe {
  /// Fast deckende Flaechen mit Glanzkante, gar kein Filter. Fuer Geraete ohne brauchbare Grafik.
  flach,

  /// Weichzeichner, Farbe, Glanzkante. Kein eigener Shader.
  einfach,

  /// Dazu die Brechung.
  brechend,
}

/// Woher die Brechung ihr Bild nimmt (glas_eigen.dart).
enum GlasWeg { filter, bild, ringe }

abstract final class GlasGuete {
  static GlasWeg weg = ui.ImageFilter.isShaderFilterSupported
      ? GlasWeg.filter
      : kIsWeb && !const bool.fromEnvironment('dart.tool.dart2wasm')
          ? GlasWeg.ringe
          : GlasWeg.bild;

  static final stufe = ValueNotifier(GlasStufe.brechend);

  /// Die gemerkte Stufe vom letzten Mal, oder von vorn mit der schoensten.
  static void nimm(String? name) => stufe.value =
      GlasStufe.values.where((s) => s.name == name).firstOrNull ?? GlasStufe.brechend;

  /// Skia: Bildpunkte je Punkt in dem Bild, aus dem die Linse liest. Der Inhalt darunter ist
  /// ohnehin 3,5 Punkt weich (glas_rand.dart).
  static double feinheit = 1.5;

  /// Impeller: Nebel, Brechung und weicher Rand teilen sich einen Hintergrund.
  static bool teilen = true;

  /// Nur im Labor: zeigt das Bild, aus dem die Linse liest.
  static bool zeigBild = false;

  /// Das macht die App dauerhaft, wenn sie von selbst heruntergeht.
  static void Function()? gemerkt;

  static final _wache = GlasWache(() {
    if (stufe.value == GlasStufe.flach) return;
    stufe.value = GlasStufe.values[stufe.value.index - 1];
    if (stufe.value == GlasStufe.flach) halt();
    gemerkt?.call();
  });
  static bool _an = false;

  /// Von da an wird zugesehen. Ohne Bilder kostet das nichts.
  static void sieh() {
    if (_an || stufe.value == GlasStufe.flach) return;
    _an = true;
    SchedulerBinding.instance.addTimingsCallback(_nimm);
  }

  static void halt() {
    if (!_an) return;
    _an = false;
    SchedulerBinding.instance.removeTimingsCallback(_nimm);
  }

  static void _nimm(List<FrameTiming> t) {
    final hertz = ui.PlatformDispatcher.instance.views.firstOrNull?.display.refreshRate ?? 60;
    for (final x in t) {
      _wache.bild(
        beginn: x.timestampInMicroseconds(ui.FramePhase.vsyncStart),
        rechnen: x.buildDuration.inMicroseconds,
        zeichnen: x.rasterDuration.inMicroseconds,
        takt: 1e6 / (hertz > 1 ? hertz : 60),
      );
    }
  }
}

/// Zaehlt, wie viele Bilder in einer laufenden Bewegung zu spaet kommen.
class GlasWache {
  GlasWache(this.zuLangsam);

  final void Function() zuLangsam;

  /// So viele Bilder werden zusammen betrachtet, und so viele davon duerfen zu spaet sein.
  static const fenster = 48, erlaubt = 6;

  final _spaet = <bool>[];
  int _vorher = 0, _anfang = 0, _elend = 0;

  void _vonVorn(int jetzt) {
    _spaet.clear();
    _elend = 0;
    _anfang = jetzt;
  }

  void bild({required int beginn, required int rechnen, required int zeichnen, required double takt}) {
    final abstand = beginn - _vorher;
    _vorher = beginn;
    // LAENGER ALS EINE ZEHNTELSEKUNDE HEISST: es hat sich nichts bewegt. Es sei denn, so lange
    // wurde gezeichnet: dann ist das Geraet nur sehr langsam.
    if (abstand <= 0 || abstand > 100000 && zeichnen < abstand * 0.3) return _vonVorn(beginn);
    // Nach einer Pause gehoert die erste halbe Sekunde niemandem: da laedt noch alles.
    if (beginn - _anfang < 500000) return;
    // Hat BitDM selbst zu lange gerechnet, kann das Glas nichts dafuer.
    if (rechnen > takt) return;
    _elend = zeichnen > takt * 5 ? _elend + 1 : 0;
    // DIE ZEICHENZEIT ALLEIN SAGT WENIG: ist Flutter dem Schirm ein Bild voraus, wartet es mit
    // und meldet einen ganzen Takt, auch wenn alles fluessig ist (gemessen).
    _spaet.add(abstand > takt * 1.5 || zeichnen > takt * 1.5);
    if (_spaet.length > fenster) _spaet.removeAt(0);
    if (_elend >= 6 || _spaet.length == fenster && _spaet.where((s) => s).length > erlaubt) {
      _vonVorn(beginn);
      zuLangsam();
    }
  }
}
