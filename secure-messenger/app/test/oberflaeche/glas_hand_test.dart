// glas_hand_test.dart — das Thema "Liquid Glass" auf dem iPhone: ab iOS 26, nur auf
// Wunsch, und bedienbar wie eine App von Apple.
//
// Ob es gut aussieht, zeigt nur der Simulator (docs/APPLE.md). Hier steht, was sich
// schalten und rechnen laesst: was an den Kanal geht, dass jede Seite ihre eigene
// Glasebene hat, Zurueckwischen, Tastatur, Schriftgroessen, und dass unter Uhr und Titel
// nichts Lesbares durchlaeuft.

import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart';
import 'package:bitdm/oberflaeche/glas_ebene.dart';
import 'package:bitdm/oberflaeche/glas_rand.dart';
import 'package:bitdm/oberflaeche/lesbar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/hand_farben.dart';
import '../support/uebungsverlauf.dart';

const _kanal = MethodChannel('bitdm/glas');

/// iPhone SE, 17 und 17 Pro Max.
const _klein = Size(375, 667), _mittel = Size(402, 874), _gross = Size(440, 956);

/// Zu den eingegebenen Woertern kennt der Server kein Geraet.
class _Unbekannt extends AppState {
  _Unbekannt(super.core);
  @override
  bool get wiederhergestelltUnbekannt => true;
}

