// n_bedienung_anfragen_test.dart — eigene offene Anfragen in der Chatliste
// (22.12.2026): unter den Chats statt darueber, ab dreien in einer Zeile.
//
// Anfragen von ANDEREN bleiben oben: da ist etwas zu tun.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/verlauf_hilfe.dart';
import '../support/zeichen_finder.dart';

class _Kern extends FakeMessengerCore {
  final List<Contact> offen = [];

  static String id(int i) => '${'abcdefghijklmnopqrstuvwxyz234567'[i]}bcdefghijklmnopqrstuvwxyz0123456789';

  void frage(int n) => offen
    ..clear()
    ..addAll([
      for (var i = 0; i < n; i++)
        Contact(
            id: id(i),
            displayName: 'Wartet $i',
            addedAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
            state: ContactState.outgoingPending),
    ]);

  @override
  Future<List<Contact>> getContacts() async => [...await super.getContacts(), ...offen];
}

void main() {
  late _Kern kern;
  late AppState st;

  setUpAll(ladeEchteSchriften);
  setUp(() {
    meldeFensterkanal();
    kern = _Kern()..simulateExistingIdentity = true;
    st = AppState(kern)..funk = FunkAttrappe();
  });
  tearDown(() {
    raeumeFensterkanal();
    st.dispose();
  });

  final sammel = find.byKey(const ValueKey('eigene-anfragen'));
  Finder eigene(int i) => find.byKey(ValueKey('eigene-anfrage-${_Kern.id(i)}'));

  Future<void> starte(WidgetTester tester, int n,
      {Size groesse = const Size(411, 1400), double schrift = 1, String sprache = 'de'}) async {
    stelleGroesse(tester, groesse, schrift: schrift);
    kern.frage(n);
    await tester.runAsync(() async {
      await st.boot();
      await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache));
    });
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    // Die fremde Anfrage kommt beim Entwurfskern kurz nach dem Verbinden.
    await tester.pump(const Duration(seconds: 1));
    await warte(tester);
    expect(st.offeneAnfragen, isNotEmpty);
    expect(st.eigeneAnfragen, hasLength(n));
  }

  double oben(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

  testWidgets('ZWEI: einzeln, und unter den Chats; die fremde Anfrage bleibt oben',
      (tester) async {
    await starte(tester, 2);
    expect(sammel, findsNothing);
    final chat = find.byKey(ValueKey(
        'chat-${st.aktiveKontakte.lastWhere((k) => !st.istNotizen(k.id)).id}'));
    expect(chat, findsOneWidget);
    expect(oben(tester, eigene(0)), greaterThan(oben(tester, chat)),
        reason: 'die eigenen Anfragen draengen die Chats nach unten');
    expect(eigene(1), findsOneWidget);
    expect(oben(tester, zeileMit(inMaterial ? 'Notiz an mich' : '+ Notiz an mich')), greaterThan(oben(tester, eigene(1))));
    expect(oben(tester, zeileMit('ANNEHMEN')), lessThan(oben(tester, chat)),
        reason: 'hier ist etwas zu tun');
  });

  testWidgets('AB DREI: eine Zeile, die sich aufklappen laesst', (tester) async {
    final griff = tester.ensureSemantics();
    await starte(tester, 4);
    expect(eigene(0), findsNothing);
    expect(find.text('4 offene Anfragen'), findsOneWidget);
    expect(
        tester.getSemantics(sammel),
        isSemantics(
            label: '4 offene Anfragen, Hier hat noch niemand geantwortet.',
            isButton: true,
            hasTapAction: true,
            hasExpandedState: true,
            isExpanded: false));
    await tester.tap(sammel);
    await warte(tester);
    for (var i = 0; i < 4; i++) {
      expect(eigene(i), findsOneWidget);
    }
    expect(tester.getSemantics(sammel), isSemantics(isExpanded: true, hasExpandedState: true));
    // Dahinter steckt dasselbe Blatt wie immer, mit "Zurückziehen".
    await tester.tap(eigene(3));
    await warte(tester, 600);
    expect(find.byKey(const ValueKey('anfrage-blatt')), findsOneWidget);
    await tester.tapAt(const Offset(200, 20));
    await warte(tester, 600);

    // Werden es weniger, stehen sie wieder einzeln da.
    kern.frage(2);
    await tester.runAsync(() => st.setzeSpitzname(st.aktiveKontakte.first.id, 'Max'));
    await warte(tester);
    expect(sammel, findsNothing);
    expect(eigene(1), findsOneWidget);
    griff.dispose();
  });

  testWidgets('FILTER, ARCHIV, SUCHE', (tester) async {
    await starte(tester, 3);
    for (final f in ['ungelesen', 'gruppen']) {
      await tester.tap(find.byKey(ValueKey('filter-$f')));
      await warte(tester);
      expect(sammel, findsNothing, reason: 'eine offene Anfrage ist nicht "$f"');
    }
    await tester.tap(find.byKey(const ValueKey('filter-alle')));
    await warte(tester);
    expect(sammel, findsOneWidget);

    // Gesucht wird jemand Bestimmtes: einzeln, ohne die Sammelzeile.
    await tester.enterText(find.byType(TextField).first, 'Wartet 1');
    await warte(tester);
    await tester.pump(const Duration(seconds: 1));
    await warte(tester);
    expect(eigene(1), findsOneWidget);
    expect(eigene(0), findsNothing);
    expect(sammel, findsNothing);
    await tester.enterText(find.byType(TextField).first, '');
    await warte(tester);

    // Im Archiv steht nur, was hineingelegt wurde.
    final id = st.aktiveKontakte.first.id;
    await tester.runAsync(() => st.setzeOrdnung(id, archiviert: true));
    await warte(tester);
    await tester.tap(zeileMit('ARCHIV (1)'));
    await warte(tester);
    expect(find.byKey(ValueKey('chat-$id')), findsOneWidget);
    expect(sammel, findsNothing);
    await tester.pump(const Duration(seconds: 1));
  });

  for (final (groesse, schrift, sprache) in [
    (const Size(360, 640), 1.0, 'en'),
    (const Size(360, 640), 2.0, 'de'),
    (const Size(800, 360), 1.5, 'de'),
    (const Size(1280, 800), 1.0, 'en'),
  ]) {
    testWidgets('OHNE UEBERLAUF: $groesse, Schrift $schrift, $sprache', (tester) async {
      await starte(tester, 3, groesse: groesse, schrift: schrift, sprache: sprache);
      await tester.scrollUntilVisible(sammel, 120,
          scrollable: find
              .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
              .first);
      await warte(tester);
      expect(tester.getSize(sammel).height, greaterThanOrEqualTo(48));
      await tester.tap(sammel);
      await warte(tester);
      expect(tester.takeException(), isNull);
      expect(eigene(0), findsOneWidget);
    });
  }
}
