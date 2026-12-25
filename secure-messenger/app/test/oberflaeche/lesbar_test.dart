// lesbar_test.dart — Kontrast, Schriftgroesse und "Hoher Kontrast".
//
// Die Kontrastwerte sind GERECHNET (WCAG 2.x), nicht geschaetzt: jedes Thema
// der App wird durch [lesbarePalette] geschickt und gegen alle Flaechen
// gemessen, auf denen gedaempfte Schrift steht.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/lesbar.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

List<Color> schriftGruende(Pal p) => [p.bg, p.surf, p.surf2, p.tint];

void main() {
  group('Kontrast rechnen', () {
    test('Schwarz auf Weiss ist 21 : 1, gleiche Farben 1 : 1', () {
      expect(kontrastVerhaeltnis(const Color(0xFF000000), const Color(0xFFFFFFFF)),
          closeTo(21.0, 0.001));
      expect(kontrastVerhaeltnis(const Color(0xFF123456), const Color(0xFF123456)),
          closeTo(1.0, 0.001));
    });

    test('die Reihenfolge der Farben ist egal', () {
      const a = Color(0xFF75798C), b = Color(0xFF232532);
      expect(kontrastVerhaeltnis(a, b), kontrastVerhaeltnis(b, a));
    });

    test('Vergleichswert von Hand: #767676 auf Weiss ist 4,54 : 1', () {
      // Der bekannte Grenzfall der WCAG-Beispiele.
      expect(kontrastVerhaeltnis(const Color(0xFF767676), const Color(0xFFFFFFFF)),
          closeTo(4.54, 0.01));
    });

    test('hebeAn laesst eine gute Farbe in Ruhe und hebt eine schwache an', () {
      const grund = Color(0xFF232532);
      const gut = Color(0xFFE9E9ED);
      expect(hebeAn(gut, [grund], 4.5), gut);
      const schwach = Color(0xFF4A4D5C);
      final hoeher = hebeAn(schwach, [grund], 4.5);
      expect(kontrastVerhaeltnis(hoeher, grund), greaterThanOrEqualTo(4.5));
      // und nur so weit wie noetig: knapp ueber der Grenze, nicht Weiss
      expect(kontrastVerhaeltnis(hoeher, grund), lessThan(5.0));
    });

    test('hebeAn geht auf hellem Grund nach dunkel', () {
      const grund = Color(0xFFE4E7F5);
      final h = hebeAn(const Color(0xFF9397AB), [grund], 4.5);
      expect(kontrastVerhaeltnis(h, grund), greaterThanOrEqualTo(4.5));
      expect(h.computeLuminance(), lessThan(const Color(0xFF9397AB).computeLuminance()));
    });
  });

  group('gedaempfte Schrift in jedem Thema', () {
    final themen = bauThemen();

    test('es gibt Themen zu pruefen', () => expect(themen, isNotEmpty));

    for (final th in themen) {
      test('"RUECKGAENGIG" IN DER MELDUNG IST ZU LESEN: ${th.id}', () {
        for (final hoch in [false, true]) {
          final pal = lesbarePalette(th.pal, hoch: hoch);
          final leiste = bitThema(pal, dunkel: th.dunkel).snackBarTheme;
          expect(kontrastVerhaeltnis(leiste.actionTextColor!, leiste.backgroundColor!),
              greaterThanOrEqualTo(4.5));
        }
      });
    }

    for (final th in themen) {
      test('${th.id}: muted und dim haben mindestens 4,5 : 1', () {
        final p = lesbarePalette(th.pal);
        for (final g in schriftGruende(p)) {
          expect(kontrastVerhaeltnis(p.muted, g), greaterThanOrEqualTo(4.5),
              reason: 'muted auf $g');
          expect(kontrastVerhaeltnis(p.dim, g), greaterThanOrEqualTo(4.5),
              reason: 'dim auf $g');
        }
      });

      test('${th.id}: die Palette bleibt sonst unveraendert', () {
        final roh = th.pal;
        final p = lesbarePalette(roh);
        expect(p.bg, roh.bg);
        expect(p.surf, roh.surf);
        expect(p.ink, roh.ink);
        expect(p.accent, roh.accent);
        expect(p.line, roh.line, reason: 'Linien aendern sich nur bei hohem Kontrast');
      });

      test('${th.id}: hoher Kontrast: Schrift ab 7 : 1, Linien ab 3 : 1', () {
        final p = lesbarePalette(th.pal, hoch: true);
        for (final g in schriftGruende(p)) {
          expect(kontrastVerhaeltnis(p.muted, g), greaterThanOrEqualTo(7.0));
          expect(kontrastVerhaeltnis(p.dim, g), greaterThanOrEqualTo(7.0));
        }
        for (final g in [p.bg, p.surf, p.surf2]) {
          expect(kontrastVerhaeltnis(p.line, g), greaterThanOrEqualTo(3.0));
        }
        expect(p.lineSoft.a, 1.0, reason: 'kein Durchscheinen mehr');
      });
    }

    test('mindestens ein Thema war vorher unter 4,5 : 1 (die Pruefung greift)', () {
      final vorher = themen.where((th) => schriftGruende(th.pal)
          .any((g) => kontrastVerhaeltnis(th.pal.dim, g) < 4.5));
      expect(vorher, isNotEmpty,
          reason: 'sonst bewiese der Test oben nichts: ohne Anheben waere er auch gruen');
    });

    test('eine schon gute Palette kommt als dieselbe Instanz zurueck', () {
      final gut = lesbarePalette(palDark);
      expect(identical(lesbarePalette(gut), gut), isTrue);
    });
  });

  group('Schriftgroesse', () {
    test('die drei Stufen und ein unbekannter Wert', () {
      expect(schriftFaktorVon('normal'), 1.0);
      expect(schriftFaktorVon('gross'), 1.2);
      expect(schriftFaktorVon('sehrgross'), 1.4);
      expect(schriftFaktorVon('riesig'), 1.0, reason: 'Unbekanntes gilt als normal');
    });

    test('die Einstellung multipliziert sich mit der des Systems', () {
      const s = LesbarSkalierer(TextScaler.linear(1.5), 1.4);
      expect(s.scale(20), closeTo(20 * 1.5 * 1.4, 0.001));
    });

    test('Fliesstext wird nie kleiner als 10 Punkt', () {
      const s = LesbarSkalierer(TextScaler.noScaling, 1.0);
      expect(s.scale(8), 10.0);
      expect(s.scale(9.5), 10.0);
      expect(s.scale(12), 12.0);
      expect(s.scale(0), 0.0);
    });

    test('alles zusammen wird bei 3-fach gedeckelt', () {
      const s = LesbarSkalierer(TextScaler.linear(3.0), 1.4);
      expect(s.scale(14), closeTo(42.0, 0.001));
    });
  });

  group('die Einstellung', () {
    test('ab Werk normal und ohne hohen Kontrast', () {
      const p = AppPreferences();
      expect(p.schriftGroesse, 'normal');
      expect(p.hoherKontrast, isFalse);
    });

    test('copyWith aendert nur, was gesagt wird', () {
      final p = const AppPreferences(thema: 'papier')
          .copyWith(schriftGroesse: 'gross', hoherKontrast: true);
      expect(p.schriftGroesse, 'gross');
      expect(p.hoherKontrast, isTrue);
      expect(p.thema, 'papier');
      final q = p.copyWith(thema: 'enigma');
      expect(q.schriftGroesse, 'gross');
      expect(q.hoherKontrast, isTrue);
    });
  });

  group('in der App', () {
    late AppState st;

    setUp(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('bitdm/fenster'), (_) async => true);
      st = AppState(FakeMessengerCore());
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
      st.dispose();
    });

    Future<void> inDieEinstellungen(WidgetTester tester) async {
      await tester.runAsync(() async => st.boot());
      await tester.pumpWidget(BitApp(state: st));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('CREATE IDENTITY'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 600));
      await woerterNotiert(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('SKIP FOR NOW'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('SETTINGS'));
      await tester.pump(const Duration(milliseconds: 400));
      await oeffneGruppe(tester, 'aussehen');
    }

    double skaliert(WidgetTester tester, String text) =>
        MediaQuery.textScalerOf(tester.element(find.text(text).first)).scale(20);

    testWidgets('die Schriftgroesse wirkt auf die ganze App und bleibt gespeichert',
        (tester) async {
      await inDieEinstellungen(tester);
      expect(skaliert(tester, 'Text size'), closeTo(20, 0.001));

      await tester.ensureVisible(find.text('Large'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Large'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(st.einstellungen.schriftGroesse, 'gross');
      expect(skaliert(tester, 'Text size'), closeTo(24, 0.001));

      await tester.ensureVisible(find.text('Extra large'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Extra large'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(skaliert(tester, 'Text size'), closeTo(28, 0.001));
    });

    testWidgets('die Systemeinstellung zaehlt zusaetzlich', (tester) async {
      // Ein hohes Fenster und die Systemschrift VOR dem Start: bei 1,5 passt
      // der Einstieg sonst nicht auf den kleinen Testbildschirm.
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(900, 2600);
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await inDieEinstellungen(tester);
      expect(skaliert(tester, 'Text size'), closeTo(30, 0.001));
      await tester.ensureVisible(find.text('Large'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Large'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(skaliert(tester, 'Text size'), closeTo(36, 0.001));
    });

    testWidgets('Hoher Kontrast ist ein Schalter und macht die Palette kraeftiger',
        (tester) async {
      await inDieEinstellungen(tester);
      expect(st.einstellungen.hoherKontrast, isFalse);
      final vorher = Theme.of(tester.element(find.text('Text size'))).colorScheme.onSurfaceVariant;

      await tester.ensureVisible(find.text('High contrast'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('High contrast'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(st.einstellungen.hoherKontrast, isTrue);

      // Flutter blendet das Thema des MaterialApp ueber 200 ms ueber.
      await tester.pump(const Duration(milliseconds: 400));
      final nachher = Theme.of(tester.element(find.text('Text size'))).colorScheme.onSurfaceVariant;
      final bg = Theme.of(tester.element(find.text('Text size'))).colorScheme.surface;
      expect(kontrastVerhaeltnis(nachher, bg), greaterThanOrEqualTo(7.0));
      expect(kontrastVerhaeltnis(nachher, bg),
          greaterThan(kontrastVerhaeltnis(vorher, bg)));
    });
  });
}
