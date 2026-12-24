// glas_test.dart — das Thema "Liquid Glass": nur am Mac, nur auf Wunsch, und lesbar.
//
// Ob es gut aussieht, zeigt nur ein echter Mac (tools/apple_glas.sh). Hier steht, was
// sich rechnen und schalten laesst: wann es das Thema gibt, was an den Kanal geht, dass
// ohne es nichts laeuft, dass es hell und dunkel folgt, ohne Durchsicht dasselbe Thema
// bleibt, und dass darin nichts mehr nach der Pixelschrift aussieht.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart';
import 'package:bitdm/oberflaeche/glas_ebene.dart';
import 'package:bitdm/oberflaeche/lesbar.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/mac_farben.dart';
import '../support/uebungsverlauf.dart';

const _kanal = MethodChannel('bitdm/glas');

void main() {
  late AppState st;
  late FakeMessengerCore kern;
  var stand = <String, Object?>{};

  /// Was an den Mac ging: ob das Fenster umgebaut ist, und die Formen je Ebene.
  final gesetzt = <bool>[];
  final formen = <String, Map<Object?, Object?>>{};

  setUp(() {
    gesetzt.clear();
    formen.clear();
    stand = macStand();
    Glas.instanz = Glas();
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(_kanal, (c) async {
      switch (c.method) {
        case 'stand':
          return stand;
        case 'setze':
          gesetzt.add((c.arguments as Map)['an'] as bool);
          return stand;
        case 'formen':
          final a = c.arguments as Map;
          formen[a['ebene'] as String] = a['formen'] as Map;
      }
      return null;
    });
    bote.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => false);
    // Die Ansicht aus AppKit: hier nur, dass eine angelegt wird.
    bote.setMockMethodCallHandler(SystemChannels.platform_views, (_) async => null);
    kern = FakeMessengerCore()..simulateExistingIdentity = true;
    st = AppState(kern);
  });

  tearDown(() {
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(_kanal, null);
    bote.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    bote.setMockMethodCallHandler(SystemChannels.platform_views, null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> auf(WidgetTester tester, TargetPlatform plattform, Future<void> Function() pruefe,
      {Size groesse = const Size(1280, 800), String? thema, bool voll = false}) async {
    debugDefaultTargetPlatformOverride = plattform;
    try {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = groesse;
      addTearDown(tester.view.reset);
      // Wie main(): am Mac wird vor dem ersten Bild gefragt.
      if (plattform == TargetPlatform.macOS) await tester.runAsync(() => Glas.instanz.frage());
      await tester.runAsync(() async {
        await st.boot();
        await st.setzeEinstellungen(
            st.einstellungen.copyWith(thema: thema, sprache: 'de', entschluesseln: false));
      });
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
      if (voll) {
        await tester.runAsync(() => Uebungsverlauf(st, kern).fuelle());
        await warte(tester);
      }
      await pruefe();
      await warte(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  Future<void> tippe(WidgetTester tester, Finder was) async {
    await tester.tap(was, warnIfMissed: false);
    await warte(tester);
  }

  final reiterEinstellungen = find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? '').toLowerCase() == 'einstellungen');

  /// Wie es der Mac von sich aus meldet.
  Future<void> meldet(WidgetTester tester, Map<String, Object?> neu) async {
    stand = neu;
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(_kanal.name,
        const StandardMethodCodec().encodeMethodCall(MethodCall('stand', neu)), (_) {});
    await warte(tester);
  }

  AppleFarben? farben(WidgetTester tester) => AppleStil.von(tester.element(find.byType(Scaffold).first));
  final kachel = find.byKey(const ValueKey('thema-liquidGlass'));

  test('AB WERK NICHT GEWAEHLT, und ohne den Mac gibt es das Thema nicht', () {
    expect(const AppPreferences().thema, 'nocturne');
    expect(bauThemen().where((t) => t.apple != null), isEmpty);
    expect(bauThemen(glas: GlasStand.aus(macStand(moeglich: false))).where((t) => t.apple != null),
        isEmpty);
    expect(bauThemen(glas: GlasStand.aus(macStand())).map((t) => t.id), contains('liquidGlass'));
  });

  test('WANDERNDE THEMEN lassen es aus', () {
    final alle = bauThemen(glas: GlasStand.aus(macStand(dunkel: true)));
    expect(wanderKreis(alle).where((t) => t.apple != null), isEmpty);
  });

  testWidgets('Mac: die Kachel ist da, und ohne sie zu waehlen geschieht nichts', (tester) async {
    await auf(tester, TargetPlatform.macOS, groesse: const Size(1280, 3000), () async {
      await tippe(tester, reiterEinstellungen.last);
      expect(kachel, findsOneWidget);
      expect(find.byType(GlasForm), findsNothing);
      expect(find.byType(GlasEbene), findsNothing);
      expect(gesetzt.where((an) => an), isEmpty, reason: 'ohne das Thema bleibt das Fenster, wie es ist');
      expect(formen, isEmpty);
    });
  });

  testWidgets('WAEHLEN UND ABWAEHLEN OHNE NEUSTART, und gemerkt', (tester) async {
    await auf(tester, TargetPlatform.macOS, groesse: const Size(1280, 3000), () async {
      await tippe(tester, reiterEinstellungen.last);
      await tippe(tester, kachel);
      expect(st.einstellungen.thema, 'liquidGlass');
      expect((await tester.runAsync(() => st.core.getPreferences()))!.thema, 'liquidGlass');
      expect(farben(tester), isNotNull);
      expect(gesetzt.last, isTrue);
      expect(formen['haupt'], isNotEmpty);

      await tippe(tester, find.byKey(const ValueKey('thema-nocturne')));
      expect(farben(tester), isNull);
      expect(gesetzt.last, isFalse, reason: 'das Fenster muss wieder werden, wie es war');
      expect(find.byType(GlasForm), findsNothing);
    });
  });

  testWidgets('im Chat liegt Glas unter Leiste, Kopf und Schreibzeile, und es wandert mit',
      (tester) async {
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      await tippe(tester, find.text('Ben Hartmann').first);
      Iterable<Map<Object?, Object?>> da() => formen['haupt']!.values.cast();
      List<double> lage(Map<Object?, Object?> f) => (f['lage']! as List).cast<double>();
      final leiste = da().where((f) => lage(f)[2] == 300).single;
      expect(lage(leiste).sublist(0, 2), [8, 8]);
      expect(lage(leiste)[3], 800 - 16);
      // Mindestens Name, Knopfgruppe, Plus, Feld und Aufnahme.
      expect(da().where((f) => f['rang'] == 1 && f['kante'] == null).length, greaterThanOrEqualTo(5));
      final unten = da().map(lage).map((l) => l[1] + l[3]).reduce((a, b) => a > b ? a : b);
      expect(unten, lessThanOrEqualTo(800));

      tester.view.physicalSize = const Size(1000, 600);
      await warte(tester);
      expect(lage(da().where((f) => lage(f)[2] == 300).single)[3], 600 - 16,
          reason: 'beim Ziehen am Fenster blieb das Glas stehen');
    });
  });

  testWidgets('DER VERLAUF LAEUFT UNTER DEM GLAS DURCH', (tester) async {
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      await tippe(tester, find.text('Ben Hartmann').first);
      final liste = tester.getRect(find.byKey(const ValueKey('verlaufsliste')));
      expect(liste.top, 0);
      expect(liste.bottom, 800);
      // Die neueste Nachricht steht trotzdem ueber der Schreibzeile.
      final neueste = tester.getRect(find.text('Bis morgen um zehn!').last);
      expect(neueste.bottom,
          lessThan(tester.getRect(find.byKey(const ValueKey('eingabezeile'))).top));
    });
  });

  testWidgets('WER GERADE SCHREIBT, SCHREIBT WEITER: das Feld bleibt dasselbe', (tester) async {
    await auf(tester, TargetPlatform.macOS, thema: 'nocturne', () async {
      await tippe(tester, find.byKey(ValueKey('chat-${st.aktiveKontakte.first.id}')));
      final feld = find.descendant(
          of: find.byKey(const ValueKey('eingabezeile')), matching: find.byType(EditableText));
      await tester.enterText(feld, 'ein halber Sa');
      final vorher = tester.state<EditableTextState>(feld);
      for (final thema in ['liquidGlass', 'papier']) {
        await tester.runAsync(
            () => st.setzeEinstellungen(st.einstellungen.copyWith(thema: thema)));
        await warte(tester);
        expect(tester.state<EditableTextState>(feld), same(vorher),
            reason: 'neu gebaut: die Tastatur haengt am alten Feld');
        expect(vorher.textEditingValue.text, 'ein halber Sa');
      }
    });
  });

  testWidgets('HELL UND DUNKEL FOLGEN DEM MAC, auch waehrend BitDM laeuft', (tester) async {
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', () async {
      expect(farben(tester)!.dunkel, isFalse);
      final hell = farben(tester)!.grund;
      await meldet(tester, macStand(dunkel: true));
      expect(farben(tester)!.dunkel, isTrue);
      expect(farben(tester)!.grund, isNot(hell));
      await meldet(tester, macStand());
      expect(farben(tester)!.grund, hell);
    });
  });

  testWidgets('BEDIENUNGSHILFEN GEHEN VOR: dasselbe Thema, deckend', (tester) async {
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      await tippe(tester, find.text('Ben Hartmann').first);
      final feld = tester.getRect(find.byKey(const ValueKey('eingabezeile')));
      for (final neu in [macStand(ohneTransparenz: true), macStand(mehrKontrast: true)]) {
        await meldet(tester, neu);
        expect(st.einstellungen.thema, 'liquidGlass');
        expect(farben(tester)!.deckend, isTrue);
        expect(tester.widgetList<GlasForm>(find.byType(GlasForm)).where((f) => f.deckend == null && !f.ohneGlas),
            isEmpty, reason: 'eine Tafel ohne Glas UND ohne Flaeche waere unsichtbar');
        expect(tester.getRect(find.byKey(const ValueKey('eingabezeile'))), feld,
            reason: 'nur die Durchsicht geht, nicht der Aufbau');
      }
      await meldet(tester, macStand());
      expect(farben(tester)!.deckend, isFalse);
    });
  });

  for (final (name, plattform, neu) in [
    ('macOS vor 26', TargetPlatform.macOS, false),
    ('Windows', TargetPlatform.windows, true),
    ('Linux', TargetPlatform.linux, true),
    ('iPhone', TargetPlatform.iOS, true),
    ('Android', TargetPlatform.android, true),
  ]) {
    testWidgets('$name: keine Kachel, und eine fremde Kennung stoert nicht', (tester) async {
      stand = macStand(moeglich: neu);
      await auf(tester, plattform, groesse: const Size(1280, 3000), thema: 'liquidGlass', () async {
        expect(tester.takeException(), isNull);
        await tippe(tester, reiterEinstellungen.last);
        expect(find.byKey(const ValueKey('thema-nocturne')), findsOneWidget);
        expect(kachel, findsNothing);
        expect(find.byType(GlasForm), findsNothing);
        expect(gesetzt.where((an) => an), isEmpty);
      });
    });
  }

  group('NICHTS SIEHT MEHR NACH PIXELSCHRIFT AUS', () {
    /// Jede sichtbare Zeile mit ihrer Schrift.
    Iterable<(String, String?)> zeilen(WidgetTester tester) sync* {
      for (final r in tester.allRenderObjects.whereType<RenderParagraph>()) {
        final teile = <(String, String?)>[];
        void geh(InlineSpan s, String? familie) {
          final f = s.style?.fontFamily ?? familie;
          if (s is TextSpan) {
            if (s.text case final x? when x.trim().isNotEmpty) teile.add((x, f));
            for (final k in s.children ?? const <InlineSpan>[]) {
              geh(k, f);
            }
          }
        }

        geh(r.text, null);
        yield* teile;
      }
    }

    void pruefe(WidgetTester tester, String wo) {
      var n = 0;
      for (final (text, familie) in zeilen(tester)) {
        n++;
        expect(familie, anyOf(startsWith('.AppleSystemUI'), 'SF Pro', isNot(anyOf('Doto', 'Chivo Mono'))),
            reason: '$wo: "$text" steht in $familie');
        expect(familie, isNot(anyOf('Doto', 'Chivo Mono')), reason: '$wo: "$text"');
        // Versalien nur, wo sie eine Kennung oder eine Abkuerzung sind.
        final wort = RegExp(r'[A-ZÄÖÜ]{5,}').firstMatch(text)?[0];
        final kennung = RegExp(r'BITD|^[A-Z0-9-…]+$').hasMatch(text) && RegExp(r'[0-9…-]').hasMatch(text);
        if (wort != null && !kennung) fail('$wo: "$text" schreit');
      }
      expect(n, greaterThan(5), reason: '$wo war leer');
    }

    for (final breit in [true, false]) {
      testWidgets(breit ? 'mit Seitenleiste' : 'schmal', (tester) async {
        await auf(tester, TargetPlatform.macOS,
            groesse: breit ? const Size(1280, 6000) : const Size(560, 6000),
            thema: 'liquidGlass',
            voll: true, () async {
          pruefe(tester, 'Liste');
          await tippe(tester, reiterEinstellungen.last);
          // Die Themenkacheln zeigen ihre eigene Schrift, dafuer sind sie da.
          for (final (text, familie) in zeilen(tester)) {
            if (bauThemen().any((t) => t.nameIn('de') == text)) continue;
            expect(familie, isNot(anyOf('Doto', 'Chivo Mono')), reason: 'Einstellungen: "$text"');
          }
          await tippe(tester, find.text('Meine ID').last);
          pruefe(tester, 'Meine ID');
          await tippe(tester, find.text('Chats').last);
          await tippe(tester, find.text('Ben Hartmann').first);
          pruefe(tester, 'Chat');
        });
      });
    }
  });

  // Die Seite mit den zwoelf Woertern laesst sich nicht fotografieren (dafuer sorgt der
  // Screenshot-Schutz). Dass sie passt, steht deshalb hier.
  for (final groesse in const [Size(1280, 760), Size(560, 640)]) {
    testWidgets('EINRICHTUNG PASST auf ${groesse.width.toInt()}x${groesse.height.toInt()}',
        (tester) async {
      kern.simulateExistingIdentity = false;
      await auf(tester, TargetPlatform.macOS, groesse: groesse, thema: 'liquidGlass', () async {
        expect(farben(tester), isNotNull);
        final los = find.text('Identität erstellen');
        await tester.ensureVisible(los);
        await tippe(tester, los);
        await warte(tester);
        expect(los, findsNothing);
        expect(st.hatIdentitaet, isTrue);
        expect(find.byType(GlasForm), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('JEDER KNOPF HAT EINEN NAMEN', (tester) async {
    final griff = tester.ensureSemantics();
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      await tippe(tester, find.text('Ben Hartmann').first);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });
    griff.dispose();
  });

  test('KONTRAST: jede Schrift hat 4,5 : 1, hell und dunkel, bei jeder Akzentfarbe', () {
    for (final dunkel in [false, true]) {
      for (final MapEntry(key: name, value: akzent) in macAkzente.entries) {
        final f = AppleFarben(GlasStand.aus(macStand(dunkel: dunkel, akzent: akzent)));
        void traegt(String was, Color vorn, Color hinten) => expect(
            kontrastVerhaeltnis(Color.alphaBlend(vorn, hinten), hinten),
            greaterThanOrEqualTo(mindestKontrast - 0.01),
            reason: '$was, Akzent $name, dunkel: $dunkel');
        for (final (wo, g) in [('Grund', f.grund), ('Gruppe', f.gruppe), ('fremde Blase', f.fremd)]) {
          traegt('Text auf $wo', f.text, g);
          traegt('gedaempfter Text auf $wo', f.text2, g);
          traegt('Akzentschrift auf $wo', f.akzentText, g);
          traegt('Warnschrift auf $wo', f.rotText, g);
        }
        traegt('eigene Blase', f.aufAkzent, f.blase);
        traegt('gewaehlte Zeile', const Color(0xFFFFFFFF), f.auswahl);
        traegt('gewaehlte Zeile hinten', f.text, f.auswahlMatt);
        traegt('Zitat in der eigenen Blase', f.palInBlase.muted,
            Color.alphaBlend(f.palInBlase.surf2, f.blase));
        traegt('Knopf in der eigenen Blase', f.palInBlase.ink,
            Color.alphaBlend(f.palInBlase.tint, f.blase));
      }
    }
  });
}
