// apple_gleiten_test.dart — das Thema "Glas": die Wahl greifen, ziehen, einrasten lassen.
//
// Ob es sich richtig ANFUEHLT, sagt nur eine Hand am Geraet.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/oberflaeche/apple_gleiten.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/glas_buehne.dart';
import '../support/uebungsverlauf.dart';

void main() {
  group('DIE FEDER', () {
    late GleitLauf lauf;
    var wechsel = 0;

    void stelle(int wahl, {bool ruhig = false}) =>
        lauf.stelle(const [0, 100, 200], const [100, 100, 100], wahl, ruhig: ruhig);

    setUp(() {
      wechsel = 0;
      Tippschreiber().horche();
      lauf = GleitLauf(const TestVSync(), beiWechsel: () => wechsel++);
    });
    tearDown(() => lauf.dispose());

    /// Loslassen und auslaufen lassen: ein laufender Takt am Ende ist fuer den Test ein Fehler.
    Future<int?> lass(WidgetTester tester) async {
      final wo = lauf.ende();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      return wo;
    }

    testWidgets('EIN TIPP LAESST SIE FLIESSEN: unterwegs hebt und dehnt sie sich, dann liegt sie',
        (tester) async {
      stelle(0);
      expect(lauf.mitte, 50);
      stelle(2);
      expect(lauf.mitte, 50, reason: 'sie ist gesprungen');
      var hoch = 0.0, lang = 0.0, vorher = 50.0;
      final wege = <double>[];
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 8));
        wege.add((lauf.mitte - vorher).abs());
        vorher = lauf.mitte;
        hoch = hoch < lauf.hub ? lauf.hub : hoch;
        lang = lang < lauf.dehnung ? lauf.dehnung : lang;
      }
      expect(wege.reduce((a, b) => a > b ? a : b), lessThan(20), reason: 'ein Ruck');
      expect(hoch, greaterThan(.6));
      expect(lang, greaterThan(.05));
      expect(lauf.mitte, 250);
      expect(lauf.hub, 0);
      expect(tester.binding.hasScheduledFrame, isFalse, reason: 'im Leerlauf entsteht kein Bild');
    });

    testWidgets('SIE FOLGT DEM FINGER OHNE VERZUG und bleibt, wo man sie angefasst hat',
        (tester) async {
      stelle(0);
      lauf.beginne(70);
      expect(lauf.mitte, 50, reason: 'sie ist unter den Finger gesprungen');
      for (final x in [90.0, 130.0, 111.0]) {
        lauf.ziehe(x);
        expect(lauf.mitte, x - 20);
      }
      await lass(tester);
    });

    testWidgets('AM ENDE GIBT SIE NACH, statt hinauszufahren', (tester) async {
      stelle(2);
      lauf
        ..beginne(250)
        ..ziehe(900);
      expect(lauf.mitte, inExclusiveRange(250, 260));
      lauf
        ..ziehe(-900)
        ..ziehe(-901);
      expect(lauf.mitte, inExclusiveRange(40, 50));
      await lass(tester);
    });

    testWidgets('WER DANEBEN BEGINNT, zu dem kommt sie', (tester) async {
      stelle(0);
      lauf.beginne(250);
      expect(lauf.hervor, 2);
      expect(lauf.mitte, lessThan(60));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(lauf.mitte, closeTo(250, 1));
      expect(await lass(tester), 2);
    });

    testWidgets('EIN ZITTERNDER FINGER AUF DER GRENZE tickt einmal, nicht immerzu', (tester) async {
      final tipp = Tippschreiber()..horche();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      stelle(0);
      lauf.beginne(50);
      for (var i = 0; i < 10; i++) {
        lauf
          ..ziehe(104)
          ..ziehe(99);
      }
      await lass(tester);
      debugDefaultTargetPlatformOverride = null;
      expect(tipp.ticks, ['selectionClick']);
    });

    testWidgets('WILL DER AUFRUFER NICHT, federt sie zurueck', (tester) async {
      stelle(0);
      lauf
        ..beginne(50)
        ..ziehe(150);
      expect(lauf.ende(), 1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(lauf.hervor, 1, reason: 'sie zuckt zurueck, waehrend der Aufrufer noch schreibt');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 1));
      expect(lauf.hervor, 0);
      expect(lauf.mitte, 50);
    });

    testWidgets('"BEWEGUNG REDUZIEREN": sie steht gleich da, ohne Linse; ziehen geht', (tester) async {
      stelle(0, ruhig: true);
      stelle(2, ruhig: true);
      expect(lauf.mitte, 250);
      lauf
        ..beginne(250)
        ..ziehe(150);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(lauf.mitte, 150);
      expect(lauf.hub, 0);
      expect(lauf.dehnung, 0);
      expect(lauf.ende(), 1);
      stelle(1, ruhig: true);
      await tester.pump(const Duration(milliseconds: 100));
      expect(lauf.mitte, 150);
    });
  });

  group('DIE REITER UNTEN', () {
    late AppState st;
    late Tippschreiber tipp;

    setUp(() {
      st = AppState(FakeMessengerCore()..simulateExistingIdentity = true);
      tipp = Tippschreiber()..horche();
    });
    tearDown(() => st.dispose());

    Finder reiter(String id) => find.byKey(ValueKey('reiter-$id'));
    Finder bild(String id) => find.byKey(ValueKey('bild-$id'));

    testWidgets('GREIFEN, ZIEHEN, EINRASTEN: ein Tick je Reiter, gewechselt wird beim Loslassen',
        (tester) async {
      await aufDerBuehne(tester, st, () async {
        final chats = tester.getCenter(reiter('chats'));
        final id = tester.getCenter(reiter('id')), set = tester.getCenter(reiter('set'));
        final finger = await tester.startGesture(chats);
        await finger.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 16));
        expect(tipp.ticks, isEmpty);
        await finger.moveTo(id + const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 16));
        expect(tipp.ticks, ['selectionClick']);
        expect(bild('chats'), findsOneWidget, reason: 'gewechselt wird erst beim Loslassen');
        await finger.moveTo(set + const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 16));
        expect(tipp.ticks, hasLength(2));
        await finger.up();
        await warteKurz(tester);
        expect(bild('set'), findsOneWidget);
        expect(tipp.ticks, hasLength(2), reason: 'ein Ereignis, ein Tick');
      });
    });

    testWidgets('ZURUECKGEZOGEN UND LOSGELASSEN: es bleibt, wie es war', (tester) async {
      await aufDerBuehne(tester, st, () async {
        final chats = tester.getCenter(reiter('chats')), id = tester.getCenter(reiter('id'));
        final finger = await tester.startGesture(chats);
        await finger.moveBy(const Offset(10, 0));
        await finger.moveTo(id);
        await finger.moveTo(chats);
        await finger.up();
        await warteKurz(tester);
        expect(bild('chats'), findsOneWidget);
      });
    });

    testWidgets('TIPPEN GEHT WIE BISHER, mit einem Tick; auf dem, der gilt, ohne', (tester) async {
      await aufDerBuehne(tester, st, () async {
        await tester.tap(reiter('id'));
        await warteKurz(tester);
        expect(bild('id'), findsOneWidget);
        expect(tipp.nimm(), ['selectionClick']);
        await tester.tap(reiter('id'));
        await warteKurz(tester);
        expect(tipp.ticks, isEmpty);
      });
    });

    testWidgets('EIN TIPP MIT ZITTRIGEM FINGER trifft trotzdem', (tester) async {
      await aufDerBuehne(tester, st, () async {
        final finger = await tester.startGesture(tester.getCenter(reiter('set')));
        await finger.moveBy(const Offset(11, 0));
        await finger.up();
        await warteKurz(tester);
        expect(bild('set'), findsOneWidget);
        expect(tipp.ticks, ['selectionClick']);
      });
    });

    testWidgets('QUER LIEGT DIE WAHL GENAU UNTER IHREM FELD', (tester) async {
      await aufDerBuehne(tester, st, groesse: const Size(915, 412), () async {
        final leiste = find.ancestor(of: reiter('id'), matching: find.byType(GleitWahl));
        final wahl = tester.widget<GleitWahl>(leiste);
        final links = tester.getRect(leiste).left;
        for (final (i, id) in ['chats', 'id', 'set'].indexed) {
          final feld = tester.getRect(reiter(id));
          expect(feld.left - links, closeTo(wahl.links[i], .01));
          expect(feld.width, closeTo(wahl.breiten[i], .01));
        }
        final finger = await tester.startGesture(tester.getCenter(reiter('chats')));
        await finger.moveBy(const Offset(10, 0));
        await finger.moveTo(tester.getCenter(reiter('set')));
        await finger.up();
        await warteKurz(tester);
        expect(bild('set'), findsOneWidget);
      });
    });

    testWidgets('ZWEI FINGER AUF DEM TRACKPAD rollen, sie waehlen nicht', (tester) async {
      await aufDerBuehne(tester, st, art: TargetPlatform.macOS, hand: false,
          groesse: const Size(1280, 760), () async {
        final zeiger = TestPointer(9, PointerDeviceKind.trackpad);
        final wo = tester.getCenter(reiter('chats'));
        await tester.sendEventToBinding(zeiger.panZoomStart(wo));
        for (var i = 1; i <= 10; i++) {
          await tester.sendEventToBinding(zeiger.panZoomUpdate(wo, pan: Offset(20.0 * i, 0)));
        }
        await tester.sendEventToBinding(zeiger.panZoomEnd());
        await warteKurz(tester);
        expect(tester.widget<GleitWahl>(find.byType(GleitWahl).last).wahl, 0);
        expect(tipp.ticks, isEmpty);
      });
    });

    for (final (name, art, browser, ticks) in [
      ('Windows', TargetPlatform.windows, false, <String>[]),
      ('Browser', TargetPlatform.linux, true, <String>[]),
      ('Mac', TargetPlatform.macOS, false, ['trackpad']),
    ]) {
      testWidgets('IM FENSTER GEHT ES AUCH ($name)', (tester) async {
        await aufDerBuehne(tester, st, art: art, hand: false, browser: browser,
            groesse: const Size(1280, 760), () async {
          final finger = await tester.startGesture(tester.getCenter(reiter('chats')));
          await finger.moveBy(const Offset(10, 0));
          await finger.moveTo(tester.getCenter(reiter('id')));
          await finger.up();
          await warteKurz(tester);
          expect(tester.widget<GleitWahl>(find.byType(GleitWahl).last).wahl, 1);
          expect(tipp.ticks, ticks);
        });
      });
    }
  });

  group('UMSCHALTER UND SCHALTER', () {
    late AppState st;
    late FakeMessengerCore kern;
    late Tippschreiber tipp;

    setUp(() {
      kern = FakeMessengerCore()..simulateExistingIdentity = true;
      st = AppState(kern);
      tipp = Tippschreiber()..horche();
    });
    tearDown(() => st.dispose());

    /// Vom einen zum anderen, wie ein Finger: erst los, dann hin.
    Future<void> ziehe(WidgetTester tester, Offset von, Offset nach) async {
      final finger = await tester.startGesture(von);
      await finger.moveBy(Offset(von.dx < nach.dx ? 10 : -10, 0));
      for (var i = 1; i <= 8; i++) {
        await finger.moveTo(Offset.lerp(von, nach, i / 8)!);
        await tester.pump(const Duration(milliseconds: 8));
      }
      await finger.up();
      await warteKurz(tester);
    }

    testWidgets('FILTER UEBER DER CHATLISTE: ziehen waehlt, mit einem Tick je Feld', (tester) async {
      await aufDerBuehne(tester, st, () async {
        await tester.runAsync(() => Uebungsverlauf(st, kern).fuelle());
        await warteKurz(tester);
        Offset feld(String f) => tester.getCenter(find.byKey(ValueKey('filter-$f')));
        int wahl() => tester
            .widgetList<GleitWahl>(find.byType(GleitWahl))
            .firstWhere((w) => w.breiten.length == 4)
            .wahl;
        tipp.nimm();
        await ziehe(tester, feld('alle'), feld('gruppen'));
        expect(wahl(), 2);
        expect(tipp.nimm(), ['selectionClick', 'selectionClick']);
        await tester.tap(find.byKey(const ValueKey('filter-alle')));
        await warteKurz(tester);
        expect(wahl(), 0);
        expect(tipp.nimm(), ['selectionClick']);
        // SCHRAEG ROLLEN, das auf dem Umschalter beginnt, bleibt Rollen.
        final finger = await tester.startGesture(feld('alle'));
        for (var i = 0; i < 12; i++) {
          await finger.moveBy(const Offset(2, -8));
        }
        await finger.up();
        await warteKurz(tester);
        expect(wahl(), 0);
        expect(tipp.ticks, isEmpty);
      });
    });

    testWidgets('EIN SCHALTER: tippen, ziehen und zittrig tippen legen ihn je einmal um',
        (tester) async {
      await aufDerBuehne(tester, st, groesse: const Size(412, 3000), () async {
        await tester.tap(find.byKey(const ValueKey('reiter-set')));
        await warteKurz(tester);
        await tester.tap(find.byKey(const ValueKey('einst-privat')));
        await warteKurz(tester);
        final alle = find.byType(AppleSchalter);
        bool an() => tester.widget<AppleSchalter>(alle.first).an;
        expect(alle, findsWidgets);
        final war = an();
        tipp.nimm();
        await tester.tap(alle.first);
        await warteKurz(tester);
        expect(an(), !war);
        expect(tipp.nimm(), ['selectionClick']);

        Offset knopf(bool an) {
          final r = tester.getRect(alle.first);
          return Offset(an ? r.right - 20 : r.left + 20, r.center.dy);
        }

        await ziehe(tester, knopf(an()), knopf(!an()));
        expect(an(), war);
        expect(tipp.nimm(), ['selectionClick']);

        final finger = await tester.startGesture(knopf(an()));
        await finger.moveBy(const Offset(0, 0));
        await finger.moveBy(Offset(an() ? 10 : -10, 0));
        await finger.up();
        await warteKurz(tester);
        expect(an(), !war);
        expect(tipp.nimm(), ['selectionClick']);
      });
    });

    for (final (weite, was) in [(14.0, 'knapp hinueber'), (30.0, 'ganz hinueber')]) {
      testWidgets('EIN SCHALTER, HIN UND ZURUECKGEZOGEN, bleibt, wie er war ($was)', (tester) async {
        await aufDerBuehne(tester, st, groesse: const Size(412, 3000), () async {
          await tester.tap(find.byKey(const ValueKey('reiter-set')));
          await warteKurz(tester);
          await tester.tap(find.byKey(const ValueKey('einst-privat')));
          await warteKurz(tester);
          final alle = find.byType(AppleSchalter);
          bool an() => tester.widget<AppleSchalter>(alle.first).an;
          final war = an(), r = tester.getRect(alle.first), hin = war ? -1.0 : 1.0;
          tipp.nimm();
          final finger =
              await tester.startGesture(Offset(war ? r.right - 20 : r.left + 20, r.center.dy));
          await finger.moveBy(Offset(10 * hin, 0));
          await finger.moveBy(Offset(weite * hin, 0));
          expect(tipp.ticks, hasLength(1), reason: 'er war nie drueben');
          await finger.moveBy(Offset(-weite * hin, 0));
          expect(tipp.ticks, hasLength(2));
          await finger.up();
          await warteKurz(tester);
          expect(an(), war);
          expect(tipp.ticks, hasLength(2));
        });
      });
    }

    testWidgets('IN EINEM ANDEREN THEMA BLEIBT ALLES, WIE ES WAR', (tester) async {
      await aufDerBuehne(tester, st, thema: 'nocturne', () async {
        expect(find.byType(GleitWahl), findsNothing);
        await tester.tap(find.text('EINSTELLUNGEN').last);
        await warteKurz(tester);
        await tester.tap(find.byKey(const ValueKey('einst-privat')));
        await warteKurz(tester);
        expect(find.byType(AppleSchalter), findsNothing);
        expect(tipp.ticks, isEmpty);
      });
    });
  });
}
