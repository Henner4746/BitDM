// leere_chatliste_test.dart — Erste Schritte in der leeren Chatliste.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/home/einladen_blatt.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/woerter_probe_hilfe.dart';

class FunkAttrappe implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);
  @override
  Future<Rechtelage> fordereRechte() async => Rechtelage.erteilt;
  @override
  Future<void> oeffneEinstellungen() async {}
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

void main() {
  late AppState st;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Finder textEgalWie(String teil) => find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? '').toUpperCase().contains(teil.toUpperCase()));

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  /// Onboarding durchlaufen, dann alle Kontakte entfernen: leere Chatliste.
  Future<void> zurListe(WidgetTester tester, {bool leeren = true}) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await warte(tester, 600);
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 400));
    // In der breiten Ansicht steht das Wort auch ueber der Liste.
    await tester.tap(find.text('CHATS').last);
    await warte(tester);
    if (leeren) {
      for (final id in st.kontakte.map((k) => k.id).toList()) {
        await tester.runAsync(() => st.entferneKontakt(id));
      }
      await warte(tester);
    }
  }

  testWidgets('LEERE LISTE ZEIGT DIE KARTE MIT DREI SCHRITTEN UND DREI KNOEPFEN',
      (tester) async {
    await zurListe(tester);
    expect(find.byKey(const ValueKey('erste-schritte')), findsOneWidget);
    expect(textEgalWie('Wait for a yes'), findsOneWidget);
    expect(find.textContaining('accepts'), findsOneWidget,
        reason: 'es fehlt der Hinweis, dass der andere annehmen muss');
    expect(textEgalWie('Invite a friend'), findsOneWidget);
    expect(textEgalWie('Add a contact'), findsOneWidget);
    expect(textEgalWie('How it works'), findsOneWidget);
    expect(find.textContaining('12 words'), findsOneWidget);
  });

  testWidgets('MIT KONTAKT BLEIBT DIE KARTE WEG', (tester) async {
    await zurListe(tester, leeren: false);
    expect(find.byKey(const ValueKey('erste-schritte')), findsNothing);
  });

  testWidgets('NUR DIE NOTIZEN: die Karte bleibt', (tester) async {
    await zurListe(tester);
    await tester.runAsync(() => st.notizenOeffnen());
    await warte(tester);
    expect(st.aktiveKontakte.map((k) => st.istNotizen(k.id)), [true]);
    expect(find.byKey(const ValueKey('erste-schritte')), findsOneWidget,
        reason: 'eine Notiz an sich selbst ist noch kein Kontakt');
  });

  testWidgets('LEERER FILTER SAGT, WARUM NICHTS DASTEHT', (tester) async {
    await zurListe(tester, leeren: false);
    final ungelesen = find.text(textFuer('en', 'n_liste.leerUngelesen'));
    final gruppen = find.text(textFuer('en', 'n_liste.leerGruppen'));
    for (final k in st.aktiveKontakte) {
      await tester.runAsync(() => st.markiereGelesen(k.id));
    }
    await warte(tester);
    expect(ungelesen, findsNothing);
    expect(gruppen, findsNothing);

    await tester.tap(find.byKey(const ValueKey('filter-ungelesen')));
    await warte(tester);
    expect(ungelesen, findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('filter-gruppen')));
    await warte(tester);
    expect(ungelesen, findsNothing);
    expect(gruppen, findsOneWidget);

    await tester.runAsync(
        () => st.legeGruppeAn('Verein', [st.aktiveKontakte.first.id]));
    await warte(tester);
    expect(find.text('Verein'), findsWidgets);
    expect(gruppen, findsNothing, reason: 'jetzt gibt es eine');
  });

  testWidgets('SO FUNKTIONIERT ES OEFFNET EIN BLATT, VERSTANDEN SCHLIESST ES',
      (tester) async {
    await zurListe(tester);
    await tester.ensureVisible(textEgalWie('How it works'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(textEgalWie('How it works'));
    await warte(tester);
    expect(find.byKey(const ValueKey('so-funktioniert-es')), findsOneWidget);
    expect(find.textContaining('swap IDs'), findsOneWidget);
    await tester.ensureVisible(textEgalWie('Got it'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(textEgalWie('Got it'));
    await warte(tester);
    expect(find.byKey(const ValueKey('so-funktioniert-es')), findsNothing);
  });

  testWidgets('KONTAKT HINZUFUEGEN FUEHRT DORTHIN, FREUND EINLADEN LAEDT EIN',
      (tester) async {
    await zurListe(tester);
    await tester.ensureVisible(textEgalWie('Add a contact'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(textEgalWie('Add a contact'));
    await warte(tester);
    expect(find.byKey(const ValueKey('erste-schritte')), findsNothing);
    expect(textEgalWie('Send request'), findsWidgets);

    await tester.tap(find.text('‹').first, warnIfMissed: false);
    await warte(tester);
    await tester.ensureVisible(textEgalWie('Invite a friend'));
    await tester.pump(const Duration(milliseconds: 300));
    // Das Blatt mit QR-Code und Link geht gleich auf. Vorher landete man auf
    // "Meine ID" und musste denselben Knopf dort noch einmal suchen.
    final geteilt = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (c) async {
      if (c.method == 'teile') geteilt.add((c.arguments as Map)['text'] as String);
      return true;
    });
    await tester.tap(textEgalWie('Invite a friend'));
    await warte(tester);
    expect(find.byType(EinladenBlatt), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('einladen-teilen')));
    await warte(tester);
    await tester.tap(find.byKey(const ValueKey('einladen-teilen')));
    await warte(tester);
    expect(geteilt, hasLength(1));
    expect(geteilt.single, contains('https://bitdm.net/add#'));
    Navigator.of(tester.element(find.byType(EinladenBlatt))).pop();
    await warte(tester);
    expect(find.byKey(const ValueKey('erste-schritte')), findsOneWidget);
  });

  // Zweiertest der Web-Fassung am 21.12.2026: links ein Chat mit einer
  // ungelesenen Nachricht, rechts daneben "Noch keine Chats. Teile deine ID".
  testWidgets('BREITE ANSICHT: mit Chats steht rechts "Wähle links einen Chat", '
      'ohne Chats der Weg zum ersten', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      String en(String k) => textFuer('en', k, telefon: false);

      await zurListe(tester, leeren: false);
      expect(st.aktiveKontakte, isNotEmpty);
      expect(find.text(en('noChats')), findsNothing,
          reason: 'links stehen Chats, rechts steht, es gebe keine');
      expect(find.text(en('chooseChat')), findsOneWidget);

      for (final id in st.kontakte.map((k) => k.id).toList()) {
        await tester.runAsync(() => st.entferneKontakt(id));
      }
      await warte(tester);
      expect(find.text(en('chooseChat')), findsNothing);
      expect(find.text(en('noChats')), findsOneWidget);

      expect(textFuer('de', 'chooseChat'), 'Wähle links einen Chat.');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
