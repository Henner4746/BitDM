// n_zeit_chat_test.dart — im Chat: geplante Nachrichten, Entwurf, "Rueckgaengig",
// "Chat leeren" und das Ende einer Umfrage (Testlauf t04 und t05, 22.12.2026).

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter_test/flutter_test.dart';

import '../support/verlauf_hilfe.dart';
import '../support/zeit_kern.dart';
import '../support/zeichen_finder.dart';

void main() {
  late ZeitKern kern;
  late AppState st;

  setUp(() {
    meldeFensterkanal();
    kern = ZeitKern();
    st = AppState(kern)..funk = FunkAttrappe();
  });
  tearDown(() {
    raeumeFensterkanal();
    st.dispose();
  });

  Future<void> auf(WidgetTester tester,
      {Size groesse = const Size(411, 891), String sprache = 'de'}) async {
    stelleGroesse(tester, groesse);
    await bisZumPartner(tester, st, kern);
    await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache));
  }

  /// Eine eigene, die in [stunden] hinausgeht.
  Message geplante(String id, int stunden) {
    final um = DateTime.now().add(Duration(hours: stunden)).toUtc();
    return Message(
        id: id, chatId: kern.partner!, senderId: 'ich', text: 'Plan $id',
        isMine: true, timestamp: um, geplantFuer: um, status: MessageStatus.sending);
  }

  String imFeld(WidgetTester tester) =>
      tester.widget<EditableText>(find.descendant(
          of: schreibfeld, matching: find.byType(EditableText))).controller.text;

  Future<void> tippeAuf(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pump();
    await tester.tap(find.byKey(ValueKey(key)));
    await warte(tester, 600);
  }

  Future<void> oeffneMenue(WidgetTester tester, String text) async {
    await tester.longPress(zeileMit(text).last);
    await warte(tester, 600);
  }

  final leiste = find.byKey(const ValueKey('geplant-leiste'));
  const ehrlich = 'Geht kurz nach dieser Zeit hinaus';

  group('Geplant', () {
    testWidgets('BEIM PLANEN steht, wann sie wirklich hinausgeht', (tester) async {
      await auf(tester);
      await oeffnePartner(tester);
      await tester.enterText(schreibfeld, 'spaeter');
      await tester.pump();
      await tester.longPressAt(tester.getTopLeft(sendeknopf) + amSendeRand);
      await warte(tester, 600);
      await tester.tap(find.text('OK'));
      await warte(tester, 600);
      await tester.tap(find.text('Übernehmen'));
      await warte(tester, 600);
      expect(kern.verlauf.single.geplantFuer, isNotNull);
      expect(zeileMit(ehrlich), findsOneWidget);
      expect(imFeld(tester), '');
      expect(find.descendant(of: leiste, matching: find.text('1 geplante Nachricht')),
          findsOneWidget);
      await warte(tester, 6000);
    });

    for (final (name, groesse, faktor) in const [
      ('Handy', Size(411, 891), 1.0),
      ('Handy mit grosser Schrift', Size(411, 891), 2.0),
      ('Fenster am Rechner', Size(1280, 850), 1.0),
    ]) {
      testWidgets('DIE MELDUNG LIEGT NICHT AUF DER ZEILE, ein Klick oeffnet die Liste: $name',
          (tester) async {
        await auf(tester, groesse: groesse);
        tester.platformDispatcher.textScaleFactorTestValue = faktor;
        await oeffnePartner(tester);
        await tester.enterText(schreibfeld, 'spaeter');
        await tester.pump();
        await tester.longPressAt(tester.getTopLeft(sendeknopf) + amSendeRand);
        await warte(tester, 600);
        await tester.tap(find.text('OK'));
        await warte(tester, 600);
        await tester.tap(find.text('Übernehmen'));
        await warte(tester, 1200);
        expect(zeileMit(ehrlich), findsOneWidget);
        final meldung = tester.getRect(find.descendant(
            of: find.byType(SnackBar), matching: find.byType(Material)).first);
        expect(meldung.top, greaterThan(0));
        // Gerechnet und nicht gemessen: der Sprungknopf der Entwickler
        // (home.dart) hebt die Meldung im Test hoeher als in der fertigen App.
        final rand = Theme.of(tester.element(find.byType(SnackBar)))
            .snackBarTheme.insetPadding!.bottom;
        expect(groesse.height - rand, lessThanOrEqualTo(tester.getRect(leiste).top));
        // Dorthin, wo ein Mensch klickt: auf die Schrift, nicht auf das Widget.
        await tester.tapAt(tester.getCenter(
            find.descendant(of: leiste, matching: find.byType(Text))));
        await warte(tester, 600);
        expect(find.text('Geplante Nachrichten'), findsOneWidget);
        await warte(tester, 8000);
      });
    }

    testWidgets('EIN BEFEHL LAESST SICH NICHT PLANEN, und er bleibt stehen', (tester) async {
      await auf(tester);
      await oeffnePartner(tester);
      await tester.enterText(schreibfeld, '/timer 1h');
      await tester.pump();
      await tester.longPressAt(tester.getTopLeft(sendeknopf) + amSendeRand);
      await warte(tester, 600);
      expect(find.text('OK'), findsNothing);
      expect(kern.verlauf, isEmpty);
      expect(imFeld(tester), '/timer 1h');
      await warte(tester, 2400);
    });

    testWidgets('DIE LISTE: jetzt senden, Text aendern, loeschen', (tester) async {
      await auf(tester);
      kern.verlauf.addAll([kern.baue('Hallo', id: 'h'), geplante('a', 2), geplante('b', 3), geplante('c', 4)]);
      await oeffnePartner(tester);
      expect(find.descendant(of: leiste, matching: find.text('3 geplante Nachrichten')),
          findsOneWidget);

      await tester.tap(leiste);
      await warte(tester, 600);
      expect(zeileMit(ehrlich), findsOneWidget);
      await tippeAuf(tester, 'geplant-jetzt-a');
      expect(kern.verlauf[1].status, MessageStatus.sent);
      expect(find.text('2 geplante Nachrichten'), findsOneWidget);

      await tester.tap(leiste);
      await warte(tester, 600);
      expect(find.byKey(const ValueKey('geplant-jetzt-a')), findsNothing);
      await tippeAuf(tester, 'geplant-text-b');
      expect(imFeld(tester), 'Plan b');
      await tester.enterText(schreibfeld, 'Plan b, neu');
      await tester.pump();
      await tippeSenden(tester);
      await warte(tester, 600);
      expect(kern.verlauf[2].text, 'Plan b, neu');
      expect(kern.verlauf[2].geplantFuer, isNotNull);

      await tester.tap(leiste);
      await warte(tester, 600);
      await tippeAuf(tester, 'geplant-weg-c');
      expect(find.byKey(const ValueKey('fuer-mich-frage')), findsOneWidget);
      expect(kern.verlauf.any((m) => m.id == 'c'), isTrue, reason: 'erst fragen');
      await tester.tap(find.descendant(
          of: find.byKey(const ValueKey('fuer-mich-frage')),
          matching: rueckfrageKnopf()).last);
      await warte(tester, 600);
      expect(kern.verlauf.any((m) => m.id == 'c'), isFalse);
      expect(find.text('1 geplante Nachricht'), findsOneWidget);
      await warte(tester, 8000);
    });

    for (final weg in ['Liste', 'Menue']) {
      testWidgets('LOESCHEN, UND WAEHREND DER FRAGE GEHT SIE HINAUS ($weg): sie bleibt stehen',
          (tester) async {
        await auf(tester);
        kern.verlauf.addAll([kern.baue('Hallo', id: 'h'), geplante('a', 2)]);
        await oeffnePartner(tester);
        if (weg == 'Liste') {
          await tester.tap(leiste);
          await warte(tester, 600);
          await tippeAuf(tester, 'geplant-weg-a');
        } else {
          await oeffneMenue(tester, 'Plan a');
          await tester.tap(find.text('Löschen und nicht senden'));
          await warte(tester, 600);
        }
        expect(find.byKey(const ValueKey('fuer-mich-frage')), findsOneWidget);
        await kern.verschiebeGeplante(kern.partner!, 'a', null);
        await warte(tester, 600);
        await tester.tap(find.byKey(const ValueKey('fuer-mich-ja')));
        await warte(tester, 600);
        expect(kern.verlauf.any((m) => m.id == 'a'), isTrue,
            reason: 'beim anderen ist sie angekommen');
        expect(find.text('Zu spät. Diese Nachricht ist schon gesendet.'), findsOneWidget);
        expect(find.text('Nachricht gelöscht'), findsNothing);
        await warte(tester, 8000);
      });
    }

    for (final (stand, satz) in [
      ('gesendet', 'Zu spät. Diese Nachricht ist schon gesendet.'),
      ('unterwegs', 'Zu spät. Diese Nachricht ist vielleicht schon unterwegs.'),
      ('weg', 'Diese Nachricht gibt es hier nicht mehr.'),
    ]) {
      for (final tun in ['weg', 'zeit']) {
        testWidgets('ZU SPAET, UND DER SATZ STIMMT: $stand, ${tun == 'weg' ? 'Loeschen' : 'Zeit aendern'}',
            (tester) async {
          await auf(tester);
          kern.verlauf.addAll([kern.baue('Hallo', id: 'h'), geplante('a', 2)]);
          await oeffnePartner(tester);
          await tester.tap(leiste);
          await warte(tester, 600);
          await tippeAuf(tester, 'geplant-$tun-a');
          // Waehrend die Frage offen steht, ist ihre Zeit um.
          final m = kern.verlauf.removeLast();
          kern.zuSpaet = true;
          if (stand != 'weg') {
            final um = DateTime.now().subtract(const Duration(minutes: 1)).toUtc();
            kern.verlauf.add(Message(
                id: m.id, chatId: m.chatId, senderId: m.senderId, text: m.text,
                isMine: true, timestamp: um, geplantFuer: um,
                status: stand == 'gesendet' ? MessageStatus.sent : MessageStatus.sending));
          }
          if (tun == 'weg') {
            await tester.tap(find.byKey(const ValueKey('fuer-mich-ja')));
          } else {
            await tester.tap(find.text('OK'));
            await warte(tester, 600);
            await tester.tap(find.text('Übernehmen'));
          }
          await warte(tester, 600);
          expect(find.text(satz), findsOneWidget);
          expect(find.text('Nachricht gelöscht'), findsNothing);
          expect(kern.verlauf.any((m) => m.id == 'a'), stand != 'weg');
          await warte(tester, 8000);
        });
      }
    }

    testWidgets('ZEIT AENDERN', (tester) async {
      await auf(tester);
      kern.verlauf.add(geplante('a', 50));
      final vorher = kern.verlauf.single.geplantFuer!;
      await oeffnePartner(tester);
      await tester.tap(leiste);
      await warte(tester, 600);
      await tippeAuf(tester, 'geplant-zeit-a');
      await tester.tap(find.text('OK'));
      await warte(tester, 600);
      await tester.tap(find.text('Übernehmen'));
      await warte(tester, 600);
      // Vorbelegt mit dem alten Zeitpunkt, auf die Minute.
      final neu = kern.verlauf.single.geplantFuer!;
      expect(neu.difference(vorher).inMinutes.abs(), lessThan(1));
      expect(neu.second, 0, reason: 'es wurde nichts verschoben');
      expect(zeileMit(ehrlich), findsOneWidget);
      await warte(tester, 6000);
    });

    for (final (groesse, schrift, sprache) in [
      (const Size(360, 640), 2.0, 'de'),
      (const Size(640, 360), 1.0, 'de'),
      (const Size(1280, 800), 1.5, 'en'),
    ]) {
      testWidgets('OHNE UEBERLAUF: $groesse, Schrift $schrift, $sprache', (tester) async {
        await auf(tester, sprache: sprache);
        kern.verlauf.addAll([for (var i = 0; i < 4; i++) geplante('g$i', i + 1)]);
        await oeffnePartner(tester);
        stelleGroesse(tester, groesse, schrift: schrift);
        await warte(tester);
        await tester.tap(leiste);
        await warte(tester, 600);
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('geplant-jetzt-g0')), findsOneWidget);
        await warte(tester, 2400);
      });
    }
  });

  group('Loeschen', () {
    testWidgets('RUECKGAENGIG bringt sie zurueck, die Meldung verschwindet von selbst', (tester) async {
      await auf(tester);
      kern.verlauf.addAll([kern.baue('Eins', id: 'x1'), kern.baue('Zwei', id: 'x2')]);
      await oeffnePartner(tester);
      Future<void> loesche() async {
        await oeffneMenue(tester, 'Eins');
        await tester.ensureVisible(find.text('Für mich löschen'));
        await tester.tap(find.text('Für mich löschen'));
        await warte(tester, 600);
        expect(zeileMit('rückgängig machen'), findsNothing,
            reason: 'es laesst sich zuruecknehmen');
        await tester.tap(find.descendant(
            of: find.byKey(const ValueKey('fuer-mich-frage')),
            matching: rueckfrageKnopf()).last);
        await warte(tester, 600);
      }

      await loesche();
      expect(kern.verlauf.map((m) => m.id), ['x2']);
      await tester.tap(find.text('Rückgängig'));
      await warte(tester, 600);
      expect(kern.verlauf.map((m) => m.id), ['x1', 'x2']);
      expect(zeileMit('Eins'), findsOneWidget);

      await loesche();
      await warte(tester, 4000);
      await warte(tester, 4000);
      expect(find.text('Rückgängig'), findsNothing,
          reason: 'ein Knopf, der nichts mehr tut');
      await warte(tester, 2400);
    });

    testWidgets('CHAT LEEREN fragt nach und leert', (tester) async {
      await auf(tester);
      kern.fuelle(3);
      await oeffnePartner(tester);
      await tester.tap(zeichen('‹').first, warnIfMissed: false);
      await warte(tester, 600);
      Future<void> bisZurFrage() async {
        await tester.longPress(find.byKey(ValueKey('chat-${kern.partner}')));
        await warte(tester, 600);
        await tester.ensureVisible(find.text('Chat leeren'));
        await tester.tap(find.text('Chat leeren'));
        await warte(tester, 600);
      }

      await bisZurFrage();
      expect(zeileMit('auch ungesendete'), findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byKey(const ValueKey('leeren-frage')),
          matching: rueckfrageKnopf()).first);
      await warte(tester, 600);
      expect(kern.verlauf, hasLength(3));

      await bisZurFrage();
      await tester.tap(find.byKey(const ValueKey('leeren-ja')));
      await warte(tester, 600);
      expect(kern.verlauf, isEmpty);
      // Nicht verlaufVon: die Vorschau baut der Entwurfskern aus eigenen Daten.
      expect(st.verlaeufe[kern.partner!] ?? const <Message>[], isEmpty);
      await warte(tester, 2400);
    });
  });

  group('Entwurf', () {
    testWidgets('WIRD IN DER PAUSE GESICHERT, steht in der Liste und geht mit dem Senden', (tester) async {
      await auf(tester);
      await oeffnePartner(tester);
      await tester.enterText(schreibfeld, 'Halber Satz');
      await tester.pump(const Duration(milliseconds: 300));
      expect(await kern.getEntwuerfe(), isEmpty, reason: 'nicht bei jedem Buchstaben');
      await warte(tester, 2000);
      expect((await kern.getEntwuerfe())[kern.partner]?.text, 'Halber Satz');
      expect(zeileMit('Entwurf:'), findsNothing);

      await tester.tap(zeichen('‹').first, warnIfMissed: false);
      await warte(tester, 600);
      expect(find.text('Entwurf: Halber Satz'), findsOneWidget);

      await tester.tap(find.byKey(ValueKey('chat-${kern.partner}')));
      await warte(tester, 600);
      expect(imFeld(tester), 'Halber Satz');
      await tippeSenden(tester);
      await warte(tester, 600);
      expect(kern.verlauf.single.text, 'Halber Satz');
      expect(await kern.getEntwuerfe(), isEmpty);
      await warte(tester, 2400);
    });

    testWidgets('GETIPPT UND SOFORT ZURUECK: er steht schon in der Liste', (tester) async {
      await auf(tester);
      await oeffnePartner(tester);
      await tester.enterText(schreibfeld, 'Gleich weg');
      await tester.pump();
      await tester.tap(zeichen('‹').first, warnIfMissed: false);
      await tester.pump();
      expect((await kern.getEntwuerfe())[kern.partner]?.text, 'Gleich weg');
      await warte(tester, 600);
      expect(find.text('Entwurf: Gleich weg'), findsOneWidget);
      await warte(tester, 2400);
    });

    testWidgets('BEIM WEGLEGEN DER APP sofort, auch worauf er antwortet', (tester) async {
      await auf(tester);
      kern.verlauf.add(kern.baue('Kommst du?', id: 'frage'));
      await oeffnePartner(tester);
      await oeffneMenue(tester, 'Kommst du?');
      await tester.tap(find.text('Antworten'));
      await warte(tester, 600);
      await tester.enterText(schreibfeld, 'Ja, a');
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect((await kern.getEntwuerfe())[kern.partner],
          (text: 'Ja, a', antwortAuf: 'frage'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await warte(tester, 2400);
    });

    testWidgets('NACH EINEM NEUSTART steht er wieder da, mit der Antwortleiste', (tester) async {
      await auf(tester);
      kern.fuelle(120);
      // Weit oben: beim Oeffnen noch nicht geladen.
      kern.verlauf[2] = kern.baue('Die alte Frage', id: 'frage');
      st.entwuerfe[kern.partner!] = (text: 'Dazu:', antwortAuf: 'frage');
      await oeffnePartner(tester);
      expect(imFeld(tester), 'Dazu:');
      expect(zeileMit('Die alte Frage'), findsWidgets);
      await tippeSenden(tester);
      await warte(tester, 600);
      expect(kern.verlauf.last.antwortAuf, 'frage');
      await warte(tester, 2400);
    });

    testWidgets('EINE BEARBEITUNG wird kein Entwurf und verdraengt keinen', (tester) async {
      await auf(tester);
      kern.verlauf.add(kern.baue('Tipfehler', id: 'm', eigene: true));
      await oeffnePartner(tester);
      await tester.enterText(schreibfeld, 'angefangen');
      await tester.pump();
      await oeffneMenue(tester, 'Tipfehler');
      await tester.ensureVisible(find.text('Bearbeiten'));
      await tester.tap(find.text('Bearbeiten'));
      await warte(tester, 2000);
      expect(imFeld(tester), 'Tipfehler');
      await tester.enterText(schreibfeld, 'Tippfehler');
      await warte(tester, 2000);
      expect((await kern.getEntwuerfe())[kern.partner]?.text, 'angefangen');
      await tippeSenden(tester);
      await warte(tester, 600);
      expect(kern.verlauf.single.text, 'Tippfehler');
      expect(imFeld(tester), 'angefangen', reason: 'das Angefangene ist weg');
      await warte(tester, 2400);
    });
  });

  group('Umfrage', () {
    testWidgets('BEENDEN: nur die eigene, danach zaehlt kein Tipp mehr', (tester) async {
      await auf(tester);
      Message umfrage(String id, String frage, {required bool eigene, DateTime? ende}) => Message(
          id: id, chatId: kern.partner!, senderId: eigene ? 'ich' : kern.partner!,
          text: Umfrage(frage, const ['Ja', 'Nein'], beendetAm: ende).alsText(),
          kind: MessageKind.umfrage, isMine: eigene,
          timestamp: DateTime.now().toUtc(), status: MessageStatus.delivered);
      kern.verlauf.addAll([
        umfrage('fremd', 'Fremde Frage', eigene: false),
        umfrage('mein', 'Meine Frage', eigene: true),
        umfrage('zu', 'Alte Frage', eigene: true, ende: DateTime.now()),
      ]);
      await oeffnePartner(tester);
      expect(find.text('Umfrage beendet'), findsOneWidget);

      await oeffneMenue(tester, 'Fremde Frage');
      expect(find.text('Umfrage beenden'), findsNothing);
      await tester.tapAt(const Offset(200, 20));
      await warte(tester, 600);
      await oeffneMenue(tester, 'Alte Frage');
      expect(find.text('Umfrage beenden'), findsNothing);
      await tester.tapAt(const Offset(200, 20));
      await warte(tester, 600);

      await oeffneMenue(tester, 'Meine Frage');
      await tester.ensureVisible(find.text('Umfrage beenden'));
      await tester.tap(find.text('Umfrage beenden'));
      await warte(tester, 600);
      expect(kern.beendet, isEmpty, reason: 'erst fragen');
      await tester.tap(find.byKey(const ValueKey('umfrage-ende-ja')));
      await warte(tester, 600);
      expect(kern.beendet, ['mein']);
      expect(find.text('Umfrage beendet'), findsNWidgets(2));
      expect(find.text('Ja'), findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Ja').at(i), warnIfMissed: false);
        await warte(tester, 600);
      }
      expect(kern.gestimmt, ['fremd'], reason: 'nur die laufende zaehlt');
      await warte(tester, 2400);
    });
  });
}
