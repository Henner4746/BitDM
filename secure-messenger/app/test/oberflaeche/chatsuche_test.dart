// chatsuche_test.dart — die Suche ueber der Chatliste: Kontakte, Gruppen und
// Nachrichten (Paket "liste", 22.12.2026).
//
// ANLASS: die Suche fand nur Text in Nachrichten. Wer den Namen eines
// Kontakts tippte, las "Nichts gefunden".

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart' hide ConnectionState;
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';
import '../support/zeichen_finder.dart';

class FunkAttrappe implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

/// Merkt sich, zu welcher Nachricht gesprungen werden soll.
class SprungState extends AppState {
  SprungState(super.core);
  final spruenge = <(String, String)>[];

  @override
  Future<void> oeffneChatBeiNachricht(String chatId, String nachrichtId) {
    spruenge.add((chatId, nachrichtId));
    return super.oeffneChatBeiNachricht(chatId, nachrichtId);
  }
}

/// Antwortet auf eine Suche erst, wenn der Test es sagt.
class LangsamerKern extends FakeMessengerCore {
  final offen = <String, Completer<List<Message>>>{};

  @override
  Future<List<Message>> suche(String text, {String? contactId, int limit = 100}) =>
      (offen[text] = Completer<List<Message>>()).future;
}