void main() {
  late AppState st;
  late FakeMessengerCore kern;
  var stand = <String, Object?>{};
  final gesetzt = <bool>[];
  final formen = <String, Map<Object?, Object?>>{};

  setUp(() {
    gesetzt.clear();
    formen.clear();
    stand = handStand();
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
    // Die Ansicht aus UIKit: hier nur, dass eine angelegt wird.
    bote.setMockMethodCallHandler(SystemChannels.platform_views, (_) async => null);
    kern = FakeMessengerCore()..simulateExistingIdentity = true;
    st = AppState(kern);
  });

  tearDown(() {
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(_kanal, null);
    bote.setMockMethodCallHandler(SystemChannels.platform_views, null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> auf(WidgetTester tester, Future<void> Function() pruefe,
      {Size groesse = _mittel, String? thema = 'liquidGlass', bool voll = false, double schrift = 1}) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = groesse
        ..padding = const FakeViewPadding(top: 62, bottom: 34)
        ..viewPadding = const FakeViewPadding(top: 62, bottom: 34);
      tester.platformDispatcher.textScaleFactorTestValue = schrift;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(() => Glas.instanz.frage());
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

  Finder reiter(String id) => find.byKey(ValueKey('reiter-$id'));
  Finder bild(String id) => find.byKey(ValueKey('bild-$id'));
  final verlauf = find.byKey(const ValueKey('verlaufsliste'));
  final zurueck = find.byWidgetPredicate((w) => w is GlasForm && w.zeichen == 'chevron.left');
  final kachel = find.byKey(const ValueKey('thema-liquidGlass'));
  AppleFarben? farben(WidgetTester tester) => AppleStil.von(tester.element(find.byType(Scaffold).first));

  Future<void> meldet(WidgetTester tester, Map<String, Object?> neu) async {
    stand = neu;
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(_kanal.name,
        const StandardMethodCodec().encodeMethodCall(MethodCall('stand', neu)), (_) {});
    await warte(tester);
  }

  for (final thema in const ['liquidGlass', 'nocturne']) {
    testWidgets('WOERTER NEU EINGEBEN: das Feld ueberlebt die Tastatur, und ein falsches Wort '
        'ist markiert und angesagt ($thema)', (tester) async {
      final griff = tester.ensureSemantics();
      st.dispose();
      st = _Unbekannt(kern);
      await auf(tester, thema: thema, () async {
        final nochmal = find.byWidgetPredicate((w) =>
            w is Text &&
            (w.data ?? '').toLowerCase() == textFuer('de', 'restoreUnknownAgain').toLowerCase());
        await tester.ensureVisible(nochmal.first);
        await tippe(tester, nochmal.first);
        final feld = find.byType(TextField);
        expect(feld, findsOneWidget);
        await tester.tap(feld);
        await tester.pump();
        expect(tester.testTextInput.hasAnyClients, isTrue);
        // Die Tastatur kommt, und der Absatz ueber dem Feld faellt weg.
        tester.view.viewInsets = const FakeViewPadding(bottom: 336);
        await warte(tester);
        expect(tester.testTextInput.hasAnyClients, isTrue,
            reason: 'das Feld wurde neu gebaut, die Tastatur ging wieder zu');
        tester.testTextInput.enterText('abandon quarkbrot about');
        await warte(tester);
        final falsch = find.byKey(const ValueKey('wort-falsch-1'));
        expect(falsch, findsOneWidget);
        expect(find.byKey(const ValueKey('wort-falsch-0')), findsNothing);
        expect(find.semantics.byLabel('2 quarkbrot, steht nicht in der Wortliste'), findsOne);
        tester.view.viewInsets = FakeViewPadding.zero;
        await warte(tester);
      });
      griff.dispose();
    });

    testWidgets('WAS AN EINER EINGABE NICHT STIMMT, rollt ins Bild ($thema)', (tester) async {
      await auf(tester, thema: thema, groesse: const Size(402, 9000), () async {
        final setzen = find.byWidgetPredicate((w) =>
            w is Text &&
            (w.data ?? '').toLowerCase() == textFuer('de', 'wipeCodeSet').toLowerCase());
        final ein = find.byWidgetPredicate((w) =>
            w.key == const ValueKey('reiter-set') ||
            w is Text && (w.data ?? '') == textFuer('de', 'navSet').toUpperCase());
        await tippe(tester, ein.last);
        await oeffneGruppe(tester, 'notfall');
        await tester.ensureVisible(setzen);
        await tippe(tester, setzen);
        expect(find.byKey(const ValueKey('codewort-eins')), findsOneWidget);
        // iPhone SE, grosse Schrift, Tastatur offen.
        tester.view
          ..physicalSize = const Size(375, 667)
          ..viewInsets = const FakeViewPadding(bottom: 260);
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        await warte(tester);
        await tester.enterText(find.byKey(const ValueKey('codewort-eins')), 'eins eins');
        await tester.enterText(find.byKey(const ValueKey('codewort-zwei')), 'zwei zwei');
        await warte(tester);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await warte(tester);
        final satz = find.text(textFuer('de', 'pwMismatch'));
        expect(satz, findsOneWidget);
        expect(satz.hitTestable(), findsOneWidget, reason: '"Speichern" tat scheinbar nichts');
        expect(tester.getRect(satz).bottom, lessThanOrEqualTo(667 - 260));
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpWidget(const SizedBox());
      });
    });
  }

  testWidgets('AB iOS 26 WAEHLBAR, AB WERK NICHT GEWAEHLT, und wieder abwaehlbar', (tester) async {
    await auf(tester, thema: null, groesse: const Size(402, 4000), () async {
      expect(st.einstellungen.thema, 'nocturne');
      expect(find.byType(GlasForm), findsNothing);
      expect(gesetzt.where((an) => an), isEmpty);
      await tippe(tester, find.text(textFuer('de', 'navSet').toUpperCase()).last);
      await oeffneGruppe(tester, 'aussehen');
      expect(kachel, findsOneWidget);
      await tippe(tester, kachel);
      expect(st.einstellungen.thema, 'liquidGlass');
      expect(farben(tester), isNotNull);
      expect(gesetzt.last, isTrue);
      expect(find.byKey(const ValueKey('hand-set-aussehen')), findsOneWidget);
      await tippe(tester, find.byKey(const ValueKey('thema-nocturne')).last);
      expect(farben(tester), isNull);
      expect(gesetzt.last, isFalse);
      expect(find.byType(GlasForm), findsNothing);
    });
  });

  testWidgets('JEDE SEITE HAT IHRE EIGENE GLASEBENE, und der Chat laeuft darunter durch',
      (tester) async {
    await auf(tester, voll: true, () async {
      await tippe(tester, find.text('Ben Hartmann').first);
      expect(tester.getRect(verlauf), Offset.zero & _mittel);
      final feld = tester.getRect(find.byKey(const ValueKey('eingabezeile')));
      expect(tester.getRect(find.text('Bis morgen um zehn!').last).bottom, lessThan(feld.top));
      // Zurueck, Name, Knoepfe rechts, Plus, Feld, Mikrofon oder Senden. Die Raender extra.
      final chat = formen.values.lastWhere((e) => e.values.any((f) => (f! as Map)['kante'] == 'unten') &&
          e.values.where((f) => (f! as Map)['kante'] == null).length >= 6);
      final arten = [for (final f in chat.values) (f! as Map)['kante']];
      expect(arten.where((k) => k == 'oben'), hasLength(1));
      expect(arten.where((k) => k == 'unten'), hasLength(1));
      expect(formen.length, greaterThanOrEqualTo(2), reason: 'Liste und Chat einzeln');
      // Alle Lagen zaehlen vom Rand der eigenen Ebene.
      for (final f in chat.values) {
        final l = ((f! as Map)['lage'] as List).cast<double>();
        expect(l[0], inInclusiveRange(0, 402));
        expect(l[1] + l[3], lessThanOrEqualTo(874));
      }
    });
  });

  testWidgets('DIE SCHREIBZEILE WANDERT MIT DER TASTATUR', (tester) async {
    await auf(tester, voll: true, () async {
      await tippe(tester, find.text('Ben Hartmann').first);
      final zeile = find.byKey(const ValueKey('eingabezeile'));
      expect(tester.getRect(find.byKey(const ValueKey('schreibfeld'))).bottom, lessThan(874 - 28));
      final ruhe = tester.getRect(zeile);
      for (final hoch in [80.0, 210.0, 336.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: hoch);
        await tester.pump();
        expect(tester.getRect(zeile).top, closeTo(ruhe.top + 28 - hoch - 8, 1.5),
            reason: 'bei $hoch Punkt Tastatur');
      }
      await warte(tester);
      expect(tester.getRect(find.text('Bis morgen um zehn!').last).bottom,
          lessThan(tester.getRect(zeile).top), reason: 'die neueste Nachricht bleibt zu sehen');
      tester.view.resetViewInsets();
      await warte(tester);
    });
  });

  testWidgets('ZURUECKWISCHEN VOM RAND: halb bleibt der Chat, weit geht er zu', (tester) async {
    await auf(tester, voll: true, () async {
      await tippe(tester, find.text('Ben Hartmann').first);
      Future<void> wische(double weit) async {
        final g = await tester.startGesture(const Offset(4, 440));
        for (var i = 0; i < 20; i++) {
          await g.moveBy(Offset(weit / 20, 0));
          await tester.pump(const Duration(milliseconds: 30));
        }
        // Der Finger steht: kein Schwung.
        await tester.pump(const Duration(milliseconds: 400));
        await g.moveBy(const Offset(.01, 0), timeStamp: const Duration(seconds: 5));
        await g.up(timeStamp: const Duration(seconds: 6));
        await warte(tester);
      }

      await wische(120);
      expect(verlauf, findsOneWidget);
      expect(tester.getRect(verlauf).left, 0);
      await wische(300);
      expect(verlauf, findsNothing);
      expect(bild('chats').hitTestable(), findsOneWidget);
    });
  });

  testWidgets('"BEWEGUNG REDUZIEREN": die Seite ist da, statt hereinzufahren', (tester) async {
    for (final wenig in [false, true]) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(reduceMotion: wenig);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await auf(tester, () async {
        await tester.tap(find.byKey(ValueKey('chat-${st.aktiveKontakte.first.id}')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 30));
        expect(tester.getRect(verlauf).left, wenig ? 0 : greaterThan(100));
        await warte(tester);
        expect(tester.getRect(verlauf).left, 0);
      });
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('HELL, DUNKEL UND BEDIENUNGSHILFEN FOLGEN DEM iPHONE, auch im Lauf', (tester) async {
    await auf(tester, voll: true, () async {
      await tippe(tester, find.text('Ben Hartmann').first);
      GlasSchwund rand() => tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((c) => c.painter)
          .whereType<GlasSchwund>()
          .last;
      GlasWeich weich() => tester.widgetList<GlasWeich>(find.byType(GlasWeich)).last;
      expect(farben(tester)!.dunkel, isFalse);
      await meldet(tester, handStand(dunkel: true));
      expect(farben(tester)!.dunkel, isTrue);
      expect(rand().grund, const Color(0xFF000000));
      expect(rand().deckend, isFalse);
      expect(weich().an, isTrue);
      await meldet(tester, handStand(ohneTransparenz: true));
      expect(st.einstellungen.thema, 'liquidGlass');
      // Das Glas macht iOS selbst deckend, unser Rand wird ein Balken.
      expect(farben(tester)!.deckend, isFalse);
      expect(rand().deckend, isTrue);
      expect(weich().an, isFalse);
      await meldet(tester, handStand());
      expect(rand().deckend, isFalse);
    });
  });

  testWidgets('DER KLEINE TITEL kommt erst beim Rollen und liegt auf keiner Kapsel', (tester) async {
    await auf(tester, voll: true, groesse: _klein, () async {
      final titel = find.text('Chats');
      // Der grosse, und das Wort unter dem Reiter.
      expect(titel, findsNWidgets(2));
      await tester.drag(bild('chats'), const Offset(0, -220));
      await warte(tester);
      expect(titel, findsNWidgets(3));
      final klein = titel.evaluate().map((e) => tester.getRect(find.byWidget(e.widget)))
          .where((r) => r.center.dx > 150 && r.center.dx < 230 && r.top < 110);
      expect(klein, hasLength(1));
      for (final f in tester.widgetList<GlasForm>(find.byType(GlasForm))) {
        if (f.kante != null) continue;
        expect(tester.getRect(find.byWidget(f)).overlaps(klein.single), isFalse);
      }
    });
  });

  test('UNTER UHR UND TITEL STEHT NICHTS LESBARES', () {
    double bei(List<(double, double)> k, double y) {
      for (var i = 1; i < k.length; i++) {
        if (y <= k[i].$1) {
          final (a, b) = (k[i - 1], k[i]);
          return a.$2 + (b.$2 - a.$2) * (y - a.$1) / (b.$1 - a.$1);
        }
      }
      return 0;
    }

    const hell = Color(0xFFFFFFFF), dunkel = Color(0xFF000000);
    // Auf dem iPhone 17 steht die Uhr bei 33, die Kapseln enden bei 106 und der Kopf bei 114.
    final uhr = bei(GlasSchwund.oben(114), 33);
    // Bis zur Kante der Kapseln bleibt daneben kein Buchstabe stehen, und in Ruhe beginnt die
    // erste Nachricht acht Punkt unter dem Kopf.
    for (final (kurve, kante) in [(GlasSchwund.oben(114), 106.0), (GlasSchwund.unten(76), 72.0)]) {
      for (var y = 0.0; y <= kante; y += 4) {
        final rest = Color.lerp(dunkel, hell, bei(kurve, y))!;
        expect(kontrastVerhaeltnis(rest, hell), lessThan(1.5), reason: 'bei $y');
      }
    }
    expect(bei(GlasSchwund.oben(114), 122), 0);
    for (final (grund, foto, schrift) in [(hell, dunkel, dunkel), (dunkel, hell, hell)]) {
      final darunter = Color.lerp(foto, grund, uhr)!;
      expect(kontrastVerhaeltnis(schrift, darunter), greaterThan(4.5), reason: '$grund');
    }
    // In Ruhe nichts, sonst laege es auf der grossen Ueberschrift.
    expect(GlasSchwund.oben(112, gerollt: 0).every((p) => p.$2 == 0), isTrue);
    // Der Titel reicht von 74 bis 95.
    final gerollt = GlasSchwund.oben(112, gerollt: 60);
    expect(bei(gerollt, 74), greaterThanOrEqualTo(.94));
    expect(bei(gerollt, 95), greaterThanOrEqualTo(.94));
    expect(bei(gerollt, 141), 0);
    expect(bei(GlasSchwund.oben(112, gerollt: 60, dunkel: true), 130), greaterThan(.1));
  });

  test('DIE SCHRIFT WAECHST WIE BEI APPLE', () {
    // Apples Tabelle (Human Interface Guidelines, Typography): grosser Titel, Text, Fussnote.
    const apple = {
      14: (31, 14, 12), 17: (34, 17, 13), 19: (36, 19, 15), 21: (38, 21, 17), 23: (40, 23, 19),
      28: (44, 28, 23), 33: (48, 33, 27), 40: (52, 40, 33),
    };
    for (final MapEntry(key: text, value: (titel, t, fuss)) in apple.entries) {
      final s = AppleSkalierer(TextScaler.linear(text / 17));
      expect(s.scale(17), closeTo(t, .01));
      expect(s.scale(34), closeTo(titel, 2.7), reason: 'Titel bei $text');
      expect(s.scale(13), closeTo(fuss, 2.2), reason: 'Fussnote bei $text');
    }
    // Hoeher geht es nicht, auch wenn System und App beide gross stellen.
    expect(const AppleSkalierer(TextScaler.linear(3.1)).scale(17), 40);
    expect(const AppleSkalierer(TextScaler.linear(.8)).scale(11), greaterThanOrEqualTo(10));
    expect(const AppleSkalierer(TextScaler.noScaling),
        const AppleSkalierer(TextScaler.noScaling));
  });

  for (final (groesse, schrift) in [
    (_klein, 1.0), (_mittel, 1.0), (_gross, 1.0), (_klein, 1.35), (_klein, 3.1), (_gross, 2.0),
    (const Size(667, 375), 1.0), (const Size(874, 402), 1.0),
  ]) {
    testWidgets('ALLE SEITEN PASSEN auf ${groesse.width.toInt()}x${groesse.height.toInt()}, '
        'Schrift mal $schrift', (tester) async {
      await auf(tester, voll: true, groesse: groesse, schrift: schrift, () async {
        void passt(String wo) {
          final e = tester.takeException();
          expect(e, isNull, reason: '$wo\n${e is FlutterError ? e.toStringDeep() : e}');
        }

        passt('Liste');
        for (final id in ['id', 'set', 'chats']) {
          await tippe(tester, reiter(id));
          expect(bild(id), findsOneWidget);
          passt(id);
        }
        await tippe(tester, find.byKey(const ValueKey('neu')));
        expect(bild('add'), findsOneWidget);
        passt('Hinzufuegen');
        await tippe(tester, zurueck.last);
        // Bis die Zeile ueber der Leiste steht.
        for (var i = 0; i < 30; i++) {
          final da = find.text('Ben Hartmann').evaluate();
          if (da.isNotEmpty && tester.getRect(find.byWidget(da.first.widget)).bottom < groesse.height - 100) break;
          await tester.drag(bild('chats'), const Offset(0, -80));
          await tester.pump(const Duration(milliseconds: 400));
        }
        await tippe(tester, find.text('Ben Hartmann').first);
        expect(verlauf, findsOneWidget);
        passt('Chat');
        await tester.enterText(find.byKey(const ValueKey('schreibfeld')), 'Eine laengere Zeile, die umbricht');
        await warte(tester);
        passt('Schreiben');
        await tippe(tester, find.byWidgetPredicate((w) => w is GlasForm && w.zeichen == 'plus').last);
        expect(find.byKey(const ValueKey('maus-menue')), findsOneWidget);
        passt('Plus');
      });
    });
  }

  testWidgets('EINRICHTUNG PASST auf dem kleinen iPhone', (tester) async {
    kern.simulateExistingIdentity = false;
    await auf(tester, groesse: _klein, () async {
      expect(farben(tester), isNotNull);
      final los = find.text('Los geht’s');
      await tester.ensureVisible(los);
      await tippe(tester, los);
      await warte(tester);
      expect(st.hatIdentitaet, isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('JEDER KNOPF HAT EINEN NAMEN und ist gross genug fuer einen Finger', (tester) async {
    final griff = tester.ensureSemantics();
    await auf(tester, voll: true, () async {
      st.spracheMoeglich = true;
      await tippe(tester, find.text('Ben Hartmann').first);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      final knoten = tester.getSemantics(find.byKey(const ValueKey('mikro-bereit')));
      expect(knoten.rect.size, const Size(44, 44));
      expect(knoten.getSemanticsData().hasAction(ui.SemanticsAction.tap), isTrue);
    });
    griff.dispose();
  });

  testWidgets('EINE MELDUNG STEHT UEBER DER TASTATUR, nicht dahinter', (tester) async {
    await auf(tester, voll: true, () async {
      await tippe(tester, find.text('Ben Hartmann').first);
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await warte(tester);
      zeigeMeldung(tester, find.byKey(const ValueKey('eingabezeile')));
      await warte(tester);
      final meldung = find.descendant(of: find.byType(SnackBar), matching: find.byType(Material));
      final r = tester.getRect(meldung.first);
      expect(r.bottom, lessThanOrEqualTo(tester.getRect(find.byKey(const ValueKey('eingabezeile'))).top));
      expect(r.top, greaterThan(0));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump(const Duration(seconds: 5));
    });
  });

  testWidgets('WAS iOS NICHT ZULAESST, STEHT IN DEN EINSTELLUNGEN', (tester) async {
    await auf(tester, groesse: const Size(402, 6000), () async {
      await tippe(tester, reiter('set'));
      for (final (gruppe, texte) in [
        ('meldungen', ['meldungenHandSub', 'empfangIphone']),
        ('verbindung', ['naheHandSub']),
        // Hier ist keine Sperre eingerichtet (AP-044).
        ('privat', ['screenshotIphoneOffen']),
        ('sperre', ['stickHand']),
      ]) {
        await tippe(tester, find.byKey(ValueKey('einst-$gruppe')));
        for (final k in texte) {
          expect(find.text(textFuer('de', 'n_apple.$k')), findsOneWidget, reason: k);
        }
        await tester.binding.handlePopRoute();
        await warte(tester);
      }
    });
  });
}
