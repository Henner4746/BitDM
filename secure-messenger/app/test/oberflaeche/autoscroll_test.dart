// autoscroll_test.dart — folgt die Unterhaltung dem, was dazukommt?
//
// ZWEI DINGE, DIE NICHT DASSELBE SIND
//
// BEIM OEFFNEN am Ende zu stehen ist kein Merkmal, sondern eine
// Selbstverstaendlichkeit. Die Liste hatte bisher gar keine Steuerung und
// begann oben — wer eine laengere Unterhaltung oeffnete, landete bei der
// aeltesten Nachricht und musste sich nach unten arbeiten. Das gilt
// unabhaengig vom Schalter.
//
// BEI EINER NEUEN NACHRICHT zu folgen ist dagegen Geschmackssache, und dafuer
// gibt es den Schalter. Steht er auf aus, bleibt die Ansicht stehen — ausser bei
// der, die man selbst gerade geschrieben hat (seit 25.12.2026).
//
// Ein Test, der nur das erste prueft, waere gruen, auch wenn der Schalter
// nichts tut. Deshalb stehen hier beide Richtungen.

import 'package:bitdm/app_state.dart';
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
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 40);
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

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(kern = FakeMessengerCore())..funk = FunkAttrappe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  /// Baut die App, geht durchs Onboarding und oeffnet die Unterhaltung.
  Future<void> inDieUnterhaltung(WidgetTester tester) async {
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
    await tester.tap(find.text('CHATS'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(
        find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 600));
  }

  /// Die Bildlaufsteuerung der Nachrichtenliste.
  ScrollController liste(WidgetTester tester) {
    final c = tester
        .widget<CustomScrollView>(find.byKey(const ValueKey('verlaufsliste')))
        .controller;
    expect(c, isNotNull, reason: 'die Nachrichtenliste hat keine Steuerung');
    return c!;
  }

  /// Schreibt eine Nachricht und schickt sie ab — ueber das Eingabefeld, also
  /// so, wie ein Mensch es tut.
  Future<void> schreibe(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).first, text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    // DREI PUMPSCHRITTE, UND DER DRITTE IST DER WICHTIGE.
    //
    // Der erste bringt die Nachricht in die Liste, der zweite loest den
    // Rueckruf nach dem Bau aus — DORT beginnt der Bildlauf. Ohne einen
    // dritten wird die begonnene Bewegung nie weitergerechnet, und der Test
    // liest den Stand von davor.
    //
    // Nachgemessen: die Ausgabe endete mit "animiere nach 1382.5", waehrend
    // die Pruefung 0.0 sah. Es lag nicht am Programm.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Fuellt die Unterhaltung, bis sie ueberlaeuft — vorher gibt es nichts zu
  /// scrollen, und jeder Vergleich waere 0 gegen 0.
  Future<void> fuelle(WidgetTester tester) async {
    for (var i = 0; i < 14; i++) {
      await schreibe(tester, 'Nachricht $i');
    }
  }

  testWidgets('BEIM OEFFNEN STEHT DIE NEUESTE NACHRICHT DA', (tester) async {
    await inDieUnterhaltung(tester);
    await fuelle(tester);
    // DIE LISTE STEHT AUF DEM KOPF (verlaufsliste.dart): das Ende ist ihr
    // kleinster Wert, die aelteste Nachricht ihr groesster.
    expect(liste(tester).position.maxScrollExtent, greaterThan(0),
        reason: 'die Unterhaltung laeuft gar nicht ueber — der Test misst '
            'nichts');

    // Zurueck zur Liste und wieder hinein: das ist der Weg, auf dem die alte
    // Fassung oben landete.
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(
        find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 600));

    final c = liste(tester);
    expect(c.offset, closeTo(c.position.minScrollExtent, 1),
        reason: 'die Unterhaltung geht bei der aeltesten Nachricht auf');
  });

  testWidgets('MIT DEM SCHALTER FOLGT SIE EINER NEUEN NACHRICHT',
      (tester) async {
    await inDieUnterhaltung(tester);
    await fuelle(tester);
    expect(st.einstellungen.autoScroll, isTrue, reason: 'ab Werk an');

    // Nach oben wegscrollen, damit ein Nachfuehren ueberhaupt sichtbar waere.
    liste(tester).jumpTo(liste(tester).position.maxScrollExtent);
    await tester.pump(const Duration(milliseconds: 200));

    await schreibe(tester, 'die neueste');

    // AUF DEN PIXEL GENAU, seit die Liste ihr Ende selbst haelt: auch die
    // Antwort, die das Gegenueber der Attrappe gleich hinterherschickt,
    // aendert daran nichts.
    final c = liste(tester);
    expect(c.offset, closeTo(c.position.minScrollExtent, 1),
        reason: 'wer selbst schreibt, will sehen, was er geschrieben hat');
  });

  testWidgets('OHNE DEN SCHALTER BLEIBT SIE STEHEN', (tester) async {
    await inDieUnterhaltung(tester);
    await fuelle(tester);

    await st.setzeEinstellungen(
        st.einstellungen.copyWith(autoScroll: false));
    await tester.pump(const Duration(milliseconds: 200));

    liste(tester).jumpTo(liste(tester).position.maxScrollExtent);
    await tester.pump(const Duration(milliseconds: 200));
    // DIE NACHRICHT IM BLICK, nicht die Zahl: beim Verankern darf sich der
    // Zaehlwert aendern, das Bild nicht.
    final oben = find.text('Nachricht 1');
    final vorher = tester.getRect(oben);

    kern.simuliereGruppenpost(
        st.offeneUnterhaltung!, st.offeneUnterhaltung!, 'noch eine');
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    // Die Gegenprobe zum Fall darueber. Ohne sie waere der Test auch dann
    // gruen, wenn der Schalter gar nichts bewirkt.
    expect(tester.getRect(oben), vorher,
        reason: 'der Schalter steht auf aus, die Ansicht ist trotzdem '
            'gesprungen');
  });
}
