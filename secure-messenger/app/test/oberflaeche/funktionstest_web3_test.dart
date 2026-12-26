// Funktionstest der Web-Fassung vom 25.12.2026, Runde 3: B-017 und B-019 bis B-022.
// Der Kern zu B-017: test/net/speicher_voll_test.dart.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/crypto/address.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/messenger_core.dart' hide ConnectionState;
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart' show liquidGlassId;
import 'package:bitdm/oberflaeche/chat_gesten.dart' show NachrichtKnoten;
import 'package:bitdm/oberflaeche/glas_eigen.dart';
import 'package:bitdm/oberflaeche/glas_guete.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';
import '../support/speicherlage_attrappe.dart';

String en(String k) => textFuer('en', k);

void main() {
  final suche = find.byKey(const ValueKey('suchfeld'));

  Future<void> tab(WidgetTester tester, {bool zurueck = false}) async {
    if (zurueck) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    if (zurueck) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump(const Duration(milliseconds: 40));
  }

  // ═══════════════════════════════════════════════════════════════ B-017

  group('B-017: VOLLER SPEICHER', () {
    aufPlattform('die Karte sagt, dass die Anfrage noch wartet', (tester) async {
      final lage = Lage();
      final st = AppState(FakeMessengerCore()..simulateExistingIdentity = true, speicherlage: lage)
        ..funk = NahfunkAttrappe();
      addTearDown(st.dispose);
      setzeGroesse(tester, const Size(1280, 900));
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await st.boot();
        await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'en'));
      });
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester, 3000);
      lage.voll();
      await tester.runAsync(() async => lage.bisAllesFest!());
      await warte(tester);

      final r = await tester.runAsync(() => st.kontaktHinzufuegen(_neueId));
      expect(r!.art, Hinzugefuegt.wartetAufPlatz);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await warte(tester);
      await tester.enterText(find.byType(TextField).first, _neueId);
      await warte(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await warte(tester, 800);
      expect(find.text(en('reqSentNote')), findsNothing, reason: 'gesendet ist nichts');
      expect(find.text(en('n_kontaktweg.wartetAufPlatz')), findsOneWidget);

      // Mit neuem Platz geht sie hinaus, und dann stimmt der gewoehnliche Satz.
      lage.wiederPlatz();
      await warte(tester);
      expect(find.text(en('n_kontaktweg.wartetAufPlatz')), findsNothing);
      expect(find.text(en('reqSentNote')), findsOneWidget);
    });
  });

  // ═══════════════════════════════════════════════════════════════ B-019

  group('B-019: ZU VIELE AUSGEWAEHLT', () {
    Future<AppState> mitVielen(WidgetTester tester, int viele) async {
      final st = await starteApp(tester);
      await tester.runAsync(() async {
        for (var i = 0; i < viele; i++) {
          final k = await st.core.addContact(_id(i));
          (st.core as FakeMessengerCore).simuliereKontaktZustand(k.id, ContactState.active);
        }
      });
      await warte(tester);
      return st;
    }

    Future<void> alle(WidgetTester tester, int wieViele) async {
      // Ueber den Rueckruf: die meisten liegen ausserhalb des Bildes.
      for (var i = 0; i < wieViele; i++) {
        tester
            .widgetList<CheckboxListTile>(find.byType(CheckboxListTile, skipOffstage: false))
            .elementAt(i)
            .onChanged!(true);
        await tester.pump();
      }
    }

    for (final (name, oeffnen, max, viele, satz) in [
      ('NEUE GRUPPE', 'groupCreate', 19, 21, 'n_gruppen.zuViele'),
      ('NEUE LISTE', 'listCreate', 50, 51, 'gruppen_verwaltung.verteilerZuViele'),
    ]) {
      aufPlattform('$name: die Meldung steht im Bild, und wie viele es sind auch', (tester) async {
        await mitVielen(tester, viele);
        final zeile = find.textContaining(en(oeffnen), findRichText: true);
        await tester.scrollUntilVisible(zeile, 200,
            scrollable: find
                .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
                .first);
        await tester.ensureVisible(zeile);
        await warte(tester);
        await tester.tap(zeile);
        await warte(tester);
        final dialog = find.byKey(const ValueKey('eingabe-dialog'));
        expect(dialog, findsOneWidget);
        expect(find.text('0 of up to $max selected'), findsOneWidget);
        await tester.enterText(
            find.descendant(of: dialog, matching: find.byType(TextField)), 'Viele');
        await alle(tester, viele);
        expect(find.text('$viele of up to $max selected').hitTestable(), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('eingabe-tun')));
        await warte(tester);
        expect(dialog, findsOneWidget);
        expect(find.text(en(satz)).hitTestable(), findsOneWidget,
            reason: 'unter $viele Kontakten sah sie niemand');
        // Abgewaehlt, und sie ist weg.
        for (var i = 0; i < viele - max; i++) {
          tester
              .widgetList<CheckboxListTile>(find.byType(CheckboxListTile, skipOffstage: false))
              .elementAt(i)
              .onChanged!(false);
        }
        await tester.pump();
        expect(find.text(en(satz)), findsNothing);
        expect(find.text('$max of up to $max selected'), findsOneWidget);
      });
    }
  });

  // ═══════════════════════════════════════════════════════════════ B-020

  group('B-020: GELOESCHT', () {
    /// Eine eigene Nachricht, markiert; geloescht wird sie an [AppState] vorbei, wie von der
    /// Gegenseite oder dem anderen Geraet.
    Future<(AppState, String, Message)> mitMarkierter(WidgetTester tester) async {
      final st = await starteApp(tester);
      final cid = demoId(st, demoEins);
      await oeffneDemoChat(tester);
      final m = (await tester.runAsync(() => st.core.sendMessage(cid, 'streng geheim')))!;
      st.haengeAn(m);
      await tester.runAsync(() => st.setzeStern(cid, m.id, true));
      await warte(tester);
      return (st, cid, m);
    }

    aufPlattform('die offene Liste "Markiert" zeigt den Text nicht weiter', (tester) async {
      final (st, cid, m) = await mitMarkierter(tester);
      await tester.tap(find.byKey(const ValueKey('filter-stern')));
      await warte(tester);
      final treffer = find.byKey(ValueKey('treffer-$cid-${m.id}'));
      expect(treffer, findsOneWidget);
      await tester.runAsync(() => st.core.widerrufe(cid, m.id));
      await warte(tester);
      expect(treffer, findsNothing);
      expect(find.textContaining('streng geheim', findRichText: true), findsNothing);
    });

    aufPlattform('die offene Suche auch nicht', (tester) async {
      final (st, cid, m) = await mitMarkierter(tester);
      await tester.enterText(suche, 'streng');
      await warte(tester);
      final treffer = find.byKey(ValueKey('treffer-$cid-${m.id}'));
      expect(treffer, findsOneWidget);
      await tester.runAsync(() async {
        await st.core.widerrufe(cid, m.id);
        // Die Suche sammelt 300 ms lang, was sich aendert.
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await warte(tester);
      expect(treffer, findsNothing);
      expect(find.textContaining('streng geheim', findRichText: true), findsNothing);
    });

    aufPlattform('Zitat, Angeheftetes, Antwortleiste und Chatliste', (tester) async {
      final (st, cid, m) = await mitMarkierter(tester);
      await tester.runAsync(() async {
        await st.hefteAn(cid, m.id, true);
        st.haengeAn(await st.core.sendMessage(cid, 'die Antwort', antwortAuf: m.id));
      });
      await warte(tester);
      expect(find.byKey(const ValueKey('angeheftet-leiste')), findsOneWidget);
      await tester.tap(find.textContaining('streng geheim', findRichText: true).last,
          buttons: kSecondaryMouseButton);
      await warte(tester);
      await tester.tap(find.text(en('reply')));
      await warte(tester);
      // Leiste oben, Blase, Zitat, Antwortleiste.
      expect(find.textContaining('streng geheim', findRichText: true), findsNWidgets(4));
      await tester.runAsync(() => st.core.widerrufe(cid, m.id));
      await warte(tester);
      expect(find.textContaining('streng geheim', findRichText: true), findsNothing);
      expect(find.byKey(const ValueKey('angeheftet-leiste')), findsNothing);
      expect(find.textContaining(RegExp(en('replyTo'), caseSensitive: false)), findsNothing,
          reason: 'worauf soll man da noch antworten');
    });

    aufPlattform('Weiterleiten schickt sie nicht mehr', (tester) async {
      final (st, cid, m) = await mitMarkierter(tester);
      await tester.runAsync(() => st.core.widerrufe(cid, m.id));
      await warte(tester);
      final ziel = demoId(st, demoZwei);
      // Mit der Nachricht von vorhin, wie aus einem Fenster, das noch offen ist.
      expect(await tester.runAsync(() => st.leiteWeiter(cid, m, ziel)), isFalse);
    });
  });

  // ═══════════════════════════════════════════════════════════════ B-021

  group('B-021: DOPPELKLICK MIT VORLESEHILFE', () {
    Future<void> doppelt(WidgetTester tester, Finder was) async {
      final knoten = tester.getSemantics(was);
      for (var i = 0; i < 2; i++) {
        tester.platformDispatcher.onSemanticsActionEvent!(SemanticsActionEvent(
            type: SemanticsAction.tap, viewId: tester.view.viewId, nodeId: knoten.id));
      }
      await warte(tester);
    }

    for (final (name, text) in [('NEUE GRUPPE', 'groupCreate'), ('NEUE LISTE', 'listCreate')]) {
      aufPlattform('$name oeffnet einmal', (tester) async {
        final griff = tester.ensureSemantics();
        await starteApp(tester);
        await doppelt(tester, find.textContaining(en(text), findRichText: true));
        expect(find.byKey(const ValueKey('eingabe-dialog')), findsOneWidget);
        // Und danach geht es wieder auf.
        await tester.tap(find.text(en('cancel')).last);
        await warte(tester);
        expect(find.byKey(const ValueKey('eingabe-dialog')), findsNothing);
        await doppelt(tester, find.textContaining(en(text), findRichText: true));
        expect(find.byKey(const ValueKey('eingabe-dialog')), findsOneWidget);
        griff.dispose();
      });
    }

    // Den Weg ueber die Geraeteliste prueft geraete_seite_test.dart.
    aufPlattform('PLUS oeffnet einmal', (tester) async {
      final griff = tester.ensureSemantics();
      await starteApp(tester);
      await oeffneDemoChat(tester);
      await doppelt(tester, find.byKey(const ValueKey('plus-knopf')));
      expect(find.text(en('pollNew')), findsOneWidget);
      griff.dispose();
    });
  });

  // ═══════════════════════════════════════════════════════════════ B-022

  group('B-022: OHNE MAUS', () {
    /// Der Name, den die Vorlesehilfe zu dem sagt, was gerade den Fokus hat.
    String wo(WidgetTester tester) {
      for (SemanticsNode? n = tester.getSemantics(find.byElementPredicate(
              (e) => e == FocusManager.instance.primaryFocus?.context));
          n != null;
          n = n.parent) {
        if (n.label.isNotEmpty) return n.label;
      }
      return '';
    }

    Future<void> unterwegs(WidgetTester tester) async {
      final griff = tester.ensureSemantics();
      final gesehen = <String>[];
      var nachrichten = 0;
      for (var i = 0; i < 60; i++) {
        await tab(tester);
        if (FocusManager.instance.primaryFocus is NachrichtKnoten) nachrichten++;
        gesehen.add(wo(tester));
      }
      for (final soll in [
        en('barrierefreiheit_semantik.mehrAnhaengen'),
        en('barrierefreiheit_semantik.chatInfo'),
        en('selfDestruct'),
      ]) {
        expect(gesehen.any((g) => g.contains(soll)), isTrue,
            reason: '"$soll" ist mit Tab nicht erreichbar: ${gesehen.toSet()}');
      }
      expect(nachrichten, greaterThan(0), reason: 'keine Nachricht erreichbar');
      griff.dispose();
    }

    Future<void> zurNachricht(WidgetTester tester) async {
      for (var i = 0; i < 60; i++) {
        if (FocusManager.instance.primaryFocus is NachrichtKnoten) return;
        await tab(tester);
      }
      fail('keine Nachricht erreichbar');
    }

    for (final plattform in [TargetPlatform.windows, TargetPlatform.linux, TargetPlatform.macOS]) {
      aufPlattform('PLUS, UHR, INFOS UND NACHRICHTEN mit Tab', (tester) async {
        await starteApp(tester);
        await oeffneDemoChat(tester);
        await unterwegs(tester);
      }, plattform: plattform);
    }

    aufPlattform('EINE NACHRICHT: Pfeile gehen weiter, Eingabe oeffnet das Menue', (tester) async {
      final st = await starteApp(tester);
      final cid = demoId(st, demoEins);
      // Erst auf, dann schreiben: sonst steht der Chat an der ersten neuen Nachricht.
      await oeffneDemoChat(tester);
      final ids = <String>[];
      await tester.runAsync(() async {
        for (var i = 0; i < 30; i++) {
          final m = await st.core.sendMessage(cid, 'Satz $i');
          st.haengeAn(m);
          ids.add(m.id);
        }
        await st.ladeSterne(); // meldet, dass es Neues zu zeichnen gibt
      });
      await warte(tester, 1200);
      await zurNachricht(tester);
      Rect hier() => FocusManager.instance.primaryFocus!.rect;
      bool auf(int i) {
        final f = find.byKey(ValueKey('ansage-${ids[i]}'));
        return f.evaluate().isNotEmpty && tester.getRect(f).contains(hier().center);
      }

      final bild = tester.getRect(find.byKey(const ValueKey('verlaufsliste')));
      expect(hier().overlaps(bild), isTrue, reason: 'eine, die man sieht');
      for (var i = 0; i < 40 && !auf(29); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(auf(29), isTrue, reason: 'mit Pfeil runter bis zur letzten');
      for (var i = 28; i >= 0; i--) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pump(const Duration(milliseconds: 40));
        expect(auf(i), isTrue, reason: 'Pfeil hoch, Satz $i');
        expect(hier().overlaps(bild), isTrue, reason: 'der Verlauf rollt mit');
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 40));
      expect(auf(1), isTrue);

      // EIN HALT und nicht dreissig: mit Tab geht es gleich zur Schreibzeile.
      await tab(tester);
      expect(FocusManager.instance.primaryFocus, isNot(isA<NachrichtKnoten>()));
      await tab(tester, zurueck: true);
      expect(FocusManager.instance.primaryFocus, isA<NachrichtKnoten>());

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await warte(tester);
      expect(find.byKey(const ValueKey('maus-menue')), findsOneWidget);
      // Im Menue: die Kreise und die Befehle.
      final reaktion = find.byKey(const ValueKey('reaktion-👍'));
      await tab(tester);
      expect(FocusManager.instance.primaryFocus!.rect.overlaps(tester.getRect(reaktion)), isTrue,
          reason: 'die Reaktionen waren nur mit der Maus zu treffen');
      final antworten = find.text(en('reply'));
      for (var i = 0; i < 12; i++) {
        if (FocusManager.instance.primaryFocus!.rect.contains(tester.getCenter(antworten))) break;
        await tab(tester);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await warte(tester);
      expect(find.byKey(const ValueKey('maus-menue')), findsNothing);
      expect(tester.widget<TextField>(schreibzeile).focusNode!.hasFocus, isTrue,
          reason: 'wer antwortet, will schreiben');
    });

    // Dass Flutter am Ende der Reihe loslaesst, tut es nur im Browser (kIsWeb). Hier von
    // Hand; der ganze Weg steht in tools/web_zwei_browser.py, `_ohne_maus`.
    aufPlattform('IM BROWSER: hinaus mit Tab und am anderen Ende wieder herein', (tester) async {
      imBrowserFuerTests = true;
      addTearDown(() => imBrowserFuerTests = null);
      await starteApp(tester);
      await oeffneDemoChat(tester);
      final feld = tester.widget<TextField>(schreibzeile).focusNode!;
      final scope = feld.enclosingScope!;
      FocusNode jetzt() => FocusManager.instance.primaryFocus!;

      for (final rueckwaerts in [false, true]) {
        feld.requestFocus();
        await tester.pump();
        if (rueckwaerts) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.tab);
        jetzt().unfocus();
        await tester.pump();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.tab);
        if (rueckwaerts) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await warte(tester);
        expect(jetzt(), scope, reason: 'die App holte ihn sich gleich zurueck');
        // Zurueck aus der Leiste: Flutter nimmt, was zuletzt den Fokus hatte.
        feld.requestFocus();
        await tester.pump();
        final ordnung = FocusTraversalGroup.of(tester.element(schreibzeile));
        expect(
            jetzt(),
            rueckwaerts
                ? ordnung.findLastFocus(scope, ignoreCurrentFocus: true)
                : ordnung.findFirstFocus(scope, ignoreCurrentFocus: true));
        expect(jetzt(), isNot(feld));
        // Nur dieses eine Mal.
        feld.requestFocus();
        await tester.pump();
        expect(jetzt(), feld);
      }

      // Ohne Tab bleibt es, wie es war: der Fokus kommt ins Schreibfeld zurueck.
      jetzt().unfocus();
      await warte(tester);
      expect(jetzt(), feld);
    });

    aufPlattform('TAB GEHT SPALTE FUER SPALTE', (tester) async {
      final st = await starteApp(tester);
      await tester.runAsync(() async {
        for (var i = 0; i < 25; i++) {
          final k = await st.core.addContact(_id(i));
          (st.core as FakeMessengerCore).simuliereKontaktZustand(k.id, ContactState.active);
          await st.unterhaltungOeffnen(k.id);
        }
      });
      await oeffneDemoChat(tester);
      final grenze = tester.getTopLeft(find.byKey(const ValueKey('verlaufsliste'))).dx - 1;
      var wechsel = 0;
      bool? links;
      for (var i = 0; i < 80; i++) {
        await tab(tester);
        final r = FocusManager.instance.primaryFocus!.rect;
        final l = r.center.dx < grenze;
        if (links != null && l != links) wechsel++;
        links = l;
      }
      expect(wechsel, lessThanOrEqualTo(4), reason: 'es springt zwischen den Spalten');
    });

    testWidgets('IM THEMA "GLAS" genauso', (tester) async {
      Glas.instanz = Glas();
      GlasGuete.nimm('');
      GlasGuete.stufe.value = GlasStufe.brechend;
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      imBrowserFuerTests = true;
      try {
        await tester.runAsync(() async {
          await EigeneGlasEbene.lade();
          await GlasSchriften.lade();
        });
        Glas.instanz.stand.value = const GlasStand(moeglich: true, eigen: true, buendig: true);
        final st = await starteApp(tester);
        await tester.runAsync(
            () => st.setzeEinstellungen(st.einstellungen.copyWith(thema: liquidGlassId)));
        await warte(tester);
        await oeffneDemoChat(tester);
        await unterwegs(tester);
        await zurNachricht(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await warte(tester);
        expect(find.byKey(const ValueKey('maus-menue')), findsOneWidget);
      } finally {
        GlasGuete.halt();
        Glas.instanz = Glas();
        imBrowserFuerTests = null;
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}

/// Eine gueltige Adresse je Zahl.
String _id(int i) =>
    BitdmAddress.encode(Uint8List.fromList(List.generate(32, (j) => (i * 7 + j * 3 + 1) % 251)));
final _neueId = _id(200);
