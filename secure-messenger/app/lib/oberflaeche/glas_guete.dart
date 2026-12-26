// glas_guete.dart — welche Fassung vom eigenen Glas dieses Geraet schafft.
//
// GEMESSEN STATT GERATEN: eine Liste von Geraeten waere am Tag darauf alt. Angefangen wird
// mit der schoenen Fassung, und solange sich etwas bewegt, wird auf den Takt gesehen
// ([GlasWache]). Stockt es, gilt die naechsteinfachere ([GlasUrteil]).
//
// BRINGT DAS NICHTS, WAR ES NICHT DAS GLAS: dann kommt die schoene Fassung zurueck, und bis zum
// naechsten Start ist Ruhe. Nur was wirklich half, merkt sich die App. Ohne diese Probe genuegte
// ein Rechner, der gerade etwas anderes tat, und das Glas war fuer immer flach.
//
// DER TAKT UND NICHT DIE ZEICHENZEIT: die nennt Flutter zwar, aber nur, was der Prozessor
// braucht. Ist die Grafik zu langsam, sieht man das nur daran, dass Bilder ausbleiben.
//
// IM BROWSER ZEICHNET EIN ANDERER PROZESS, und Flutter erfaehrt nie, wie lange. Ohne Grafikkarte
// kam beim Tippen alle 800 Millisekunden ein Bild, gemeldet waren 8, und das galt als Ruhe.
// Darum wird der Browser gefragt, wann er wieder frei ist (glas_takt.dart).

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../core/browser/glas_takt.dart';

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

  /// Mehr wird hier gar nicht erst versucht. Ohne Grafikkarte dauert im Browser jedes Bild mit
  /// Filter fast eine Sekunde, auch das mit der einfachen Fassung.
  static final hoechstens =
      kIsWeb && browserOhneGrafik() ? GlasStufe.flach : GlasStufe.brechend;

  static final stufe = ValueNotifier(hoechstens);

  static String _gemerkteStufe = '';

  /// Die gemerkte Stufe vom letzten Mal, oder leer: von vorn mit der schoensten. Darf bei jeder
  /// Regung der App gerufen werden: es zaehlt nur, was neu ist, sonst waere jede Probe gleich
  /// wieder zu Ende.
  static void nimm(String name) {
    if (name == _gemerkteStufe) return;
    _gemerkteStufe = name;
    final gemerkt = GlasStufe.values.where((s) => s.name == name).firstOrNull ?? hoechstens;
    final neu = gemerkt.index < hoechstens.index ? gemerkt : hoechstens;
    if (neu == stufe.value) return;
    halt();
    _urteil = GlasUrteil();
    stufe.value = neu;
  }

  /// Skia: Bildpunkte je Punkt in dem Bild, aus dem die Linse liest. Der Inhalt darunter ist
  /// ohnehin 3,5 Punkt weich (glas_rand.dart).
  static double feinheit = 1.5;

  /// Impeller: Nebel, Brechung und weicher Rand teilen sich einen Hintergrund.
  static bool teilen = true;

  /// Nur im Labor: zeigt das Bild, aus dem die Linse liest.
  static bool zeigBild = false;

  /// Das macht die App dauerhaft, wenn eine einfachere Fassung geholfen hat.
  static void Function()? gemerkt;

  static GlasUrteil _urteil = GlasUrteil();
  static final _wache = GlasWache((langsam) {
    switch (_urteil.fenster(langsam, stufe.value)) {
      case (final neu?, final merken):
        stufe.value = neu;
        if (merken) gemerkt?.call();
      case (null, true):
        gemerkt?.call();
      case (null, false):
    }
    if (_urteil.fertig) halt();
  });
  static bool _an = false;

  /// Von da an wird zugesehen. Ohne Bilder kostet das nichts.
  static void sieh() {
    if (_an || _urteil.fertig || stufe.value == GlasStufe.flach) return;
    _an = true;
    if (kIsWeb) {
      if (!_wartet) _nachDemBild();
      return;
    }
    SchedulerBinding.instance.addTimingsCallback(_nimm);
  }

  static void halt() {
    if (!_an) return;
    _an = false;
    if (!kIsWeb) SchedulerBinding.instance.removeTimingsCallback(_nimm);
  }

  /// Ein Ruf nach dem Bild laesst sich nicht zuruecknehmen: so wird nie ein zweiter bestellt.
  static bool _wartet = false;

  static void _nachDemBild() {
    _wartet = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _wartet = false;
      if (!_an) return;
      _nachDemBild();
      final beginn = SchedulerBinding.instance.currentSystemFrameTimeStamp.inMicroseconds;
      final gebaut = browserJetzt();
      browserWiederFrei((wann) {
        if (!_an) return;
        if (wann == null) return _wache.pause(browserJetzt());
        _wache.bild(
            beginn: beginn, rechnen: gebaut - beginn, zeichnen: wann - gebaut, takt: _takt);
      });
    });
  }

  static double get _takt {
    final hertz = ui.PlatformDispatcher.instance.views.firstOrNull?.display.refreshRate ?? 60;
    return 1e6 / (hertz > 1 ? hertz : 60);
  }

  static void _nimm(List<FrameTiming> t) {
    for (final x in t) {
      _wache.bild(
        beginn: x.timestampInMicroseconds(ui.FramePhase.vsyncStart),
        rechnen: x.buildDuration.inMicroseconds,
        zeichnen: x.rasterDuration.inMicroseconds,
        takt: _takt,
      );
    }
  }
}

