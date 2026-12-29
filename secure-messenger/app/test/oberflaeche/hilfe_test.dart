// hilfe_test.dart — die Hilfe in den Einstellungen und die Tastenkuerzel.
//
// WAS HIER FESTGENAGELT IST
//
//  * Die Texte: jede Frage hat Frage und Antwort in beiden Sprachen, und die
//    Antworten nennen die Stellen der Oberflaeche so, wie sie dort wirklich
//    heissen. Aendert jemand eine Beschriftung in data.dart, wird dieser Test
//    rot, statt dass die Hilfe still auf eine Taste zeigt, die es nicht mehr
//    gibt.
//  * Der Weg: Einstellungen → Hilfe → Frage auf- und zuklappen → zurueck.
//  * Am PC (windows): der Eintrag "Tastenkuerzel" in der Hilfe, F1 und ?.
//    Das ? darf in einem Textfeld NICHT abgefangen werden.
//  * Auf dem Telefon (android, die Voreinstellung von flutter_test) gibt es
//    weder den Eintrag noch die Tasten.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/key_vault.dart' show KeyVault;
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/texte/hilfe.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/woerter_probe_hilfe.dart';
import '../support/zeichen_finder.dart';

void main() {
  late AppState st;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore());
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  // ── Texte ────────────────────────────────────────────────────────────────

  group('Texte', () {
    final alleNamen = [...hilfeFragen, ...hilfeVersteckt];

    test('jede Frage hat Frage und Antwort, in beiden Sprachen', () {
      for (final sprache in ['en', 'de']) {
        for (final n in alleNamen) {
          for (final teil in ['frage', 'antwort']) {
            final k = 'hilfe.$n.$teil';
            final text = textFuer(sprache, k);
            expect(text, isNot(k), reason: '$sprache: $k fehlt');
            expect(text.trim(), isNotEmpty, reason: '$sprache: $k ist leer');
          }
        }
        for (var i = 1; i <= hilfeKuerzelAnzahl; i++) {
          for (final teil in ['taste', 'was']) {
            final k = 'hilfe.k$i.$teil';
            expect(textFuer(sprache, k), isNot(k), reason: '$sprache: $k fehlt');
          }
        }
        for (final k in [
          'hilfe.titel',
          'hilfe.zeile',
          'hilfe.zeileSub',
          'hilfe.fragenKopf',
          'hilfe.versteckKopf',
          'hilfe.pcKopf',
          'hilfe.kuerzel.frage',
          'hilfe.kuerzel.titel',
        ]) {
          expect(textFuer(sprache, k), isNot(k), reason: '$sprache: $k fehlt');
        }
      }
    });

    test('die Hilfe fragt genau das, was der Auftrag nennt', () {
      expect(hilfeFragen,
          ['verloren', 'finden', 'wartet', 'hintergrund', 'grenzen', 'updates']);
      expect(hilfeVersteckt, ['notiz', 'liste', 'panik', 'vertraute']);
    });

    test('die Antworten nennen die Stellen der App so, wie sie heissen', () {
      // (Antwort, Schluessel in data.dart, dessen Text in der Antwort stehen muss)
      const belege = <(String, String)>[
        ('verloren', 'restoreLink'),
        ('verloren', 'backup'),
        ('wartet', 'nearOnly'),
        ('wartet', 'connTestRow'),
        ('hintergrund', 'n_einst.meldungen'),
        ('hintergrund', 'lockDelay'),
        // Bis 21.12.2026 hiess die Option im Englischen hier "Immediately",
        // in den Einstellungen aber "Instantly".
        ('hintergrund', 'delayNow'),
        ('notiz', 'notes'),
        ('liste', 'listCreate'),
        ('panik', 'panicPw'),
        ('panik', 'panic'),
        ('panik', 'emergency'),
        ('vertraute', 'n_einst.konto'),
        ('vertraute', 'emergency'),
        ('vertraute', 'n_einst.fernloeschung'),
      ];
      for (final sprache in ['en', 'de']) {
        for (final (name, schluessel) in belege) {
          final antwort = textFuer(sprache, 'hilfe.$name.antwort');
          final soll = textFuer(sprache, schluessel);
          expect(antwort, contains(soll),
              reason: '$sprache: die Antwort "$name" nennt "$soll" nicht — '
                  'heisst es in data.dart ($schluessel) jetzt anders?');
        }
      }
    });

    test('Hintergrund nennt den Akku-Knopf so, wie er heisst', () {
      // Der Knopf kommt aus dem Paket empfang_hinweise (Einstellungen › Meldungen & Empfang).
      for (final sprache in ['en', 'de']) {
        final a = textFuer(sprache, 'hilfe.hintergrund.antwort');
        expect(a, contains(textFuer(sprache, 'empfang_hinweise.akkuOeffnen')),
            reason: '$sprache: "empfang_hinweise.akkuOeffnen" heisst jetzt anders');
        expect(a, contains('Xiaomi'));
      }
    });

    test('Jemanden finden nennt Einladungslink und QR-Bild so, wie die Knoepfe heissen', () {
      // Die Knoepfe kommen aus den Paketen freund_einladen und qr_am_pc.
      for (final sprache in ['en', 'de']) {
        final a = textFuer(sprache, 'hilfe.finden.antwort');
        for (final schluessel in ['freund_einladen.knopf', 'qr_am_pc.bildOeffnen', 'myId']) {
          expect(a, contains(textFuer(sprache, schluessel)),
              reason: '$sprache: "$schluessel" heisst jetzt anders');
        }
        // Am PC und auf dem iPhone oeffnet der Link die Webseite, nicht die
        // App (bitdm:// ist dort nicht angemeldet). Bis 21.12.2026 hiess es,
        // der Link oeffne BitDM.
        expect(a, contains('bitdm.net/add'));
        expect(a, contains('iPhone'));
      }
    });

    test('Updates: Obtainium und die eigene F-Droid-Quelle stehen drin', () {
      for (final sprache in ['en', 'de']) {
        final a = textFuer(sprache, 'hilfe.updates.antwort');
        expect(a, contains('Obtainium'));
        expect(a, contains('F-Droid'));
        expect(a, contains('bitdm.net'));
      }
    });

    test('die Grenzen sind ehrlich: keine Anrufe, kein alter Verlauf', () {
      expect(textFuer('de', 'hilfe.grenzen.antwort'), contains('anrufe'));
      expect(textFuer('de', 'hilfe.grenzen.antwort'), contains('Verlauf'));
      expect(textFuer('en', 'hilfe.grenzen.antwort'), contains('calls'));
      expect(textFuer('en', 'hilfe.grenzen.antwort'), contains('history'));
    });

    // Bis 22.12.2026 behauptete die Hilfe, ab Werk empfange BitDM nur beim
    // Oeffnen. Voreingestellt sind 15 Minuten.
    test('DIE HILFE NENNT DIE VOREINSTELLUNG DES EMPFANGS, WIE SIE IST', () {
      expect(textFuer('de', 'hilfe.hintergrund.antwort'),
          contains('alle ${KeyVault.empfangsTaktAbWerk} Minuten'));
      expect(textFuer('en', 'hilfe.hintergrund.antwort'),
          contains('every ${KeyVault.empfangsTaktAbWerk} minutes'));
      expect(textFuer('de', 'hilfe.hintergrund.antwort'),
          isNot(contains('nur, wenn du die App öffnest')));
      // Mit "Sofort" und App-Sperre kommt trotzdem nichts — das steht dabei.
      expect(textFuer('de', 'hilfe.hintergrund.antwort'),
          contains('Sofort“ kommt im Hintergrund nichts an'));
    });

    test('DER RELAY SIEHT, WER AN WEN SCHREIBT, UND DIE HILFE SAGT ES', () {
      expect(textFuer('de', 'hilfe.grenzen.antwort'),
          contains('welche ID wann an welche andere schreibt'));
      expect(textFuer('en', 'hilfe.grenzen.antwort'),
          contains('which ID writes to which other ID'));
    });

    test('EIN VERSCHICKTER TEIL BLEIBT BEIM FREUND, BEI DIR WERDEN ES PUNKTE', () {
      // geheim_test prueft das Verhalten, hier nur, dass die Hilfe es sagt.
      expect(textFuer('de', 'hilfe.vertraute.antwort'), contains('zu Punkten'));
      expect(textFuer('en', 'hilfe.vertraute.antwort'), contains('into dots'));
    });

    test('echte Umlaute, kein Zeichensalat', () {
      for (final t in texteHilfe['de']!.values) {
        expect(t, isNot(contains('Ã')), reason: t);
      }
      expect(textFuer('de', 'hilfe.verloren.antwort'), contains('Wörter'));
    });
  });

  // ── Bedienung ────────────────────────────────────────────────────────────

  /// Baut die App bis zum ersten Bildschirm.
  Future<void> starte(WidgetTester tester, {bool fenster = false}) async {
    if (fenster) {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
    }
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Identitaet anlegen, ohne Schutz weiter, in die Einstellungen.
  Future<void> inDieEinstellungen(WidgetTester tester) async {
    await tester.tap(find.text('GET STARTED'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 600));
    await bisInDieChats(tester);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('SETTINGS'));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> indieHilfe(WidgetTester tester) async {
    final zeile = find.byKey(const ValueKey('hilfe-zeile'));
    expect(zeile, findsOneWidget, reason: 'Die Einstellungen haben keinen Punkt "Hilfe"');
    await tester.ensureVisible(zeile);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(zeile);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('HELP'), findsOneWidget, reason: 'die Hilfeseite ist nicht aufgegangen');
  }

  testWidgets('EINSTELLUNGEN → HILFE: jede Frage klappt auf und wieder zu',
      (tester) async {
    await starte(tester);
    await inDieEinstellungen(tester);
    await indieHilfe(tester);

    for (final n in [...hilfeFragen, ...hilfeVersteckt]) {
      final frage = find.text(textFuer('en', 'hilfe.$n.frage'));
      final antwort = find.byKey(ValueKey('hilfe-$n-antwort'));
      await tester.ensureVisible(frage);
      await tester.pump(const Duration(milliseconds: 100));
      expect(antwort, findsNothing, reason: '$n: die Antwort steht schon offen da');
      await tester.tap(frage);
      await tester.pump(const Duration(milliseconds: 200));
      expect(antwort, findsOneWidget, reason: '$n: die Antwort kam nicht');
      expect((tester.widget(antwort) as Text).data,
          textFuer('en', 'hilfe.$n.antwort'));
      await tester.tap(frage);
      await tester.pump(const Duration(milliseconds: 200));
      expect(antwort, findsNothing, reason: '$n: die Antwort ging nicht zu');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('EINE OFFENE ANTWORT BLEIBT OFFEN, wenn die App neu zeichnet',
      (tester) async {
    await starte(tester);
    await inDieEinstellungen(tester);
    await indieHilfe(tester);

    await tester.tap(find.text(textFuer('en', 'hilfe.verloren.frage')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('hilfe-verloren-antwort')), findsOneWidget);

    // Ein neues Fenstermass zeichnet das ganze Geruest neu.
    tester.view.physicalSize = const Size(700, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('hilfe-verloren-antwort')), findsOneWidget,
        reason: 'die Antwort ist beim Neuzeichnen wieder zugeklappt');
  });

  testWidgets('AM PC BEGINNT DER EMPFANG MIT DEM SATZ FUER DEN PC', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await starte(tester, fenster: true);
      await inDieEinstellungen(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('hilfe-zeile')));
      await indieHilfe(tester);
      final frage = find.text(textFuer('en', 'hilfe.hintergrund.frage'));
      await tester.ensureVisible(frage);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(frage);
      await tester.pump(const Duration(milliseconds: 200));
      final text = tester
          .widget<Text>(find.byKey(const ValueKey('hilfe-hintergrund-antwort')))
          .data!;
      expect(text, startsWith('On the PC,'));
      // Es fehlt nichts, nur die Reihenfolge ist anders.
      expect(text.split('\n\n').toSet(),
          textFuer('en', 'hilfe.hintergrund.antwort').split('\n\n').toSet());
      expect(textFuer('de', 'hilfe.hintergrund.antwort').split('\n\n').last,
          startsWith('Am PC'));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('ZURUECK AUS DER HILFE führt in die Einstellungen', (tester) async {
    await starte(tester);
    await inDieEinstellungen(tester);
    await indieHilfe(tester);

    await tester.tap(zeichen('‹'));
    await tester.pump(const Duration(milliseconds: 400));
    await bisSieSteht(tester);
    expect(find.text('HELP'), findsNothing);
    expect(find.byKey(const ValueKey('hilfe-zeile')), findsOneWidget,
        reason: 'wir sind nicht in den Einstellungen gelandet');
  });

  testWidgets('AUF DEM TELEFON gibt es keinen Eintrag "Tastenkürzel" und kein F1',
      (tester) async {
    await starte(tester);
    expect(defaultTargetPlatform, TargetPlatform.android);
    await inDieEinstellungen(tester);
    await indieHilfe(tester);
    expect(find.byKey(const ValueKey('hilfe-kuerzel')), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.f1);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('kuerzel-uebersicht')), findsNothing);
  });

  // ── Am PC ────────────────────────────────────────────────────────────────

  void amPc(String name, Future<void> Function(WidgetTester) koerper) {
    testWidgets('$name (windows)', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        await koerper(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  Future<void> sendeFragezeichen(WidgetTester tester) async {
    // Umschalt+7 oder Umschalt+ß, je nach Tastatur: entscheidend ist das
    // Zeichen. Die Taste "slash" gibt es auf Windows und Linux in der
    // Tastenzuordnung des Testwerkzeugs, "question" nicht.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.slash, character: '?');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.slash);
    await tester.pump(const Duration(milliseconds: 300));
  }

  final uebersicht = find.byKey(const ValueKey('kuerzel-uebersicht'));

  void pruefeInhalt() {
    for (var i = 1; i <= hilfeKuerzelAnzahl; i++) {
      expect(find.text(textFuer('en', 'hilfe.k$i.taste')), findsOneWidget);
      expect(find.text(textFuer('en', 'hilfe.k$i.was')), findsOneWidget);
    }
  }

  amPc('DIE HILFE hat den Eintrag "Tastenkürzel", und er zeigt die Übersicht',
      (tester) async {
    await starte(tester, fenster: true);
    await inDieEinstellungen(tester);
    await indieHilfe(tester);

    final eintrag = find.byKey(const ValueKey('hilfe-kuerzel'));
    await tester.ensureVisible(eintrag);
    await tester.tap(eintrag);
    await tester.pump(const Duration(milliseconds: 400));
    expect(uebersicht, findsOneWidget);
    pruefeInhalt();

    await tester.tap(find.text('Close'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(uebersicht, findsNothing);
  });

  testWidgets('AM MAC NENNT DIE UEBERSICHT DIE TASTEN, DIE ES DORT GIBT (AP-028)', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await starte(tester, fenster: true);
      await tester.sendKeyEvent(LogicalKeyboardKey.f1);
      await tester.pump(const Duration(milliseconds: 400));
      expect(uebersicht, findsOneWidget);
      final texte = [
        for (final e in find.descendant(of: uebersicht, matching: find.byType(Text)).evaluate())
          (e.widget as Text).data ?? ''
      ];
      expect(texte, containsAll(['Keyboard shortcuts on the Mac', 'Command + Enter', 'Command + F',
          'Command + N', 'Option + arrow key', 'Command + ,']));
      expect(texte.where((s) => s.contains(RegExp(r'Ctrl|Alt|\bPC\b'))), isEmpty);
      // Und "Befehl + Eingabe" tut, was dasteht.
      await tester.tap(find.text('Close'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('I ALREADY USE BITDM'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.enterText(find.byType(TextField).first, 'eins zwei drei');
      await tester.pump();
      Set<String> da() => {
            for (final e in find.byType(Text).evaluate()) (e.widget as Text).data ?? ''
          };
      final vorher = da();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump(const Duration(milliseconds: 400));
      expect(da().difference(vorher), isNotEmpty, reason: 'es geschah nichts');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  amPc('F1 ÖFFNET DIE ÜBERSICHT, auch beim ersten Bildschirm', (tester) async {
    await starte(tester, fenster: true);
    expect(find.text('GET STARTED'), findsOneWidget);
    expect(uebersicht, findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.f1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(uebersicht, findsOneWidget);
    pruefeInhalt();

    // Ein zweites F1 legt kein zweites Fenster darüber.
    await tester.sendKeyEvent(LogicalKeyboardKey.f1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(uebersicht, findsOneWidget);
  });

  amPc('DAS ? ÖFFNET DIE ÜBERSICHT, wenn kein Feld den Fokus hat', (tester) async {
    await starte(tester, fenster: true);
    expect(uebersicht, findsNothing);
    await sendeFragezeichen(tester);
    expect(uebersicht, findsOneWidget);
  });

  amPc('DAS ? BLEIBT BEIM TEXT, wenn man in ein Feld schreibt', (tester) async {
    await starte(tester, fenster: true);
    await tester.tap(find.text('I ALREADY USE BITDM'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('RESTORE IDENTITY'), findsOneWidget);

    // Der Fokus steht im Phrasenfeld (_sorgeFuerFokus).
    final feld = find.byType(TextField).first;
    await tester.tap(feld);
    await tester.pump(const Duration(milliseconds: 100));
    expect(
        FocusManager.instance.primaryFocus!.context!
            .findAncestorWidgetOfExactType<EditableText>(),
        isNotNull,
        reason: 'der Fokus steht nicht in einem Textfeld');

    await sendeFragezeichen(tester);
    expect(uebersicht, findsNothing,
        reason: 'das ? hat in einem Textfeld die Übersicht geöffnet');

    // F1 dagegen gilt auch im Feld.
    await tester.sendKeyEvent(LogicalKeyboardKey.f1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(uebersicht, findsOneWidget);
  });

  amPc('ESCAPE führt aus der Hilfe zurück in die Einstellungen', (tester) async {
    await starte(tester, fenster: true);
    await inDieEinstellungen(tester);
    await indieHilfe(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 400));
    await bisSieSteht(tester);
    expect(find.text('HELP'), findsNothing);
    expect(find.byKey(const ValueKey('hilfe-zeile')), findsOneWidget);
  });
}
