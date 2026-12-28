// n_tasten_dialoge_test.dart — Eingabetaste und Schreibmarke in Fenstern und
// bei "Kontakt hinzufuegen", am Rechner (r8-linux der Nacht 2026-12-22,
// Fund 5, 6 und 7).

import 'dart:io';

import 'package:bitdm/core/dateien.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';
import '../support/zeichen_finder.dart';

/// Waehlt immer dasselbe Foto.
class _EinFoto extends DateiWahl {
  _EinFoto(this.datei);
  final File datei;

  @override
  Future<GewaehlteDatei?> waehlen() async => GewaehlteDatei(
      pfad: datei.path,
      name: 'see.jpg',
      groesse: datei.lengthSync(),
      zettel: 'z',
      kopiert: false);

  @override
  Future<void> gibFrei(String zettel) async {}

  @override
  Future<bool> oeffne(String pfad, {String? name}) async => false;
}

void main() {
  // Wo die bereinigte Kopie des Fotos landet.
  const pfade = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('bitdm_tasten');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pfade, (_) async => tmp.path);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pfade, null);
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  final frage = find.text('Discard what you entered?');
  final vorschau = find.byKey(const ValueKey('foto-vorschau'));
  final unterschrift = find.byKey(const ValueKey('foto-unterschrift'));

  bool hatFokus(WidgetTester tester, Finder feld) => tester
      .state<EditableTextState>(
          find.descendant(of: feld, matching: find.byType(EditableText)))
      .widget
      .focusNode
      .hasFocus;

  /// Die Eingabetaste, wie die Engine sie meldet: als die Handlung des Feldes.
  Future<void> eingabetaste(WidgetTester tester, Finder feld) async {
    await tester.testTextInput
        .receiveAction(tester.widget<TextField>(feld).textInputAction!);
    await warte(tester);
  }

  Future<void> zumFotodialog(WidgetTester tester) async {
    await oeffneDemoChat(tester);
    await tester.tap(zeichen('+').last);
    await warte(tester);
    await tester.tap(textMit('Choose photos'));
    await warte(tester);
    expect(vorschau, findsOneWidget);
  }

  for (final plattform in [TargetPlatform.windows, TargetPlatform.linux]) {
    aufPlattform('FOTO: EINGABE SENDET, UMSCHALT+EINGABE MACHT EINE ZEILE',
        (tester) async {
      final st = await starteApp(tester,
          dateien: _EinFoto(File('test/anhang/proben/mit_gps.jpg')));
      await zumFotodialog(tester);
      expect(hatFokus(tester, unterschrift), isTrue);
      expect(tester.widget<TextField>(unterschrift).textInputAction,
          TextInputAction.send);

      await tester.enterText(unterschrift, 'Am See');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await warte(tester);
      expect(tester.widget<TextField>(unterschrift).controller!.text, 'Am See\n');
      expect(vorschau, findsOneWidget);

      await tester.enterText(unterschrift, 'Am See');
      final cid = st.offeneUnterhaltung!;
      await eingabetaste(tester, unterschrift);
      expect(vorschau, findsNothing, reason: 'die Eingabetaste sendete nicht');
      for (var i = 0; i < 80; i++) {
        await tester.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
        if (st.verlaufVon(cid).any((m) => m.text == 'Am See') &&
            st.schwebendeKennung == null) {
          break;
        }
      }
      expect([for (final m in st.verlaufVon(cid)) m.text], contains('Am See'));
      await warte(tester, 2400);
    }, plattform: plattform);

    aufPlattform('FOTO: EIN KLICK DANEBEN FRAGT, WENN EIN TEXT DASTEHT',
        (tester) async {
      await starteApp(tester,
          dateien: _EinFoto(File('test/anhang/proben/mit_gps.jpg')));
      await zumFotodialog(tester);
      await tester.enterText(unterschrift, 'Am See');
      await tester.tapAt(const Offset(4, 4));
      await warte(tester);
      expect(frage, findsOneWidget, reason: 'Foto und Text waren ohne Frage weg');
      await tester.tap(find.text('Keep editing'));
      await warte(tester);
      expect(tester.widget<TextField>(unterschrift).controller!.text, 'Am See');

      // Escape fragt genauso; "Verwerfen" schliesst.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await warte(tester);
      expect(frage, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('eingabe-verwerfen')));
      await warte(tester);
      expect(vorschau, findsNothing);

      // Ohne Text schliesst es wie bisher, ohne zu fragen.
      await tester.tap(zeichen('+').last);
      await warte(tester);
      await tester.tap(textMit('Choose photos'));
      await warte(tester);
      await tester.tapAt(const Offset(4, 4));
      await warte(tester);
      expect(frage, findsNothing);
      expect(vorschau, findsNothing);
    }, plattform: plattform);

    aufPlattform('NEUE GRUPPE: GLEICH TIPPEN, EINGABE LEGT AN', (tester) async {
      final st = await starteApp(tester);
      final vorher = st.gruppen.length;
      await tester.tap(textMit('New group').first);
      await warte(tester);
      final name = find.descendant(
          of: find.byKey(const ValueKey('eingabe-dialog')), matching: find.byType(TextField));
      expect(hatFokus(tester, name), isTrue);
      tester.testTextInput.enterText('Kegeln');
      await warte(tester);
      // Noch niemand gewaehlt: es steht da, und die Schreibmarke bleibt.
      await eingabetaste(tester, name);
      expect(name, findsOneWidget);
      expect(hatFokus(tester, name), isTrue);
      expect(st.gruppen.length, vorher);

      await tester.tap(find.byType(CheckboxListTile).first);
      await warte(tester);
      await tester.showKeyboard(name);
      await eingabetaste(tester, name);
      expect(name, findsNothing);
      expect(st.gruppen.map((g) => g.name), contains('Kegeln'));
    }, plattform: plattform);

    aufPlattform('VERTEILERLISTE EBENSO', (tester) async {
      final st = await starteApp(tester);
      // Unter der Karte der fremden Anfrage steht der Knopf am unteren Rand.
      await tester.ensureVisible(textMit('New distribution list').first);
      await warte(tester);
      await tester.tap(textMit('New distribution list').first);
      await warte(tester);
      final name = find.byKey(const ValueKey('verteiler-name'));
      expect(hatFokus(tester, name), isTrue);
      tester.testTextInput.enterText('Nachbarn');
      await warte(tester);
      await tester.tap(find.byType(CheckboxListTile).first);
      await warte(tester);
      await tester.showKeyboard(name);
      await eingabetaste(tester, name);
      expect(name, findsNothing);
      expect(st.verteiler.map((v) => v.name), contains('Nachbarn'));
    }, plattform: plattform);

    aufPlattform('KONTAKT HINZUFUEGEN: EINGABE SCHICKT DIE ANFRAGE', (tester) async {
      await starteApp(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await warte(tester);
      final feld = find.byKey(const ValueKey('neue-id'));
      expect(hatFokus(tester, feld), isTrue);
      await tester.enterText(feld, 'keine id');
      await warte(tester);
      await eingabetaste(tester, feld);
      // Ungueltig ist auch eine Antwort: der Knopf wurde ausgeloest.
      expect(find.byKey(const ValueKey('adress-fehler')), findsOneWidget);
      expect(tester.widget<TextField>(feld).controller!.text, 'keine id',
          reason: 'die Eingabetaste machte eine leere Zeile');
      expect(hatFokus(tester, feld), isTrue, reason: 'gleich verbessern');
    }, plattform: plattform);
  }

  aufPlattform('AM TELEFON BLEIBT DIE EINGABETASTE EINE NEUE ZEILE', (tester) async {
    await starteApp(tester,
        groesse: const Size(411, 891),
        dateien: _EinFoto(File('test/anhang/proben/mit_gps.jpg')));
    await zumFotodialog(tester);
    expect(hatFokus(tester, unterschrift), isFalse,
        reason: 'die Tastatur soll das Foto nicht gleich verdecken');
    expect(tester.widget<TextField>(unterschrift).textInputAction,
        TextInputAction.newline);
  }, plattform: TargetPlatform.android);
}
