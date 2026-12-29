// m3_seiten_test.dart — das Thema "Material" auf den Unterseiten der Einstellungen und in ihren
// Fenstern: nichts laeuft ueber, kein Wort bricht, und jede Wahl tut, was sie sagt.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/empfang.dart';
import 'package:bitdm/core/real_messenger_core.dart' show GeraetAnzeige, ListenStand;
import 'package:bitdm/oberflaeche/m3_fenster.dart';
import 'package:bitdm/oberflaeche/m3_teile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/m3_buehne.dart';

/// Mit einer Geraeteliste: nur dann gibt es die Zeile "Geraete".
class _MitGeraeten extends AppState {
  _MitGeraeten(super.core);
  @override
  bool get hatGeraeteliste => true;
  @override
  ListenStand get geraeteStand => ListenStand.mitglied;
  @override
  List<GeraetAnzeige> get eigeneGeraete => [
        GeraetAnzeige(id: 1, istDieses: true, name: 'Android', seit: DateTime.utc(2026, 11, 3)),
        GeraetAnzeige(id: 2, istDieses: false, name: 'Windows', seit: DateTime.utc(2026, 12, 1)),
      ];
}

void main() {
  Finder k(String s) => find.byKey(ValueKey(s));

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f.first);
    await tester.pump();
    await tester.tap(f.first, warnIfMissed: false);
    await warteM3(tester);
  }

  Future<void> einst(WidgetTester tester) async {
    for (var i = 0; i < 4 && k('reiter-set').evaluate().isEmpty; i++) {
      await tester.binding.handlePopRoute();
      await warteM3(tester);
    }
    await tippe(tester, k('reiter-set'));
  }

  Future<void> gruppe(WidgetTester tester, String g) async {
    await einst(tester);
    await tippe(tester, k('einst-$g'));
    expect(k('einst-seite-$g'), findsOneWidget);
  }

  for (final (name, groesse, skala) in [
    ('360x640, doppelte Schrift', const Size(360, 640), 2.0),
    ('320x568, doppelte Schrift', const Size(320, 568), 2.0),
    ('quer', const Size(800, 360), 1.0),
    ('Tablet', const Size(1280, 800), 1.0),
  ]) {
    testWidgets('NICHTS LAEUFT UEBER: $name', (tester) async {
      await aufDerM3Buehne(tester, groesse: groesse, skala: skala, zustand: _MitGeraeten.new, (st, ben) async {
        void heil(String wo) => expect(tester.takeException(), isNull, reason: wo);
        for (final g in ['konto', 'sperre', 'privat', 'sicherung', 'notfall', 'meldungen', 'chats', 'verbindung', 'ueber']) {
          await gruppe(tester, g);
          heil(g);
        }
        await gruppe(tester, 'verbindung');
        await tippe(tester, k('einstellungen-server'));
        heil('Server');
        await tester.binding.handlePopRoute();
        await warteM3(tester);
        await gruppe(tester, 'konto');
        await tippe(tester, k('einstellungen-geraete'));
        heil('Geraete');
        await tester.binding.handlePopRoute();
        await warteM3(tester);
        await einst(tester);
        await tippe(tester, k('hilfe-zeile'));
        await tippe(tester, k('hilfe-verloren'));
        expect(k('hilfe-verloren-antwort'), findsOneWidget);
        heil('Hilfe');
        await tippe(tester, k('hilfe-lupe'));
        await tester.enterText(k('hilfe-suche'), 'ich will nicht mehr leben');
        await warteM3(tester);
        expect(k('beistand'), findsOneWidget);
        heil('Beistand');
        st
          ..fernloeschung = st.fernloeschung
              .copyWith(an: true, faellig: DateTime.now().toUtc().add(const Duration(minutes: 9)))
          ..notifyListeners();
        await warteM3(tester);
        expect(k('fern-banner'), findsOneWidget);
        heil('Balken der Fernloeschung');
        st
          ..fernloeschung = st.fernloeschung.copyWith(an: false, ohneFaellig: true)
          ..notifyListeners();
        await warteM3(tester);
      });
    });
  }

  testWidgets('EMPFANG: eine Zeile je Wahl, und der Satz steht nur unter der, die gilt', (tester) async {
    final semantik = tester.ensureSemantics();
    await aufDerM3Buehne(tester, (st, ben) async {
      await gruppe(tester, 'meldungen');
      await tippe(tester, find.text('Aus'));
      expect(st.empfangsTakt, EmpfangsTakt.aus);
      expect(tester.getSemantics(find.text('Aus').first), isSemantics(isSelected: true, isButton: true));
      expect(tester.getSemantics(find.text('1 Std.')), isSemantics(isSelected: false, isButton: true));
      final eine = tester.getSize(find.ancestor(of: find.text('1 Std.'), matching: find.byType(M3Zeile)));
      final gewaehlt = tester.getSize(find.ancestor(of: find.text('Aus').first, matching: find.byType(M3Zeile)));
      expect(eine.height, lessThan(gewaehlt.height));
    });
    semantik.dispose();
  });

  testWidgets('EIN FENSTER MIT VIEL INHALT nimmt am Handy den ganzen Bildschirm, am Tablet schwebt es',
      (tester) async {
    for (final (groesse, ganz) in [(const Size(360, 800), true), (const Size(1280, 800), false)]) {
      await aufDerM3Buehne(tester, groesse: groesse, (st, ben) async {
        await gruppe(tester, 'verbindung');
        await tippe(tester, k('einstellungen-server'));
        final flaeche = find.descendant(of: find.byType(M3Fenster), matching: find.byType(Material)).first;
        final r = tester.getRect(flaeche);
        if (ganz) {
          // AUCH HINTER DER UHR: sonst staende dort ein Streifen der Seite dahinter.
          expect(r, Offset.zero & groesse);
        } else {
          expect(r.width, lessThanOrEqualTo(560));
          expect(r.top, greaterThan(24));
        }
        await tester.tap(ganz
            ? find.descendant(of: find.byType(M3Fenster), matching: find.byType(M3Symbolknopf)).first
            : find.text('Schließen'));
        await warteM3(tester);
        expect(find.byType(M3Fenster), findsNothing);
      });
    }
  });

  testWidgets('FERNLOESCHUNG: ohne genug Kontakte steht der Fehler im Bild, mit zweien wird gespeichert',
      (tester) async {
    for (final (groesse, skala) in [(const Size(360, 640), 1.0), (const Size(320, 568), 2.0)]) {
      await aufDerM3Buehne(tester, groesse: groesse, skala: skala, (st, ben) async {
        await gruppe(tester, 'notfall');
        await tippe(tester, find.descendant(of: k('einst-seite-notfall'), matching: find.text('Einrichten')));
        await tippe(tester, find.descendant(of: k('fern-einrichten'), matching: find.byType(M3Schalter)));
        await tester.tap(find.text('Speichern'));
        await warteM3(tester);
        final fehler = find.textContaining('mindestens 2');
        expect(fehler.hitTestable(), findsOneWidget, reason: 'der Fehler liegt ausserhalb des Bilds');
        await tippe(tester, find.byType(M3Haken).at(0));
        expect(fehler, findsNothing);
        await tippe(tester, find.byType(M3Haken).at(1));
        await tester.tap(find.text('Speichern'));
        await warteM3(tester);
        expect(k('fern-einrichten'), findsNothing);
        expect(st.fernloeschung.an, isTrue);
        expect(st.fernloeschung.vertraute, hasLength(2));
      });
    }
  });

  testWidgets('HILFE: wird die Seite beim Suchen kuerzer, steht der Titel nicht doppelt da', (tester) async {
    await aufDerM3Buehne(tester, groesse: const Size(360, 800), (st, ben) async {
      await einst(tester);
      await tippe(tester, k('hilfe-zeile'));
      await tester.drag(k('hilfe-verloren'), const Offset(0, -400), warnIfMissed: false);
      await warteM3(tester);
      final klein = find.ancestor(of: find.text('Hilfe'), matching: find.byType(AnimatedOpacity));
      expect(tester.widget<AnimatedOpacity>(klein.first).opacity, 1);
      await tippe(tester, k('hilfe-lupe'));
      await tester.enterText(k('hilfe-suche'), 'glas');
      await warteM3(tester);
      expect(tester.widget<AnimatedOpacity>(klein.first).opacity, 0);
    });
  });

  testWidgets('M3Worte: DAS LAENGSTE WORT PASST IN DIE ZEILE, bei jeder Schrift', (tester) async {
    for (final skala in [1.0, 1.5, 2.0, 3.0]) {
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(skala)),
          child: const Center(
            child: SizedBox(
                width: 340,
                child: M3Worte('Hardware-Sicherheitsschlüssel', stil: TextStyle(fontSize: 16, height: 1.5))),
          ),
        ),
      ));
      final absatz = tester.renderObject<RenderParagraph>(find.descendant(
          of: find.byType(M3Worte), matching: find.byType(RichText)));
      const wort = 'Sicherheitsschlüssel';
      final kaesten = absatz.getBoxesForSelection(const TextSelection(baseOffset: 9, extentOffset: 9 + wort.length));
      expect(kaesten.map((b) => b.top).toSet(), hasLength(1), reason: 'bei $skala bricht "$wort" um');
    }
  });

  testWidgets('MIT DOPPELTER SCHRIFT bricht kein Name einer Zeile mitten im Wort', (tester) async {
    await aufDerM3Buehne(tester, groesse: const Size(360, 800), skala: 2, zustand: _MitGeraeten.new, (st, ben) async {
      for (final g in ['konto', 'sperre', 'privat', 'sicherung', 'notfall', 'chats', 'verbindung', 'ueber']) {
        await gruppe(tester, g);
        for (final e in find.descendant(of: k('einst-seite-$g'), matching: find.byType(M3Worte)).evaluate()) {
          final absatz = tester.renderObject<RenderParagraph>(
              find.descendant(of: find.byElementPredicate((x) => x == e), matching: find.byType(RichText)));
          final text = absatz.text.toPlainText();
          for (final wort in RegExp(r'[^\s-]+').allMatches(text)) {
            final zeilen = absatz
                .getBoxesForSelection(TextSelection(baseOffset: wort.start, extentOffset: wort.end))
                .map((b) => b.top.round())
                .toSet();
            expect(zeilen, hasLength(1), reason: '$g: "${wort[0]}" in "$text"');
          }
        }
      }
    });
  });

  testWidgets('MIT DOPPELTER SCHRIFT kleben zwei Knoepfe untereinander nicht aneinander', (tester) async {
    await aufDerM3Buehne(tester, groesse: const Size(360, 800), skala: 2, (st, ben) async {
      await gruppe(tester, 'sicherung');
      final r = [
        for (final b in tester.widgetList<M3Knopf>(find.byType(M3Knopf)))
          tester.getRect(find.descendant(of: find.byWidget(b), matching: find.byType(M3Flaeche)))
      ];
      expect(r.length, greaterThanOrEqualTo(2));
      expect(r[1].top - r[0].bottom, greaterThanOrEqualTo(8));
    });
  });
}
