// glas_test.dart — Liquid Glass am Mac: aus ab Werk, nur dort, und lesbar.
//
// Ob das Glas gut aussieht, zeigt nur ein echter Mac. Hier steht, was sich
// rechnen und schalten laesst: der Schalter, wann er da ist, was an den Kanal
// geht, dass ohne ihn nichts anders ist, und der Kontrast in jedem Thema.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/glas_flaeche.dart';
import 'package:bitdm/oberflaeche/lesbar.dart';
import 'package:bitdm/texte/n_apple.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _kanal = MethodChannel('bitdm/glas');

/// Flaechen, die gerade wirklich Glas zeigen. Am Mac liegen sie auch sonst im
/// Baum, untaetig (siehe [GlasFlaeche]).
final glasDa = find.byWidgetPredicate((w) => w is GlasFlaeche && w.aktiv);

void main() {
  late AppState st;
  final gesetzt = <Map<Object?, Object?>>[];
  var stand = <String, Object?>{};

  setUp(() {
    gesetzt.clear();
    stand = {'moeglich': true, 'ausgesetzt': false, 'oben': 32.0};
    Glas.instanz = Glas();
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(_kanal, (c) async {
      if (c.method == 'stand') return stand;
      if (c.method == 'setze') gesetzt.add(c.arguments as Map);
      return null;
    });
    bote.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => false);
    st = AppState(FakeMessengerCore()..simulateExistingIdentity = true);
  });

  tearDown(() {
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(_kanal, null);
    bote.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> auf(WidgetTester tester, TargetPlatform plattform,
      Future<void> Function() pruefe,
      {Size groesse = const Size(1280, 5000)}) async {
    debugDefaultTargetPlatformOverride = plattform;
    try {
      // `view`, nicht `setSurfaceSize`: ob zwei Spalten passen, fragt die
      // Oberflaeche MediaQuery.
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = groesse;
      addTearDown(tester.view.reset);
      await tester.runAsync(() => st.boot());
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
      await pruefe();
      await warte(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  Future<void> einstellungen(WidgetTester tester) async {
    await tester.tap(find.text('SETTINGS').last);
    await warte(tester);
  }

  /// Wie es der Mac von sich aus meldet.
  Future<void> meldet(WidgetTester tester, Map<String, Object?> neu) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        _kanal.name,
        const StandardMethodCodec().encodeMethodCall(MethodCall('stand', neu)),
        (_) {});
    await warte(tester);
  }

  final titel = texteNApple['en']!['n_apple.glas']!;
  final pause = texteNApple['en']!['n_apple.glasAusgesetzt']!;

  test('AUS AB WERK', () {
    expect(const AppPreferences().glas, isFalse);
  });

  testWidgets('Mac: der Schalter ist da und aus, und der Mac erfaehrt nichts',
      (tester) async {
    await auf(tester, TargetPlatform.macOS, () async {
      await einstellungen(tester);
      expect(find.text(titel), findsOneWidget);
      expect(glasDa, findsNothing);
      expect(gesetzt, isEmpty, reason: 'ohne den Schalter bleibt das Fenster, wie es ist');
    });
  });

  testWidgets('EIN UND AUS OHNE NEUSTART, und gemerkt', (tester) async {
    await auf(tester, TargetPlatform.macOS, () async {
      await einstellungen(tester);
      await tester.tap(find.text(titel));
      await warte(tester);
      expect(st.einstellungen.glas, isTrue);
      expect((await st.core.getPreferences()).glas, isTrue);
      expect(glasDa, findsOneWidget, reason: 'die Seitenleiste');
      expect(gesetzt.last['an'], isTrue);
      final seite = ((gesetzt.last['flaechen'] as Map)['seite'] as List).cast<double>();
      expect(seite.sublist(0, 3), [8, 8, 300]);

      await tester.tap(find.text(titel));
      await warte(tester);
      expect(st.einstellungen.glas, isFalse);
      expect(glasDa, findsNothing);
      expect(gesetzt.last['an'], isFalse);
      expect(gesetzt.last['flaechen'], isEmpty);
    });
  });

  testWidgets('im Chat: Seitenleiste, Kopf- und Eingabezeile, und sie wandern mit',
      (tester) async {
    await auf(tester, TargetPlatform.macOS, () async {
      await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(glas: true)));
      await warte(tester);
      await tester.tap(find.byKey(ValueKey('chat-${st.aktiveKontakte.first.id}')));
      await warte(tester);
      Map<Object?, Object?> lagen() => gesetzt.last['flaechen'] as Map;
      expect(lagen().keys.toSet(), {'seite', 'kopf', 'eingabe'});
      final vorher = (lagen()['eingabe'] as List).cast<double>();
      tester.view.physicalSize = const Size(1000, 700);
      await warte(tester);
      final nachher = (lagen()['eingabe'] as List).cast<double>();
      expect(nachher, isNot(vorher), reason: 'beim Ziehen am Fenster blieb das Glas stehen');
      expect(nachher[1] + nachher[3], lessThanOrEqualTo(700));

      // Schmal gezogen gibt es keine Flaechen mehr: alles deckend.
      tester.view.physicalSize = const Size(700, 700);
      await warte(tester);
      expect(lagen(), isEmpty);
    }, groesse: const Size(1280, 800));
  });

  testWidgets('WER GERADE SCHREIBT, SCHREIBT WEITER: das Feld bleibt dasselbe',
      (tester) async {
    await auf(tester, TargetPlatform.macOS, () async {
      await tester.tap(find.byKey(ValueKey('chat-${st.aktiveKontakte.first.id}')));
      await warte(tester);
      final feld = find.descendant(
          of: find.byKey(const ValueKey('eingabezeile')), matching: find.byType(EditableText));
      final vorher = tester.state<EditableTextState>(feld);
      for (final an in [true, false]) {
        await tester.runAsync(
            () => st.setzeEinstellungen(st.einstellungen.copyWith(glas: an)));
        await warte(tester);
        expect(tester.state<EditableTextState>(feld), same(vorher),
            reason: 'neu gebaut: die Tastatur haengt am alten Feld');
      }
    }, groesse: const Size(1280, 800));
  });

  testWidgets('BEDIENUNGSHILFEN GEHEN VOR, auch waehrend BitDM laeuft', (tester) async {
    await auf(tester, TargetPlatform.macOS, () async {
      await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(glas: true)));
      await warte(tester);
      expect(glasDa, findsOneWidget);

      await meldet(tester, {...stand, 'ausgesetzt': true});
      expect(glasDa, findsNothing);
      expect(gesetzt.last['an'], isFalse);
      expect(st.einstellungen.glas, isTrue, reason: 'die Einstellung bleibt');
      await einstellungen(tester);
      expect(find.text(pause), findsOneWidget);

      await meldet(tester, stand);
      expect(glasDa, findsOneWidget);
    });
  });

  testWidgets('macOS ohne das Material: kein Schalter', (tester) async {
    stand = {'moeglich': false, 'ausgesetzt': false, 'oben': 28.0};
    await auf(tester, TargetPlatform.macOS, () async {
      await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(glas: true)));
      await warte(tester);
      await einstellungen(tester);
      expect(find.text(titel), findsNothing);
      expect(glasDa, findsNothing);
      expect(gesetzt, isEmpty);
    });
  });

  for (final plattform in [
    TargetPlatform.windows,
    TargetPlatform.linux,
    TargetPlatform.iOS,
    TargetPlatform.android,
  ]) {
    testWidgets('${plattform.name}: weder Schalter noch Glas', (tester) async {
      await auf(tester, plattform, () async {
        await tester.runAsync(
            () => st.setzeEinstellungen(st.einstellungen.copyWith(glas: true)));
        await warte(tester);
        await einstellungen(tester);
        expect(find.text(titel), findsNothing);
        expect(glasDa, findsNothing);
        expect(gesetzt, isEmpty);
      });
    });
  }

  test('KONTRAST: jede Schrift hat in jedem Thema 4,5 : 1, vor Weiss und vor Schwarz',
      () {
    for (final thema in bauThemen()) {
      for (final hoch in [false, true]) {
        final p = glasPalette(lesbarePalette(thema.pal, hoch: hoch));
        for (final (name, farbe) in [
          ('ink', p.ink),
          ('muted', p.muted),
          ('dim', p.dim),
          ('accLight', p.accLight),
        ]) {
          expect(schlechtesterKontrast(farbe, glasGruende(p.bg)),
              greaterThanOrEqualTo(mindestKontrast - 0.01),
              reason: '${thema.id}, $name, hoher Kontrast: $hoch');
        }
      }
    }
  });
}
