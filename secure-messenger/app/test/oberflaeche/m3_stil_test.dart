// m3_stil_test.dart — das Thema "Material": Farben, Lesbarkeit und Federn, nachgerechnet.

import 'dart:math' as math;

import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/material_farben.dart';
import 'package:bitdm/data.dart' show Pal;
import 'package:bitdm/oberflaeche/lesbar.dart';
import 'package:bitdm/oberflaeche/m3_stil.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// L* in CIELAB.
double _ton(Color c) {
  final y = c.computeLuminance();
  return y > 216 / 24389 ? 116 * math.pow(y, 1 / 3) - 16 : y * 24389 / 27;
}

/// Die Tonreihen von Android 12 zu einem Hintergrundbild, aus Flutters eigener Rechnung.
Map<String, int> _reihen(Color grund) {
  final h = ColorScheme.fromSeed(seedColor: grund), d = ColorScheme.fromSeed(seedColor: grund, brightness: Brightness.dark);
  return {
    'accent1_0': 0xFFFFFFFF, 'accent1_100': h.primaryContainer.toARGB32(), 'accent1_200': d.primary.toARGB32(),
    'accent1_600': h.primary.toARGB32(), 'accent1_700': d.primaryContainer.toARGB32(),
    'accent1_800': d.onPrimary.toARGB32(), 'accent1_900': h.onPrimaryFixed.toARGB32(),
    'accent2_0': 0xFFFFFFFF, 'accent2_100': h.secondaryContainer.toARGB32(), 'accent2_200': d.secondary.toARGB32(),
    'accent2_600': h.secondary.toARGB32(), 'accent2_700': d.secondaryContainer.toARGB32(),
    'accent2_800': d.onSecondary.toARGB32(), 'accent2_900': h.onSecondaryFixed.toARGB32(),
    'accent3_0': 0xFFFFFFFF, 'accent3_100': h.tertiaryContainer.toARGB32(), 'accent3_200': d.tertiary.toARGB32(),
    'accent3_600': h.tertiary.toARGB32(), 'accent3_700': d.tertiaryContainer.toARGB32(),
    'accent3_800': d.onTertiary.toARGB32(), 'accent3_900': h.onTertiaryFixed.toARGB32(),
    'neutral2_50': 0xFFF4EFF7, 'neutral2_100': d.onSurface.toARGB32(), 'neutral2_200': h.outlineVariant.toARGB32(),
    'neutral2_400': d.outline.toARGB32(), 'neutral2_500': h.outline.toARGB32(),
    'neutral2_600': mitHelligkeit(h.outline, 40).toARGB32(), 'neutral2_700': h.onSurfaceVariant.toARGB32(),
    'neutral2_800': 0xFF322F35, 'neutral2_900': h.onSurface.toARGB32(),
  };
}

