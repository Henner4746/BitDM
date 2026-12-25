// lesbar.dart — Lesbarkeit: Kontrast, Schriftgroesse, "Hoher Kontrast".
//
// WARUM ES DAS GIBT. Die Paletten in data.dart sind const und bleiben, wie sie
// sind. Die gedaempften Schriftfarben `muted` und `dim` kommen darin aber auf
// die Flaechen `bg`, `surf`, `surf2` und `tint` nicht ueberall auf 4,5 : 1
// (die Grenze der WCAG fuer kleine Schrift); `dim` liegt bei ein paar Themen
// um 3 : 1. Statt jede der ueber 200 Stellen einzeln anzufassen, wird die
// Palette EINMAL zwischen Thema und Oberflaeche angehoben: [lesbarePalette].
// Die Farbtoene bleiben erkennbar, es wird nur so weit zur hellen bzw. dunklen
// Seite geschoben, wie der Kontrast es braucht.
//
// Die Schriftgroesse wirkt ueber [LesbarSkalierer], der in `MediaQuery`
// haengt: die Einstellung (normal / gross / sehr gross) MAL die des Systems.

import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../data.dart';

/// Kontrastverhaeltnis zweier Farben nach WCAG 2.x: 1 (gleich) bis 21
/// (schwarz auf weiss). Durchscheinende Farben werden nicht ueberblendet; die
/// Aufrufer reichen deckende Farben herein.
double kontrastVerhaeltnis(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hell = math.max(la, lb);
  final dunkel = math.min(la, lb);
  return (hell + 0.05) / (dunkel + 0.05);
}

/// Mindestkontrast fuer kleine Schrift (WCAG AA).
const double mindestKontrast = 4.5;

/// Mindestkontrast bei "Hoher Kontrast" (WCAG AAA fuer Schrift).
const double mindestKontrastHoch = 7.0;

/// Mindestkontrast fuer Linien und Rahmen bei "Hoher Kontrast" (WCAG 1.4.11).
const double mindestKontrastLinie = 3.0;

/// Kleinste Schrift in Punkt, die die App zeichnet. Darunter wird angehoben:
/// 8 bis 9,5 Punkt sind auf einem Handy nicht zu lesen.
const double kleinsteSchrift = 10.0;

/// Der schlechteste Kontrast von [vorn] gegen alle [hintergruende].
double schlechtesterKontrast(Color vorn, Iterable<Color> hintergruende) =>
    hintergruende.map((h) => kontrastVerhaeltnis(vorn, h)).reduce(math.min);

/// Schiebt [vorn] so wenig wie noetig Richtung Weiss (auf dunklem Grund) bzw.
/// Schwarz (auf hellem), bis es gegen JEDEN der [hintergruende] mindestens
/// [mindest] erreicht. Reicht es auch bei vollem Weiss/Schwarz nicht, kommt
/// das zurueck. Hat die Farbe den Kontrast schon, bleibt sie unveraendert.
Color hebeAn(Color vorn, List<Color> hintergruende, double mindest) {
  if (schlechtesterKontrast(vorn, hintergruende) >= mindest) return vorn;
  final mittel = hintergruende.map((h) => h.computeLuminance()).reduce((a, b) => a + b) /
      hintergruende.length;
  final ziel = mittel < 0.4 ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
  if (schlechtesterKontrast(ziel, hintergruende) < mindest) return ziel;
  var lo = 0.0, hi = 1.0;
  for (var i = 0; i < 14; i++) {
    final m = (lo + hi) / 2;
    if (schlechtesterKontrast(Color.lerp(vorn, ziel, m)!, hintergruende) >= mindest) {
      hi = m;
    } else {
      lo = m;
    }
  }
  return Color.lerp(vorn, ziel, hi)!;
}

/// Die Flaechen, auf denen gedaempfte Schrift steht.
List<Color> _schriftGruende(Pal p) => [p.bg, p.surf, p.surf2, p.tint];