/// Sieht in einer laufenden Bewegung auf den Abstand der Bilder und meldet je [fenster] Bilder,
/// wie viel zu langsam sie im Mittel kamen: 1 ist im Takt, 2 ist jedes zweite ausgefallen.
class GlasWache {
  GlasWache(this.melde);

  final void Function(double langsam) melde;

  /// So viele Bilder werden zusammen betrachtet.
  static const fenster = 48;

  /// Schneller als 90 Bilder je Sekunde verlangt hier niemand, auch auf einem Schirm mit 120.
  static const schnellstens = 1e6 / 90;

  /// So viele sehr langsame Bilder hintereinander genuegen, oder [elendKurz], wenn sie zusammen
  /// schon [elendZeit] Mikrosekunden brauchten: bei einem Bild je Sekunde wartet niemand auf sechs.
  static const elendLang = 6, elendKurz = 3, elendZeit = 2000000;

  var _summe = 0.0;
  int _anzahl = 0, _vorher = 0, _anfang = 0, _elend = 0, _elendSeit = 0;

  void _leere() {
    _summe = 0;
    _anzahl = _elend = 0;
  }

  /// Es war nichts zu sehen: [jetzt] faengt alles von vorn an.
  void pause(int jetzt) {
    _leere();
    _vorher = _anfang = jetzt;
  }

  void bild({required int beginn, required int rechnen, required int zeichnen, required double takt}) {
    final abstand = beginn - _vorher;
    _vorher = beginn;
    // LAENGER ALS EINE ZEHNTELSEKUNDE HEISST: es hat sich nichts bewegt. Es sei denn, so lange
    // wurde gezeichnet: dann ist das Geraet nur sehr langsam.
    if (abstand <= 0 || abstand > 100000 && zeichnen < abstand * 0.3) {
      return pause(beginn);
    }
    // Nach einer Pause gehoert die erste halbe Sekunde niemandem: da laedt noch alles.
    if (beginn - _anfang < 500000) return;
    // Hat BitDM selbst zu lange gerechnet, kann das Glas nichts dafuer. Es sei denn, gezeichnet
    // wurde noch viel laenger.
    if (rechnen > takt && rechnen * 3 > zeichnen) return;
    if (zeichnen <= takt * 5) {
      _elend = 0;
    } else if (_elend++ == 0) {
      _elendSeit = beginn;
    }
    _summe += abstand / math.max(takt, schnellstens);
    final genug = _elend >= elendLang ||
        _elend >= elendKurz && beginn + rechnen + zeichnen - _elendSeit >= elendZeit;
    if (++_anzahl < fenster && !genug) return;
    final langsam = _summe / _anzahl;
    _leere();
    melde(langsam);
  }
}

/// Was aus den Meldungen der [GlasWache] folgt.
class GlasUrteil {
  /// Ab hier stockt es (unter 48 von 60 Bildern je Sekunde), und so oft hintereinander muss es
  /// das. Nach einem Wechsel wird genauso lange nachgemessen.
  static const zuLangsam = 1.25, oft = 2;

  /// Ab hier (unter 6 von 60 Bildern je Sekunde) wird die mittlere Fassung uebersprungen: es ist
  /// das Weichzeichnen, das so lange dauert, und das hat sie auch.
  static const hoffnungslos = 10.0;

  /// Es bleibt, wie es ist, bis zum naechsten Start.
  bool fertig = false;

  final _werte = <double>[];

  /// Auf Probe: was vorher galt, und wie langsam es war.
  (GlasStufe, double)? _vorher;

  /// Die neue Stufe oder null, und ob sich die App merken soll, was dann gilt.
  (GlasStufe?, bool) fenster(double langsam, GlasStufe jetzt) {
    if (fertig) return (null, false);
    if (_vorher == null && langsam <= zuLangsam) {
      _werte.clear();
      return (null, false);
    }
    _werte.add(langsam);
    if (_werte.length < oft) return (null, false);
    final mittel = _werte.reduce((a, b) => a + b) / _werte.length;
    _werte.clear();
    if (_vorher case (final war, final wie)) {
      // GEHOLFEN HAT ES, wenn mindestens die Haelfte dessen weg ist, was gefehlt hat.
      if (mittel <= zuLangsam || mittel - 1 <= (wie - 1) / 2) {
        _vorher = null;
        fertig = jetzt == GlasStufe.flach;
        return (null, true);
      }
      if (jetzt == GlasStufe.flach) {
        fertig = true;
        return (war, false);
      }
    } else {
      if (jetzt == GlasStufe.flach) {
        fertig = true;
        return (null, false);
      }
      _vorher = (jetzt, mittel);
      if (mittel >= hoffnungslos) return (GlasStufe.flach, false);
    }
    return (GlasStufe.values[jetzt.index - 1], false);
  }
}
