// vorlesen_apple_test.dart — was VoiceOver am Mac und am iPhone bekommt (Funktionstest vom
// 25.12.2026, AP-031 bis AP-034 und AP-040).
//
// Was davon macOS erreicht, steht in Flutters Mac-Bruecke (accessibility_bridge.cc und
// ax_platform_node_mac.mm, 3.44.8): Name, WERT und Antippen eines Knopfs, nicht `selected`, kein
// langes Druecken, keine eigenen Aktionen und nichts, was in einem Textfeld liegt.

import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/masse.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart' show liquidGlassId;
import 'package:bitdm/oberflaeche/geheim_feld.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/glas_buehne.dart';

void main() {
  String de(String k) => textFuer('de', k);
  const breit = Size(1280, 860);

  /// Alle Knoten, die einzeln vorgelesen werden.
  List<SemanticsNode> knoten() {
    final aus = <SemanticsNode>[];
    void geh(SemanticsNode n) {
      if (n.flagsCollection.isHidden) return;
      aus.add(n);
      if (n.mergeAllDescendantsIntoThisNode) return;
      n.visitChildren((k) {
        geh(k);
        return true;
      });
    }

    final wurzel =
        RendererBinding.instance.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode;
    if (wurzel != null) geh(wurzel);
    return aus;
  }

  late FakeMessengerCore kern;
  late AppState st;
  setUp(() => st = AppState(kern = FakeMessengerCore()..simulateExistingIdentity = true));
  tearDown(() => st.dispose());

  Future<void> buehne(WidgetTester tester, Future<void> Function() pruefe,
      {TargetPlatform art = TargetPlatform.macOS, String thema = 'nocturne'}) async {
    final griff = tester.ensureSemantics();
    final handy = art == TargetPlatform.iOS;
    await aufDerBuehne(tester, st, pruefe,
        art: art,
        hand: handy,
        groesse: handy ? const Size(393, 852) : breit,
        thema: thema);
    griff.dispose();
  }

  String erster() => st.aktiveKontakte.first.id;
  Future<void> inDenChat(WidgetTester tester) async {
    await tester.tap(find.byKey(ValueKey('chat-${erster()}')));
    await warteKurz(tester);
  }

  for (final thema in ['nocturne', liquidGlassId]) {
    testWidgets('AM MAC SAGT DER WERT "ausgewählt", und nur, wo es stimmt ($thema)', (tester) async {
      await buehne(tester, thema: thema, () async {
        final wort = de('n_vorlesen.gewaehlt');
        void stimmt(String wo, Set<String> namen) {
          final gewaehlt = <String>[];
          for (final n in knoten()) {
            final d = n.getSemanticsData();
            final an = d.flagsCollection.isSelected == Tristate.isTrue;
            expect(d.value == wort, an, reason: '$wo: "${d.label}" gewaehlt=$an, Wert "${d.value}"');
            if (!an) continue;
            expect(d.flagsCollection.isButton, isTrue, reason: '$wo: "${d.label}"');
            gewaehlt.add(d.label.toLowerCase());
          }
          for (final name in namen) {
            expect(gewaehlt.any((g) => g.contains(name.toLowerCase())), isTrue,
                reason: '$wo: "$name" fehlt in $gewaehlt');
          }
        }

        stimmt('Liste', {de('filterAll')});
        await inDenChat(tester);
        stimmt('Chat', {de('filterAll')});
        await tester.tap(find.byKey(const ValueKey('reiter-set')).evaluate().isEmpty
            ? find.text(de('settings').toUpperCase())
            : find.byKey(const ValueKey('reiter-set')));
        await warteKurz(tester);
        stimmt('Einstellungen', {de('settings')});
        await oeffneGruppe(tester, 'aussehen');
        stimmt('Aussehen', {'Deutsch'});
      });
    });

    testWidgets('AUCH IN DER ABFRAGE DER ZWOELF WOERTER ($thema)', (tester) async {
      await buehne(tester, thema: thema, () async {
        await tester.tap(find.byKey(const ValueKey('reiter-set')).evaluate().isEmpty
            ? find.text(de('settings').toUpperCase())
            : find.byKey(const ValueKey('reiter-set')));
        await warteKurz(tester);
        await oeffneGruppe(tester, 'konto');
        final zeile = find.byKey(const ValueKey('woerter-pruefen'));
        await Scrollable.ensureVisible(tester.element(zeile), alignment: .5);
        await warteKurz(tester);
        await tester.tap(zeile);
        await warteKurz(tester);
        final wahl = find.byWidgetPredicate((w) =>
            w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('probe-wahl-0-'));
        expect(wahl, findsNWidgets(4));
        List<String> gesagt() => [
              for (final n in knoten())
                if (n.getSemanticsData() case final d when d.value == de('n_vorlesen.gewaehlt')) d.label
            ];
        final wort = (tester.widget(wahl.at(1)).key! as ValueKey<String>).value.split('-').last;
        expect(gesagt(), isNot(contains(wort)));
        await tester.tap(wahl.at(1));
        await warteKurz(tester);
        expect(gesagt(), contains(wort));
        await tester.tap(find.text(de('cancel')));
        await warteKurz(tester);
      });
    });
  }

  testWidgets('ANDERSWO STEHT ES NICHT DOPPELT DA', (tester) async {
    await buehne(tester, art: TargetPlatform.linux, () async {
      expect(knoten().where((n) => n.getSemanticsData().flagsCollection.isSelected == Tristate.isTrue),
          isNotEmpty);
      expect(knoten().where((n) => n.value == de('n_vorlesen.gewaehlt')), isEmpty);
    });
  });

  for (final art in [TargetPlatform.macOS, TargetPlatform.iOS]) {
    testWidgets('DAS AUGE IM PASSWORTFELD: am Mac neben dem Feld, sonst darin (${art.name})',
        (tester) async {
      debugDefaultTargetPlatformOverride = art;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final griff = tester.ensureSemantics();
      final ctl = TextEditingController(text: 'geheim');
      addTearDown(ctl.dispose);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Padding(
                  padding: const EdgeInsets.all(Masse.innen),
                  child: GeheimFeld(
                      controller: ctl,
                      hinweis: 'Passwort',
                      schrift: const TextStyle(),
                      hinweisSchrift: const TextStyle(),
                      augeFarbe: Colors.black,
                      zeigenText: 'Anzeigen',
                      verbergenText: 'Verbergen')))));
      SemanticsNode? auge(String name) =>
          knoten().where((n) => n.label == name).singleOrNull;
      bool imFeld(SemanticsNode n) {
        for (var v = n.parent; v != null; v = v.parent) {
          if (v.flagsCollection.isTextField) return true;
        }
        return false;
      }

      final da = auge('Anzeigen');
      expect(da, isNotNull);
      expect(da!.flagsCollection.isButton, isTrue);
      expect(imFeld(da), art == TargetPlatform.iOS);
      // Dort, wo es zu sehen ist.
      final bild = tester.getRect(find.byKey(const ValueKey('passwort-auge')));
      expect((_imBaum(da).center - bild.center).distance, lessThan(3));
      da.owner!.performAction(da.id, SemanticsAction.tap);
      await tester.pump();
      expect(auge('Verbergen'), isNotNull);
      expect(tester.widget<EditableText>(find.byType(EditableText)).obscureText, isFalse);
      // Und die Maus trifft es weiter.
      await tester.tap(find.byKey(const ValueKey('passwort-auge')));
      await tester.pump();
      expect(auge('Anzeigen'), isNotNull);
      griff.dispose();
      debugDefaultTargetPlatformOverride = null;
    });
  }

  for (final thema in ['nocturne', liquidGlassId]) {
    testWidgets('AM MAC OEFFNET DRUECKEN DAS MENUE EINER NACHRICHT ($thema)', (tester) async {
      await buehne(tester, thema: thema, () async {
        await inDenChat(tester);
        late String klar, spoiler;
        await tester.runAsync(() async {
          klar = (await kern.sendMessage(erster(), 'zum Antworten')).id;
          spoiler = (await kern.sendMessage(erster(), 'der ||Moerder|| ist es')).id;
          await st.unterhaltungOeffnen(erster());
        });
        await warteKurz(tester);
        for (final id in [klar, spoiler]) {
          final n = tester.getSemantics(find.byKey(ValueKey('ansage-$id')));
          expect(n.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
          n.owner!.performAction(n.id, SemanticsAction.tap);
          await warteKurz(tester);
          expect(find.text(de('reply')), findsOneWidget, reason: id);
          await tester.tapAt(const Offset(1270, 5));
          await warteKurz(tester);
          expect(find.text(de('reply')), findsNothing);
        }
        // Aufdecken laesst er sich weiter.
        expect(
            knoten().where((n) =>
                n.label.contains('▒▒▒') && n.getSemanticsData().hasAction(SemanticsAction.tap)),
            isNotEmpty);
      });
    });
  }

  for (final art in [TargetPlatform.macOS, TargetPlatform.iOS]) {
    testWidgets('DAS SUCHFELD IN LIQUID GLASS HEISST AUCH MIT TEXT SO (${art.name})', (tester) async {
      await buehne(tester, art: art, thema: liquidGlassId, () async {
        final feld = find.byKey(const ValueKey('suchfeld'));
        if (feld.evaluate().isEmpty) {
          await tester.drag(find.byType(Scrollable).first, const Offset(0, 200));
          await warteKurz(tester);
        }
        List<String> namen() => [
              for (final n in knoten())
                if (n.flagsCollection.isTextField) n.getSemanticsData().label
            ];
        expect(namen(), contains(de('search')));
        await tester.enterText(feld, 'paula');
        await warteKurz(tester);
        expect(namen(), contains(de('search')));
      });
    });
  }

  // AP-040, behoben mit [_RenderSeitenAnordnung] in apple_rahmen.dart. Ohne das liegen Plus und Feld
  // hier 62 Punkt zu tief. Das Menue ist beim Erscheinen noch ganz da oder faehrt schon hinaus.
  for (final bilder in [0, 4]) {
    testWidgets('EIN HINWEIS UEBER DER SCHREIBZEILE, der hinter einem Menue entsteht: danach liegt '
        'fuer VoiceOver alles, wo es zu sehen ist ($bilder Bilder davor)', (tester) async {
      final ordner = Directory.systemTemp.createTempSync('bitdm_vorlesen');
      addTearDown(() => ordner.deleteSync(recursive: true));
      final leer = File('${ordner.path}/leer.txt')..writeAsBytesSync(const []);
      await buehne(tester, art: TargetPlatform.iOS, thema: liquidGlassId, () async {
        await inDenChat(tester);
        // Ein Verlauf, der hoeher ist als der Schirm.
        await tester.runAsync(() async {
          for (var i = 0; i < 30; i++) {
            st.haengeAn(await kern.sendMessage(erster(), 'Zeile $i'));
          }
        });
        await warteKurz(tester);
        final plus = find.bySemanticsLabel(de('barrierefreiheit_semantik.mehrAnhaengen'));
        final zeile = find.byKey(const ValueKey('schreibfeld'));
        void stimmt(String wann) {
          for (final was in [plus, zeile]) {
            final baum = _imBaum(tester.getSemantics(was)), bild = tester.getRect(was);
            expect((baum.center - bild.center).dy.abs(), lessThan(3),
                reason: '$wann: im Baum $baum, im Bild $bild');
          }
        }

        stimmt('vorher');
        final vorher = tester.getRect(plus);
        await tester.tap(plus);
        await warteKurz(tester);
        final navigator = Navigator.of(tester.element(zeile));
        expect(navigator.canPop(), isTrue, reason: 'es liegt nichts darueber');
        await tester.runAsync(() => st.anhangSenden(erster(), leer));
        for (var i = 0; i < bilder; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        navigator.popUntil((r) => r.isFirst);
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(find.text(de('n_anhang.leer')), findsOneWidget);
        stimmt('mit Hinweis');
        expect(tester.getRect(plus), vorher, reason: 'die Zeile selbst bleibt unten');
      });
    });
  }
}

/// Wo die Vorlesehilfe [k] sucht, in Punkten des Fensters.
Rect _imBaum(SemanticsNode k) {
  var r = k.rect;
  for (SemanticsNode? n = k; n != null; n = n.parent) {
    if (n.transform case final t?) r = MatrixUtils.transformRect(t, r);
  }
  return r;
}
