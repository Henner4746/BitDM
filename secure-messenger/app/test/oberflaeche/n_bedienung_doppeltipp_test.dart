// n_bedienung_doppeltipp_test.dart — der zweite Tipp eines Doppeltipps schliesst
// nicht wieder, was der erste geoeffnet hat, und waehlt nichts aus
// (Testlauf t06, Fund 5 und 6; lib/oberflaeche/doppeltipp.dart).

import 'package:bitdm/app_state.dart';
import 'package:bitdm/oberflaeche/doppeltipp.dart';
import 'package:bitdm/oberflaeche/home.dart' show Home;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/verlauf_hilfe.dart';
import '../support/zeichen_finder.dart';

void main() {
  /// Tippt, und 120 ms spaeter noch einmal genau dort — so schnell, wie es ein
  /// Finger tut. Die Bilder dazwischen werden gezeichnet.
  Future<void> doppelt(WidgetTester tester, Offset wo) async {
    await tester.tapAt(wo);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.tapAt(wo);
    await warte(tester, 600);
  }

  group('in der App', () {
    late VerlaufKern kern;
    late AppState st;
    setUp(() {
      meldeFensterkanal();
      kern = VerlaufKern();
      st = AppState(kern)..funk = FunkAttrappe();
    });
    tearDown(() {
      raeumeFensterkanal();
      st.dispose();
    });

    Future<void> inDenChat(WidgetTester tester) async {
      stelleGroesse(tester, const Size(411, 891));
      await bisZumPartner(tester, st, kern);
      await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'de'));
      kern.verlauf.add(kern.baue('Bis morgen', id: 'm', eigene: true));
      await oeffnePartner(tester);
      await warte(tester, 600);
    }

    testWidgets('DIE APP SELBST steht auf der Grundseite', (tester) async {
      await inDenChat(tester);
      expect(ModalRoute.of(tester.element(find.byType(Home))), isA<Grundseite>());
    });

    testWidgets('AUF DAS PLUS: das Menue bleibt offen und waehlt nichts', (tester) async {
      await inDenChat(tester);
      final menue = zeileMit('Zahlung anfordern');
      await doppelt(tester, tester.getCenter(zeichen('+').last));
      expect(menue, findsOneWidget, reason: 'der zweite Tipp schloss es oder waehlte etwas');
      // Danach ist es ein gewoehnliches Menue.
      await tester.tap(menue);
      await warte(tester, 600);
      expect(find.byKey(const ValueKey('zahlung-senden')), findsOneWidget);
      await warte(tester, 2400);
    });

    testWidgets('AUF DEN KOPF DES CHATS: das Blatt bleibt offen', (tester) async {
      await inDenChat(tester);
      final kopf = tester.getCenter(kopfDetails.first);
      await doppelt(tester, kopf);
      expect(find.byKey(const ValueKey('spitzname-bereich')), findsOneWidget);
      // Und ein Tipp daneben schliesst es wie immer.
      await tester.tapAt(kopf);
      await warte(tester, 600);
      expect(find.byKey(const ValueKey('spitzname-bereich')), findsNothing);
      await warte(tester, 2400);
    });

    testWidgets('AUF "Für alle löschen": die Rueckfrage bleibt stehen', (tester) async {
      await inDenChat(tester);
      await tester.longPress(zeileMit('Bis morgen').last);
      await warte(tester, 600);
      final eintrag = find.text('Für alle löschen');
      await tester.ensureVisible(eintrag);
      await warte(tester);
      await doppelt(tester, tester.getCenter(eintrag));
      expect(find.byType(AlertDialog), findsOneWidget,
          reason: 'es sah aus, als taete der Knopf nichts');
      expect(kern.verlauf.single.widerrufen, isFalse);
      await tester.tap(find.text('Abbrechen').last);
      await warte(tester, 600);
      expect(find.byType(AlertDialog), findsNothing);
      await warte(tester, 2400);
    });
  });

  group('der Schutz selbst', () {
    var gedrueckt = 0;

    /// Ein Knopf oben links, der einen Dialog mit einem Knopf in der Mitte
    /// oeffnet (800 x 600).
    Future<void> baue(WidgetTester tester) async {
      gedrueckt = 0;
      await tester.pumpWidget(MaterialApp(
        navigatorObservers: [DoppeltippBeobachter()],
        builder: (_, kind) => DoppeltippSchutz(child: kind!),
        home: Builder(
          builder: (context) => Align(
            alignment: Alignment.topLeft,
            child: GestureDetector(
              onSecondaryTap: () => showDialog<void>(
                  context: context, builder: (_) => const SizedBox.shrink()),
              onTap: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(actions: [
                  TextButton(
                      autofocus: true,
                      onPressed: () => gedrueckt++,
                      child: const Text('Ja')),
                ]),
              ),
              child: const SizedBox(width: 80, height: 80, child: ColoredBox(color: Colors.red)),
            ),
          ),
        ),
      ));
    }

    const knopf = Offset(20, 20);

    testWidgets('NUR 300 ms, und nur an derselben Stelle', (tester) async {
      await baue(tester);
      await tester.tapAt(knopf);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      // Woanders: sofort.
      await tester.tap(find.text('Ja'));
      expect(gedrueckt, 1, reason: 'ein gewollter Tipp ging verloren');
      // Auch der Knopf gleich darunter ist schon "woanders" (87 dp waren es
      // von "Entfernen" zu "Entsperren").
      expect(tester.hitTestOnBinding(knopf + const Offset(0, 60)).path.length,
          greaterThan(3));
      expect(tester.hitTestOnBinding(knopf + const Offset(0, 40)).path.length,
          lessThanOrEqualTo(3));
      // Ein wackliger Finger trifft ein paar Punkte daneben.
      await tester.tapAt(knopf + const Offset(15, 10));
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
      // Nach 300 ms schliesst ein Tipp daneben wie immer.
      await tester.pump(const Duration(milliseconds: 110));
      await tester.tapAt(knopf);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('BEIM SCHLIESSEN zaehlt der zweite Klick nicht', (tester) async {
      await tester.pumpWidget(MaterialApp(
        navigatorObservers: [DoppeltippBeobachter()],
        builder: (_, kind) => DoppeltippSchutz(child: kind!),
        home: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx), child: const Text('Zu')),
                ]),
              ),
              child: const Text('Auf'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Auf'));
      await tester.pumpAndSettle();
      await tester.pump(DoppeltippSchutz.dauer);
      final zu = tester.getCenter(find.text('Zu'));
      await tester.tapAt(zu);
      await tester.tapAt(zu);
      await tester.pumpAndSettle();
      expect(find.text('Zu'), findsNothing);
      expect(find.text('Auf'), findsOneWidget, reason: 'die App dahinter ging mit zu');
      await tester.pump(DoppeltippSchutz.dauer);
    });

    testWidgets('ZWEIMAL SCHLIESSEN laesst die App stehen, auch mit Vorlesehilfe',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        onGenerateRoute: (s) => Grundseite(
          settings: s,
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, true), child: const Text('Zu')),
                ]),
              ),
              child: const Text('Auf'),
            ),
          ),
        ),
      ));
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Auf'));
        await tester.pumpAndSettle();
        final druck = tester
            .widget<TextButton>(rueckfrageKnopf('Zu'))
            .onPressed!;
        druck();
        druck();
        await tester.pumpAndSettle();
        expect(find.text('Zu'), findsNothing);
        expect(find.text('Auf'), findsOneWidget, reason: 'der Bildschirm ist schwarz');
      }
    });

    // So kommt ein Doppelklick im Browser an, wenn die Vorlesehilfe an ist (B-021).
    testWidgets('ERST ANGESAGT, DANN GEKLICKT: das Fenster bleibt offen', (tester) async {
      final griff = tester.ensureSemantics();
      await baue(tester);
      final knoten = tester.getSemantics(find.byType(ColoredBox).last);
      tester.platformDispatcher.onSemanticsActionEvent!(SemanticsActionEvent(
          type: SemanticsAction.tap, viewId: tester.view.viewId, nodeId: knoten.id));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tapAt(knopf);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(AlertDialog), findsOneWidget);
      // Danach schliesst ein Klick daneben wie immer.
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tapAt(knopf);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      await tester.pump(DoppeltippSchutz.dauer);
      griff.dispose();
    });

    testWidgets('TASTATUR UND VORLESEN wirken sofort', (tester) async {
      final griff = tester.ensureSemantics();
      await baue(tester);
      await tester.tapAt(knopf);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      tester.semantics.tap(find.semantics.byLabel('Ja'));
      expect(gedrueckt, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(gedrueckt, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      griff.dispose();
    });

    testWidgets('NACH DER RECHTEN MAUSTASTE gilt der naechste Klick sofort', (tester) async {
      await baue(tester);
      await tester.tapAt(knopf, buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(knopf, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      // Kein Doppelklick mehr: der Klick danach soll wieder etwas oeffnen.
      await tester.pump(DoppeltippSchutz.dauer);
      await tester.tapAt(knopf);
      await tester.pumpAndSettle();
      expect(find.text('Ja'), findsOneWidget, reason: 'der Klick daneben schloss das Menue nicht');
    });

    testWidgets('EIN BLATT OHNE NAVIGATOR meldet sich selbst', (tester) async {
      var offen = false;
      late StateSetter neu;
      await tester.pumpWidget(MaterialApp(
        builder: (_, kind) => DoppeltippSchutz(child: kind!),
        home: StatefulBuilder(builder: (_, setzen) {
          neu = setzen;
          return Stack(children: [
            Positioned.fill(
                child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => neu(() => offen = true))),
            if (offen)
              GeradeGeoeffnet(
                child: Positioned.fill(
                    child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => neu(() => offen = false))),
              ),
          ]);
        }),
      ));
      await doppelt(tester, const Offset(300, 300));
      expect(offen, isTrue);
      await tester.tapAt(const Offset(300, 300));
      await tester.pump();
      expect(offen, isFalse);
    });
  });
}