void main() {
  group('Farben des Systems', () {
    test('OHNE SIE GILT GOOGLES GRUNDFARBE', () {
      expect(m3Schema(const {}, dunkel: false), m3Hell);
      expect(m3Schema(const {}, dunkel: true), m3Dunkel);
    });

    test('ANDROID 12: die Rollen kommen aus den Tonreihen, die Flaechen aus dem Neutralton', () {
      final r = _reihen(const Color(0xFF3B6939));
      final h = m3Schema(r, dunkel: false), d = m3Schema(r, dunkel: true);
      expect(h.primary.toARGB32(), r['accent1_600']);
      expect(d.primary.toARGB32(), r['accent1_200']);
      expect(h.onPrimaryContainer.toARGB32(), r['accent1_900']);
      expect(d.secondaryContainer.toARGB32(), r['accent2_700']);
      for (final (farbe, ton) in [
        (h.surface, 98), (h.surfaceContainerLow, 96), (h.surfaceContainer, 94), (h.surfaceContainerHigh, 92),
        (h.surfaceContainerHighest, 90), (d.surface, 6), (d.surfaceContainer, 12), (d.surfaceContainerHigh, 17),
        (d.surfaceContainerHighest, 22), (d.surfaceBright, 24),
      ]) {
        expect(_ton(farbe), closeTo(ton, .8), reason: '$farbe');
      }
    });

    test('ANDROID 14: nennt das System die Rolle selbst, gilt seine', () {
      final r = {..._reihen(const Color(0xFF3B6939)), 'primary_light': 0xFF123456, 'surface_container_dark': 0xFF202122};
      expect(m3Schema(r, dunkel: false).primary, const Color(0xFF123456));
      expect(m3Schema(r, dunkel: true).surfaceContainer, const Color(0xFF202122));
      expect(m3Schema(r, dunkel: true).primary.toARGB32(), r['accent1_200'], reason: 'was fehlt, kommt aus der Reihe');
    });

    test('DER KANAL WIRFT NIE und nimmt nur, was Farben sind', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const kanal = MethodChannel('bitdm/farben');
      final f = MaterialFarben();
      await f.frage(); // ohne Gegenseite
      expect(f.stand.value.farben, isEmpty);
      bote.setMockMethodCallHandler(kanal, (_) async => {'accent1_600': 0xFF00FF00, 'x': 'rot', 3: 4});
      addTearDown(() => bote.setMockMethodCallHandler(kanal, null));
      await f.frage();
      expect(f.stand.value.farben, {'accent1_600': 0xFF00FF00});
      bote.setMockMethodCallHandler(kanal, (_) async => throw PlatformException(code: 'nein'));
      await f.frage();
      expect(f.stand.value.farben, {'accent1_600': 0xFF00FF00}, reason: 'dann bleibt es beim letzten Stand');
    });
  });

  group('LESBAR: mindestens 4,5 zu 1, mit hohem Kontrast 7', () {
    const gruende = {
      'Grundfarbe': null, 'gruen': Color(0xFF3B6939), 'blau': Color(0xFF1565C0), 'gelb': Color(0xFFF9C80E),
      'rot': Color(0xFFB3261E), 'grau': Color(0xFF777777),
    };
    for (final MapEntry(key: name, value: farbe) in gruende.entries) {
      for (final dunkel in [false, true]) {
        for (final hoch in [false, true]) {
          test('$name, ${dunkel ? 'dunkel' : 'hell'}${hoch ? ', hoher Kontrast' : ''}', () {
            final f = M3Farben(m3Schema(farbe == null ? const {} : _reihen(farbe), dunkel: dunkel), hoch: hoch);
            final s = f.s;
            void pruefe(String was, Color vorn, List<Color> hinten, [double mindest = 4.5]) {
              for (final h in hinten) {
                expect(kontrastVerhaeltnis(vorn, h), greaterThanOrEqualTo(mindest), reason: '$was auf $h');
              }
            }

            final flaechen = [f.grund, f.karte, f.blatt, s.surfaceContainerHigh, s.surfaceContainerLow];
            pruefe('Schrift', s.onSurface, [...flaechen, f.fremd], 7);
            pruefe('gedaempft', s.onSurfaceVariant, [...flaechen, f.fremd], hoch ? 6.9 : 4.5);
            pruefe('Akzent', s.primary, flaechen, 4.4);
            pruefe('Warnung', f.warnText, flaechen);
            pruefe('Knopf', s.onPrimary, [s.primary]);
            pruefe('Reiter', s.secondary, [s.surfaceContainer], 4.4);
            for (final (vorn, hinten) in [
              (s.onPrimaryContainer, s.primaryContainer), (s.onSecondaryContainer, s.secondaryContainer),
              (s.onTertiaryContainer, s.tertiaryContainer), (s.onErrorContainer, s.errorContainer),
              (s.onInverseSurface, s.inverseSurface),
            ]) {
              pruefe('auf Behaelter', vorn, [hinten]);
            }
            // DIESELBEN ROLLEN, WIE SIE DER REST DER APP KENNT. In der eigenen Blase auch Kaesten.
            for (final (wo, p) in <(String, Pal)>[
              ('Seite', f.pal), ('Blatt', f.palAufBlatt), ('fremde Blase', f.palInFremd), ('eigene Blase', f.palInBlase),
            ]) {
              pruefe('$wo: ink', p.ink, [p.bg, p.surf2]);
              pruefe('$wo: muted', p.muted, [p.bg]);
              pruefe('$wo: dim', p.dim, [p.bg]);
              pruefe('$wo: accLight', p.accLight, [p.bg], 4.4);
              pruefe('$wo: tintInk', p.tintInk, [p.tint]);
              pruefe('$wo: onAcc', p.onAcc, [p.accent]);
            }
          });
        }
      }
    }
  });

  group('Die Eintraege', () {
    List<Thema> material(MaterialStand s) => bauThemen(material: s).where((t) => t.m3 != null).toList();

    test('DREI EINTRAEGE, EINE OBERFLAECHE, und nie beide Weichen zugleich', () {
      final alle = bauThemen(glas: const GlasStand(moeglich: true, eigen: true));
      expect(alle.where((t) => t.m3 != null).map((t) => t.id).toSet(), materialIds);
      expect(alle.where((t) => t.m3 != null && t.apple != null), isEmpty);
    });

    test('EINER FOLGT DEM SYSTEM, die beiden alten bleiben hell und dunkel', () {
      for (final dunkel in [false, true]) {
        final m = {for (final t in material(MaterialStand(dunkel: dunkel))) t.id: t};
        expect(m[materialAutoId]!.dunkel, dunkel);
        expect(m[materialDunkelId]!.dunkel, isTrue);
        expect(m[materialHellId]!.dunkel, isFalse);
      }
    });

    test('DAS WANDERN laesst sie aus: es ist eine andere Oberflaeche, keine andere Farbe', () {
      expect(wanderKreis(bauThemen()).where((t) => t.m3 != null), isEmpty);
    });
  });

  test('DIE FEDERN kommen in der angegebenen Zeit zur Ruhe, Wirkung schwingt nie ueber', () {
    for (final f in [M3Feder.raumSchnell, M3Feder.raum, M3Feder.raumLangsam, M3Feder.wirkungSchnell, M3Feder.wirkung, M3Feder.wirkungLangsam]) {
      expect(f.transform(0), 0);
      expect(f.transformInternal(1), closeTo(1, .012), reason: '${f.steif}');
      if (f.daempfung == 1) {
        for (var t = 0.0; t < 1; t += .05) {
          expect(f.transformInternal(t), lessThanOrEqualTo(1.0001));
        }
      }
    }
  });
}