/// [p] mit gedaempfter Schrift (`muted`, `dim`) ab [mindestKontrast] auf allen
/// Flaechen. Mit [hoch] ("Hoher Kontrast"): Schrift ab 7 : 1, `dim` nicht mehr
/// blasser als `muted`, Linien und Rahmen ab 3 : 1 und `lineSoft` ohne
/// Durchscheinen — kein Grau auf Grau mehr.
///
/// Gibt bei einer Palette, die schon passt, dieselbe Instanz zurueck.
Pal lesbarePalette(Pal p, {bool hoch = false}) {
  final gruende = _schriftGruende(p);
  final schrift = hoch ? mindestKontrastHoch : mindestKontrast;
  final muted = hebeAn(p.muted, gruende, schrift);
  final dim = hebeAn(hoch ? p.muted : p.dim, gruende, schrift);
  var line = p.line, lineSoft = p.lineSoft, tintLine = p.tintLine;
  if (hoch) {
    line = hebeAn(p.line, [p.bg, p.surf, p.surf2], mindestKontrastLinie);
    lineSoft = line;
    tintLine = hebeAn(p.tintLine, [p.tint], mindestKontrastLinie);
  }
  if (muted == p.muted &&
      dim == p.dim &&
      line == p.line &&
      lineSoft == p.lineSoft &&
      tintLine == p.tintLine) {
    return p;
  }
  return Pal(
    shell: p.shell,
    bg: p.bg,
    surf: p.surf,
    surf2: p.surf2,
    navbg: p.navbg,
    ink: p.ink,
    muted: muted,
    dim: dim,
    line: line,
    lineSoft: lineSoft,
    accent: p.accent,
    accLight: p.accLight,
    wash: p.wash,
    tint: p.tint,
    tintLine: tintLine,
    tintInk: p.tintInk,
    scrim: p.scrim,
    onAcc: p.onAcc,
    accHover: p.accHover,
  );
}

// ---- Schriftgroesse ----

/// Die Stufen der Einstellung "Schriftgroesse", wie sie gespeichert werden.
const List<String> schriftStufen = ['normal', 'gross', 'sehrgross'];

/// Faktor einer Stufe. Unbekanntes (etwa aus einer neueren Fassung) gilt als
/// normal.
double schriftFaktorVon(String stufe) => switch (stufe) {
      'gross' => 1.2,
      'sehrgross' => 1.4,
      _ => 1.0,
    };

/// Mehr als das Dreifache der gezeichneten Schrift gibt es nie — darueber
/// laufen die Bildschirme aus allen Fugen, auch wenn System UND App gross
/// stellen.
const double hoechsterSchriftFaktor = 3.0;

/// Setzt die Schrift der Einstellung ZUSAETZLICH zu der des Systems: erst
/// skaliert [system] (bei Android 14 sogar nichtlinear), dann [faktor], und
/// nichts wird kleiner als [kleinsteSchrift].
class LesbarSkalierer implements TextScaler {
  const LesbarSkalierer(this.system, this.faktor);

  final TextScaler system;
  final double faktor;

  @override
  double scale(double fontSize) {
    final gross = math.min(system.scale(fontSize) * faktor, fontSize * hoechsterSchriftFaktor);
    return math.max(gross, math.min(kleinsteSchrift, fontSize * hoechsterSchriftFaktor));
  }

  // Der alte, lineare Wert. NICHT UEBER scale(): das fragt bei Flutters eigenem
  // Skalierer das System nach dem Wert VON JETZT. Und an dieser Zahl vergleicht
  // MediaQueryData alt und neu. Bis 25.12.2026 waren beide deshalb immer gleich,
  // niemand baute neu, und groesserer Text in den Einstellungen des Geraets galt
  // erst nach einem Neustart von BitDM.
  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => math.min(system.textScaleFactor * faktor, hoechsterSchriftFaktor);

  @override
  TextScaler clamp({double minScaleFactor = 0, double maxScaleFactor = double.infinity}) =>
      TextScaler.linear(textScaleFactor).clamp(
          minScaleFactor: minScaleFactor, maxScaleFactor: maxScaleFactor);

  @override
  bool operator ==(Object other) =>
      other is LesbarSkalierer && other.system == system && other.faktor == faktor;

  @override
  int get hashCode => Object.hash(system, faktor);
}