void main() {
  late SprungState st;

  setUpAll(() async {
    for (final (familie, datei) in const [
      ('Doto', 'Doto.ttf'),
      ('Chivo Mono', 'ChivoMono.ttf'),
      ('BitDM Symbole', 'NotoSansSymbols2-BitDM.ttf'),
    ]) {
      final bytes = File('assets/fonts/$datei').readAsBytesSync();
      await (FontLoader(familie)
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    }
  });

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = SprungState(FakeMessengerCore())..funk = FunkAttrappe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Future<void> zurListe(WidgetTester tester) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('GET STARTED'));
    await tester.pump(const Duration(milliseconds: 600));
    await warte(tester, 600);
    await bisInDieChats(tester);
    await warte(tester);
  }

  final feld = find.byKey(const ValueKey('suchfeld'));
  final leeren = find.byKey(const ValueKey('suche-leeren'));
  Finder zeile(String id) => find.byKey(ValueKey('chat-$id'));

  Future<void> suche(WidgetTester tester, String text) async {
    await tester.enterText(feld, text);
    await warte(tester);
  }

  bool darfHeraus(WidgetTester tester) =>
      tester.widget<PopScope>(find.byKey(const Key('zurueckWaechter'))).canPop;

  testWidgets('EIN KONTAKT WIRD UNTER SEINEM NAMEN GEFUNDEN, UMLAUT ODER NICHT',
      (tester) async {
    await zurListe(tester);
    final a = st.aktiveKontakte[0].id, b = st.aktiveKontakte[1].id;
    await tester.runAsync(() => st.setzeSpitzname(b, 'Jörg Müller'));
    await warte(tester);
    for (final s in ['jörg', 'MUELLER', 'muller']) {
      await suche(tester, s);
      expect(zeile(b), findsOneWidget, reason: '"$s" findet Jörg Müller nicht');
      expect(zeile(a), findsNothing);
      expect(find.text('Nothing found'), findsNothing);
    }
    // Und nach dem Anfang der ID (die Demo-Adressen beginnen alle gleich).
    await suche(tester, a.substring(0, 14).toLowerCase());
    expect(zeile(a), findsOneWidget);
    expect(zeile(b), findsNothing);

    await tester.tap(zeile(a));
    await warte(tester);
    expect(st.offeneUnterhaltung, a);
    // Zurueck steht wieder die ganze Liste da, nicht die alte Suche.
    await tester.tap(zeichen('‹').first, warnIfMissed: false);
    await warte(tester);
    expect(zeile(a), findsOneWidget);
    expect(zeile(b), findsOneWidget);
  });

  testWidgets('GRUPPEN NACH NAMEN, AUCH AUS DEM ARCHIV, UND NACHRICHTEN DARUNTER',
      (tester) async {
    await zurListe(tester);
    final a = st.aktiveKontakte[0].id;
    late String g;
    await tester.runAsync(() async {
      g = await st.legeGruppeAn('Wandergruppe', [a]);
      await st.setzeOrdnung(g, archiviert: true);
      await st.senden(a, 'Kommst du mit wandern?');
    });
    await warte(tester);
    expect(zeile(g), findsNothing, reason: 'archiviert');

    await suche(tester, 'wander');
    expect(zeile(g), findsOneWidget);
    expect(find.text('CHATS'), findsWidgets);
    expect(find.text('MESSAGES'), findsOneWidget);
    expect(find.text('Kommst du mit wandern?'), findsOneWidget);
    await warte(tester, 2400);
  });

  testWidgets('EIN NACHRICHTENTREFFER OEFFNET DEN CHAT BEI DIESER NACHRICHT',
      (tester) async {
    await zurListe(tester);
    await suche(tester, 'file');
    final treffer = st.suchTreffer.single;
    await tester.tap(find.byKey(ValueKey('treffer-${treffer.chatId}-${treffer.id}')));
    await warte(tester);
    expect(st.spruenge, [(treffer.chatId, treffer.id)]);
    expect(st.offeneUnterhaltung, treffer.chatId);
    expect(st.suchText, isEmpty);
  });

  testWidgets('AM SCHREIBTISCH OEFFNET EIN DOPPELKLICK KEINEN FREMDEN CHAT',
      (tester) async {
    await zurListe(tester);
    // Der letzte in der Liste: unter seiner Trefferzeile laege in der ganzen
    // Liste ein anderer Chat.
    final b = st.aktiveKontakte.last.id;
    await tester.runAsync(() async {
      for (final k in st.offeneAnfragen) {
        await st.anfrageAblehnen(k.id);
      }
      await st.setzeSpitzname(b, 'Zacharias');
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.reset);
      await warte(tester);
      await suche(tester, 'zacharias');
      final stelle = tester.getCenter(zeile(b));
      await tester.tapAt(stelle);
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tapAt(stelle);
      await warte(tester);
      expect(st.offeneUnterhaltung, b);
      expect(st.suchText, 'zacharias');

      // Zurueck (und Esc) raeumt die Suche weg, der Chat bleibt offen.
      await tester.binding.handlePopRoute();
      await warte(tester);
      expect(st.suchText, isEmpty);
      expect(st.offeneUnterhaltung, b);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('SCHNELL GETIPPT: DIE AELTERE SUCHE UEBERSCHREIBT DIE NEUERE NICHT', () async {
    final kern = LangsamerKern();
    final s = AppState(kern);
    Message treffer(String id) => Message(
        id: id, chatId: 'x', senderId: 'x', text: id, isMine: false,
        timestamp: DateTime.utc(2026, 12, 22));
    final aeltere = s.suche('ha'), neuere = s.suche('hallo');
    kern.offen['hallo']!.complete([treffer('neu')]);
    await neuere;
    kern.offen['ha']!.complete([treffer('alt')]);
    await aeltere;
    expect(s.suchTreffer.single.id, 'neu');
    s.dispose();
  });

  testWidgets('KREUZ UND ZURUECK LEEREN DIE SUCHE, STATT DIE APP ZU BEENDEN',
      (tester) async {
    await zurListe(tester);
    expect(leeren, findsNothing);
    await suche(tester, 'xyz gibt es nicht');
    expect(find.text('Nothing found'), findsOneWidget);
    await tester.tap(leeren);
    await warte(tester);
    expect(find.text('Nothing found'), findsNothing);
    expect(tester.widget<TextField>(feld).controller!.text, isEmpty);
    expect(darfHeraus(tester), isTrue, reason: 'aus der Liste beendet Zurueck die App');

    await suche(tester, 'xyz');
    expect(darfHeraus(tester), isFalse);
    await tester.binding.handlePopRoute();
    await warte(tester);
    expect(st.suchText, isEmpty);

    // Dasselbe im Archiv.
    final a = st.aktiveKontakte[0].id;
    await tester.runAsync(() => st.setzeOrdnung(a, archiviert: true));
    await warte(tester);
    await tester.scrollUntilVisible(find.text(inMaterial ? 'Archived (1)' : 'ARCHIVED (1)'), 100,
        scrollable: inMaterial || inRetro
            ? find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first
            : find.byType(Scrollable).last);
    await tester.ensureVisible(find.text(inMaterial ? 'Archived (1)' : 'ARCHIVED (1)'));
    await tester.pump();
    await tester.tap(find.text(inMaterial ? 'Archived (1)' : 'ARCHIVED (1)'));
    await warte(tester);
    expect((inMaterial || inRetro ? find.text('ARCHIVED') : find.text('‹ Back to chats')), findsOneWidget);
    expect(darfHeraus(tester), isFalse);
    await tester.binding.handlePopRoute();
    await warte(tester);
    expect((inMaterial || inRetro ? find.text('ARCHIVED') : find.text('‹ Back to chats')), findsNothing);
  });

  for (final sprache in ['EN', 'DE']) {
    for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
      for (final schrift in const [1.0, 1.5, 2.0]) {
        testWidgets(
            'DIE TREFFER PASSEN: $sprache ${groesse.width.toInt()}x${groesse.height.toInt()} '
            'Schrift $schrift', (tester) async {
          await zurListe(tester);
          final a = st.aktiveKontakte[0].id;
          await tester.runAsync(() async {
            for (final k in st.offeneAnfragen) {
              await st.anfrageAblehnen(k.id);
            }
            await st.setzeSpitzname(a, 'Wanderfreundin Katharina Obermüller');
            final g = await st.legeGruppeAn('Wandergruppe Sächsische Schweiz 2026', [a]);
            await st.senden(g, 'Wandern am Samstag, Treffpunkt ist der Bahnhof in Pirna?');
            await st.legeVerteilerAn('Alle Wanderer aus dem ganzen Verein', [a]);
          });
          await warte(tester);
          if (sprache == 'DE') {
            await tester.tap(find.text('SETTINGS'));
            await warte(tester);
            await oeffneGruppe(tester, 'aussehen');
            await tester.tap(find.text('Deutsch'));
            await warte(tester);
            await zurUebersicht(tester);
            await tester.tap(find.text('CHATS').first, warnIfMissed: false);
            await warte(tester);
          }
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = groesse;
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await suche(tester, 'wander');
          final titel = sprache == 'DE' ? 'NACHRICHTEN' : 'MESSAGES';
          await tester.scrollUntilVisible(find.text(titel), 120,
              scrollable: find.descendant(
                  of: find.byType(ListView), matching: find.byType(Scrollable)).first);
          await warte(tester, 2400);
          final fehler = tester.takeException();
          expect(fehler, isNull,
              reason: fehler is FlutterError ? fehler.toStringDeep() : '$fehler');
        });
      }
    }
  }
}
