// einst_gruppen_test.dart — die gruppierten Einstellungen: Uebersicht, Gruppen, Suche, und die
// Menues mit Zeichen (Henrik, 25.12.2026: "dass du die Einstellungen gruppierst, dass man die
// einfacher findet").

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/home.dart';
import 'package:bitdm/texte/n_einst.dart';
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppState st;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore());
  });
  tearDown(() {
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
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 600));
    await woerterNotiert(tester);
    await warte(tester);
    await tester.tap(find.text('SKIP FOR NOW'));
    await warte(tester);
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await warte(tester);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
  }

  Future<void> suche(WidgetTester tester, String wort) async {
    await tester.enterText(find.byKey(const ValueKey('einst-suche')), wort);
    await warte(tester);
  }

  Finder treffer(String id) => find.byKey(ValueKey('einst-treffer-$id'));

  testWidgets('DIE UEBERSICHT PASST AUF ZWEI BILDSCHIRME und nennt jede Gruppe', (tester) async {
    await start(tester);
    for (final g in einstGruppen.keys) {
      expect(find.byKey(ValueKey('einst-$g')), findsOneWidget, reason: g);
    }
    for (final k in ['wallet-zeile', 'hilfe-zeile']) {
      expect(find.byKey(ValueKey(k)), findsOneWidget);
    }
    expect(find.text('Panic mode'), findsOneWidget, reason: 'im Notfall ohne Umweg');
    final rolle = tester.state<ScrollableState>(find
        .descendant(
            of: find.byKey(const ValueKey('einst-uebersicht')), matching: find.byType(Scrollable))
        .first);
    expect(rolle.position.maxScrollExtent, lessThan(890), reason: 'vorher waren es acht');
  });

  testWidgets('JEDE GRUPPE GEHT AUF, UND ZURUECK STEHT DIE UEBERSICHT, WO SIE WAR', (tester) async {
    await start(tester, groesse: const Size(411, 640));
    for (final MapEntry(key: g, value: titel) in einstGruppen.entries) {
      await oeffneGruppe(tester, g);
      expect(find.byKey(ValueKey('einst-seite-$g')), findsOneWidget, reason: g);
      expect(find.bySemanticsLabel(textFuer('en', titel)), findsWidgets, reason: g);
      expect(find.text('SETTINGS'), findsNothing, reason: 'die Reiter machen Platz');
      await tester.binding.handlePopRoute();
      await warte(tester);
      expect(find.byKey(const ValueKey('einst-uebersicht')), findsOneWidget, reason: g);
      expect(find.byKey(ValueKey('einst-$g')).hitTestable(), findsOneWidget, reason: '$g: gleiche Stelle');
    }
  });

  testWidgets('DER TEST DER VERBINDUNG FUEHRT DORTHIN ZURUECK, WO MAN HERKAM', (tester) async {
    await start(tester);
    await oeffneGruppe(tester, 'verbindung');
    await tester.tap(find.text('Check connection'));
    await warte(tester);
    expect(find.byKey(const ValueKey('einst-seite-verbindung')), findsNothing);
    await tester.binding.handlePopRoute();
    await warte(tester);
    expect(find.byKey(const ValueKey('einst-seite-verbindung')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await warte(tester);
    expect(find.byKey(const ValueKey('einst-uebersicht')), findsOneWidget);
  });

  testWidgets('DIE UEBERSICHT SAGT, WAS GERADE GILT', (tester) async {
    await start(tester);
    expect(find.text('Off. Anyone holding this device can read along.'), findsOneWidget);
    expect(find.textContaining('read receipts on'), findsOneWidget);
    await st.setzeEinstellungen(st.einstellungen.copyWith(readReceipts: false, tor: true));
    await warte(tester);
    expect(find.textContaining('read receipts off'), findsOneWidget);
    expect(find.textContaining('Tor on'), findsOneWidget);
  });

  testWidgets('OHNE SPERRE ERKLAERT DAS PANIK-WORT, WAS FEHLT, und fuehrt hin', (tester) async {
    await start(tester);
    await oeffneGruppe(tester, 'notfall');
    await tester.tap(find.byKey(const ValueKey('panikwort-braucht-sperre')));
    await warte(tester);
    expect(find.byKey(const ValueKey('einst-seite-sperre')), findsOneWidget);
  });

  group('SUCHE', () {
    for (final (wort, id) in const [
      ('password', 'sperre-methoden'),
      ('battery', 'meldungen-empfang'),
      ('dark', 'aussehen-thema'),
      ('BACKUP', 'sicherung-sichern'),
      ('photos', 'chats-bilder'),
      ('text size', 'aussehen-schrift'),
      ('size text', 'aussehen-schrift'),
      ('seed', 'konto-woerter'),
      ('ip address', 'verbindung-tor'),
      ('laptop', 'konto-geraete'),
      ('btc', 'wallet'),
    ]) {
      testWidgets('"$wort" findet $id', (tester) async {
        await start(tester);
        if (id == 'konto-geraete' && !st.hatGeraeteliste) return;
        await suche(tester, wort);
        expect(treffer(id), findsOneWidget);
      });
    }

    testWidgets('EIN TREFFER FUEHRT ZUR EINSTELLUNG und rollt sie ins Bild', (tester) async {
      await start(tester);
      tester.view.physicalSize = const Size(360, 560);
      await warte(tester);
      await suche(tester, 'code word');
      await tester.tap(treffer('notfall-fern'));
      await warte(tester);
      expect(find.byKey(const ValueKey('einst-seite-notfall')), findsOneWidget);
      expect(find.byKey(const ValueKey('einst-ziel-fern')), findsOneWidget);
      expect(find.text('Remote wipe').hitTestable(), findsOneWidget);
      // Das Leuchten hoert auf, und die Zeile ist wieder eine wie jede andere.
      await tester.pump(const Duration(seconds: 2));
      await st.setzeEinstellungen(st.einstellungen.copyWith(readReceipts: false));
      await warte(tester);
      expect(find.byKey(const ValueKey('einst-ziel-fern')), findsNothing);
      // Zurueck steht die Suche noch da.
      await tester.binding.handlePopRoute();
      await warte(tester);
      expect(treffer('notfall-fern'), findsOneWidget);
    });

    testWidgets('AUCH DIE HILFE WIRD GEFUNDEN, und die Antwort steht schon offen', (tester) async {
      await start(tester);
      await suche(tester, 'updates');
      await tester.tap(treffer('hilfe-updates'));
      await warte(tester);
      expect(find.byKey(const ValueKey('hilfe-updates-antwort')), findsOneWidget);
    });

    testWidgets('NICHTS GEFUNDEN SAGT ES, und Leeren bringt die Uebersicht zurueck', (tester) async {
      await start(tester);
      await suche(tester, 'xyzzy');
      expect(find.byKey(const ValueKey('einst-nichts')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('einst-suche-leeren')));
      await warte(tester);
      expect(find.byKey(const ValueKey('einst-konto')), findsOneWidget);
    });

    test('Umlaute gehen getippt und ausgeschrieben, Satzzeichen zaehlen nicht', () {
      expect(einstSuchform('Löschen'), einstSuchform('loeschen'));
      expect(einstSuchform('Schriftgröße'), 'schriftgroesse');
      expect(einstSuchform('Tipp-Anzeige'), 'tipp anzeige');
    });

    test('jede Einstellung hat in beiden Sprachen andere Woerter', () {
      Set<String> worte(String s) =>
          {for (final k in texteNEinst[s]!.keys) if (k.startsWith('n_einst.w_')) k};
      expect(worte('de'), worte('en'));
      expect(worte('de').length, greaterThan(30));
      for (final s in ['de', 'en']) {
        expect(texteNEinst[s]!.values.where((v) => v.trim().isEmpty), isEmpty);
      }
    });
  });

  // Nichts laeuft ueber: kleinstes Telefon, sehr grosse Schrift, beide Sprachen, zwei Themen.
  for (final sprache in ['en', 'de']) {
    for (final thema in ['nocturne', 'liquidGlass']) {
      testWidgets('KLEINES TELEFON, GROSSE SCHRIFT: $sprache, $thema', (tester) async {
        await start(tester);
        await st.setzeEinstellungen(st.einstellungen
            .copyWith(sprache: sprache, thema: thema, schriftGroesse: 'sehrgross'));
        await warte(tester);
        tester.view.physicalSize = const Size(320, 568);
        tester.platformDispatcher.textScaleFactorTestValue = 1.4;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await warte(tester);
        expect(tester.takeException(), isNull);
        for (final g in einstGruppen.keys) {
          await oeffneGruppe(tester, g);
          expect(tester.takeException(), isNull, reason: g);
          await tester.binding.handlePopRoute();
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
        }
        await suche(tester, 'tor');
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('AM RECHNER STEHT ALLES OBEN: kurze Gruppe, und das Suchfeld springt nicht',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await start(tester, groesse: const Size(1200, 800));
      final feld = find.byKey(const ValueKey('einst-suche'));
      final vorher = tester.getTopLeft(feld);
      await suche(tester, 'backup');
      expect(treffer('sicherung-sichern'), findsOneWidget);
      expect(tester.getTopLeft(feld), vorher);
      // Escape raeumt erst die Suche weg, dann verlaesst es die Seite.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await warte(tester);
      expect(find.byKey(const ValueKey('einst-konto')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('einst-konto')));
      await warte(tester);
      expect(tester.getTopLeft(find.byKey(const ValueKey('einst-seite-konto'))).dy, lessThan(10));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('MIT DER TASTATUR in eine Gruppe und zurueck auf ihre Zeile', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    bool unter(String k) {
      var da = false;
      primaryFocus?.context?.visitAncestorElements((e) => !(da = e.widget.key == ValueKey(k)));
      return da;
    }

    try {
      await start(tester, groesse: const Size(1200, 800));
      for (var i = 0; i < 40 && !unter('einst-privat'); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(unter('einst-privat'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await warte(tester);
      expect(unter('einst-seite-privat'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(unter('einst-seite-privat'), isTrue, reason: 'Tab geht in der Gruppe weiter');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await warte(tester);
      expect(unter('einst-privat'), isTrue);
      // Mit der Maus bleibt der Fokus, wo er war: nichts leuchtet auf.
      await tester.tap(find.byKey(const ValueKey('einst-notfall')));
      await warte(tester);
      expect(unter('einst-seite-notfall'), isFalse);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('AM RECHNER BLEIBT LINKS DIE CHATLISTE STEHEN', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await start(tester, groesse: const Size(1200, 800));
      await oeffneGruppe(tester, 'privat');
      expect(find.byKey(const ValueKey('einst-seite-privat')), findsOneWidget);
      expect(find.text('SETTINGS'), findsOneWidget, reason: 'die Reiter links');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await warte(tester);
      expect(find.byKey(const ValueKey('einst-uebersicht')), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
