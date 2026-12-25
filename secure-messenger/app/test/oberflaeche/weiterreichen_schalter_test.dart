// weiterreichen_schalter_test.dart — der Schalter "Fuer andere weiterreichen"
// und die Frage, die ihn einmal anbietet.
//
// AB WERK AUS, und erst zu sehen, wenn Bluetooth an ist. Der Text sagt, was es
// kostet, und verspricht keine Reichweite: wie weit ein Handy funkt und ob ein
// passendes vorbeikommt, weiss die App nicht.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/models.dart' show AppPreferences;
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart' show liquidGlassId;
import 'package:bitdm/oberflaeche/apple_teile.dart' show AppleKapsel;
import 'package:bitdm/oberflaeche/glas_eigen.dart';
import 'package:bitdm/oberflaeche/glas_guete.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart'
    show Container, FocusManager, Offset, Scrollable, ScrollableState, Size, SizedBox;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

class FunkMitZustand implements Nahfunk {
  FunkMitZustand(this.z);
  Funkzustand z;
  @override
  Future<Funkzustand> zustand() async => z;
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

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  String en(String k) => strings['en']![k]!;

  /// In die Einstellungen, mit einem Telefon, das [z] meldet.
  Future<void> einstellungenMit(WidgetTester tester, Funkzustand z) async {
    st = AppState(FakeMessengerCore())..funk = FunkMitZustand(z);
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 600));
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    // Seit 23.11.2026 fragt die App, bevor es ohne Schutz weitergeht (SEC-H1).
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SETTINGS'));
    await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 400));
    await oeffneGruppe(tester, 'verbindung');
    // Unter dem Block steht der Link zur Anleitung; ist er zu sehen, ist der
    // Block gebaut.
    await tester
        .ensureVisible(find.text(en('nearGuideLink').toUpperCase()));
    await tester.pump(const Duration(milliseconds: 200));
  }

  const kann = Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> tippe(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text(text));
    await warte(tester);
  }

  testWidgets('erst mit Bluetooth zu sehen, ab Werk aus, ein Tipp schaltet ihn',
      (tester) async {
    await einstellungenMit(tester, kann);
    expect(st.einstellungen.weiterreichen, isFalse);
    expect(find.text(en('nearOthers')), findsNothing);

    await tippe(tester, en('nearbyUse'));
    await tester.tap(find.byKey(const ValueKey('weiter-nein')));
    await warte(tester);
    expect(st.einstellungen.naheAn, isTrue);
    expect(find.text(en('nearOthers')), findsOneWidget);
    expect(find.text(en('nearOthersCost')), findsNothing,
        reason: 'was es kostet, steht da, sobald es an ist');
    expect(st.einstellungen.weiterreichen, isFalse,
        reason: 'Bluetooth einzuschalten heisst nicht, fuer andere zu tragen');

    await tippe(tester, en('nearOthers'));
    expect(st.einstellungen.weiterreichen, isTrue);
    expect(find.text(en('nearOthersCost')), findsOneWidget);

    await tippe(tester, en('nearOthers'));
    expect(st.einstellungen.weiterreichen, isFalse);
  });

  // ─────────────────────────────────────────────────── Die Frage, einmal

  final frage = find.byKey(const ValueKey('weiter-frage'));
  final ja = find.byKey(const ValueKey('weiter-ja'));
  final nein = find.byKey(const ValueKey('weiter-nein'));

  /// Ein Handy, auf dem BitDM schon eingerichtet ist, mit [e] gespeichert.
  Future<FunkMitZustand> eingerichtet(WidgetTester tester,
      {AppPreferences Function(AppPreferences)? e,
      Funkzustand z = kann}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 915);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final funk = FunkMitZustand(z);
    st = AppState(FakeMessengerCore()..simulateExistingIdentity = true)..funk = funk;
    await tester.runAsync(() async {
      await st.boot();
      final v = st.einstellungen.copyWith(sprache: 'en');
      await st.setzeEinstellungen(e == null ? v : e(v));
    });
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    return funk;
  }

  Future<void> reiter(WidgetTester tester, String name) async {
    // In einer Gruppe der Einstellungen stehen die Reiter nicht: erst zurueck.
    if (find.text(name).evaluate().isEmpty) {
      await tester.binding.handlePopRoute();
      await warte(tester);
    }
    await tester.tap(find.text(name).last);
    await warte(tester);
  }

  /// Rollt wie ein Finger, bis der Bluetooth-Schalter in der Mitte steht.
  Future<void> zumFunk(WidgetTester tester, {String sprache = 'en'}) async {
    if (find.byKey(const ValueKey('einst-verbindung')).evaluate().isNotEmpty) {
      await oeffneGruppe(tester, 'verbindung');
    }
    final ziel = find.text(strings[sprache]!['nearbyUse']!);
    final liste = find
        .ancestor(of: ziel, matching: find.byType(Scrollable))
        .first;
    final hoehe = tester.getSize(liste).height;
    for (var i = 0; i < 60; i++) {
      final y = tester.getCenter(ziel).dy - tester.getTopLeft(liste).dy;
      if (y > hoehe * .3 && y < hoehe * .7) break;
      final weg = (y - hoehe / 2).clamp(-hoehe * .6, hoehe * .6);
      tester.state<ScrollableState>(liste).position.moveTo(
          tester.state<ScrollableState>(liste).position.pixels + weg);
      await tester.pump(const Duration(milliseconds: 50));
    }
    // Ein echter kleiner Wisch: erst danach steht die Seite wieder still.
    await tester.drag(liste, const Offset(0, -30));
    await warte(tester);
  }

  testWidgets('BEIM ERSTEN EINSCHALTEN wird gefragt, beide Antworten sind gleich, '
      'Ja schaltet ein, und danach fragt niemand mehr', (tester) async {
    await einstellungenMit(tester, kann);
    expect(frage, findsNothing);
    await tippe(tester, en('nearbyUse'));

    expect(frage, findsOneWidget);
    expect(st.einstellungen.naheAn, isTrue, reason: 'Bluetooth ist schon an');
    expect(st.einstellungen.weiterreichen, isFalse, reason: 'nichts vorweggenommen');
    expect(st.einstellungen.weiterGefragt, isFalse);
    expect(tester.getSize(ja), tester.getSize(nein));
    expect(tester.getSize(ja).height, greaterThanOrEqualTo(40));
    final fokus = FocusManager.instance.primaryFocus?.context;
    for (final k in [ja, nein]) {
      expect(find.descendant(of: k, matching: find.byWidget(fokus?.widget ?? const SizedBox())),
          findsNothing,
          reason: 'keine Antwort ist vorausgewaehlt');
    }

    await tester.tap(ja);
    await warte(tester);
    expect(frage, findsNothing);
    expect(st.einstellungen.weiterreichen, isTrue);
    expect(st.einstellungen.weiterGefragt, isTrue);
    expect(find.text(en('nearOthers')), findsOneWidget);

    // Umstellen geht jederzeit, und Bluetooth aus und an fragt nicht noch einmal.
    await tippe(tester, en('nearOthers'));
    expect(st.einstellungen.weiterreichen, isFalse);
    await tippe(tester, en('nearbyUse'));
    await tippe(tester, en('nearbyUse'));
    expect(st.einstellungen.naheAn, isTrue);
    expect(frage, findsNothing);
  });

  for (final (wie, schliesse) in <(String, Future<void> Function(WidgetTester))>[
    ('Nein', (t) => t.tap(nein)),
    ('daneben tippen', (t) => t.tapAt(const Offset(20, 20))),
    ('Zurueck', (t) => t.binding.handlePopRoute()),
  ]) {
    testWidgets('$wie HEISST NEIN, und zwar ein fuer alle Mal', (tester) async {
      await eingerichtet(tester);
      await reiter(tester, 'SETTINGS');
      await zumFunk(tester);
      expect(frage, findsNothing, reason: 'Bluetooth ist noch aus');
      await tippe(tester, en('nearbyUse'));
      expect(frage, findsOneWidget);
      await schliesse(tester);
      await warte(tester);
      expect(frage, findsNothing);
      expect(st.einstellungen.naheAn, isTrue, reason: 'Bluetooth bleibt an');
      expect(st.einstellungen.weiterreichen, isFalse);
      expect(st.einstellungen.weiterGefragt, isTrue);

      await reiter(tester, 'CHATS');
      await reiter(tester, 'SETTINGS');
      await zumFunk(tester);
      expect(frage, findsNothing);
    });
  }

  testWidgets('WER BLUETOOTH SCHON AN HATTE, wird erst bei "In der Naehe" gefragt',
      (tester) async {
    await eingerichtet(tester, e: (v) => v.copyWith(naheAn: true));
    expect(frage, findsNothing, reason: 'nicht in der Chatliste');
    await reiter(tester, 'SETTINGS');
    expect(frage, findsNothing, reason: 'nicht oben in den Einstellungen');
    await zumFunk(tester);
    expect(frage, findsOneWidget);
    await tester.tap(ja);
    await warte(tester);
    expect(st.einstellungen.weiterreichen, isTrue);

    await reiter(tester, 'CHATS');
    await reiter(tester, 'SETTINGS');
    await zumFunk(tester);
    expect(frage, findsNothing);
  });

  testWidgets('GEHT DER FUNK GERADE NICHT, wartet die Frage', (tester) async {
    const aus = Funkzustand(
        zuAlt: false, vorhanden: true, an: false, rechte: true, jeWerbung: 20);
    final funk = await eingerichtet(tester, e: (v) => v.copyWith(naheAn: true), z: aus);
    await reiter(tester, 'SETTINGS');
    await zumFunk(tester);
    expect(find.text(en('nearbyBtOff')), findsOneWidget, reason: 'GEGENPROBE');
    expect(frage, findsNothing);
    expect(st.einstellungen.weiterGefragt, isFalse);

    funk.z = kann;
    await reiter(tester, 'CHATS');
    await reiter(tester, 'SETTINGS');
    await zumFunk(tester);
    expect(frage, findsOneWidget);
    await tester.tap(nein);
    await warte(tester);
  });

  testWidgets('WER SCHON GEWAEHLT HAT, wird nicht gefragt', (tester) async {
    await eingerichtet(tester,
        e: (v) => v.copyWith(naheAn: true, weiterreichen: true));
    await reiter(tester, 'SETTINGS');
    await zumFunk(tester);
    expect(frage, findsNothing);
    // Von Hand ausgeschaltet ist auch eine Antwort.
    await tippe(tester, en('nearOthers'));
    expect(st.einstellungen.weiterreichen, isFalse);
    await zumFunk(tester);
    expect(frage, findsNothing);
  });

  testWidgets('SPERRT SICH BitDM, WAEHREND DIE FRAGE OFFEN IST, ist das keine '
      'Antwort', (tester) async {
    await eingerichtet(tester, e: (v) => v.copyWith(naheAn: true));
    await reiter(tester, 'SETTINGS');
    await zumFunk(tester);
    expect(frage, findsOneWidget);

    st
      ..gesperrt = true
      ..notifyListeners(); // ignore: invalid_use_of_protected_member
    await warte(tester);
    expect(frage, findsNothing, reason: 'nichts bleibt ueber dem Sperrbildschirm');
    st
      ..gesperrt = false
      ..notifyListeners(); // ignore: invalid_use_of_protected_member
    await warte(tester);
    expect(st.einstellungen.weiterGefragt, isFalse);
    expect(st.einstellungen.weiterreichen, isFalse);

    // Nach dem Entsperren steht "In der Naehe" noch da, also kommt sie wieder.
    await zumFunk(tester);
    expect(frage, findsOneWidget);
    await tester.tap(nein);
    await warte(tester);
  });

  for (final glas in [false, true]) {
    for (final sprache in ['de', 'en']) {
      for (final (groesse, schrift) in const [
        (Size(412, 915), 1.0),
        (Size(320, 568), 2.0),
        (Size(915, 412), 1.3),
      ]) {
        testWidgets(
            'SIE PASST: ${glas ? 'Glas' : 'normal'}, $sprache, $groesse, Schrift $schrift',
            (tester) async {
          Glas.instanz = Glas();
          GlasGuete.nimm('');
          addTearDown(() {
            GlasGuete.halt();
            Glas.instanz = Glas();
          });
          if (glas) {
            Glas.instanz.stand.value = const GlasStand(
                moeglich: true, eigen: true, hand: true, systemDeckt: true, buendig: true,
                dunkel: false, mehrKontrast: false, ohneTransparenz: false);
            await tester.runAsync(() async {
              await EigeneGlasEbene.lade();
              await GlasSchriften.lade();
            });
          }
          await eingerichtet(tester,
              e: (v) => v.copyWith(
                  naheAn: true, sprache: sprache, thema: glas ? liquidGlassId : 'nocturne'));
          final name = textFuer(sprache, 'navSet');
          await reiter(tester, glas ? name : name.toUpperCase());
          // Erst jetzt klein: im Test liegt dort sonst der Sprungknopf ueber dem Reiter.
          tester.view.physicalSize = groesse;
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
          await warte(tester);
          await zumFunk(tester, sprache: sprache);
          expect(frage, findsOneWidget);
          expect(find.text(textFuer(sprache, 'n_weiter.bringt')), findsOneWidget);
          final schirm = Offset.zero & groesse;
          for (final k in [ja, nein]) {
            expect(k.hitTestable(), findsOneWidget);
            final r = tester.getRect(k);
            expect(schirm.contains(r.topLeft) && schirm.contains(r.bottomRight), isTrue,
                reason: 'die Antworten stehen auch ohne Rollen da: $r');
          }
          expect(tester.getSize(ja), tester.getSize(nein));
          // Und keine sticht hervor.
          Object? aussehen(Finder k) => glas
              ? tester.widget<AppleKapsel>(find.descendant(of: k, matching: find.byType(AppleKapsel))).haupt
              : tester
                  .widget<Container>(find.descendant(of: k, matching: find.byType(Container)).first)
                  .decoration;
          expect(aussehen(ja), aussehen(nein));
          expect(aussehen(ja), glas ? isFalse : isNotNull);
          await tester.tap(ja);
          await warte(tester);
          expect(st.einstellungen.weiterreichen, isTrue);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        });
      }
    }
  }

  for (final wo in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    testWidgets('AUF iPHONE UND MAC GIBT ES IHN NICHT, auch wenn er gespeichert an ist [${wo.name}]',
        (tester) async {
      debugDefaultTargetPlatformOverride = wo;
      try {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(900, 7000);
        addTearDown(tester.view.reset);
        // Dort haengt main.dart keinen Funk an.
        st = AppState(FakeMessengerCore()..simulateExistingIdentity = true);
        await tester.runAsync(() async {
          await st.boot();
          await st.setzeEinstellungen(st.einstellungen
              .copyWith(naheAn: true, weiterreichen: true, sprache: 'en'));
        });
        await tester.pumpWidget(BitApp(state: st));
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.text('SETTINGS').last);
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 300));
        }
        await oeffneGruppe(tester, 'verbindung');
        expect(find.text(en('coverTitle')), findsOneWidget, reason: 'die Seite steht da');
        for (final k in ['nearOthers', 'nearOthersSub', 'nearOthersCost', 'nearbyUse', 'nearOnly']) {
          expect(find.text(en(k)), findsNothing, reason: k);
        }
        expect(find.byKey(const ValueKey('weiter-frage')), findsNothing);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  test('die Texte nennen Kosten und versprechen keine Reichweite', () {
    st = AppState(FakeMessengerCore()); // fuer das Aufraeumen danach
    for (final sprache in ['en', 'de']) {
      for (final schluessel in [
        ['nearOthers', 'nearOthersSub', 'nearOthersCost'],
        [for (final k in ['titel', 'bringt', 'lesen', 'wen', 'kostet']) 'n_weiter.$k'],
      ]) {
        final alles = [for (final k in schluessel) textFuer(sprache, k)].join(' ');
        expect(alles.toLowerCase(), contains(sprache == 'de' ? 'akku' : 'battery'));
        expect(
            RegExp(r'\d+\s*(m|km|meter|metres|meters|kilomet\w+)\b',
                    caseSensitive: false)
                .hasMatch(alles),
            isFalse);
      }
    }
  });
}
