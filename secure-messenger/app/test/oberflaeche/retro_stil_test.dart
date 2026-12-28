// retro_stil_test.dart: das Thema "Retro": Farben, Lesbarkeit, Zeichen und der Eintrag in der
// Themenwahl.

import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/material_farben.dart';
import 'package:bitdm/oberflaeche/lesbar.dart';
import 'package:bitdm/oberflaeche/retro_stil.dart';
import 'package:bitdm/oberflaeche/retro_teile.dart';
import 'package:bitdm/oberflaeche/retro_zeichen.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LESBAR: mindestens 4,5 zu 1, mit hohem Kontrast 7', () {
    for (final dunkel in [false, true]) {
      for (final hoch in [false, true]) {
        test('${dunkel ? 'dunkel' : 'hell'}${hoch ? ', hoher Kontrast' : ''}', () {
          final f = RetroFarben(dunkel: dunkel, hoch: hoch);
          final p = lesbarePalette(f.pal, hoch: hoch);
          void pruefe(String was, Color vorn, List<Color> hinten, [double? mindest]) {
            for (final h in hinten) {
              expect(kontrastVerhaeltnis(vorn, h), greaterThanOrEqualTo(mindest ?? (hoch ? 7 : 4.5)),
                  reason: '$was: $vorn auf $h');
            }
          }

          final flaechen = [f.flaeche, f.flaecheHell, f.feld, f.eigen, f.fremd, f.zettel];
          for (final (was, farbe) in [
            ('Schrift', f.tinte), ('leise', f.leise), ('blass', f.blass), ('Verweis', f.akzent),
            ('muted', p.muted), ('dim', p.dim), ('ink', p.ink), ('accLight', p.accLight),
          ]) {
            pruefe(was, farbe, flaechen, was == 'Verweis' || was == 'accLight' ? 4.5 : null);
          }
          pruefe('Titelleiste', f.aufTitel, [f.titelA, f.titelB, f.titelStill]);
          pruefe('gewaehlt', f.aufWahl, [f.wahl]);
          pruefe('Zettel', f.zettelTinte, [f.zettel]);
          pruefe('Warnung', f.warn, [f.flaeche, f.flaecheHell, f.feld, f.zettel], 4.5);
          // Uhr und Akku stehen auf dem Schreibtisch, dunkel im Hellen und hell im Dunkeln.
          pruefe('Uhr', dunkel ? Colors.white : Colors.black, [f.tisch]);
          // Woran man ein Feld erkennt (WCAG 1.4.11): eine seiner Kanten.
          expect(kontrastVerhaeltnis(dunkel ? f.licht : f.kante, f.flaeche), greaterThanOrEqualTo(3));
        });
      }
    }
  });

  group('Der Eintrag', () {
    test('EINER, WAEHLBAR UEBERALL, nie zugleich mit einem anderen Fenster', () {
      for (final glas in const [GlasStand(), GlasStand(moeglich: true, eigen: true)]) {
        final alle = bauThemen(glas: glas);
        expect(alle.where((t) => t.id == retroId), hasLength(1));
        expect(alle.where((t) => [t.apple, t.m3, t.retro].nonNulls.length > 1), isEmpty);
      }
      final t = bauThemen().firstWhere((t) => t.id == retroId);
      expect(t.nameIn('de'), 'Retro');
      expect(t.nameIn('en'), 'Retro');
    });

    test('ES FOLGT DEM SYSTEM', () {
      for (final dunkel in [false, true]) {
        final t = bauThemen(material: MaterialStand(dunkel: dunkel)).firstWhere((t) => t.id == retroId);
        expect(t.dunkel, dunkel);
        expect(t.retro!.dunkel, dunkel);
      }
    });

    test('DAS WANDERN laesst es aus', () {
      expect(wanderKreis(bauThemen(material: const MaterialStand(dunkel: true))).where((t) => t.retro != null), isEmpty);
    });
  });

  group('Die Zeichen', () {
    test('JEDES IST SECHZEHN MAL SECHZEHN und benutzt nur bekannte Farben', () {
      for (final MapEntry(key: name, value: zeilen) in RetroZeichen.bilder.entries) {
        expect(zeilen, hasLength(16), reason: name);
        for (final z in zeilen) {
          expect(z, matches(RegExp(r'^[.KIWGDVLYORPTH]{16}$')), reason: '$name: $z');
        }
      }
    });
  });

  group('DIE TEILE', () {
    Widget rahmen(Widget kind, {TextDirection richtung = TextDirection.ltr}) {
      final f = RetroFarben(dunkel: false);
      return MaterialApp(
        theme: retroThemaDaten(f),
        home: RetroStil(
          farben: f,
          child: Directionality(
              textDirection: richtung, child: Scaffold(body: Center(child: SizedBox(width: 340, child: kind)))),
        ),
      );
    }

    RetroArt kante(WidgetTester tester) => tester
        .widgetList<Container>(find.descendant(of: find.byType(RetroKnopf), matching: find.byType(Container)))
        .map((c) => c.decoration)
        .whereType<RetroKasten>()
        .first
        .art;

    testWidgets('EIN KNOPF DRUECKT SICH EIN, und unter der Maus passiert nichts', (tester) async {
      var getippt = 0;
      await tester.pumpWidget(rahmen(RetroKnopf('Los', () => getippt++)));
      final maus = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await maus.addPointer(location: Offset.zero);
      addTearDown(maus.removePointer);
      await maus.moveTo(tester.getCenter(find.text('Los')));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      expect(kante(tester), RetroArt.erhaben);
      await maus.down(tester.getCenter(find.text('Los')));
      await tester.pump(const Duration(milliseconds: 150));
      expect(kante(tester), RetroArt.versenkt);
      await maus.up();
      await tester.pump();
      expect(getippt, 1);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(kante(tester), RetroArt.erhaben, reason: 'danach steht er wieder');
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('AUCH EIN SCHNELLER TIPP IST ZU SEHEN', (tester) async {
      await tester.pumpWidget(rahmen(RetroKnopf('Los', () {})));
      await tester.tap(find.text('Los'));
      await tester.pump();
      expect(kante(tester), RetroArt.versenkt);
      await tester.pumpAndSettle();
      expect(kante(tester), RetroArt.erhaben);
    });

    testWidgets('MIT DER TASTATUR: ein gepunkteter Rahmen, und die Leertaste drueckt', (tester) async {
      var getippt = 0;
      await tester.pumpWidget(rahmen(RetroKnopf('Los', () => getippt++)));
      expect(tester.widget<RetroFokus>(find.byType(RetroFokus)).an, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(tester.widget<RetroFokus>(find.byType(RetroFokus)).an, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(getippt, 2);
      await tester.pumpAndSettle();
    });

    testWidgets('DIE VORLESEHILFE hoert Knopf, Namen und ob er geht', (tester) async {
      final semantik = tester.ensureSemantics();
      await tester.pumpWidget(rahmen(Column(mainAxisSize: MainAxisSize.min, children: [
        RetroKnopf('LOS', () {}, ansage: 'Los'),
        const RetroKnopf('Zu', null),
      ])));
      expect(tester.getSemantics(find.bySemanticsLabel('Los')),
          matchesSemantics(label: 'Los', isButton: true, hasEnabledState: true, isEnabled: true, hasTapAction: true, isFocusable: true, hasFocusAction: true));
      expect(tester.getSemantics(find.bySemanticsLabel('Zu')),
          matchesSemantics(label: 'Zu', isButton: true, hasEnabledState: true));
      semantik.dispose();
    });

    testWidgets('EIN KLEINER KNOPF ist trotzdem 48 Punkte gross zu treffen', (tester) async {
      var getippt = 0;
      await tester.pumpWidget(rahmen(Center(child: RetroBildknopf('xmark', 'Zu', () => getippt++, groesse: 28))));
      final r = tester.getRect(find.byType(RetroBildknopf));
      expect(r.size, const Size(48, 48));
      await tester.tapAt(r.topLeft + const Offset(2, 2));
      await tester.tapAt(r.bottomRight - const Offset(2, 2));
      expect(getippt, 2);
      await tester.pumpAndSettle();
    });

    testWidgets('VON RECHTS NACH LINKS zeigt der Pfeil nach links', (tester) async {
      String pfeil() => tester.widget<RetroZeichen>(find.byType(RetroZeichen)).name;
      await tester.pumpWidget(rahmen(const RetroWeiter()));
      expect(pfeil(), 'chevron.right');
      await tester.pumpWidget(rahmen(const RetroWeiter(), richtung: TextDirection.rtl));
      expect(pfeil(), 'chevron.left');
    });
  });
}
