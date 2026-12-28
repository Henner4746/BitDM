// mehr_dazu_test.dart — das Fragezeichen im Kopf einer Seite und "Mehr dazu" in einem Fenster.
//
// Sie oeffnen die Hilfe genau bei einer Antwort, aufgeklappt und im Bild, und Zurueck fuehrt
// dorthin, wo man war.
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/home.dart';
import 'package:bitdm/texte/hilfe.dart';
import 'package:bitdm/texte/hilfe_worte.dart';
import 'package:bitdm/oberflaeche/m3_teile.dart' show M3Schalter;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';
import '../support/zeichen_finder.dart' as bedien;

void main() {
  late AppState st;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore());
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> start(WidgetTester tester, {Size groesse = const Size(411, 890)}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = groesse;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await tester.tap(find.text('GET STARTED'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 600));
    await bisInDieChats(tester);
    await warte(tester);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
  }

  Finder frage(String n) => find.text(textFuer('en', 'hilfe.$n.frage'));
  Finder antwort(String n) => find.byKey(ValueKey('hilfe-$n-antwort'));
  Finder zeichen(String n) => find.byKey(ValueKey('mehr-dazu-$n'));

  // Aus dem Quelltext gelesen, damit keins vergessen wird.
  final ziele = {
    ...mehrDazuSeiten.values,
    for (final f in [
      ...Directory('lib/oberflaeche').listSync(recursive: true).whereType<File>(),
      File('lib/geraete_seite.dart'),
    ])
      if (f.path.endsWith('.dart'))
        for (final m in RegExp(r"(?:_mehrDazu(?:ImFenster)?|\bm)\((?:\w+, )?'(\w+)'\)")
            .allMatches(f.readAsStringSync()))
          m[1]!,
  };

  test('JEDES "MEHR DAZU" ZEIGT AUF EINE ANTWORT, DIE ES GIBT', () {
    final alle = {...hilfeFragen, ...hilfeVersteckt, ...hilfeNurSuche};
    expect(ziele, containsAll(['fern', 'panik', 'gruppe', 'mehrere', 'wallet', 'schloss']));
    for (final n in ziele) {
      expect(alle, contains(n), reason: n);
      for (final sprache in ['en', 'de']) {
        expect(textFuer(sprache, 'hilfe.$n.frage'), isNot('hilfe.$n.frage'));
        expect(textFuer(sprache, 'hilfe.$n.antwort'), isNot('hilfe.$n.antwort'));
      }
    }
  });

  test('jede Antwort, die nur die Suche findet, hat Alltagswoerter', () {
    for (final sprache in ['en', 'de']) {
      for (final n in [...hilfeFragen, ...hilfeVersteckt, ...hilfeNurSuche]) {
        expect(hilfeWorte[sprache]![n], isNotNull, reason: '$sprache/$n');
      }
    }
  });

  test('die Hilfe nennt den Knopf der Startseite, wie er heisst', () {
    for (final sprache in ['en', 'de']) {
      for (final n in ['verloren', 'wechsel']) {
        final a = textFuer(sprache, 'hilfe.$n.antwort');
        expect(a, contains(strings[sprache]!['restoreLink']!));
        expect(a, isNot(contains('{')));
      }
    }
  });

  testWidgets('VON JEDER SEITE DER EINSTELLUNGEN ZUR ANTWORT, OFFEN UND IM BILD, UND ZURUECK',
      (tester) async {
    await start(tester);
    for (final MapEntry(key: gruppe, value: n) in mehrDazuSeiten.entries) {
      await oeffneGruppe(tester, gruppe);
      await warte(tester);
      expect(zeichen(n), findsOneWidget, reason: gruppe);
      await tester.tap(zeichen(n));
      await warte(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(antwort(n), findsOneWidget, reason: '$gruppe: die Antwort ist zu');
      // Zuoberst, auch wenn sie sonst weiter unten steht, und nur einmal.
      expect(frage(n), findsOneWidget);
      final oben = tester.getTopLeft(frage(n)).dy;
      expect(oben, inInclusiveRange(0, 200), reason: '$gruppe: die Frage steht nicht im Bild');
      await tester.tap(bedien.zeichen('‹'));
      await warte(tester);
      expect(find.byKey(ValueKey('einst-seite-$gruppe')), findsOneWidget,
          reason: 'Zurueck fuehrte nicht nach $gruppe');
      await tester.tap(bedien.zeichen('‹'));
      await warte(tester);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('VON "KONTAKT HINZUFUEGEN" UND ZURUECK, das Getippte steht noch da', (tester) async {
    await start(tester);
    await tester.tap(find.text('CHATS'));
    await warte(tester);
    await tester.tap(bedien.zeichen('+'));
    await warte(tester);
    await tester.enterText(find.byType(TextField).first, 'abcd');
    await warte(tester);
    await tester.tap(zeichen('finden'));
    await warte(tester);
    expect(antwort('finden'), findsOneWidget);
    await tester.tap(bedien.zeichen('‹'));
    await warte(tester);
    expect(find.text('ADD CONTACT'), findsOneWidget);
    expect(find.text('abcd'), findsOneWidget);
  });

  testWidgets('IN EINEM FENSTER LEGT SICH DIE HILFE DARUEBER, und danach ist alles noch da',
      (tester) async {
    await start(tester);
    await oeffneGruppe(tester, 'notfall');
    await warte(tester);
    final knopf = find.text('SET UP');
    await tester.ensureVisible(knopf);
    await tester.tap(knopf);
    await warte(tester);
    expect(find.byKey(const ValueKey('fern-einrichten')), findsOneWidget);
    // Die Bedingung steht im Fenster, nicht nur in der Hilfe.
    expect(find.text(textFuer('en', 'n_notfall.fernGrenze')), findsOneWidget);
    // In "Material" ist es der gezeichnete Schalter, und die ganze Zeile nimmt den Tipp.
    final schalter = bedien.inMaterial ? find.byType(M3Schalter) : find.byType(Switch);
    await tester.tap(schalter);
    await warte(tester);
    await tester.ensureVisible(zeichen('fern'));
    await tester.tap(zeichen('fern'));
    await warte(tester);
    expect(find.byKey(const ValueKey('hilfe-fenster')), findsOneWidget);
    expect(antwort('fern'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await warte(tester);
    expect(find.byKey(const ValueKey('hilfe-fenster')), findsNothing);
    expect(find.byKey(const ValueKey('fern-einrichten')), findsOneWidget);
    expect(
        bedien.inMaterial
            ? tester.widget<M3Schalter>(schalter).an
            : tester.widget<Switch>(schalter).value,
        isTrue);
  });

  testWidgets('DIE VORLESEFUNKTION HOERT, WORUM ES GEHT', (tester) async {
    final semantik = tester.ensureSemantics();
    await start(tester);
    await oeffneGruppe(tester, 'sicherung');
    await warte(tester);
    expect(
        find.bySemanticsLabel('${textFuer('en', 'hilfe.mehr')}: '
            '${textFuer('en', 'hilfe.sicherung.frage')}'),
        findsOneWidget);
    semantik.dispose();
  });

  testWidgets('AM PC MIT TAB UND EINGABE', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await start(tester, groesse: const Size(1280, 900));
      await oeffneGruppe(tester, 'sicherung');
      await warte(tester);
      bool drauf() {
        final c = FocusManager.instance.primaryFocus?.context;
        var ja = false;
        c?.visitAncestorElements((e) {
          ja = e.widget.key == const ValueKey('mehr-dazu-sicherung');
          return !ja;
        });
        return ja;
      }

      for (var i = 0; i < 40 && !drauf(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(drauf(), isTrue, reason: 'mit Tab nicht zu erreichen');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await warte(tester);
      expect(antwort('sicherung'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await warte(tester);
      expect(find.byKey(const ValueKey('einst-seite-sicherung')), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('NIE AM SPERRBILDSCHIRM', () {
    for (final p in ['lib/oberflaeche/home/sperre.dart', 'lib/oberflaeche/home/alte_daten.dart']) {
      expect(File(p).readAsStringSync(), isNot(contains('_mehrDazu')), reason: p);
    }
  });
}
