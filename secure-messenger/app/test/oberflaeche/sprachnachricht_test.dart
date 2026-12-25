// sprachnachricht_test.dart — Mikrofonknopf, Aufnahme, Versand, Abspielknopf.
//
// Der Kanal zu SprachKanal.kt ist nachgebildet: aufnehmen kann ein Testlauf
// nicht, und der Kanal selbst ist zehn Zeilen MediaRecorder. Geprueft wird,
// was BitDM gehoert: dass der Knopf nur erscheint, wo es den Kanal gibt, dass
// Aufnehmen und Schicken in der richtigen Reihenfolge laufen, und dass die
// Aufnahme als Sprachnachricht im Verlauf steht.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/sprache.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/sende_stelle.dart';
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
  final aufrufe = <String>[];
  var zuKurz = false;
  var inhalt = List.filled(2048, 1);
  var ms = 3000;
  const kanal = MethodChannel('bitdm/sprache');

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_sprache');
    aufrufe.clear();
    zuKurz = false;
    inhalt = List.filled(2048, 1);
    ms = 3000;
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    bote.setMockMethodCallHandler(kanal, (c) async {
      aufrufe.add(c.method);
      switch (c.method) {
        case 'verfuegbar':
          return true;
        case 'rechte':
          return 'ja';
        case 'starte':
          return true;
        case 'stoppe':
          if (zuKurz) return null;
          final f = File('${tmp.path}/aufnahme.m4a')..writeAsBytesSync(inhalt);
          return {'pfad': f.path, 'ms': ms};
      }
      return null;
    });
    st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
  });

  tearDown(() {
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    bote.setMockMethodCallHandler(kanal, null);
    st.dispose();
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Future<void> inDenChat(WidgetTester tester) async {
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
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(
        find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await warte(tester, 600);
  }

  testWidgets('ZU KURZ AUFGENOMMEN: die App sagt es', (tester) async {
    await inDenChat(tester);
    final vorher = st.verlaufVon(st.verlaeufe.keys.first).length;
    zuKurz = true;
    await tippeMikro(tester);
    await warte(tester);
    await tippeMikro(tester, 'mikro-laeuft');
    await warte(tester);
    expect(aufrufe.last, 'stoppe');
    expect(st.verlaufVon(st.verlaeufe.keys.first).length, vorher);
    expect(find.text(textFuer('en', 'n_verlauf.aufnahmeKurz')), findsOneWidget);
    await warte(tester, 2400);
  });

  // Android liefert auch nach wenigen Zehntelsekunden eine Datei.
  testWidgets('UNTER EINER SEKUNDE geht nichts hinaus, und die Datei ist weg',
      (tester) async {
    await inDenChat(tester);
    final vorher = st.verlaufVon(st.verlaeufe.keys.first).length;
    ms = 999;
    await tippeMikro(tester);
    await warte(tester);
    await tippeMikro(tester, 'mikro-laeuft');
    await warte(tester);
    expect(aufrufe.last, 'stoppe');
    expect(find.text(textFuer('en', 'n_verlauf.aufnahmeKurz')), findsOneWidget);
    expect(st.verlaufVon(st.verlaeufe.keys.first).length, vorher);
    expect(File('${tmp.path}/aufnahme.m4a').existsSync(), isFalse);
    await warte(tester, 2400);
  });

  test('EINE SEKUNDE GESTOPPT, ABER KUERZER IN DER DATEI: an der Nachricht stuende 0:00',
      () async {
    List<int> u32(int n) => [n >> 24 & 255, n >> 16 & 255, n >> 8 & 255, n & 255];
    List<int> atom(String art, List<int> i) =>
        [...u32(i.length + 8), ...art.codeUnits, ...i];
    List<int> ton(int ms) => atom('moov',
        atom('mvhd', [...List.filled(12, 0), ...u32(1000), ...u32(ms), ...List.filled(80, 0)]));
    ms = 1010;
    inhalt = ton(980);
    expect(await Sprache.stoppe(), isNull);
    expect(File('${tmp.path}/aufnahme.m4a').existsSync(), isFalse);
    inhalt = ton(1000);
    expect(await Sprache.stoppe(), isNotNull);
  });

  test('ab genau einer Sekunde gilt sie', () async {
    ms = 1000;
    expect((await Sprache.stoppe())?.dauer, const Duration(seconds: 1));
  });

  testWidgets('AUFNEHMEN, SCHICKEN, UND ES STEHT ALS SPRACHNACHRICHT DA',
      (tester) async {
    await inDenChat(tester);
    expect(st.spracheMoeglich, isTrue);
    expect(find.byKey(const ValueKey('mikro-bereit')), findsOneWidget, reason: 'kein Mikrofonknopf');

    await tippeMikro(tester);
    await warte(tester);
    expect(aufrufe, containsAllInOrder(['rechte', 'starte']),
        reason: 'erst fragen, dann aufnehmen');
    expect(find.byKey(const ValueKey('mikro-laeuft')), findsOneWidget, reason: 'keine laufende Aufnahme zu sehen');

    await tippeMikro(tester, 'mikro-laeuft');
    // Der Versand wechselt zwischen echter Datei-Ein/Ausgabe (Laenge lesen)
    // und kuenstlicher Testzeit (die Fortschrittsschritte des Entwurfskerns).
    // Beides braucht seine eigenen Runden.
    for (var i = 0; i < 6; i++) {
      await warte(tester, 400);
    }
    expect(aufrufe.last, 'stoppe');

    final verlauf = st.verlaufVon(st.verlaeufe.keys.first);
    expect(verlauf.any((m) => sprachName.hasMatch(m.text)), isTrue,
        reason: 'die Aufnahme steht nicht als Sprachnachricht im Verlauf — '
            'Fehler=${st.letzterFehler}, schwebend=${st.schwebendeKennung}, '
            'verlauf=${verlauf.map((m) => m.text).toList()}');
    expect(
        find.byWidgetPredicate((w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('sprache-spielen-')),
        findsOneWidget,
        reason: 'kein Abspielknopf');
  });

  testWidgets('OHNE KANAL (RECHNER, BROWSER) GIBT ES KEINEN KNOPF', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, null);
    await tester.runAsync(() async => st.pruefeSprache());
    expect(st.spracheMoeglich, isFalse);
  });
}
