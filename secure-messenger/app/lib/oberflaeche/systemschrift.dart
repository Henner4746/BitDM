// systemschrift.dart — die Schrift von Mac und iPhone, so gesetzt, wie AppKit und UIKit
// sie setzen. Nur fuer das Thema "Liquid Glass".
//
// Flutter findet SF Pro und SF Mono unter ihren Systemnamen, laesst aber drei
// Dinge weg, die AppKit von selbst macht: die optische Groesse, Apples
// Zwischengewichte (510, 590) und die Laufweite je Schriftgrad. Ohne sie laeuft
// 13 Punkt zu weit und 26 Punkt viel zu weit.
//
// Die Laufweiten sind auf macOS 27.3.1 gemessen: NSAttributedString gegen
// TextPainter, derselbe Satz, alle vier Gewichte. Mit dieser Tafel stimmen beide
// auf ein Hundertstel Punkt je Zeichen ueberein, unter iOS 27.3 auf ein Tausendstel. SF
// Mono braucht nichts davon.

import 'package:flutter/widgets.dart';

import '../core/glas.dart' show appleHand, eigenesGlas;
import 'glas_schrift.dart';

const sfPro = '.AppleSystemUIFont';
const sfMono = '.AppleSystemUIFontMonospaced';

/// Die Schrift des Themas auf diesem Geraet: SF Pro, oder Inter, wo es SF nicht geben darf
/// (glas_schrift.dart).
String get appleText => eigenesGlas ? glasText : sfPro;

const _laufweite = <(double, double)>[
  (9, .167), (10, .117), (11, .064), (12, 0), (13, -.076), (14, -.150), (15, -.234),
  (16, -.313), (17, -.432), (18, -.439), (19, -.445), (20, -.449), (21, -.359), (22, -.258),
  (23, -.101), (24, .070), (25, .134), (26, .216), (28, .383), (30, .396), (34, .382),
];

/// Wie weit SF Pro bei [g] Punkt laeuft.
double laufweite(double g) {
  if (g <= _laufweite.first.$1) return _laufweite.first.$2;
  for (var i = 1; i < _laufweite.length; i++) {
    final (g1, l1) = _laufweite[i];
    if (g <= g1) {
      final (g0, l0) = _laufweite[i - 1];
      return l0 + (l1 - l0) * (g - g0) / (g1 - g0);
    }
  }
  return _laufweite.last.$2;
}

/// Apples Schriftgrade am Mac und dieselben auf dem iPhone, Stil fuer Stil: Fussnote,
/// Untertitel, Hinweis, Text, Titel 3 bis 1 und der grosse Titel. Der Rest liegt dazwischen.
const _handgrade = <(double, double)>[
  (9, 11), (10, 12), (11, 13), (12, 15), (13, 17), (15, 20), (17, 22), (22, 28), (26, 34),
];

/// Der Grad auf dem iPhone zu einem vom Mac.
double handGrad(double g) {
  if (g <= _handgrade.first.$1) return g + 2;
  for (var i = 1; i < _handgrade.length; i++) {
    final (m1, h1) = _handgrade[i];
    if (g <= m1) {
      final (m0, h0) = _handgrade[i - 1];
      return h0 + (h1 - h0) * (g - m0) / (m1 - m0);
    }
  }
  return g + 8;
}

/// SF Pro in [grad] Punkt AM MAC; unter dem Finger wird daraus Apples Grad fuers iPhone
/// ([handGrad]). [genau]: so wie es dasteht.
TextStyle systemschrift(double grad,
        {FontWeight gewicht = FontWeight.w400,
        Color? farbe,
        double? hoehe,
        bool fest = false,
        bool genau = false}) =>
    eigenesGlas
        ? glasSchrift(grad, gewicht: gewicht, farbe: farbe, hoehe: hoehe, fest: fest, genau: genau)
        : _gesetzt(appleHand && !genau ? handGrad(grad) : grad, gewicht, farbe, hoehe, fest);

TextStyle _gesetzt(double groesse, FontWeight gewicht, Color? farbe, double? hoehe, bool fest) =>
    TextStyle(
      fontFamily: fest ? sfMono : sfPro,
      fontSize: groesse,
      fontWeight: gewicht,
      letterSpacing: fest ? 0 : laufweite(groesse),
      fontVariations: fest
          ? null
          : [
              FontVariation('opsz', groesse.clamp(17, 96)),
              FontVariation('wght', switch (gewicht) {
                FontWeight.w500 => 510,
                FontWeight.w600 => 590,
                _ => gewicht.value.toDouble(),
              }),
            ],
      color: farbe,
      height: hoehe,
    );

/// Apples Schriftgrade am Mac. Die Groessen des Entwurfs (8 bis 36 Punkt, in halben
/// Schritten) gehoeren zur Pixelschrift; hier faellt jede auf den naechsten von
/// Apple.
double appleGrad(double g) => switch (g) {
      < 9.8 => 10, // Fussnote
      < 11.8 => 11, // Untertitel
      < 12.8 => 12, // Hinweis
      < 14.5 => 13, // Text
      < 16.5 => 15, // Titel 3
      < 18.5 => 17, // Titel 2
      < 24.5 => 22, // Titel 1
      _ => g <= 28 ? 26 : g, // Grosser Titel
    };
