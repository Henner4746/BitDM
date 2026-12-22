// n_zeit_eingabe_test.dart — Befehle, die gefuellten Fenster (Umfrage,
// Verteilerliste) und das Schreiben an eine Verteilerliste
// (Testlauf t05 Fund 3, 5, 8, 9, 12, 13; t08 Fund 9 bis 11; 22.12.2026).

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/oberflaeche/home.dart' show Home;
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/verlauf_hilfe.dart';
import '../support/zeit_kern.dart';

void main() {
  late ZeitKern kern;
  late AppState st;

  // Ob etwas ueberlaeuft, zeigt nur die Schrift, die auch in der App steht.
  setUpAll(ladeEchteSchriften);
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

  String imFeld(WidgetTester tester) =>
      tester.widget<EditableText>(find.descendant(
          of: schreibfeld, matching: find.byType(EditableText))).controller.text;

  Future<void> sende(WidgetTester tester, String text) async {
    await tester.enterText(schreibfeld, text);
    await tester.pump();
    await tippeSenden(tester);
    await warte(tester, 600);
  }

  final dialog = find.byKey(const ValueKey('eingabe-dialog'));
  Finder felder() => find.descendant(of: dialog, matching: find.byType(TextField));
  final tun = find.byKey(const ValueKey('eingabe-tun'));

  group('Befehle', () {
    testWidgets('BEIM ANTWORTEN: /timer gilt, /shrug behaelt den Bezug', (tester) async {
      await auf(tester);
      kern.verlauf.add(kern.baue('Kommst du?', id: 'frage'));
      await oeffnePartner(tester);
      await tester.longPress(zeileMit('Kommst du?').last);
      await warte(tester, 600);
      await tester.tap(find.text('Antworten'));
      await warte(tester, 600);
      await sende(tester, '/timer 1h');
      expect(st.fristFuer(kern.partner!), const Duration(hours: 1));
      expect(kern.gesendet, isEmpty, reason: 'der Befehl ging als Text hinaus');
      await sende(tester, '/shrug na gut');
      expect(kern.verlauf.last.text, r'na gut ¯\_(ツ)_/¯');
      expect(kern.verlauf.last.antwortAuf, 'frage',
          reason: 'der Befehl davor nahm die angefangene Antwort weg');
      await warte(tester, 2400);
    });

    testWidgets('BEIM BEARBEITEN ist "/timer 1h" Text', (tester) async {
      await auf(tester);
      kern.verlauf.add(kern.baue('Tippe das ein', id: 'm', eigene: true));
      await oeffnePartner(tester);
      await tester.longPress(zeileMit('Tippe das ein').last);
      await warte(tester, 600);
      await tester.ensureVisible(find.text('Bearbeiten'));
      await tester.tap(find.text('Bearbeiten'));
      await warte(tester, 600);
      await sende(tester, '/timer 1h');
      expect(kern.verlauf.single.text, '/timer 1h');
      expect(st.fristFuer(kern.partner!), isNull);
      await warte(tester, 2400);
    });

    testWidgets('EIN FALSCHER WERT laesst den Text stehen', (tester) async {
      await auf(tester);
      await oeffnePartner(tester);
      await sende(tester, '/timer 3h');
      expect(imFeld(tester), '/timer 3h');
      expect(kern.gesendet, isEmpty);
      await warte(tester, 2400);
    });

    testWidgets('/wipe IN DEN NOTIZEN sagt, wo es geht', (tester) async {
      await auf(tester);
      await st.notizenOeffnen();
      await warte(tester);
      await tester.tap(zeileMit('Notiz an mich').hitTestable().first, warnIfMissed: false);
      await warte(tester, 600);
      await sende(tester, '/wipe');
      expect(find.text('Das geht nur im Chat mit einer Person.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(kern.gesendet, isEmpty);
      await warte(tester, 2400);
    });

    testWidgets('DIE MELDUNG NACH /timer verdeckt das Schreibfeld nicht', (tester) async {
      await auf(tester, groesse: const Size(360, 640));
      await oeffnePartner(tester);
      await sende(tester, '/timer 1h');
      final meldung = find.byType(SnackBar);
      expect(meldung, findsOneWidget);
      final text = find.descendant(of: meldung, matching: find.byType(Text)).first;
      expect(tester.getRect(text).bottom, lessThanOrEqualTo(tester.getRect(schreibfeld).top));
      await tester.tap(schreibfeld);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await warte(tester, 2400);
    });
  });

  group('Befehlsliste mit Tasten', () {
    // Am Rechner; auf dem Handy gibt es dieselben Tasten nur mit Tastatur.
    final rechner = TargetPlatformVariant.only(TargetPlatform.windows);

    Future<void> taste(WidgetTester tester, LogicalKeyboardKey k) async {
      await tester.sendKeyEvent(k);
      await warte(tester);
    }

    testWidgets('PFEIL UND EINGABE waehlen, statt "/" zu schicken', (tester) async {
      await auf(tester, groesse: const Size(1280, 800));
      await oeffnePartner(tester);
      await tester.tap(schreibfeld);
      await tester.enterText(schreibfeld, '/');
      await tester.pump();
      await taste(tester, LogicalKeyboardKey.arrowDown);
      await taste(tester, LogicalKeyboardKey.enter);
      expect(imFeld(tester), '/verify ');
      expect(kern.gesendet, isEmpty);

      await tester.enterText(schreibfeld, '/sh');
      await tester.pump();
      await taste(tester, LogicalKeyboardKey.enter);
      expect(imFeld(tester), '/shrug ');
      expect(kern.gesendet, isEmpty);
      await warte(tester, 2400);
    }, variant: rechner);

    testWidgets('ESCAPE macht nur die Liste zu', (tester) async {
      await auf(tester, groesse: const Size(1280, 800));
      await oeffnePartner(tester);
      await tester.tap(schreibfeld);
      await tester.enterText(schreibfeld, '/');
      await tester.pump();
      expect(find.byKey(const ValueKey('befehl-timer')), findsOneWidget);
      await taste(tester, LogicalKeyboardKey.escape);
      expect(find.byKey(const ValueKey('befehl-timer')), findsNothing);
      expect(schreibfeld, findsOneWidget, reason: 'der ganze Chat ging zu');
      expect(imFeld(tester), '/');
      // Neu angefangen ist sie wieder da.
      await tester.enterText(schreibfeld, '');
      await tester.enterText(schreibfeld, '/t');
      await tester.pump();
      expect(find.byKey(const ValueKey('befehl-timer')), findsOneWidget);
      await warte(tester, 2400);
    }, variant: rechner);
  });

  group('Umfrage', () {
    testWidgets('IM QUERFORMAT MIT TASTATUR ist das Feld zu sehen, in dem man tippt', (tester) async {
      await auf(tester);
      await oeffnePartner(tester);
      await sende(tester, '/poll');
      stelleGroesse(tester, const Size(800, 360));
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await warte(tester, 600);
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 2; i++) {
        await tester.ensureVisible(find.descendant(of: dialog, matching: find.textContaining('+ ')));
        await tester.pump();
        await tester.tap(find.descendant(of: dialog, matching: find.textContaining('+ ')));
        await warte(tester, 600);
      }
      final letztes = felder().last;
      expect(tester.widget<TextField>(letztes).focusNode!.hasFocus, isTrue);
      final r = tester.getRect(letztes);
      expect(r.top, greaterThanOrEqualTo(0));
      expect(r.bottom, lessThanOrEqualTo(160), reason: 'unter der Tastatur');
      expect(tester.getRect(tun).bottom, lessThanOrEqualTo(160));
      expect(r.bottom, lessThanOrEqualTo(tester.getRect(tun).top + 1),
          reason: 'das Feld liegt hinter den Knoepfen');
      await warte(tester, 2400);
    });

    testWidgets('DANEBENTIPPEN schliesst nur das leere Fenster', (tester) async {
      await auf(tester);
      await oeffnePartner(tester);
      await sende(tester, '/poll');
      await tester.tapAt(const Offset(5, 5));
      await warte(tester, 600);
      expect(dialog, findsNothing, reason: 'leer: einfach zu');

      await sende(tester, '/poll');
      await tester.enterText(felder().first, 'Wann?');
      await tester.pump();
      await tester.tapAt(const Offset(5, 5));
      await warte(tester, 600);
      expect(find.text('Wann?'), findsOneWidget, reason: 'der Text war weg');
      await tester.tap(find.byType(TextButton).hitTestable().first);
      await warte(tester, 600);
      expect(dialog, findsOneWidget);
      // Escape und Zurueck fragen genauso.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await warte(tester, 600);
      expect(dialog, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('eingabe-verwerfen')));
      await warte(tester, 600);
      expect(dialog, findsNothing);
      await warte(tester, 2400);
    });

    testWidgets('ZWEIMAL AUF SENDEN GETIPPT ist eine Umfrage', (tester) async {
      await auf(tester);
      await oeffnePartner(tester);
      await sende(tester, '/poll');
      await tester.enterText(felder().at(0), 'Wann?');
      await tester.enterText(felder().at(1), 'Heute');
      await tester.enterText(felder().at(2), 'Morgen');
      kern.halt = Completer();
      await tester.tap(tun);
      await tester.pump();
      await tester.tap(tun, warnIfMissed: false);
      await tester.pump();
      kern.halt!.complete();
      await warte(tester, 600);
      expect(kern.umfragen, ['Wann?']);
      expect(dialog, findsNothing);
      await warte(tester, 2400);
    });

    // Im Browser kommen beide Klicks, bevor das naechste Bild gezeichnet ist.
    testWidgets('DOPPELKLICK OHNE BILD DAZWISCHEN: eine Umfrage, und die App steht noch',
        (tester) async {
      await auf(tester);
      await oeffnePartner(tester);
      await sende(tester, '/poll');
      await tester.enterText(felder().at(0), 'Wann?');
      await tester.enterText(felder().at(1), 'Heute');
      await tester.enterText(felder().at(2), 'Morgen');
      await tester.pump();
      await tester.tap(tun);
      await tester.tap(tun, warnIfMissed: false);
      await warte(tester, 600);
      expect(kern.umfragen, ['Wann?']);
      expect(dialog, findsNothing);
      expect(find.byType(Home), findsOneWidget, reason: 'der Bildschirm ist schwarz');
      await warte(tester, 2400);
    });

    // Mit Vorlesehilfe geht der Klick am Doppeltipp-Schutz vorbei. War die
    // Umfrage sofort draussen, blendete das Fenster erst aus, und der zweite
    // Klick schickte noch eine (am Browser gesehen, 22.12.2026).
    testWidgets('DER ZWEITE KLICK, WAEHREND DAS FENSTER SCHON ZUGEHT: eine Umfrage',
        (tester) async {
      await auf(tester);
      await oeffnePartner(tester);
      await sende(tester, '/poll');
      await tester.enterText(felder().at(0), 'Wann?');
      await tester.enterText(felder().at(1), 'Heute');
      await tester.enterText(felder().at(2), 'Morgen');
      await tester.pump();
      final druck = tester.widget<TextButton>(tun).onPressed!;
      druck();
      await tester.idle();
      expect(kern.umfragen, ['Wann?']);
      druck();
      await warte(tester, 600);
      expect(kern.umfragen, ['Wann?']);
      expect(dialog, findsNothing);
      expect(find.byType(Home), findsOneWidget, reason: 'der Bildschirm ist schwarz');
      await warte(tester, 2400);
    });

    testWidgets('ABBRECHEN, WAEHREND ES HINAUSGEHT, schliesst nur das Fenster', (tester) async {
      await auf(tester);
      await oeffnePartner(tester);
      await sende(tester, '/poll');
      await tester.enterText(felder().at(0), 'Wann?');
      await tester.enterText(felder().at(1), 'Heute');
      await tester.enterText(felder().at(2), 'Morgen');
      kern.halt = Completer();
      await tester.tap(tun);
      await tester.pump();
      await tester.tap(find.descendant(of: dialog, matching: find.text('Abbrechen')));
      await tester.pump(const Duration(milliseconds: 20));
      // Es ging hinaus, bevor das Fenster ausgeblendet war.
      kern.halt!.complete();
      await warte(tester, 600);
      expect(dialog, findsNothing);
      expect(find.byType(Home), findsOneWidget, reason: 'der Bildschirm ist schwarz');
      await warte(tester, 2400);
    });

    for (final (groesse, schrift, sprache) in [
      (const Size(320, 480), 1.0, 'de'),
      (const Size(360, 640), 2.0, 'de'),
      (const Size(640, 360), 1.5, 'en'),
      (const Size(1280, 800), 1.0, 'en'),
    ]) {
      testWidgets('OHNE UEBERLAUF: $groesse, Schrift $schrift, $sprache', (tester) async {
        await auf(tester, sprache: sprache);
        await oeffnePartner(tester);
        await sende(tester, '/poll');
        stelleGroesse(tester, groesse, schrift: schrift);
        await warte(tester);
        await tester.tap(tun);
        await warte(tester);
        expect(tester.takeException(), isNull);
        expect(dialog, findsOneWidget);
        await tester.enterText(felder().at(0), 'Wann?');
        await tester.enterText(felder().at(1), 'Heute');
        await tester.enterText(felder().at(2), 'Morgen');
        await tester.tap(tun);
        await warte(tester, 600);
        expect(dialog, findsNothing);
        expect(tester.takeException(), isNull);
        await warte(tester, 2400);
      });
    }
  });

  group('Verteilerliste', () {
    late List<String> ids;

    /// Zur Chatliste, mit einer Liste "Nachbarn" an alle Kontakte.
    Future<void> mitListe(WidgetTester tester, {String sprache = 'de'}) async {
      await auf(tester, sprache: sprache);
      ids = [for (final k in st.aktiveKontakte) if (!st.istNotizen(k.id)) k.id];
      expect(ids.length, greaterThanOrEqualTo(2));
      await tester.runAsync(() => st.legeVerteilerAn('Nachbarn', ids));
      await warte(tester);
    }

    Future<void> oeffneListe(WidgetTester tester) async {
      await tester.tap(find.text('Nachbarn'));
      await warte(tester, 600);
    }

    final text = find.byKey(const ValueKey('verteiler-text'));
    Future<void> tippe(WidgetTester tester, String was) async {
      final knopf = find
          .byWidgetPredicate((w) => w is Text && w.data?.toUpperCase() == was.toUpperCase())
          .last;
      await tester.ensureVisible(knopf);
      await tester.tap(knopf);
      await warte(tester, 600);
    }

    testWidgets('OHNE TEXT GRAU, zu lang vorher gesagt', (tester) async {
      await mitListe(tester);
      await oeffneListe(tester);
      await tippe(tester, 'Senden');
      expect(text, findsOneWidget, reason: 'das Blatt schloss sich, "an 0 gesendet"');
      expect(kern.gesendet, isEmpty);
      await tester.enterText(text, 'ä' * (kMaxTextBytes ~/ 2 + 3));
      await warte(tester);
      expect(zeileMit('3 Zeichen'), findsOneWidget);
      await tippe(tester, 'Senden');
      expect(kern.gesendet, isEmpty);
      expect(text, findsOneWidget);
      await warte(tester, 2400);
    });

    testWidgets('DOPPELKLICK AUF SENDEN: eine Nachricht je Person, und die App steht noch',
        (tester) async {
      await mitListe(tester);
      await oeffneListe(tester);
      await tester.enterText(text, 'Grillen am Samstag');
      await tester.pump();
      final knopf = find
          .byWidgetPredicate((w) => w is Text && w.data?.toUpperCase() == 'SENDEN')
          .last;
      await tester.ensureVisible(knopf);
      await tester.pump();
      await tester.tap(knopf);
      await tester.tap(knopf, warnIfMissed: false);
      await warte(tester, 600);
      expect(kern.gesendet.map((g) => g.$1), ids);
      expect(text, findsNothing);
      expect(find.byType(Home), findsOneWidget, reason: 'der Bildschirm ist schwarz');
      await warte(tester, 2400);
    });

    testWidgets('SCHEITERT ES BEI EINEM: Namen, Text bleibt, der zweite Versuch geht nur an ihn', (tester) async {
      await mitListe(tester);
      kern.scheitertBei.add(ids.last);
      await oeffneListe(tester);
      await tester.enterText(text, 'Grillen am Samstag');
      await tester.pump();
      await tippe(tester, 'Senden');
      expect(text, findsOneWidget, reason: 'der Text ist weg');
      expect(zeileMit('Nicht gesendet an:'), findsOneWidget);
      expect(kern.gesendet.map((g) => g.$1), ids.sublist(0, ids.length - 1));

      kern.gesendet.clear();
      kern.scheitertBei.clear();
      await tippe(tester, 'Senden');
      expect(kern.gesendet, [(ids.last, 'Grillen am Samstag')]);
      expect(text, findsNothing);
      await warte(tester, 2400);
    });

    testWidgets('WAEHREND ES SENDET, nimmt das Feld nichts Neues an', (tester) async {
      await mitListe(tester);
      kern.scheitertBei.add(ids.last);
      await oeffneListe(tester);
      await tester.enterText(text, 'Grillen am Samstag');
      await tester.pump();
      kern.halt = Completer();
      await tippe(tester, 'Senden');
      expect(tester.widget<TextField>(text).readOnly, isTrue,
          reason: 'der neue Text ginge danach nur an die Gescheiterten');
      kern.halt!.complete();
      await warte(tester, 600);
      expect(zeileMit('Nicht gesendet an:'), findsOneWidget);
      expect(tester.widget<TextField>(text).readOnly, isFalse);
      await warte(tester, 2400);
    });

    testWidgets('ERST HALB GESENDET, DANN DIE LISTE GEAENDERT: an alle, die ihn noch nicht haben', (tester) async {
      await auf(tester);
      // Ein dritter Kontakt; der Entwurfskern nimmt nach 1,2 s an.
      await st.kontaktHinzufuegen('zyxwvutsrqponmlkjihgfedcba9876543210');
      await tester.pump(const Duration(seconds: 2));
      await warte(tester);
      ids = [for (final k in st.aktiveKontakte) if (!st.istNotizen(k.id)) k.id];
      expect(ids.length, greaterThanOrEqualTo(3));
      // Der Letzte steht noch nicht drauf, und beim Vorletzten scheitert es.
      final (weg, neu) = (ids[ids.length - 2], ids.last);
      await tester.runAsync(
          () => st.legeVerteilerAn('Nachbarn', ids.sublist(0, ids.length - 1)));
      await warte(tester);
      kern.scheitertBei.add(weg);
      await oeffneListe(tester);
      await tester.enterText(text, 'Grillen am Samstag');
      await tester.pump();
      await tippe(tester, 'Senden');
      kern.gesendet.clear();
      kern.scheitertBei.clear();

      Future<void> kreuze(String id) async {
        await tippe(tester, 'Liste ändern');
        final zeile = find.byType(CheckboxListTile).at(ids.indexOf(id));
        await tester.ensureVisible(zeile);
        await tester.tap(zeile);
        await warte(tester);
        await tester.tap(tun);
        await warte(tester, 600);
      }

      // Runter mit dem, bei dem es scheiterte: jetzt haben ihn alle.
      await kreuze(weg);
      expect(zeileMit('Nicht gesendet an:'), findsNothing);
      expect(find.text('Alle auf dieser Liste haben die Nachricht schon.'), findsOneWidget);
      await tippe(tester, 'Senden');
      expect(kern.gesendet, isEmpty, reason: 'wer ihn hat, bekam ihn doppelt');
      expect(text, findsOneWidget);

      // Und ein Neuer drauf.
      await kreuze(neu);
      expect(zeileMit('Nicht gesendet an:'), findsOneWidget);
      await tippe(tester, 'Senden');
      expect(kern.gesendet, [(neu, 'Grillen am Samstag')],
          reason: 'wer neu auf der Liste stand, wurde still ausgelassen');
      expect(text, findsNothing);
      await warte(tester, 2400);
    });

    testWidgets('WEITERGETIPPT, WAEHREND ES NOCH LAEUFT: der neue Text geht an alle', (tester) async {
      await mitListe(tester);
      kern.scheitertBei.add(ids.last);
      kern.halt = Completer();
      await oeffneListe(tester);
      await tester.enterText(text, 'Grillen am Samstag');
      await tester.pump();
      await tippe(tester, 'Senden');
      await tester.enterText(text, 'Grillen am Sonntag');
      await tester.pump();
      kern.halt!.complete();
      kern.halt = null;
      await warte(tester, 600);
      expect(zeileMit('Nicht gesendet an:'), findsOneWidget);
      expect(kern.gesendet.map((g) => g.$2).toSet(), {'Grillen am Samstag'});

      kern.gesendet.clear();
      kern.scheitertBei.clear();
      await tippe(tester, 'Senden');
      expect(kern.gesendet, [for (final id in ids) (id, 'Grillen am Sonntag')],
          reason: 'der neue Text galt bei den anderen als schon gesendet');
      await warte(tester, 2400);
    });

    testWidgets('LOESCHEN FRAGT NACH', (tester) async {
      await mitListe(tester);
      await oeffneListe(tester);
      await tippe(tester, 'Liste löschen');
      expect(st.verteiler, hasLength(1));
      expect(find.text('„Nachbarn“ löschen?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('liste-weg')));
      await warte(tester, 600);
      expect(st.verteiler, isEmpty);
      await warte(tester, 2400);
    });

    testWidgets('AENDERN: Name und Personen', (tester) async {
      await mitListe(tester);
      await oeffneListe(tester);
      await tippe(tester, 'Liste ändern');
      expect(dialog, findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('verteiler-name')), 'Straße');
      final erste = find.byType(CheckboxListTile).first;
      expect(tester.widget<CheckboxListTile>(erste).value, isTrue);
      await tester.ensureVisible(erste);
      await tester.tap(erste);
      await warte(tester);
      await tester.tap(tun);
      await warte(tester, 600);
      expect(st.verteiler.single.name, 'Straße');
      expect(st.verteiler.single.mitglieder, hasLength(ids.length - 1));
      expect(find.text('Straße'), findsWidgets);
      await warte(tester, 2400);
    });

    for (final (groesse, schrift, sprache) in [
      (const Size(360, 640), 2.0, 'de'),
      (const Size(640, 360), 1.0, 'de'),
      (const Size(1280, 800), 1.5, 'en'),
    ]) {
      testWidgets('OHNE UEBERLAUF: $groesse, Schrift $schrift, $sprache', (tester) async {
        await mitListe(tester, sprache: sprache);
        await oeffneListe(tester);
        stelleGroesse(tester, groesse, schrift: schrift);
        await warte(tester);
        await tester.enterText(text, 'x' * (kMaxTextBytes + 1));
        await warte(tester);
        expect(tester.takeException(), isNull);
        await tippe(tester, sprache == 'de' ? 'Liste ändern' : 'Edit list');
        expect(tester.takeException(), isNull);
        expect(dialog, findsOneWidget);
        await warte(tester, 2400);
      });
    }
  });
}
