// chat_export_ui_test.dart — "Chat exportieren" im Menue einer Unterhaltung:
// erst der Hinweis "nicht verschluesselt", dann Text oder Webseite, dann die
// Datei am Speichern-Weg. Von der Oberflaeche aus, gegen den Entwurfskern.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/dateien.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/main.dart';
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
  late Directory tmp;
  late _SpeicherAttrappe speicher;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_export_ui');
    speicher = _SpeicherAttrappe();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => tmp.path);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore(), dateien: speicher)..funk = FunkAttrappe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'), null);
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Finder textEgalWie(String teil) => find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? '').toUpperCase().contains(teil.toUpperCase()));

  /// Die Zeile des Demo-Kontakts, dessen Adresse auf "2L-X" endet.
  Finder zeile() => find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? '').contains('2L-X'));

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
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await warte(tester, 600);
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    // Seit 23.11.2026 fragt die App, bevor es ohne Schutz weitergeht (SEC-H1).
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CHATS'));
    await warte(tester);
  }

  Future<void> menueOeffnen(WidgetTester tester) async {
    await tester.longPress(zeile().first);
    await warte(tester);
    await tester.tap(textEgalWie('Export chat').last);
    await warte(tester);
  }

  /// Wartet, bis der Export wirklich fertig ist: die Meldung mit dem Ort
  /// kommt als Letztes, nach Schreiben, Speichern und Aufraeumen.
  ///
  /// AUF DIE BEDINGUNG UND NICHT AUF ZEIT: die Datei geht mit `flush` auf die
  /// echte Platte. Bis 21.12.2026 standen hier feste 300 ms, und auf dem
  /// Windows-Rechner der CI reichten sie einmal nicht.
  Future<void> bisGespeichert(WidgetTester tester) async {
    final ende = DateTime.now().add(const Duration(seconds: 20));
    while (textEgalWie('Saved:').evaluate().isEmpty) {
      if (DateTime.now().isAfter(ende)) {
        fail('der Export wurde in 20 s nicht fertig (Datei: ${speicher.name})');
      }
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Fuer "es passiert NICHTS": darauf laesst sich nur eine Weile warten.
  Future<void> ioAbwarten(WidgetTester tester) async {
    await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 300)));
    await warte(tester);
  }

  testWidgets('DER HINWEIS KOMMT VOR DEM EXPORT, ABBRECHEN SCHREIBT NICHTS',
      (tester) async {
    await zurListe(tester);
    await menueOeffnen(tester);
    expect(find.byKey(const ValueKey('export-dialog')), findsOneWidget);
    expect(textEgalWie('NOT encrypted'), findsOneWidget,
        reason: 'kein deutlicher Hinweis vor dem Export');
    expect(speicher.name, isNull, reason: 'es wurde schon vor der Antwort gespeichert');

    await tester.tap(find.text('Cancel'));
    await warte(tester);
    await ioAbwarten(tester);
    expect(find.byKey(const ValueKey('export-dialog')), findsNothing);
    expect(speicher.name, isNull);
  });

  testWidgets('ALS TEXT: DIE DATEI KOMMT AM SPEICHERN-WEG AN UND DIE MELDUNG SAGT WO',
      (tester) async {
    await zurListe(tester);
    await menueOeffnen(tester);
    await tester.tap(find.byKey(const ValueKey('export-text')));
    await bisGespeichert(tester);

    expect(speicher.name, endsWith('.txt'));
    expect(speicher.inhalt, contains('Did you get the file?'));
    expect(speicher.inhalt, contains('NOT encrypted'));
    expect(textEgalWie('Saved:'), findsOneWidget);
  });

  testWidgets('ALS WEBSEITE: ENDUNG .html', (tester) async {
    await zurListe(tester);
    await menueOeffnen(tester);
    await tester.tap(find.byKey(const ValueKey('export-html')));
    await bisGespeichert(tester);

    expect(speicher.name, endsWith('.html'));
    expect(speicher.inhalt, startsWith('<!DOCTYPE html>'));
  });
}

class _SpeicherAttrappe extends DateiWahl {
  String? name;
  String? inhalt;

  @override
  Future<GewaehlteDatei?> waehlen() async => null;
  @override
  Future<void> gibFrei(String zettel) async {}
  @override
  Future<bool> oeffne(String pfad, {String? name}) async => false;
  @override
  Future<String?> speichere(String quelle, String name) async {
    this.name = name;
    inhalt = utf8.decode(File(quelle).readAsBytesSync());
    return name;
  }
}
