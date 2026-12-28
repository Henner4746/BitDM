// einst_gruppen_test.dart — die gruppierten Einstellungen: Uebersicht, Gruppen, Suche, und die
// Menues mit Zeichen.

import 'dart:math' as math;

import 'package:bitdm/texte/hilfe_suche.dart';
import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart' show liquidGlassId;
import 'package:bitdm/oberflaeche/glas_eigen.dart';
import 'package:bitdm/oberflaeche/glas_guete.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/oberflaeche/home.dart';
import 'package:bitdm/texte/n_einst.dart';
import 'package:bitdm/themen.dart' show EntschluesselnderText;
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:bitdm/oberflaeche/m3_teile.dart' show M3Zeile;
import 'package:bitdm/oberflaeche/retro_teile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';
import '../support/zeichen_finder.dart';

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
    await tester.tap(find.text('GET STARTED'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 600));
    await bisInDieChats(tester);
    await warte(tester);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
  }

  /// Startet am Rechner im Thema [thema]. "Glas" gibt es nur, wo es sich zeichnen laesst.
  Future<void> amRechner(
      WidgetTester tester, String thema, Size groesse, Future<void> Function() was) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    Glas.instanz = Glas();
    GlasGuete.nimm('');
    GlasGuete.stufe.value = GlasStufe.brechend;
    try {
      await tester.runAsync(() async {
        await EigeneGlasEbene.lade();
        await GlasSchriften.lade();
      });
      Glas.instanz.stand.value = const GlasStand(moeglich: true, eigen: true, buendig: true);
      await start(tester, groesse: groesse);
      await tester.runAsync(
          () => st.setzeEinstellungen(st.einstellungen.copyWith(thema: thema)));
      await warte(tester);
      await was();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    } finally {
      GlasGuete.halt();
      Glas.instanz = Glas();
      debugDefaultTargetPlatformOverride = null;
    }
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

  for (final ruhig in [false, true]) {
    testWidgets('FUENFMAL AUF DIE VERSION: sie entschluesselt sich neu${ruhig ? ', nicht bei wenig Bewegung' : ''}',
        (tester) async {
      if (ruhig) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      }
      await start(tester);
      await oeffneGruppe(tester, 'ueber');
      final zeile = find.textContaining('BitDM · ');
      final vorher = tester.getSize(zeile);
      for (var i = 0; i < 4; i++) {
        await tester.tap(zeile);
      }
      await tester.pump();
      expect(find.byType(EntschluesselnderText), findsNothing, reason: 'viermal ist Zufall');
      await tester.tap(zeile);
      await tester.pump();
      expect(find.byType(EntschluesselnderText), ruhig ? findsNothing : findsOneWidget);
      if (!ruhig) {
        expect(tester.getSize(find.byType(EntschluesselnderText)), vorher, reason: 'nichts springt');
      }
      // Der Effekt laeuft nach der Uhr und nicht nach dem Test.
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 1400)));
      await tester.pump();
      await tester.pump();
      expect(zeile, findsOneWidget);
    });
  }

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
    expect(find.text(textFuer('en', 'n_einst.sperreAus')), findsOneWidget);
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

    testWidgets('DREI WOERTER BEKOMMEN EINE ANTWORT, aber nur, wo sonst nichts stuende', (tester) async {
      await start(tester);
      for (final (wort, antwort) in [('soup', 'Mara is waiting'), ('42', 'The answer'), ('Meow', 'Encrypted')]) {
        await suche(tester, wort);
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('einst-nichts')), matching: find.textContaining(antwort)),
            findsOneWidget,
            reason: wort);
      }
      await suche(tester, 'soups');
      expect(find.textContaining('Mara'), findsNothing);
      await suche(tester, 'lock');
      expect(find.byKey(const ValueKey('einst-nichts')), findsNothing);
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

  // Im Browser gesehen (25.12.2026): beim Suchen rutschte das Feld unter jedem Buchstaben
  // nach unten, und jede Gruppe fing woanders an.
  for (final (wo, groesse, geraet) in const [
    ('AM HANDY', Size(411, 890), TargetPlatform.android),
    ('AM RECHNER', Size(1280, 860), TargetPlatform.linux),
  ]) {
    testWidgets('$wo STEHT ALLES OBEN: das Suchfeld bleibt beim Tippen, wo es ist',
        (tester) async {
      debugDefaultTargetPlatformOverride = geraet;
      try {
        await start(tester, groesse: groesse);
        double oben(Finder f) => tester.getTopLeft(f).dy;
        final feld = find.byKey(const ValueKey('einst-suche'));
        final vorher = oben(feld);
        for (final wort in ['p', 'password', 'gibt es nicht']) {
          await suche(tester, wort);
          expect(oben(feld), vorher, reason: wort);
        }
        await suche(tester, '');
        for (final g in ['chats', 'notfall', 'aussehen']) {
          await oeffneGruppe(tester, g);
          expect(oben(find.descendant(
                  // In "Retro" steht der Titel in der Leiste des Fensters.
                  of: inRetro ? find.byType(RetroTitelleiste) : find.byKey(ValueKey('einst-seite-$g')),
                  matching: find.text(textFuer('en', einstGruppen[g]!).toUpperCase()))),
              lessThan(80),
              reason: g);
          await zurUebersicht(tester);
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  // Im Browser gesehen (25.12.2026): Tab ging von der Sprache gleich zur Schriftgroesse.
  for (final thema in ['nocturne', liquidGlassId]) {
    testWidgets('MIT DER TASTATUR ZU DEN THEMEN, aus $thema', (tester) async {
      await amRechner(tester, thema, const Size(1280, 900), () async {
        await oeffneGruppe(tester, 'aussehen');
        bool amZiel() {
          final hier = FocusManager.instance.primaryFocus?.context;
          return hier != null &&
              hier.size!.width < 400 &&
              find
                      .descendant(
                          of: find.byElementPredicate((e) => e == hier),
                          matching: find.byKey(const ValueKey('thema-papier')))
                      .evaluate()
                      .length ==
                  1;
        }

        for (var i = 0; i < 60 && !amZiel(); i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
        }
        expect(amZiel(), isTrue, reason: 'Tab kommt nie bei "Papier" vorbei');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await warte(tester);
        expect(st.einstellungen.thema, 'papier');
      });
    });
  }

  for (final (thema, breite) in [
    ('nocturne', 1280.0), ('nocturne', 600.0), (liquidGlassId, 1280.0), (liquidGlassId, 600.0),
  ]) {
    testWidgets('TAB GEHT SCHICHT FUER SCHICHT, $thema, ${breite.round()} breit', (tester) async {
      await amRechner(tester, thema, Size(breite, 900), () async {
        // Links die Chatliste mit den drei Reitern; schmal nur die Reiter, ganz unten.
        final grenze = tester.getTopLeft(find.byKey(const ValueKey('einst-uebersicht'))).dx;
        bool daneben() {
          final r = FocusManager.instance.primaryFocus!.rect;
          return breite > 1000 ? r.center.dx < grenze : r.top > 800 && r.width < 250;
        }

        final folge = <String>[];
        bool? zuletzt;
        var wechsel = 0;
        for (var i = 0; i < 45; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final jetzt = daneben();
          if (zuletzt != null && jetzt != zuletzt) wechsel++;
          zuletzt = jetzt;
          folge.add('$jetzt ${FocusManager.instance.primaryFocus!.rect}');
        }
        expect(wechsel, inInclusiveRange(1, 4), reason: 'es springt:\n${folge.join('\n')}');
      });
    });
  }

  testWidgets('IN "GLAS" GEHT ES OHNE MAUS IN DIE GRUPPE UND ZURUECK AUF IHRE ZEILE', (tester) async {
    await amRechner(tester, liquidGlassId, const Size(1280, 900), () async {
      bool unter(String key) {
        var darin = false;
        FocusManager.instance.primaryFocus?.context
            ?.visitAncestorElements((e) => !(darin = e.widget.key == ValueKey(key)));
        return darin;
      }

      for (var i = 0; i < 60 && !unter('einst-privat'); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(unter('einst-privat'), isTrue, reason: 'Tab kommt nie bei der Gruppe vorbei');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await warte(tester);
      expect(unter('einst-seite-privat'), isTrue, reason: 'der Fokus steht nicht in der Gruppe');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(unter('einst-seite-privat'), isTrue, reason: 'Tab springt aus der Gruppe');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await warte(tester);
      expect(unter('einst-privat'), isTrue, reason: 'zurueck steht man woanders');
    });
  });

  testWidgets('WAS DIE SUCHE ANLEUCHTET, leuchtet beim naechsten Oeffnen von Hand nicht wieder',
      (tester) async {
    await start(tester);
    await suche(tester, 'BACKUP');
    await tester.tap(treffer('sicherung-sichern'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // Gleich wieder weg, bevor es fertig ist.
    await tester.binding.handlePopRoute();
    await warte(tester);
    await suche(tester, '');
    await oeffneGruppe(tester, 'sicherung');
    expect(find.byKey(const ValueKey('einst-ziel-sichern')), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('DER PANIK-MODUS IST SO BREIT WIE DIE KARTEN DARUNTER', (tester) async {
    await start(tester);
    await oeffneGruppe(tester, 'notfall');
    double breite(String text) {
      // Die Karte: das groesste Kaestchen um den Text, das noch in der Seite liegt.
      final karte = find.ancestor(of: find.text(text), matching: inMaterial ? find.byType(M3Zeile) : find.byType(Container));
      return karte.evaluate().map((e) => e.size!.width).where((b) => b < 400).reduce(math.max);
    }

    expect(breite('Panic mode'), breite('Panic word'));
  });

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
      expect(tester.getTopLeft(find.byKey(const ValueKey('einst-seite-konto'))).dy, lessThan(inMaterial || inRetro ? 65 : 10));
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
