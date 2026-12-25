// glas_systeme_test.dart — das Thema "Glas" auf Android, Windows, Linux und im Browser: nur auf
// Wunsch, bedienbar auf jeder Seite, und ohne etwas, das Apple gehoert.
//
// WINDOWS WIRD NUR HIER GEPRUEFT und nicht am Bildschirm: Flutter baut Windows-Programme nur unter
// Windows. Gezeichnet wird im Test ueber denselben Weg wie dort (Skia, eigenes Bild vom Inhalt).
//
// Was das Glas rechnet, prueft glas_eigen_test.dart; ob es gut aussieht, zeigen nur Geraete
// (docs/GLAS.md).

import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart';
import 'package:bitdm/oberflaeche/apple_teile.dart' show Rueckfrage, showDialog;
import 'package:bitdm/oberflaeche/glas_ebene.dart';
import 'package:bitdm/oberflaeche/glas_eigen.dart';
import 'package:bitdm/oberflaeche/glas_guete.dart';
import 'package:bitdm/oberflaeche/glas_rand.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/themen.dart' show bauThemen;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide showDialog;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/uebungsverlauf.dart';

/// Ein System: was Flutter meldet, ob es der Browser ist, und wie gross.
typedef _System = ({String name, TargetPlatform art, bool browser, bool hand, Size groesse});

const _systeme = <_System>[
  (name: 'Android', art: TargetPlatform.android, browser: false, hand: true, groesse: Size(412, 915)),
  (name: 'Android klein', art: TargetPlatform.android, browser: false, hand: true, groesse: Size(360, 640)),
  (name: 'Android quer', art: TargetPlatform.android, browser: false, hand: true, groesse: Size(915, 412)),
  (name: 'Browser am Handy', art: TargetPlatform.android, browser: true, hand: true, groesse: Size(393, 780)),
  (name: 'Browser quer', art: TargetPlatform.iOS, browser: true, hand: true, groesse: Size(932, 430)),
  (name: 'Windows', art: TargetPlatform.windows, browser: false, hand: false, groesse: Size(1280, 720)),
  (name: 'Windows schmal', art: TargetPlatform.windows, browser: false, hand: false, groesse: Size(500, 640)),
  (name: 'Linux', art: TargetPlatform.linux, browser: false, hand: false, groesse: Size(1280, 720)),
  (name: 'Browser', art: TargetPlatform.linux, browser: true, hand: false, groesse: Size(1280, 760)),
];

