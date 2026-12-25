// glas.frag — die Brechung im Thema "Glas": holt je Bildpunkt den Inhalt darunter von der
// Stelle, an der ihn die Linse zeigt. NUR DAS. Weichzeichnung, Farbe, Glanz und Schatten
// macht glas_eigen.dart mit Flutters Bordmitteln. Heraus kommt eine durchscheinende Schicht,
// die UEBER dem Nebel liegt.
//
// ZWEI WEGE FUEHREN HIERHER, mit denselben Werten:
//  1. Impeller: als ImageFilter.shader in einem Hintergrundfilter. [uGroesse] und [uUnten]
//     setzt dann Flutter, FlutterFragCoord zaehlt Bildpunkte des Fensters.
//  2. Skia (Windows, Linux, Browser): als Farbe einer Flaeche. [uUnten] ist ein eigenes Bild
//     vom Inhalt darunter, FlutterFragCoord zaehlt Punkte.
//
// Gerechnet wird in PUNKTEN DES FENSTERS.
#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

uniform vec2 uGroesse; // Groesse von uUnten in Bildpunkten. MUSS ZUERST STEHEN.
uniform vec4 uHier;    // Fensterpunkt = FlutterFragCoord * z + xy; w: Bildpunkte je Einheit davon
uniform vec4 uBild;    // Bildpunkt in uUnten = (Fensterpunkt - xy) * z
uniform vec4 uGrenze;  // so weit darf in uUnten gelesen werden, in Fensterpunkten
uniform vec4 uLinse;   // Tiefe am Rand, Breite des Rands, Farbsaum, Weichheit
uniform vec4 uKraft;  // so stark liegt sie ueber dem Nebel, und so viel mehr am Rand
uniform vec4 uForm[8]; // links, oben, rechts, unten; leer, wo rechts <= links
uniform vec4 uRund[8]; // Rundung, Staerke 0..1

uniform sampler2D uUnten;

out vec4 farbe;

vec4 hole(vec2 p) {
  vec2 uv = (clamp(p, uGrenze.xy, uGrenze.zw) - uBild.xy) * uBild.z / uGroesse;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(uUnten, uv);
}

// [k] von -1 bis 1: die einen Proben sehen etwas weiter hinein und zaehlen mehr fuer Rot, die
// anderen weniger weit und zaehlen mehr fuer Blau. Das ist der Farbsaum.
vec3 probe(vec2 p, vec2 d, float k, vec2 r) {
  return hole(p - d * (1.0 + uLinse.z * k) + r).rgb * vec3(1.0 + k, 1.0, 1.0 - k);
}

void main() {
  vec2 p = FlutterFragCoord().xy * uHier.z + uHier.xy;

  // Wie tief p in seiner Form liegt, und wohin deren Rand zeigt.
  float tief = -1.0, kurz = 1.0, kraft = 1.0;
  vec2 aus = vec2(0.0);
  for (int i = 0; i < 8; i++) {
    vec4 f = uForm[i];
    vec2 halb = (f.zw - f.xy) * 0.5;
    if (halb.x <= 0.0) continue;
    float r = uRund[i].x;
    vec2 m = p - (f.xy + f.zw) * 0.5;
    vec2 q = abs(m) - halb + r;
    vec2 e = max(q, 0.0);
    float l = length(e);
    float s = r - l - min(max(q.x, q.y), 0.0);
    if (s > tief) {
      tief = s;
      kurz = min(halb.x, halb.y);
      kraft = uRund[i].y;
      vec2 n = l > 0.0001 ? e / l : (q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
      aus = n * vec2(m.x < 0.0 ? -1.0 : 1.0, m.y < 0.0 ? -1.0 : 1.0);
    }
  }

  // EIN VIERTELKREIS ALS RANDPROFIL. Tiefe 17,6 und Breite 12 Punkt sind an Apples Glas
  // abgelesen (BERICHT.md): am Rand sieht man, was 17,6 Punkt weiter innen liegt, dadurch
  // steht der Inhalt dort gespiegelt; ab 12 Punkt nach innen liegt er unveraendert.
  float breite = min(uLinse.y, kurz);
  float t = clamp(1.0 - tief / breite, 0.0, 1.0);
  vec2 d = aus * uLinse.x * (breite / uLinse.y) * kraft * (1.0 - sqrt(max(1.0 - t * t, 0.0)));

  // ACHT PROBEN AUF EINER SPIRALE, ein wenig weich: sonst stuenden Buchstaben im Glas.
  // AN JEDEM BILDPUNKT ANDERS GEDREHT: bei fester Lage saehe man von durchlaufender Schrift
  // acht blasse Abzuege nebeneinander. So wird ein Korn daraus, zu fein zum Sehen.
  float w = 6.2831853 *
            fract(52.9829189 * fract(dot(FlutterFragCoord().xy * uHier.w, vec2(0.06711056, 0.00583715))));
  mat2 dreh = mat2(cos(w), sin(w), -sin(w), cos(w)) * uLinse.w;
  vec3 summe = probe(p, d, -1.000, dreh * vec2(0.206, 0.141))
      + probe(p, d, -0.714, dreh * vec2(-0.429, 0.061))
      + probe(p, d, -0.429, dreh * vec2(0.355, -0.432))
      + probe(p, d, -0.143, dreh * vec2(0.036, 0.660))
      + probe(p, d, 0.143, dreh * vec2(-0.536, -0.525))
      + probe(p, d, 0.429, dreh * vec2(0.829, 0.028))
      + probe(p, d, 0.714, dreh * vec2(-0.685, 0.586))
      + probe(p, d, 1.000, dreh * vec2(0.117, -0.961));
  // AM RAND STAERKER: dort soll man die Linse sehen, und dort steht keine Schrift.
  // Mit der Deckkraft malgenommen, so verlangt es Flutter.
  farbe = vec4(summe / 8.0, 1.0) * (uKraft.x + uKraft.y * t * t) * kraft;
}
