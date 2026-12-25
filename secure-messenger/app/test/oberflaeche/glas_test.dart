// glas_test.dart — das Thema "Liquid Glass": nur am Mac, nur auf Wunsch, und lesbar.
//
// Ob es gut aussieht, zeigt nur ein echter Mac (tools/apple_glas.sh). Hier steht, was
// sich rechnen und schalten laesst: wann es das Thema gibt, was an den Kanal geht, dass
// ohne es nichts laeuft, dass es hell und dunkel folgt, ohne Durchsicht dasselbe Thema
// bleibt, und dass darin nichts mehr nach der Pixelschrift aussieht.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/messenger_core.dart' hide ConnectionState;
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_spiegel.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart';
import 'package:bitdm/oberflaeche/apple_teile.dart' show AppleKapsel;
import 'package:bitdm/oberflaeche/glas_ebene.dart';
import 'package:bitdm/oberflaeche/glas_rand.dart';
import 'package:bitdm/oberflaeche/lesbar.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/grosses_png.dart';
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
  final nummern = <int>[];

  setUp(() {
    gesetzt.clear();
    formen.clear();
    nummern.clear();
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
          nummern.add(a['nr'] as int);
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

  /// Ein Reiter: in "Liquid Glass" ein Zeichen, in jedem anderen Thema sein Wort.
  Finder reiter(String id, String wort) => find.byWidgetPredicate((w) =>
      w.key == ValueKey('reiter-$id') ||
      w is Text && (w.data ?? '').toLowerCase() == wort.toLowerCase());
  final reiterEinstellungen = reiter('set', 'einstellungen');
  final reiterId = reiter('id', 'meine id');
  final reiterChats = reiter('chats', 'chats');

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
      await oeffneGruppe(tester, 'aussehen');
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
      await oeffneGruppe(tester, 'aussehen');
      await tippe(tester, kachel);
      expect(st.einstellungen.thema, 'liquidGlass');
      expect((await tester.runAsync(() => st.core.getPreferences()))!.thema, 'liquidGlass');
      expect(farben(tester), isNotNull);
      expect(gesetzt.last, isTrue);
      expect(formen['haupt'], isNotEmpty);
      // Der Mac wirft weg, was von einer juengeren Meldung ueberholt wurde.
      expect(nummern, [...nummern]..sort());
      expect(nummern.toSet(), hasLength(nummern.length));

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

  testWidgets('AB macOS 27 REICHT DIE SEITENLEISTE BIS AN DEN RAND, und nichts darin verrutscht',
      (tester) async {
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      await tippe(tester, find.text('Ben Hartmann').first);
      final neu = tester.getRect(find.byKey(const ValueKey('neu')));
      final neueste = find.descendant(
          of: find.byKey(const ValueKey('verlaufsliste')), matching: find.text('Bis morgen um zehn!'));
      final vorher = tester.getRect(neueste.last);
      await meldet(tester, macStand(buendig: true));
      final leiste = formen['haupt']!.values
          .cast<Map<Object?, Object?>>()
          .where((f) => f['rang'] == 0)
          .map((f) => (f['lage']! as List).cast<double>())
          .single;
      // Links, oben und unten geht das Glas ueber das Fenster hinaus, rechts endet es.
      expect(leiste[0], lessThan(0));
      expect(leiste[1], lessThan(0));
      expect(leiste[1] + leiste[3], greaterThan(800));
      expect(leiste[0] + leiste[2], 300);
      expect(leiste[4], 0);
      expect(tester.getRect(find.byKey(const ValueKey('neu'))).top, neu.top);
      expect(tester.getRect(neueste.last), vorher);
      expect(tester.takeException(), isNull);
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
        expect(tester.widgetList<GlasForm>(find.byType(GlasForm)).where((f) => f.deckend == null),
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
    ('iPhone vor iOS 26', TargetPlatform.iOS, false),
    ('Android', TargetPlatform.android, true),
  ]) {
    testWidgets('$name: keine Kachel, und eine fremde Kennung stoert nicht', (tester) async {
      stand = macStand(moeglich: neu);
      await auf(tester, plattform, groesse: const Size(1280, 3000), thema: 'liquidGlass', () async {
        expect(tester.takeException(), isNull);
        await tippe(tester, reiterEinstellungen.last);
        await oeffneGruppe(tester, 'aussehen');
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
          for (final (text, familie) in zeilen(tester)) {
            expect(familie, isNot(anyOf('Doto', 'Chivo Mono')), reason: 'Einstellungen: "$text"');
          }
          await tippe(tester, reiterId.last);
          pruefe(tester, 'Meine ID');
          await tippe(tester, reiterChats.last);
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

  testWidgets('JEDER KNOPF HAT EINEN NAMEN, auch die Aufnahme', (tester) async {
    final griff = tester.ensureSemantics();
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      st.spracheMoeglich = true;
      await tippe(tester, find.text('Ben Hartmann').first);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      // Der Name und die Aktion gehoeren zusammen, und der Knoten ist so gross wie der
      // Knopf. Vorher hing die Aktion namenlos am ganzen Fenster.
      final knoten = tester.getSemantics(find.byKey(const ValueKey('mikro-bereit')));
      final d = knoten.getSemanticsData();
      expect(d.label, 'Sprachnachricht');
      expect(d.hasAction(SemanticsAction.tap), isTrue);
      expect(knoten.rect.size, const Size(36, 36));
    });
    griff.dispose();
  });

  testWidgets('SCHMAL liegen die drei Knoepfe des Fensters auf eigenem Glas', (tester) async {
    await auf(tester, TargetPlatform.macOS,
        groesse: const Size(620, 700), thema: 'liquidGlass', voll: true, () async {
      bool ampel() => formen['haupt']!.values.any((f) {
            final l = ((f! as Map)['lage'] as List).cast<double>();
            return l[0] == 8 && l[1] == 8 && l[3] == 36;
          });
      expect(ampel(), isTrue, reason: 'in der Liste');
      await tippe(tester, find.text('Ben Hartmann').first);
      expect(ampel(), isTrue, reason: 'im Chat');
      // Im Vollbild gibt es sie nicht.
      await meldet(tester, {...macStand(), 'oben': 0.0});
      expect(ampel(), isFalse);
    });
  });

  testWidgets('DER BALKEN DER FERNLOESCHUNG steht unter jedem Kopf', (tester) async {
    for (final groesse in const [Size(1280, 800), Size(620, 800)]) {
      await auf(tester, TargetPlatform.macOS, groesse: groesse, thema: 'liquidGlass', () async {
        final balken = find.byKey(const ValueKey('fern-banner'));
        final v = st.aktiveKontakte.where((k) => !st.istNotizen(k.id)).map((k) => k.id).take(2).toList();
        await tester.runAsync(() => st.setzeFernloeschung(Fernloeschung(an: true, schwelle: 2, vertraute: v)));
        v.forEach(kern.simuliereLoeschanfrage);
        await warte(tester);
        expect(st.fernloeschung.faellig, isNotNull);
        expect(balken.hitTestable(), findsOneWidget, reason: 'Chatliste, $groesse');
        for (final (wo, was) in [
          ('Meine ID', reiterId.last), ('Einstellungen', reiterEinstellungen.last),
          ('Chatliste', reiterChats.last), ('Hinzufuegen', find.byKey(const ValueKey('neu'))),
        ]) {
          await tippe(tester, was);
          expect(balken.hitTestable(), findsOneWidget, reason: '$wo, $groesse');
        }
        await tester.runAsync(() => st.brichFernloeschungAb());
        await warte(tester);
        expect(balken, findsNothing);
      });
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('"LOESCHEN" BEI "ALLES LOESCHEN?" IST ROT, nicht blau wie die Empfehlung',
      (tester) async {
    await auf(tester, TargetPlatform.macOS,
        groesse: const Size(1280, 5000), thema: 'liquidGlass', () async {
      await tippe(tester, reiterEinstellungen.last);
      await tippe(tester, find.text(textFuer('de', 'panic')));
      final knopf = find.descendant(
          of: find.byKey(const ValueKey('auf-panik')),
          matching: find.byWidgetPredicate((w) => w is AppleKapsel && w.haupt));
      expect(tester.widget<AppleKapsel>(knopf).text, 'Löschen');
      expect(tester.widget<AppleKapsel>(knopf).warnend, isTrue);
    });
  });

  for (final wie in ['Menue', 'Fristblatt']) {
    testWidgets('ALLES LOESCHEN, WAEHREND EIN $wie OFFEN IST, stuerzt nicht ab', (tester) async {
      await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
        await tippe(tester, find.text('Ben Hartmann').first);
        wie == 'Menue'
            ? await tester.tap(find.text('Bis morgen um zehn!').last,
                buttons: kSecondaryButton, warnIfMissed: false)
            : await tester.tap(find.byKey(const ValueKey('frist-knopf')));
        await warte(tester);
        expect(formen.keys.where((e) => e.startsWith('blatt')), isNotEmpty);
        await tester.runAsync(() => st.allesLoeschen());
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.takeException(), isNull);
        }
      });
    });
  }

  testWidgets('BREIT UND SCHMAL liegt kein eigenes Glas ueber den Filtern der Liste', (tester) async {
    List<Rect> glas() => [
          for (final f in formen['haupt']!.values)
            if ((f! as Map)['rang'] != 0)
              () {
                final l = ((f as Map)['lage'] as List).cast<double>();
                return Rect.fromLTWH(l[0], l[1], l[2], l[3]);
              }()
        ];
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      Rect filter() => tester.getRect(find.byKey(const ValueKey('filter-alle')));
      expect(glas().where((g) => g.overlaps(filter())), isEmpty, reason: 'in der Leiste');
      tester.view.physicalSize = const Size(620, 700);
      await warte(tester);
      expect(glas().where((g) => g.overlaps(filter())), isEmpty);
    });
  });

  testWidgets('UNTER JEDER KAPSEL BLEIBT DER CHAT SCHARF, und in Ruhe steht nichts im Rand',
      (tester) async {
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      RenderGlasRand rand() => tester.renderObject(find.byType(GlasRand));
      await tippe(tester, find.text('Ben Hartmann').first);
      // Name, Knoepfe rechts, Plus, Feld, Mikrofon oder Senden. Nicht die drei Stuecke auf
      // der Seitenleiste.
      expect(rand().kapseln, hasLength(5));
      final feld = tester.getRect(find.byKey(const ValueKey('schreibfeld')));
      bool frei() => rand().kapseln.any((k) => k.contains(feld.center));
      expect(frei(), isTrue);
      // Waechst das Feld, waechst das Loch mit.
      final vorher = rand().kapseln.map((k) => k.height).reduce((a, b) => a > b ? a : b);
      await tester.enterText(find.byKey(const ValueKey('schreibfeld')), 'eins\nzwei\ndrei');
      await warte(tester);
      expect(rand().kapseln.map((k) => k.height).reduce((a, b) => a > b ? a : b),
          greaterThan(vorher + 10));

      await tippe(tester, reiterEinstellungen.last);
      final titel = find.descendant(
          of: find.byKey(const ValueKey('bild-set')), matching: find.text('Einstellungen'));
      expect(tester.getTopLeft(titel.first).dy,
          greaterThanOrEqualTo(tester.widget<GlasRand>(find.byType(GlasRand)).kopf + GlasRand.auslauf));

      // Ohne Durchsicht rechnet niemand etwas weich.
      await meldet(tester, {...macStand(), 'ohneTransparenz': true});
      expect(rand().alwaysNeedsCompositing, isFalse);
    });
  });

  testWidgets('VIER REAKTIONEN AN EINEM "Ok" sind alle da und lassen sich anklicken',
      (tester) async {
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      final g = st.gruppen.first;
      const zeichen = ['👍', '😂', '😮', '🎉'];
      for (final ich in [false, true]) {
        kern.simuliereNachricht(Message(
            id: 'ok-$ich', chatId: g.id, senderId: ich ? st.meineAdresse : g.mitglieder.last,
            text: 'Ok', isMine: ich, timestamp: DateTime.now().toUtc(),
            status: MessageStatus.delivered));
        for (final (i, z) in zeichen.indexed) {
          kern.simuliereReaktion(g.id, 'ok-$ich', 'jemand-$i', z);
        }
      }
      await tippe(tester, find.text(g.name).first);
      for (final z in zeichen) {
        final alle = find.text(z).evaluate().map((e) => e.renderObject! as RenderBox);
        expect(alle.length, greaterThanOrEqualTo(2), reason: z);
        for (final r in alle) {
          final wo = r.localToGlobal(r.size.center(Offset.zero));
          final treffer = HitTestResult();
          tester.binding.hitTestInView(treffer, wo, tester.view.viewId);
          expect(treffer.path.any((e) => e.target == r), isTrue, reason: '$z bei $wo');
        }
      }
      // Die Blasen bleiben an ihrem Rand.
      final ok = [for (final e in find.text('Ok').evaluate()) (e.renderObject! as RenderBox)]
          .map((r) => r.localToGlobal(Offset.zero).dx);
      expect(ok.reduce((a, b) => a < b ? a : b), lessThan(400));
      expect(ok.reduce((a, b) => a > b ? a : b), greaterThan(1180));
    });
  });

  testWidgets('AUF 360 PUNKT UND "SEHR GROSS" klebt nichts aneinander', (tester) async {
    await auf(tester, TargetPlatform.macOS,
        groesse: const Size(360, 1500), thema: 'liquidGlass', voll: true, () async {
      await tester.runAsync(
          () => st.setzeEinstellungen(st.einstellungen.copyWith(schriftGroesse: 'sehrgross')));
      await warte(tester);
      await tippe(tester, find.byKey(const ValueKey('neu')));
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.text(textFuer('de', 'qr_am_pc.bildOeffnen'))).right, lessThan(340));
      await tippe(tester,
          find.byWidgetPredicate((w) => w is GlasForm && w.zeichen == 'chevron.left').last);
      await tippe(tester, find.text('Ben Hartmann').first);
      await tippe(tester, find.text('Ben Hartmann').last);
      expect(tester.takeException(), isNull);
      final segmente = [
        for (final w in ['Aus', '1 Std.', '24 Std.', '7 Tage'])
          tester.getRect(find.text(w).last)
      ]..sort((a, b) => a.left.compareTo(b.left));
      for (var i = 1; i < segmente.length; i++) {
        expect(segmente[i].left - segmente[i - 1].right, greaterThanOrEqualTo(6), reason: '$segmente');
      }
    });
  });

  testWidgets('MENUELEISTE DES MACS: Einstellungen und Hilfe, aber nicht vor der Sperre',
      (tester) async {
    Future<void> waehle(String seite) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage('bitdm/fenster',
          const StandardMethodCodec().encodeMethodCall(MethodCall('seite', seite)), (_) {});
      await warte(tester);
    }

    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      await waehle('set');
      expect(find.byKey(const ValueKey('bild-set')), findsOneWidget);
      await waehle('hilfe');
      expect(find.byKey(const ValueKey('bild-hilfe')), findsOneWidget);
      await tippe(tester, reiterChats.last);
      st.gesperrt = true;
      st.vergissFehler();
      await waehle('set');
      expect(find.byKey(const ValueKey('bild-set')), findsNothing);
      st.gesperrt = false;
    });
  });

  testWidgets('EINE REAKTION laesst sich auf ihrer ganzen Hoehe anklicken', (tester) async {
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      await tippe(tester, find.text('Ben Hartmann').first);
      final pille = find.ancestor(of: find.text('😂').last, matching: find.byType(GestureDetector)).first;
      final r = tester.getRect(pille), ziel = tester.renderObject(pille);
      for (final p in [r.topCenter + const Offset(0, 1), r.center, r.bottomCenter - const Offset(0, 1),
          r.centerLeft + const Offset(2, 0), r.centerRight - const Offset(2, 0)]) {
        final treffer = HitTestResult();
        tester.binding.hitTestInView(treffer, p, tester.view.viewId);
        expect(treffer.path.any((e) => e.target == ziel), isTrue, reason: '$p in $r');
      }
    });
  });

  testWidgets('DIE EIGENE SPRACHNACHRICHT hat einen Knopf in der Schriftfarbe der Blase',
      (tester) async {
    final ordner = Directory.systemTemp.createTempSync('glas-ton');
    addTearDown(() => ordner.deleteSync(recursive: true));
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      st.spracheMoeglich = true;
      final ton = File('${ordner.path}/ton.m4a')..writeAsBytesSync(List.filled(200, 0));
      final ben = st.aktiveKontakte.firstWhere((k) => st.spitznameVon(k.id) == 'Ben Hartmann').id;
      const name = 'Sprachnachricht-20261224-091500.m4a';
      for (final ich in [true, false]) {
        final von = ich ? st.meineAdresse : ben;
        kern.simuliereAnhang(
            Message(id: 'ton-$ich', chatId: ben, senderId: von, text: name, kind: MessageKind.anhang,
                isMine: ich, timestamp: DateTime.now().toUtc(), status: MessageStatus.delivered),
            AnhangEintrag(messageId: 'ton-$ich', chatId: ben, senderId: von, name: name,
                groesse: 200, zustand: AnhangZustand.da, pfad: ton.path));
      }
      await tippe(tester, find.text('Ben Hartmann').first);
      final f = farben(tester)!;
      for (final (ich, soll) in [(true, f.palInBlase.accent), (false, f.blase)]) {
        final knopf = tester.widget<Container>(find.byKey(ValueKey('sprache-spielen-ton-$ich')));
        expect((knopf.decoration! as ShapeDecoration).color, soll);
      }
    });
  });

  for (final groesse in const [Size(1280, 800), Size(560, 640)]) {
    testWidgets('SCHRIFT "SEHR GROSS" laeuft auf ${groesse.width.toInt()} nirgends ueber', (tester) async {
      await auf(tester, TargetPlatform.macOS, groesse: groesse, thema: 'liquidGlass', voll: true, () async {
        await tester.runAsync(
            () => st.setzeEinstellungen(st.einstellungen.copyWith(schriftGroesse: 'sehrgross')));
        await warte(tester);
        for (final was in [reiterId.last, reiterEinstellungen.last, reiterChats.last, find.text('Ben Hartmann').first]) {
          await tippe(tester, was);
          expect(tester.takeException(), isNull, reason: '$was');
        }
        await tippe(tester, find.text('Ben Hartmann').last);
        expect(tester.takeException(), isNull, reason: 'Info');
      });
    });
  }

  testWidgets('BITDMS "HOHER KONTRAST" wirkt auch auf Glas', (tester) async {
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      Color vorschau() => tester.widget<Text>(find.text('Perfekt, dann bis Samstag').first).style!.color!;
      final vorher = vorschau(), linie = farben(tester)!.linie;
      await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(hoherKontrast: true)));
      await warte(tester);
      expect(vorschau().a, greaterThan(vorher.a + 0.2));
      expect(farben(tester)!.linie, isNot(linie));
      expect(farben(tester)!.deckend, isFalse, reason: 'das Glas bleibt');
      await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(hoherKontrast: false)));
      await warte(tester);
      expect(vorschau(), vorher);
    });
  });

  testWidgets('JEDE ZEILE DER LISTE IST GLEICH HOCH', (tester) async {
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      final hoehen = {
        for (final name in ['Ben Hartmann', 'Wochenende am See', 'Clara Winter', 'David'])
          tester.getSize(find.ancestor(of: find.text(name).first, matching: find.byType(Container)).first).height
      };
      expect(hoehen, hasLength(1));
    });
  });

  testWidgets('EIN FELD NENNT SEINEN NAMEN als Platzhalter, und der Vorlesefunktion immer',
      (tester) async {
    final griff = tester.ensureSemantics();
    await auf(tester, TargetPlatform.macOS, thema: 'liquidGlass', voll: true, () async {
      await tippe(tester, find.text('Ben Hartmann').first);
      await tippe(tester, find.bySemanticsLabel(textFuer('de', 'barrierefreiheit_semantik.mehrAnhaengen')));
      await tippe(tester, find.text('Neue Umfrage'));
      final feld = find.widgetWithText(TextField, 'Frage');
      expect(tester.widget<TextField>(feld).decoration!.labelText, isNull);
      expect(tester.getSize(feld).height, lessThanOrEqualTo(34));
      await tester.enterText(feld, 'Wer bringt Holz mit?');
      await warte(tester);
      expect(tester.getSemantics(find.widgetWithText(TextField, 'Wer bringt Holz mit?')).label,
          contains('Frage'));
      expect(tester.takeException(), isNull);
    });
    griff.dispose();
  });

  test('DER WIDERSCHEIN EINES FOTOS bleibt unter der Schrift hell oder dunkel genug', () {
    for (final (dunkel, grund) in [(false, const Color(0xFFFFFFFF)), (true, const Color(0xFF1E1E1E))]) {
      final punkte = Uint8List.fromList([
        for (final c in [0xFF000000, 0xFFFFFFFF, 0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFF07A4B])
          ...[(c >> 16) & 255, (c >> 8) & 255, c & 255, 255]
      ]);
      final aus = widerschein(punkte, grund: grund, dunkel: dunkel);
      final farben = [
        for (var i = 0; i < aus.length; i += 4) Color.fromARGB(255, aus[i], aus[i + 1], aus[i + 2])
      ];
      for (final c in farben) {
        dunkel
            ? expect(c.computeLuminance(), lessThanOrEqualTo(hellsteHelligkeit + 0.01))
            : expect(c.computeLuminance(), greaterThanOrEqualTo(dunkelsteHelligkeit - 0.01));
      }
      expect(farben.toSet(), hasLength(farben.length), reason: 'die Farbe kommt an');
    }
  });

  test('DAS SPIEGELBILD endet weich, statt an einer Kante', () {
    final voll = Uint8List.fromList(List.filled(3 * 2 * 4, 200));
    final aus = mitAuslauf(voll, 3, 2, 2);
    int deckt(int x, int y) => aus[(y * 7 + x) * 4 + 3];
    expect([for (var x = 0; x < 7; x++) deckt(x, 2)], [0, 100, 200, 200, 200, 100, 0]);
    expect([for (var y = 0; y < 6; y++) deckt(3, y)], [0, 100, 200, 200, 100, 0]);
  });

  testWidgets('WAS ENTPACKT ZU GROSS WAERE, spiegelt sich nicht', (tester) async {
    for (final (png, da) in [(grossesPng(400, 300), true), (grossesPng(9000, 8000), false)]) {
      await tester.pumpWidget(Directionality(
          textDirection: TextDirection.ltr,
          child: AppleSpiegel(png,
              key: ValueKey(da),
              foto: const Size(300, 210), grund: const Color(0xFFFFFFFF), dunkel: false)));
      final bild = find.byType(RawImage);
      for (var i = 0; i < 40 && bild.evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      expect(bild, da ? findsOneWidget : findsNothing);
    }
  });

  test('KONTRAST AUF GLAS, vor einem weissen, schwarzen und bunten Foto', () {
    // Was Apples Glas aus einem Grau macht, gemessen auf macOS 27.3.1 (24.12.2026).
    const orte = [0.0, 30, 60, 90, 120, 160, 200, 255];
    const nachher = {
      false: [101.0, 119, 138, 156, 174, 197, 220, 251],
      true: [31.0, 59, 85, 108, 128, 150, 168, 183],
    };
    double glas(double v, bool dunkel) {
      final i = orte.lastIndexWhere((o) => o <= v).clamp(0, orte.length - 2);
      final a = nachher[dunkel]!;
      return a[i] + (a[i + 1] - a[i]) * (v - orte[i]) / (orte[i + 1] - orte[i]);
    }

    for (final dunkel in [false, true]) {
      final f = AppleFarben(GlasStand.aus(macStand(dunkel: dunkel)));
      final m = unterGlas(f.grund, dunkel: dunkel);
      for (final foto in const [
        Color(0xFFFFFFFF), Color(0xFF000000), Color(0xFFFF0000), Color(0xFF00FF00),
        Color(0xFF0000FF), Color(0xFFFFFF00), Color(0xFF00FFFF), Color(0xFFFF00FF),
      ]) {
        double k(int z) => glas(
            ((m[z * 5] * foto.r + m[z * 5 + 1] * foto.g + m[z * 5 + 2] * foto.b) * 255 + m[z * 5 + 4])
                .clamp(0, 255),
            dunkel);
        final kapsel = Color.from(alpha: 1, red: k(0) / 255, green: k(1) / 255, blue: k(2) / 255);
        double auf(Color vorn, Color hinten) =>
            kontrastVerhaeltnis(Color.alphaBlend(vorn, hinten), hinten);
        final mitHauch = Color.alphaBlend(f.schleier, kapsel);
        expect(auf(f.glasText, mitHauch), greaterThanOrEqualTo(mindestKontrast), reason: 'Name $foto');
        expect(auf(f.glasText2, mitHauch), greaterThanOrEqualTo(mindestKontrast), reason: 'Unterzeile $foto');
        // Zeichen im Glas selbst haben keinen Hauch darunter.
        expect(auf(f.glasText, kapsel), greaterThanOrEqualTo(3), reason: 'Zeichen $foto');
      }
      // Die Wahl in Filtern und Reitern, auf dem hellsten Grau, das dort gemessen ist.
      final wahl = dunkel ? const Color(0xFF656667) : const Color(0xFFCBCBCC);
      expect(kontrastVerhaeltnis(f.glasText, wahl), greaterThanOrEqualTo(mindestKontrast));
      expect(kontrastVerhaeltnis(f.wahlZeichen, wahl), greaterThanOrEqualTo(3));
      if (dunkel) {
        expect(kontrastVerhaeltnis(f.glasText, const Color(0xFF636366)),
            greaterThanOrEqualTo(mindestKontrast));
      }
    }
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
          if (wo != 'fremde Blase') {
            traegt('Warnschrift auf einem Knopf auf $wo', f.rotText, Color.alphaBlend(f.fuell, g));
          }
        }
        traegt('eigene Blase', f.aufAkzent, f.blase);
        traegt('Knopf zum Loeschen', const Color(0xFFFFFFFF), f.rotFlaeche);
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
