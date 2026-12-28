// retro_bedienung_test.dart: das Thema "Retro" in der Hand und an der Tastatur: Reiter, Chat,
// Menue, Zurueck, und dass auf keinem Schirm etwas ueberlaeuft.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart' show MessageKind;
import 'package:bitdm/oberflaeche/m3_stil.dart';
import 'package:bitdm/oberflaeche/retro_stil.dart';
import 'package:bitdm/oberflaeche/retro_teile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/m3_buehne.dart';

void main() {
  Finder reiter(String id) => find.byKey(ValueKey('reiter-$id'));
  final feld = find.byKey(const ValueKey('schreibfeld'));
  final suche = find.byKey(const ValueKey('suchfeld'));
  final liste = find.byKey(const PageStorageKey('retro-chatliste'));

  Future<void> aufDerBuehne(WidgetTester tester, Future<void> Function(AppState st, String ben) pruefe,
          {TargetPlatform art = TargetPlatform.android,
          Size groesse = const Size(412, 915),
          double skala = 1,
          bool dunkel = false}) =>
      aufDerM3Buehne(tester, pruefe,
          art: art, groesse: groesse, skala: skala, dunkel: dunkel, thema: retroId);

  Future<void> oeffneBen(WidgetTester tester, String ben) async {
    final zeile = find.byKey(ValueKey('chat-$ben'));
    if (zeile.hitTestable().evaluate().isEmpty) {
      await tester.scrollUntilVisible(zeile, 120,
          scrollable: find.descendant(of: liste, matching: find.byType(Scrollable)).first);
      await Scrollable.ensureVisible(tester.element(zeile), alignment: .3);
      await tester.pump();
    }
    await tester.tap(zeile);
    await warteM3(tester);
    expect(feld, findsOneWidget);
  }

  testWidgets('LISTE, CHAT, SCHREIBEN, SENDEN UND ZURUECK', (tester) async {
    await aufDerBuehne(tester, (st, ben) async {
      expect(reiter('chats'), findsOneWidget);
      await oeffneBen(tester, ben);
      expect(reiter('chats'), findsNothing, reason: 'im Chat ist die Leiste weg');
      await tester.enterText(feld, 'Bis gleich');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('senden-knopf')));
      await warteM3(tester);
      expect(st.verlaufVon(ben).where((m) => m.isMine && m.text == 'Bis gleich'), hasLength(1));
      expect(tester.widget<TextField>(feld).controller!.text, isEmpty);
      await tester.tap(find.bySemanticsLabel('Zurück').first);
      await warteM3(tester);
      expect(reiter('chats'), findsOneWidget);
      expect(feld, findsNothing);
    });
  });

  testWidgets('DAS PLUS FUEHRT ZU "KONTAKT HINZUFUEGEN", der Knopf in der Titelleiste zurueck', (tester) async {
    await aufDerBuehne(tester, (st, ben) async {
      await tester.tap(find.bySemanticsLabel('Kontakt hinzufügen').first);
      await warteM3(tester);
      expect(reiter('chats'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Zurück').first);
      await warteM3(tester);
      expect(reiter('chats'), findsOneWidget);
    });
  });

  testWidgets('DIE KARTEIKARTEN FILTERN', (tester) async {
    await aufDerBuehne(tester, (st, ben) async {
      bool an(String id) => tester.widget<RetroReiter>(find.byKey(ValueKey('filter-$id'))).an;
      expect(an('alle'), isTrue);
      await tester.tap(find.byKey(const ValueKey('filter-gruppen')));
      await warteM3(tester, 2);
      expect(an('gruppen'), isTrue);
      expect(an('alle'), isFalse);
      expect(find.byKey(ValueKey('chat-$ben')), findsNothing);
    });
  });

  testWidgets('GEDRUECKT HALTEN: Reaktionen und Menue; Loeschen fragt in einem Fenster nach', (tester) async {
    await aufDerBuehne(tester, (st, ben) async {
      await oeffneBen(tester, ben);
      final m = st.verlaufVon(ben).lastWhere((m) => !m.isMine && m.kind == MessageKind.text);
      await tester.longPress(find.textContaining(m.text, findRichText: true).last);
      await warteM3(tester);
      await tester.tap(find.byKey(const ValueKey('reaktion-👍')));
      await warteM3(tester);
      expect(st.reaktionenZu(ben, m.id)[st.meineAdresse], '👍');

      await tester.longPress(find.textContaining(m.text, findRichText: true).last);
      await warteM3(tester);
      final weg = find.byType(RetroMenueZeile).last;
      expect(tester.widget<RetroMenueZeile>(weg).warnend, isTrue);
      await tester.ensureVisible(weg);
      await tester.pump();
      await tester.tap(weg);
      await warteM3(tester);
      expect(find.byKey(const ValueKey('fuer-mich-frage')), findsOneWidget);
      expect(find.descendant(of: find.byType(RetroRueckfrage), matching: find.byType(RetroTitelleiste)), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('fuer-mich-ja')));
      await warteM3(tester, 2);
      expect(st.verlaufVon(ben).any((x) => x.id == m.id), isFalse);
    });
  });

  testWidgets('DAS KREUZ SCHLIESST EINE FRAGE, ohne dass etwas geschieht', (tester) async {
    await aufDerBuehne(tester, (st, ben) async {
      await oeffneBen(tester, ben);
      final m = st.verlaufVon(ben).lastWhere((m) => !m.isMine && m.kind == MessageKind.text);
      await tester.longPress(find.textContaining(m.text, findRichText: true).last);
      await warteM3(tester);
      await tester.ensureVisible(find.byType(RetroMenueZeile).last);
      await tester.pump();
      await tester.tap(find.byType(RetroMenueZeile).last);
      await warteM3(tester);
      await tester.tap(find.byType(RetroSchliessen));
      await warteM3(tester, 2);
      expect(find.byType(RetroRueckfrage), findsNothing);
      expect(st.verlaufVon(ben).any((x) => x.id == m.id), isTrue);
    });
  });

  testWidgets('48 PUNKTE ZUM TREFFEN: Kopf, Schreibzeile, Reiter, Karten, Einstellungen', (tester) async {
    await aufDerBuehne(tester, (st, ben) async {
      void gross(Finder f, String was) {
        final g = tester.getSize(f);
        expect(g.width >= 48 && g.height >= 48, isTrue, reason: '$was: $g');
      }

      for (final id in ['chats', 'id', 'set']) {
        gross(reiter(id), id);
      }
      for (final id in ['alle', 'ungelesen', 'gruppen', 'stern']) {
        gross(find.byKey(ValueKey('filter-$id')), id);
      }
      gross(find.byKey(const ValueKey('verbindungsstand')), 'Verbindung');
      gross(find.bySemanticsLabel('Kontakt hinzufügen').first, 'Plus');
      await oeffneBen(tester, ben);
      for (final k in ['info-knopf', 'plus-knopf', 'senden-knopf', 'frist-knopf']) {
        gross(find.byKey(ValueKey(k)), k);
      }
      gross(find.bySemanticsLabel('Zurück').first, 'Zurueck');
      await tester.binding.handlePopRoute();
      await warteM3(tester);
      await tester.tap(reiter('set'));
      await warteM3(tester);
      for (final g in ['konto', 'sperre', 'privat']) {
        gross(find.byKey(ValueKey('einst-$g')), g);
      }
    });
  });

  testWidgets('TABLET UND PC: Liste und Chat nebeneinander; beim Drehen bleibt der Text', (tester) async {
    for (final art in [TargetPlatform.android, TargetPlatform.windows]) {
      await aufDerBuehne(tester, art: art, groesse: const Size(1280, 800), (st, ben) async {
        await oeffneBen(tester, ben);
        expect(liste, findsOneWidget, reason: 'die Liste bleibt daneben stehen');
        expect(reiter('set'), findsOneWidget, reason: 'die Leiste bleibt');
        await tester.enterText(feld, 'mitten im Satz');
        tester.view.physicalSize = const Size(620, 1000);
        await warteM3(tester);
        expect(tester.widget<TextField>(feld).controller!.text, 'mitten im Satz');
        expect(liste, findsNothing);
      });
    }
  });

  testWidgets('DREHEN MITTEN IM SCHREIBEN: Text und Tastatur bleiben', (tester) async {
    await aufDerBuehne(tester, groesse: const Size(400, 860), (st, ben) async {
      for (final (feldHier, hin) in [(suche, false), (feld, true)]) {
        if (hin) await oeffneBen(tester, ben);
        await tester.enterText(feldHier, 'Ben');
        await warteM3(tester, 2);
        for (final g in const [Size(860, 400), Size(1280, 800), Size(400, 860)]) {
          tester.view.physicalSize = g;
          await warteM3(tester, 2);
          expect(tester.widget<TextField>(feldHier).controller!.text, 'Ben', reason: '$g');
          expect(
              tester
                  .state<EditableTextState>(find.descendant(of: feldHier, matching: find.byType(EditableText)))
                  .widget
                  .focusNode
                  .hasFocus,
              isTrue,
              reason: 'bei $g ging die Tastatur zu');
        }
        await tester.enterText(feldHier, '');
        await warteM3(tester, 2);
      }
    });
  });

  testWidgets('NICHTS AUS "MATERIAL": keine Seite und kein Fenster', (tester) async {
    // Die Kachel in der Themenwahl zeigt Material in seinen eigenen Teilen.
    final fremd = find.byWidgetPredicate((w) => w is! M3Stil && '${w.runtimeType}'.startsWith('M3'));
    await aufDerBuehne(tester, (st, ben) async {
      await tester.tap(reiter('set'));
      await warteM3(tester);
      for (final g in ['konto', 'sperre', 'privat', 'sicherung', 'notfall', 'meldungen', 'chats', 'verbindung', 'ueber']) {
        await oeffneGruppe(tester, g);
        await warteM3(tester, 2);
        expect(fremd, findsNothing, reason: g);
        if (g == 'verbindung') {
          await tester.tap(find.text('Server').first);
          await warteM3(tester);
          expect(find.byKey(const ValueKey('server-dialog')), findsOneWidget);
          expect(find.byType(RetroRueckfrage), findsOneWidget);
          expect(fremd, findsNothing, reason: 'Fenster Server');
          expect(tester.takeException(), isNull);
          await tester.binding.handlePopRoute();
          await warteM3(tester);
        }
        await tester.binding.handlePopRoute();
        await warteM3(tester);
      }
    });
  });

  for (final groesse in const [Size(700, 620), Size(1200, 800), Size(1200, 620)]) {
    testWidgets('EIN HOHES BLATT AM PC geht mit Vorlesehilfe auf, ${groesse.width.round()}x${groesse.height.round()}',
        (tester) async {
      await aufDerBuehne(tester, art: TargetPlatform.windows, groesse: groesse, skala: 2, (st, ben) async {
        final zeile = find.byKey(ValueKey('chat-$ben'));
        await tester.scrollUntilVisible(zeile, 120,
            scrollable: find.descendant(of: liste, matching: find.byType(Scrollable)).first);
        await Scrollable.ensureVisible(tester.element(zeile), alignment: .3);
        // EIN BILD DAZWISCHEN: springt die Liste und geht im selben Augenblick ein Blatt auf, wirft
        // Flutter 3.44.8 beim Aufbau fuer die Vorlesehilfe. So schnell ist kein Mensch.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.longPress(zeile);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull, reason: 'Bild $i');
        }
        expect(find.byType(RetroMenueZeile), findsWidgets);
        expect(find.byType(RawScrollbar), findsWidgets);
      });
    });
  }

  testWidgets('NICHTS BEWEGT SICH VON ALLEIN', (tester) async {
    await aufDerBuehne(tester, (st, ben) async {
      for (final id in ['chats', 'id', 'set']) {
        await tester.tap(reiter(id));
        await warteM3(tester);
        expect(tester.hasRunningAnimations, isFalse, reason: id);
      }
    });
  });

  testWidgets('TAB geht der Reihe nach, mit einem gepunkteten Rahmen, und Escape schliesst', (tester) async {
    await aufDerBuehne(tester, art: TargetPlatform.windows, groesse: const Size(1200, 800), (st, ben) async {
      await tester.tap(reiter('set'));
      await warteM3(tester);
      String wo() {
        var k = '';
        primaryFocus?.context?.visitAncestorElements((e) {
          if (e.widget.key case ValueKey<String>(:final value)
              when value.startsWith('einst-') || value.startsWith('reiter-')) {
            k = value;
            return false;
          }
          return true;
        });
        return k;
      }

      final weg = <String>[];
      var rahmen = 0;
      for (var i = 0; i < 60; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        rahmen += tester.widgetList<RetroFokus>(find.byType(RetroFokus)).where((f) => f.an).length;
        if (wo() case final k when k.isNotEmpty && !weg.contains(k)) weg.add(k);
      }
      expect(weg, containsAllInOrder(['einst-suche', 'einst-konto', 'einst-sperre', 'einst-privat']));
      expect(weg, containsAll(['reiter-chats', 'reiter-id', 'reiter-set']));
      expect(rahmen, greaterThan(5));
      // Die Eingabetaste oeffnet, Escape geht zurueck.
      while (wo() != 'einst-konto') {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await warteM3(tester);
      expect(find.byKey(const ValueKey('einst-seite-konto')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await warteM3(tester);
      expect(find.byKey(const ValueKey('einst-konto')), findsOneWidget);
    });
  });

  testWidgets('VORLESEHILFE: Reiter, Karten, Schalter und Titel sagen, was sie sind', (tester) async {
    final semantik = tester.ensureSemantics();
    await aufDerBuehne(tester, (st, ben) async {
      SemanticsData an(Finder f) => tester.getSemantics(f).getSemanticsData();
      final karte = an(find.bySemanticsLabel('Alle').first);
      expect(karte.flagsCollection.isButton, isTrue);
      expect(karte.flagsCollection.isSelected.toBoolOrNull(), isTrue);
      final titel = an(find.bySemanticsLabel('Chats').first);
      expect(titel.flagsCollection.isHeader, isTrue);
      await tester.tap(reiter('set'));
      await warteM3(tester);
      await oeffneGruppe(tester, 'privat');
      await warteM3(tester);
      final schalter = find.byWidgetPredicate((w) => w is Semantics && w.properties.toggled != null);
      expect(schalter, findsWidgets);
      final s = an(schalter.first);
      expect(s.hasAction(SemanticsAction.tap), isTrue);
      expect(s.label, isNotEmpty);
    });
    semantik.dispose();
  });

  group('NICHTS LAEUFT UEBER', () {
    Future<void> rundgang(WidgetTester tester, AppState st, String ben) async {
      void heil(String wo) => expect(tester.takeException(), isNull, reason: wo);
      heil('Liste');
      await oeffneBen(tester, ben);
      heil('Chat');
      final hoehe = tester.view.physicalSize.height;
      tester.view.viewInsets = FakeViewPadding(bottom: hoehe * .4);
      await warteM3(tester, 2);
      heil('Chat mit Tastatur');
      tester.view.resetViewInsets();
      await warteM3(tester, 2);
      await tester.tap(find.byKey(const ValueKey('info-knopf')));
      await warteM3(tester);
      heil('Infoblatt');
      await tester.binding.handlePopRoute();
      await warteM3(tester);
      if (reiter('set').evaluate().isEmpty) {
        await tester.binding.handlePopRoute();
        await warteM3(tester);
      }
      await tester.tap(reiter('set'));
      await warteM3(tester);
      heil('Einstellungen');
      for (final g in ['konto', 'sperre', 'privat', 'sicherung', 'notfall', 'meldungen', 'chats', 'verbindung', 'aussehen', 'ueber']) {
        await oeffneGruppe(tester, g);
        await warteM3(tester, 2);
        heil(g);
        await tester.binding.handlePopRoute();
        await warteM3(tester);
      }
      await tester.tap(reiter('id'));
      await warteM3(tester);
      heil('Meine ID');
    }

    for (final (groesse, skala) in const [
      (Size(320, 568), 1.0), (Size(320, 568), 2.0), (Size(360, 800), 1.0), (Size(360, 800), 2.0),
      (Size(800, 360), 1.0), (Size(800, 360), 2.0), (Size(700, 1000), 2.0), (Size(1280, 800), 2.0),
    ]) {
      testWidgets('${groesse.width.round()}x${groesse.height.round()}, Schrift ${(skala * 100).round()} %',
          (tester) async {
        await aufDerBuehne(tester,
            groesse: groesse, skala: skala, dunkel: skala > 1, (st, ben) => rundgang(tester, st, ben));
      });
    }
    testWidgets('am PC, 1200x800, Schrift 200 %', (tester) async {
      await aufDerBuehne(tester,
          art: TargetPlatform.windows, groesse: const Size(1200, 800), skala: 2, (st, ben) => rundgang(tester, st, ben));
    });
  });
}
