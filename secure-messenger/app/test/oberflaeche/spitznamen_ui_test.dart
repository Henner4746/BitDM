// spitznamen_ui_test.dart — "Name fuer dich" in der Oberflaeche.
//
// DIE LUECKE: Kontakte erschienen nur als "BITD…2L-X". Sechs von zehn
// Erstnutzern im Dezember 2026 kamen daran nicht vorbei, und mit
// Screenreader klangen alle Kontakte gleich. Dieser Test tippt den ganzen
// Weg: Blatt oeffnen, Namen geben, und ihn dann in Chatliste, Kopfzeile,
// Gruppenblatt und ueber der Blase in einer Gruppe wiederfinden — immer mit
// der Kurz-ID daneben.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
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
  late FakeMessengerCore kern;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = FakeMessengerCore();
    st = AppState(kern)..funk = FunkAttrappe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Finder textEgalWie(String teil) => find.byWidgetPredicate((w) =>
      w is Text &&
      (w.data ?? w.textSpan?.toPlainText() ?? '')
          .toUpperCase()
          .contains(teil.toUpperCase()));

  /// Die Kurz-ID des Demo-Kontakts, wie die App sie schreibt ("BITD…2L-X").
  Finder kurzId() => textEgalWie('2L-X');

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  /// Der Demo-Kontakt, dessen Adresse auf "q2lx" endet.
  String demo() => st.aktiveKontakte.firstWhere((k) => k.id.endsWith('q2lx')).id;

  Future<void> starte(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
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

  Future<void> inDieUnterhaltung(WidgetTester tester) async {
    await tester.tap(kurzId().first, warnIfMissed: false);
    await warte(tester, 600);
  }

  /// Oeffnet das Blatt ueber "DETAILS" in der Kopfzeile (siehe
  /// kontakt_entfernen_test.dart, warum nicht ueber die Adresse).
  Future<void> oeffneBlatt(WidgetTester tester) async {
    await tester.tap(find.textContaining('DETAILS').first, warnIfMissed: false);
    await warte(tester, 600);
  }

  Future<void> setzeImDialog(WidgetTester tester, String name) async {
    await tester.enterText(find.byKey(const ValueKey('spitzname-feld')), name);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('spitzname-speichern')));
    await warte(tester, 600);
  }

  testWidgets('UNTER DER LISTE steht, dass es Namen gibt — nicht mehr das Gegenteil',
      (tester) async {
    await starte(tester);
    expect(textEgalWie('only you see'), findsOneWidget);
    expect(textEgalWie('There are no names'), findsNothing,
        reason: 'der alte Satz "Namen gibt es nicht" steht noch da');
  });

  testWidgets('NAME GEBEN im Blatt, und er steht in Kopfzeile und Liste',
      (tester) async {
    await starte(tester);
    await inDieUnterhaltung(tester);
    final cid = demo();
    await oeffneBlatt(tester);

    expect(find.byKey(const ValueKey('spitzname-bereich')), findsOneWidget,
        reason: 'im Blatt des Kontakts fehlt "Name fuer dich"');
    expect(textEgalWie('Name for you'), findsWidgets);
    expect(textEgalWie('never sent'), findsWidgets,
        reason: 'der Hinweis, dass der Name das Geraet nicht verlaesst, fehlt');

    await tester.tap(textEgalWie('Add name'));
    await warte(tester);
    await setzeImDialog(tester, '  Grandma   Erna ');
    expect(st.spitznameVon(cid), 'Grandma Erna', reason: 'geglaettet gespeichert');
    expect(find.byKey(const ValueKey('spitzname-anzeige')), findsOneWidget);
    expect(
        tester.widget<Text>(find.byKey(const ValueKey('spitzname-anzeige'))).data,
        'Grandma Erna');

    // Blatt zu: die Kopfzeile zeigt den Namen UND weiter die Kurz-ID.
    await tester.tap(textEgalWie('Close').last);
    await warte(tester);
    expect(find.text('Grandma Erna'), findsWidgets);
    expect(kurzId(), findsWidgets, reason: 'die Kurz-ID ist aus der Kopfzeile verschwunden');

    // Zurueck in die Liste: dasselbe dort.
    await tester.tap(find.text('‹').first);
    await warte(tester, 600);
    expect(find.text('Grandma Erna'), findsOneWidget,
        reason: 'die Chatliste zeigt den Namen nicht');
    expect(kurzId(), findsWidgets,
        reason: 'die Kurz-ID muss als zweite Zeile stehen bleiben');

    // DIE VORLESEFUNKTION LIEST DEN NAMEN.
    final semantik = tester.ensureSemantics();
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('Grandma Erna')), findsWidgets);
    semantik.dispose();
  });

  testWidgets('NAME LOESCHEN: danach steht wieder nur die Kurz-ID',
      (tester) async {
    await starte(tester);
    final cid = demo();
    await tester.runAsync(() => st.setzeSpitzname(cid, 'Grandma Erna'));
    await warte(tester);
    expect(find.text('Grandma Erna'), findsOneWidget);

    await tester.tap(find.text('Grandma Erna'));
    await warte(tester, 600);
    await oeffneBlatt(tester);
    await tester.tap(textEgalWie('Change name'));
    await warte(tester);
    await tester.tap(find.byKey(const ValueKey('spitzname-loeschen')));
    await warte(tester, 600);

    expect(st.spitznameVon(cid), isNull);
    expect(find.text('Grandma Erna'), findsNothing);
    expect(textEgalWie('No name yet'), findsOneWidget);
  });

  testWidgets('ABBRECHEN aendert nichts, ein leeres Feld loescht', (tester) async {
    await starte(tester);
    final cid = demo();
    await inDieUnterhaltung(tester);
    await oeffneBlatt(tester);

    await tester.tap(textEgalWie('Add name'));
    await warte(tester);
    await tester.enterText(find.byKey(const ValueKey('spitzname-feld')), 'Max');
    await tester.tap(textEgalWie('Cancel').last);
    await warte(tester, 600);
    expect(st.spitznameVon(cid), isNull, reason: 'Abbrechen hat gespeichert');

    await tester.tap(textEgalWie('Add name'));
    await warte(tester);
    await setzeImDialog(tester, 'Max');
    expect(st.spitznameVon(cid), 'Max');

    await tester.tap(textEgalWie('Change name'));
    await warte(tester);
    await setzeImDialog(tester, '   ');
    expect(st.spitznameVon(cid), isNull, reason: 'ein leeres Feld heisst loeschen');
  });

  testWidgets('IN GRUPPEN: Absender ueber der Blase und Mitgliederliste',
      (tester) async {
    await starte(tester);
    final cid = demo();
    late String gid;
    await tester.runAsync(() async {
      await st.setzeSpitzname(cid, 'Grandma Erna');
      gid = await st.legeGruppeAn('Family', [cid]);
    });
    kern.simuliereNachricht(Message(
        id: 'g1',
        chatId: gid,
        senderId: cid,
        text: 'Hello everyone',
        isMine: false,
        timestamp: DateTime.now().toUtc()));
    await warte(tester, 600);

    await tester.tap(find.text('Family').first);
    // Lange genug, dass die frische Nachricht ihren Entschluesselungs-Effekt
    // hinter sich hat.
    await warte(tester, 2400);
    expect(st.verlaufVon(gid).map((m) => m.text), contains('Hello everyone'),
        reason: 'die Gruppennachricht ist nicht angekommen');
    // Ueber der Blase: der Name, und die Kurz-ID dahinter.
    final absender = find.byWidgetPredicate((w) =>
        w is Text &&
        w.textSpan != null &&
        w.textSpan!.toPlainText().contains('Grandma Erna'));
    expect(absender, findsOneWidget, reason: 'der Absender zeigt den Namen nicht');
    expect(tester.widget<Text>(absender).textSpan!.toPlainText(), contains('2L-X'),
        reason: 'die Kurz-ID gehoert neben den Namen');

    // Das Gruppenblatt: Mitglied mit Namen, Kurz-ID darunter.
    await tester.tap(find.text('Family').first, warnIfMissed: false);
    await warte(tester, 600);
    expect(textEgalWie('members'), findsWidgets, reason: 'das Gruppenblatt ist nicht offen');
    expect(find.text('Grandma Erna'), findsOneWidget,
        reason: 'die Mitgliederliste zeigt den Namen nicht');
    expect(find.text(kurzIdVon(cid)), findsWidgets);
  });
}

/// Die Kurz-ID wie in der App ("BITD…2L-X").
String kurzIdVon(String adresse) {
  final f = adresseFormatiert(adresse);
  return '${f.substring(0, 4)}…${f.substring(f.length - 4)}';
}
