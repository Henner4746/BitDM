// chat_bedienung_test.dart — Komfort in der Unterhaltung (Erstnutzer-Paket
// "chat_bedienung", 20.12.2026): Entwurf je Chat, Befehlsliste, Uhr im
// Chatkopf, Wischen zum Antworten, weitere Reaktionen, Hinweis am
// Senden-Knopf und der Menueknopf beim Ueberfahren.
//
// Gegen den Entwurfskern (FakeMessengerCore). Seine zwei Demo-Kontakte
// stehen in der Liste als "…2L-X" (mit zwei Nachrichten) und "…-VQD" (leer).

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/errors.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/gestures.dart';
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

/// Ein Kern, bei dem sich die Frist nicht umstellen laesst.
class _FristKern extends FakeMessengerCore {
  bool kaputt = false;

  @override
  Future<void> setzeChatFrist(String contactId, Duration? frist) async {
    if (kaputt) throw UnknownContactException(contactId);
    return super.setzeChatFrist(contactId, frist);
  }
}

void main() {
  late AppState st;
  late _FristKern kern;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = _FristKern();
    st = AppState(kern)..funk = FunkAttrappe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Finder textEgalWie(String teil) => find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? '').toUpperCase().contains(teil.toUpperCase()));

  Finder zeile(String teil) =>
      find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains(teil));

  /// Laesst Kern und Animationen durchlaufen — wie in befehle_test.dart.
  /// `pumpAndSettle` geht nicht, weil der Einbrennschutz einen Dauerwecker hat.
  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  /// Vom Onboarding bis zur Chatliste — ohne boot und pumpWidget, damit es
  /// nach einem Loeschen ein zweites Mal geht.
  Future<void> legeAn(WidgetTester tester) async {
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
  }

  Future<void> oeffne(WidgetTester tester, String teil) async {
    await tester.tap(zeile(teil).first, warnIfMissed: false);
    await warte(tester, 600);
  }

  Future<void> zurListe(WidgetTester tester) async {
    await tester.tap(find.text('‹'));
    await warte(tester);
  }

  Future<void> inDieUnterhaltung(WidgetTester tester) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await legeAn(tester);
    await oeffne(tester, '2L-X');
  }

  String feld(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField).last).controller!.text;

  Future<void> tippe(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).last, text);
    await tester.pump();
  }

  /// Die Unterhaltung mit den zwei Demo-Nachrichten.
  String alice() => st.verlaeufe.keys.first;

  // ════════════════════════════════════════════════════════ Entwurf je Chat

  testWidgets('DER ENTWURF BLEIBT BEIM CHAT, NICHT BEIM FELD', (tester) async {
    await inDieUnterhaltung(tester);
    await tippe(tester, 'Halber Satz an Alice');
    await zurListe(tester);

    await oeffne(tester, 'VQD');
    expect(feld(tester), '',
        reason: 'der Text aus dem anderen Chat stand im falschen Chat bereit');
    await tippe(tester, 'Für Bob');
    await zurListe(tester);

    await oeffne(tester, '2L-X');
    expect(feld(tester), 'Halber Satz an Alice');
    await zurListe(tester);
    await oeffne(tester, 'VQD');
    expect(feld(tester), 'Für Bob');
    await warte(tester, 2400);
  });

  testWidgets('AUCH WORAUF DER ENTWURF ANTWORTET, BLEIBT BEIM CHAT', (tester) async {
    await inDieUnterhaltung(tester);
    await tester.longPress(find.text('Did you get the file?'));
    await warte(tester);
    await tester.tap(textEgalWie('Reply'));
    await warte(tester);
    expect(textEgalWie('Reply to'), findsOneWidget);

    await zurListe(tester);
    await oeffne(tester, 'VQD');
    expect(textEgalWie('Reply to'), findsNothing,
        reason: 'die Antwort auf eine Nachricht aus einem anderen Chat stand hier');
    await zurListe(tester);
    await oeffne(tester, '2L-X');
    expect(textEgalWie('Reply to'), findsOneWidget,
        reason: 'der Bezug ging beim Wechsel verloren');
    await warte(tester, 2400);
  });

  testWidgets('NACH DEM LOESCHEN DER IDENTITAET SIND ALLE ENTWUERFE WEG', (tester) async {
    await inDieUnterhaltung(tester);
    await zurListe(tester);
    await oeffne(tester, 'VQD');
    await tippe(tester, 'Geheimer Entwurf');
    await zurListe(tester);
    // Der Entwurf liegt jetzt im Gedaechtnis, nicht mehr im Feld.
    await oeffne(tester, '2L-X');

    await tester.runAsync(() => st.allesLoeschen());
    await warte(tester, 600);
    expect(find.text('CREATE IDENTITY'), findsOneWidget);

    // Der Entwurfskern legt dieselben Demo-Kontakte wieder an — ein
    // vergessener Entwurf kaeme also genau hier zurueck.
    await legeAn(tester);
    await oeffne(tester, 'VQD');
    expect(feld(tester), '', reason: 'der Entwurf der alten Identitaet kam zurueck');
    await warte(tester, 2400);
  });

  // ═════════════════════════════════════════════════════════ Befehlsliste

  testWidgets('"/" ZEIGT DIE BEFEHLE, UND DAS PLUS-MENUE SCHREIBT DAS "/"', (tester) async {
    await inDieUnterhaltung(tester);
    await tippe(tester, '/');
    expect(find.byKey(const ValueKey('befehl-timer')), findsOneWidget);
    expect(find.byKey(const ValueKey('befehl-poll')), findsOneWidget);
    await tippe(tester, '');
    await warte(tester);
    expect(find.byKey(const ValueKey('befehl-timer')), findsNothing);

    await tester.tap(find.text('+').last);
    await warte(tester);
    await tester.tap(find.text('Commands (/timer, /poll …)'));
    await warte(tester);
    expect(feld(tester), '/');
    expect(find.byKey(const ValueKey('befehl-timer')), findsOneWidget,
        reason: 'der Eintrag schrieb das "/", aber die Liste kam nicht');

    // Mit Text im Feld fehlt der Eintrag — er wuerde ihn ueberschreiben.
    await tippe(tester, 'Hallo');
    await tester.tap(find.text('+').last);
    await warte(tester);
    expect(find.text('Commands (/timer, /poll …)'), findsNothing);
    expect(feld(tester), 'Hallo');
    await warte(tester, 2400);
  });

  // ══════════════════════════════════════════════════════ Uhr im Chatkopf

  testWidgets('DIE UHR IM KOPF ZEIGT DIE FRIST UND OEFFNET DIE AUSWAHL', (tester) async {
    final semantik = tester.ensureSemantics();
    await inDieUnterhaltung(tester);
    final cid = alice();
    final uhr = find.byKey(const ValueKey('frist-knopf'));
    expect(uhr, findsOneWidget, reason: 'keine Uhr im Chatkopf');

    await tester.tap(uhr);
    await warte(tester);
    for (final k in ['std', 'off', '1h', '24h', '7d']) {
      expect(find.byKey(ValueKey('frist-$k')), findsOneWidget, reason: 'Auswahl ohne $k');
    }
    await tester.tap(find.byKey(const ValueKey('frist-off')));
    await warte(tester);
    expect(st.fristFuer(cid), isNull);
    expect(find.bySemanticsLabel('Disappearing messages: Off'), findsOneWidget);

    await tester.tap(uhr);
    await warte(tester);
    await tester.tap(find.byKey(const ValueKey('frist-1h')));
    await warte(tester);
    expect(st.fristFuer(cid), const Duration(hours: 1));
    expect(find.descendant(of: uhr, matching: find.text('1 hour')), findsOneWidget,
        reason: 'die Uhr zeigt nicht, dass eine Frist gilt');
    expect(find.bySemanticsLabel('Disappearing messages: 1 hour'), findsOneWidget);

    // Die gewaehlte steht mit Haken da; "Standard" folgt wieder den
    // Einstellungen.
    await tester.tap(uhr);
    await warte(tester);
    expect(find.descendant(of: find.byKey(const ValueKey('frist-1h')), matching: find.text('✓')),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('frist-std')));
    await warte(tester);
    expect(st.fristFuer(cid), st.einstellungen.messageLifetime);
    semantik.dispose();
    await warte(tester, 2400);
  });

  testWidgets('FRIST UMSTELLEN SCHEITERT: im Infoblatt und bei /timer steht es da',
      (tester) async {
    final satz = find.text(textFuer('en', 'chat_bedienung.frist_fehler'));
    await inDieUnterhaltung(tester);
    final vorher = st.fristFuer(alice());
    kern.kaputt = true;

    await tippe(tester, '/timer 1h');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await warte(tester);
    expect(satz, findsOneWidget, reason: '/timer');
    expect(st.letzterFehler, isNull, reason: 'es ging um keine Nachricht');
    expect(feld(tester), '/timer 1h', reason: 'der Befehl bleibt stehen');
    await tippe(tester, '');
    ScaffoldMessenger.of(tester.element(find.byType(TextField).last)).clearSnackBars();
    await warte(tester);

    await tester.tap(find.text('i').last);
    await warte(tester);
    final wahl = find.text('1 hour').last;
    await tester.ensureVisible(wahl);
    await tester.pump();
    await tester.tap(wahl);
    await warte(tester);
    expect(satz, findsOneWidget, reason: 'Infoblatt');
    expect(st.fristFuer(alice()), vorher);
    await warte(tester, 2400);
  });

  // ═══════════════════════════════════════════════ Wischen zum Antworten

  testWidgets('NACH RECHTS WISCHEN ANTWORTET — MIT DEM FINGER, NICHT MIT DER MAUS',
      (tester) async {
    await inDieUnterhaltung(tester);
    await tester.drag(find.text('Did you get the file?'), const Offset(120, 0));
    await warte(tester);
    expect(textEgalWie('Reply to'), findsOneWidget, reason: 'Wischen machte keine Antwort auf');

    await tippe(tester, 'Ja, gerade eben');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await warte(tester);
    final eigene = st.verlaufVon(alice()).where((m) => m.isMine).last;
    expect(eigene.text, 'Ja, gerade eben');
    expect(eigene.antwortAuf, st.verlaufVon(alice()).first.id,
        reason: 'der Bezug ging nicht mit');
    await warte(tester, 2400);

    // Ein kurzes Stueck reicht nicht — das ist Scrollen mit krummem Daumen.
    // (`.first`: die Nachricht steht jetzt zweimal da, als Blase und als
    // Zitat in der Antwort.)
    await tester.drag(find.text('Did you get the file?').first, const Offset(45, 0));
    await warte(tester);
    expect(textEgalWie('Reply to'), findsNothing);

    // Die Maus zieht keine Blase zur Seite.
    await tester.drag(find.text('Did you get the file?').first, const Offset(120, 0),
        kind: PointerDeviceKind.mouse);
    await warte(tester);
    expect(textEgalWie('Reply to'), findsNothing);
    await warte(tester, 2400);
  });

  // ═══════════════════════════════════════════════════ Weitere Reaktionen

  testWidgets('HINTER DEM "+" STEHEN WEITERE REAKTIONEN', (tester) async {
    await inDieUnterhaltung(tester);
    final m = st.verlaufVon(alice()).first;
    await tester.longPress(find.text('Did you get the file?'));
    await warte(tester);
    expect(find.byKey(const ValueKey('reaktionen-weitere')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('reaktion-mehr')));
    await warte(tester);
    expect(find.byKey(const ValueKey('reaktionen-weitere')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('reaktion-🔥')));
    await warte(tester);
    expect(st.reaktionenZu(alice(), m.id)[st.meineAdresse], '🔥');
    expect(find.text('🔥'), findsOneWidget, reason: 'unter der Blase steht keine Reaktion');

    // Ist die eigene eine der weiteren, steht die Auswahl gleich offen, und
    // dieselbe noch einmal nimmt sie zurueck.
    await tester.longPress(find.text('Did you get the file?'));
    await warte(tester);
    expect(find.byKey(const ValueKey('reaktionen-weitere')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reaktion-🔥')));
    await warte(tester);
    expect(st.reaktionenZu(alice(), m.id)[st.meineAdresse], isNull);
    await warte(tester, 2400);
  });

  // ═════════════════════════════════════════════ Hinweis am Senden-Knopf

  testWidgets('DER LEERE SENDEN-KNOPF SAGT, DASS HALTEN PLANT', (tester) async {
    await inDieUnterhaltung(tester);
    final vorher = st.verlaufVon(alice()).length;
    expect(find.text('Hold to schedule'), findsNothing);
    Future<void> tippeSenden() => tippeMikro(tester, 'senden-knopf');
    await tippeSenden();
    await warte(tester);
    expect(find.text('Hold to schedule'), findsOneWidget);
    expect(st.verlaufVon(alice()).length, vorher, reason: 'ein leerer Knopf schickte etwas');

    // Mit Text schickt derselbe Knopf, wie bisher.
    await tippe(tester, 'Mit Text');
    await tippeSenden();
    await warte(tester);
    expect(st.verlaufVon(alice()).where((m) => m.isMine).last.text, 'Mit Text');
    await warte(tester, 2400);
  });

  // ═══════════════════════════════════════ Menueknopf beim Ueberfahren

  testWidgets('BEIM UEBERFAHREN MIT DER MAUS ERSCHEINT DER MENUEKNOPF', (tester) async {
    await inDieUnterhaltung(tester);
    final m = st.verlaufVon(alice()).first;
    final knopf = find.byKey(ValueKey('menueknopf-${m.id}'));
    expect(knopf, findsNothing, reason: 'ohne Maus soll nichts zusaetzlich dastehen');

    final maus = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await maus.addPointer(location: Offset.zero);
    addTearDown(maus.removePointer);
    await maus.moveTo(tester.getCenter(find.text('Did you get the file?')));
    await tester.pump();
    expect(knopf, findsOneWidget);

    await tester.tap(knopf);
    await warte(tester);
    expect(find.byKey(const ValueKey('reaktion-mehr')), findsOneWidget,
        reason: 'der Knopf oeffnete das Menue nicht');
    await warte(tester, 2400);
  });
}