void main() {
  late AppState st;
  late FakeMessengerCore kern;

  setUp(() {
    Glas.instanz = Glas();
    GlasGuete.nimm('');
    GlasGuete.stufe.value = GlasStufe.brechend;
    kern = FakeMessengerCore()..simulateExistingIdentity = true;
    st = AppState(kern);
  });

  tearDown(() {
    GlasGuete.halt();
    Glas.instanz = Glas();
    imBrowserFuerTests = null;
    debugDefaultTargetPlatformOverride = null;
    st.dispose();
  });

  GlasStand stand(_System s,
          {bool dunkel = false, bool kontrast = false, bool deckend = false}) =>
      GlasStand(
          moeglich: true, eigen: true, hand: s.hand, systemDeckt: s.hand, buendig: true,
          dunkel: dunkel, mehrKontrast: kontrast, ohneTransparenz: deckend);

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> auf(WidgetTester tester, _System s, Future<void> Function() pruefe,
      {String? thema = liquidGlassId,
      GlasStand? glas,
      bool voll = true,
      double schrift = 1,
      String sprache = 'de'}) async {
    debugDefaultTargetPlatformOverride = s.art;
    if (s.browser) imBrowserFuerTests = true;
    try {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = s.groesse;
      if (s.hand && !s.browser) {
        const rand = FakeViewPadding(top: 24, bottom: 48);
        tester.view
          ..padding = rand
          ..viewPadding = rand;
      }
      tester.platformDispatcher.textScaleFactorTestValue = schrift;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      Glas.instanz.stand.value = glas ?? stand(s);
      await tester.runAsync(() async {
        await EigeneGlasEbene.lade();
        await GlasSchriften.lade();
        await st.boot();
        await st.setzeEinstellungen(
            st.einstellungen.copyWith(thema: thema, sprache: sprache, entschluesseln: false));
      });
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
      if (voll) {
        await tester.runAsync(() => Uebungsverlauf(st, kern).fuelle());
        await warte(tester);
      }
      await pruefe();
      await warte(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    } finally {
      debugDefaultTargetPlatformOverride = null;
      imBrowserFuerTests = null;
    }
  }

  Future<void> tippe(WidgetTester tester, Finder was) async {
    await tester.tap(was, warnIfMissed: false);
    await warte(tester);
  }

  /// Rollt die Chatliste, bis Ben zu sehen ist (quer und mit grosser Schrift ist er es nicht),
  /// und oeffnet ihn.
  Future<void> zuBen(WidgetTester tester) async {
    final ben = find.text('Ben Hartmann');
    for (var i = 0; i < 20 && ben.hitTestable().evaluate().isEmpty; i++) {
      final liste = find
          .byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down)
          .hitTestable()
          .first;
      final p = tester.state<ScrollableState>(liste).position;
      p.jumpTo((p.pixels + 80).clamp(0, p.maxScrollExtent));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tippe(tester, ben.first);
  }

  Finder reiter(String id) => find.byKey(ValueKey('reiter-$id'));
  AppleFarben? farben(WidgetTester tester) =>
      AppleStil.von(tester.element(find.byType(Scaffold).first));
  Finder zeichen(String name) =>
      find.byWidgetPredicate((w) => w is GlasForm && w.zeichen == name);

  /// WAS APPLE GEHOERT, DARF HIER NICHT STEHEN: kein Name, keine Schrift.
  void nichtsVonApple(WidgetTester tester, String wo) {
    for (final t in tester.allWidgets.whereType<RichText>()) {
      final text = t.text.toPlainText(includeSemanticsLabels: true);
      for (final wort in ['Liquid Glass', 'macOS', 'iPhone', 'Apple']) {
        expect(text, isNot(contains(wort)), reason: '$wo: $text');
      }
      t.text.visitChildren((span) {
        expect(span.style?.fontFamily ?? '', isNot(contains('AppleSystem')),
            reason: '$wo: ${span.toPlainText()}');
        return true;
      });
    }
  }

  test('ANDROID, WINDOWS, LINUX UND BROWSER BIETEN ES AN, und es heisst dort "Glas"', () {
    for (final s in _systeme) {
      Glas.instanz.stand.value = stand(s);
      final thema = liquidGlassThema(stand(s))!;
      expect(thema.nameIn('de'), 'Glas');
      expect(thema.nameIn('en'), 'Glass');
      expect(thema.textSchrift, glasText);
    }
    expect(liquidGlassThema(const GlasStand(moeglich: true))!.nameIn('de'), 'Liquid Glass');
  });

  for (final s in _systeme.where((s) => !s.name.contains(' ') || s.name == 'Browser am Handy')) {
    testWidgets('${s.name}: AB WERK NICHT GEWAEHLT, waehlbar und wieder abwaehlbar', (tester) async {
      await auf(tester, s, thema: null, () async {
        expect(st.einstellungen.thema, 'nocturne');
        expect(find.byType(GlasForm), findsNothing);
        expect(find.byType(EigeneGlasEbene), findsNothing);
        await tippe(tester, find.text(textFuer('de', 'navSet').toUpperCase()).last);
        final kachel = find.byKey(const ValueKey('thema-liquidGlass'));
        await tester.scrollUntilVisible(kachel, 120,
            scrollable: find.byType(Scrollable).hitTestable().last);
        await warte(tester);
        await tippe(tester, kachel);
        expect(st.einstellungen.thema, liquidGlassId);
        expect(farben(tester), isNotNull);
        expect(find.byType(EigeneGlasEbene), findsWidgets);
        nichtsVonApple(tester, 'Einstellungen');
        final zurueck = find.byKey(const ValueKey('thema-nocturne'));
        await tester.ensureVisible(zurueck);
        await warte(tester);
        await tippe(tester, zurueck);
        expect(farben(tester), isNull);
        expect(find.byType(GlasForm), findsNothing);
      });
    });
  }

  for (final s in _systeme) {
    for (final schrift in [1.0, if (s.hand) 1.6]) {
      testWidgets('${s.name}, Schrift $schrift: ALLE SEITEN PASSEN', (tester) async {
        await auf(tester, s, schrift: schrift, glas: stand(s, dunkel: schrift > 1), () async {
          nichtsVonApple(tester, 'Chats');
          expect(reiter('chats'), findsOneWidget);
          // Der Chat: Inhalt, Glas und darueber der weiche Rand.
          await zuBen(tester);
          expect(find.byKey(const ValueKey('eingabezeile')), findsOneWidget);
          final ebenen = find.byType(EigeneGlasEbene).evaluate().length;
          expect(ebenen, greaterThanOrEqualTo(1));
          expect(s.hand ? find.byType(GlasWeich) : find.byType(GlasSeite), findsNothing);
          nichtsVonApple(tester, 'Chat');
          // Das Menue am Plus.
          await tippe(tester, zeichen('plus').last);
          expect(find.byKey(const ValueKey('maus-menue')), findsOneWidget);
          await tippe(tester, find.text('Neue Umfrage'));
          expect(find.byType(TextField), findsWidgets);
          Navigator.of(tester.element(find.byType(TextField).last), rootNavigator: true).pop();
          await warte(tester);
          await tippe(tester, find.byKey(const ValueKey('frist-knopf')));
          nichtsVonApple(tester, 'Frist');
          Navigator.of(tester.element(find.text('24 Std.').last), rootNavigator: true).pop();
          await warte(tester);
          if (reiter('id').hitTestable().evaluate().isEmpty) {
            await tippe(tester, zeichen('chevron.left').first);
          }
          for (final id in ['id', 'set']) {
            await tippe(tester, reiter(id));
            nichtsVonApple(tester, id);
            // Bis ganz nach unten: jede Zeile einmal.
            final rollt = find.descendant(
                of: find.byKey(ValueKey('bild-$id')), matching: find.byType(Scrollable));
            final p = tester.state<ScrollableState>(rollt.first).position;
            for (var y = 0.0; y < p.maxScrollExtent; y += 400) {
              p.jumpTo(y);
              await tester.pump(const Duration(milliseconds: 50));
              nichtsVonApple(tester, '$id bei $y');
            }
          }
        });
      });
    }
  }

  for (final s in _systeme) {
    testWidgets('${s.name}: DIE EINRICHTUNG PASST', (tester) async {
      kern.simulateExistingIdentity = false;
      await auf(tester, s, voll: false, () async {
        expect(find.text(textFuer('de', 'create')), findsOneWidget);
        expect(farben(tester), isNotNull);
        nichtsVonApple(tester, 'Einrichtung');
        final woerter = find.text(textFuer('de', 'restoreLink'));
        await tester.ensureVisible(woerter);
        await warte(tester);
        await tippe(tester, woerter);
        expect(find.byType(TextField), findsWidgets);
        nichtsVonApple(tester, 'Wiederherstellen');
      });
    });
  }

  testWidgets('ANDROID: DAS GEDREHTE RAD GILT, auch wenn der andere dabei tippt', (tester) async {
    await auf(tester, _systeme.first, () async {
      await zuBen(tester);
      await tester.enterText(find.byKey(const ValueKey('schreibfeld')), 'Bis dann');
      await warte(tester);
      await tippe(tester, zeichen('plus').last);
      await tippe(tester, find.text(textFuer('de', 'scheduleTitle')).last);
      await tester.drag(
          find
              .descendant(
                  of: find.byKey(const ValueKey('zeit-rad')),
                  matching: find.byType(ListWheelScrollView))
              .first,
          const Offset(0, -96),
          touchSlopY: 0,
          warnIfMissed: false);
      await warte(tester);
      kern.simuliereTippen(st.offeneUnterhaltung!, true);
      await warte(tester);
      await tippe(tester, find.byKey(const ValueKey('zeit-fertig')));
      final um = st.geplante.values.expand((v) => v).single.geplantFuer!.toLocal();
      final ab = DateTime.now().add(const Duration(hours: 1));
      expect((um.month, um.day), (
        DateTime(ab.year, ab.month, ab.day + 3).month,
        DateTime(ab.year, ab.month, ab.day + 3).day,
      ));
      await tester.pump(const Duration(seconds: 8));
    });
  });

  testWidgets('MIT SEHR GROSSER SCHRIFT stehen die Knoepfe einer Rueckfrage untereinander',
      (tester) async {
    await auf(tester, _systeme.first, voll: false, schrift: 1.8, () async {
      showDialog<void>(
          context: tester.element(find.byType(Scaffold).first),
          builder: (_) => Rueckfrage(title: const Text('Frage'), actions: [
                TextButton(onPressed: () {}, child: const Text('Abbrechen')),
                TextButton(onPressed: () {}, child: const Text('Löschen')),
              ]));
      await warte(tester);
      expect(tester.getCenter(find.text('Löschen')).dy,
          lessThan(tester.getCenter(find.text('Abbrechen')).dy));
    });
  });

  testWidgets('HOHER KONTRAST DES SYSTEMS: alles deckend, kein Filter', (tester) async {
    for (final s in [_systeme.first, _systeme.firstWhere((s) => s.name == 'Linux')]) {
      await auf(tester, s, glas: stand(s, kontrast: true), () async {
        await zuBen(tester);
        final filter = <Layer>[];
        void geh(Layer l) {
          if (l is BackdropFilterLayer) filter.add(l);
          if (l is ContainerLayer) {
            for (var k = l.firstChild; k != null; k = k.nextSibling) {
              geh(k);
            }
          }
        }

        geh(tester.binding.renderViews.first.debugLayer!);
        expect(filter, isEmpty, reason: s.name);
        expect(GlasWerte.deckt, isTrue);
      });
      st.dispose();
      kern = FakeMessengerCore()..simulateExistingIdentity = true;
      st = AppState(kern);
    }
  });

  testWidgets('HELL UND DUNKEL FOLGEN DEM SYSTEM, auch im Lauf', (tester) async {
    final s = _systeme.first;
    await auf(tester, s, () async {
      expect(farben(tester)!.dunkel, isFalse);
      Glas.instanz.stand.value = stand(s, dunkel: true);
      await warte(tester);
      expect(farben(tester)!.dunkel, isTrue);
      expect(farben(tester)!.grund, const Color(0xFF000000));
    });
  });

  testWidgets('ANDROID: IM HELLEN GEWECKT, IM DUNKELN GEOEFFNET: auch die Knoepfe sind dunkel',
      (tester) async {
    final s = _systeme.first;
    // Wie main.dart beim Wecken ohne Bildschirm: das Thema steht fest, die Seite gibt es noch nicht.
    final vorher = anzeigeThema.value;
    addTearDown(() => anzeigeThema.value = vorher);
    anzeigeThema.value =
        bauThemen(glas: stand(s)).firstWhere((t) => t.id == liquidGlassId);
    await auf(tester, s, () async {
      expect(farben(tester)?.dunkel, isTrue, reason: 'sonst dunkle Schrift auf dunklem Grund');
      expect(anzeigeThema.value.apple?.dunkel, isTrue);
    }, glas: stand(s, dunkel: true));
  });

  testWidgets('WINDOWS UND LINUX: die Titelleiste nimmt die Farbe an und gibt sie wieder her',
      (tester) async {
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const kanal = MethodChannel('bitdm/fenster');
    final farbe = <Object?>[];
    bote.setMockMethodCallHandler(kanal, (c) async {
      if (c.method == 'titelfarbe') farbe.add((c.arguments as Map)['farbe']);
      return null;
    });
    addTearDown(() => bote.setMockMethodCallHandler(kanal, null));
    final s = _systeme.firstWhere((s) => s.name == 'Windows');
    await auf(tester, s, () async {
      Glas.instanz.stand.value = stand(s, dunkel: true);
      await warte(tester);
      expect(farbe.last, 0xFF1E1E1E);
      Glas.instanz.stand.value = stand(s);
      await warte(tester);
      expect(farbe.last, 0xFFFFFFFF);
      await tester.runAsync(
          () => st.setzeEinstellungen(st.einstellungen.copyWith(thema: 'nocturne')));
      await warte(tester);
      expect(farbe.last, isNull);
    });
  });

  // DIE ANDEREN THEMEN BLEIBEN, WIE SIE SIND: ob es "Glas" hier gibt oder nicht, darf man ihnen
  // nicht ansehen.
  for (final s in _systeme.where((s) => !s.name.contains('schmal') && !s.name.contains('klein'))) {
    testWidgets('${s.name}: ein anderes Thema sieht aus wie ohne "Glas"', (tester) async {
      Future<List<Uint8List>> bilder(GlasStand glas) async {
        final aus = <Uint8List>[];
        Future<void> bild() async {
          final r = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
          final i = (await tester.runAsync(() => r.toImage(Offset.zero & s.groesse)))!;
          final d = await tester.runAsync(() => i.toByteData(format: ui.ImageByteFormat.rawRgba));
          aus.add(d!.buffer.asUint8List());
        }

        await auf(tester, s, thema: 'papier', glas: glas, () async {
          await bild();
          await zuBen(tester);
          await bild();
        });
        st.dispose();
        kern = FakeMessengerCore()..simulateExistingIdentity = true;
        st = AppState(kern);
        return aus;
      }

      final ohne = await bilder(const GlasStand()), mit = await bilder(stand(s));
      for (final (i, b) in ohne.indexed) {
        // Wo sie abweichen, nicht nur dass.
        var n = 0;
        Rect? wo;
        for (var k = 0; k < b.length; k += 4) {
          if (b[k] == mit[i][k] && b[k + 1] == mit[i][k + 1] && b[k + 2] == mit[i][k + 2]) continue;
          n++;
          final punkt = Rect.fromLTWH((k ~/ 4 % s.groesse.width).toDouble(),
              (k ~/ 4 ~/ s.groesse.width).toDouble(), 1, 1);
          wo = wo?.expandToInclude(punkt) ?? punkt;
        }
        expect(n, 0, reason: 'Bild $i weicht ab bei $wo');
      }
    });
  }
}
