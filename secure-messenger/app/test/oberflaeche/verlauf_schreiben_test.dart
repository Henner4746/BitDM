// verlauf_schreiben_test.dart — die Schreibzeile (Nacht vom 22.12.2026):
// der Text geht erst weg, wenn das Senden angenommen ist; am Handy macht die
// Eingabetaste eine neue Zeile, am Rechner schickt sie; der Fokus bleibt.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/store/encrypted_database.dart' show StaleStateException;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/verlauf_hilfe.dart';

void main() {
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

  TextField feld(WidgetTester tester) => tester.widget<TextField>(schreibfeld);
  String text(WidgetTester tester) => feld(tester).controller!.text;
  bool fokus(WidgetTester tester) => feld(tester).focusNode!.hasFocus;

  Future<void> hinein(WidgetTester tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(6);
    await oeffnePartner(tester);
  }

  testWidgets('ZU LANG: DER TEXT BLEIBT STEHEN, UND ES STEHT DA, UM WIE VIEL', (tester) async {
    await hinein(tester);
    // 4100 Zeichen, davon 10 Umlaute: 4110 Bytes, erlaubt sind 4096.
    final lang = '${'a' * 4090}${'ü' * 10}';
    await tester.enterText(schreibfeld, lang);
    await tippeSenden(tester);
    await warte(tester);

    expect(text(tester), lang, reason: 'der Text war weg, obwohl nichts hinausging');
    // Von hinten gekuerzt: sieben Umlaute sind die vierzehn Bytes zu viel.
    expect(find.text('That message is too long. Shorten it by about 7 characters.'),
        findsOneWidget);
    expect(kern.verlauf.length, 6);

    // Kuerzen: der Hinweis geht von selbst, und der Fokus bleibt dabei.
    await tester.enterText(schreibfeld, 'a' * 4000);
    await warte(tester);
    expect(zeileMit('too long'), findsNothing);
    expect(fokus(tester), isTrue,
        reason: 'mit dem Fehlerkasten verschwand auch der Fokus');
    await tippeSenden(tester);
    await warte(tester);
    expect(text(tester), '');
    expect(kern.verlauf.last.text, 'a' * 4000);
  });

  testWidgets('SCHEITERT DIE ABLAGE, STEHT DER TEXT NOCH DA UND EINE MELDUNG', (tester) async {
    await hinein(tester);
    kern.wirf = const StaleStateException(164, 172);
    await tester.enterText(schreibfeld, 'Bin um acht da');
    await tippeSenden(tester);
    await warte(tester);

    expect(text(tester), 'Bin um acht da',
        reason: 'die Nachricht verschwand ohne ein Wort');
    expect(zeileMit('Not sent. Your text is still in the field.'), findsOneWidget);
    expect(kern.verlauf.length, 6);

    // Noch einmal: diesmal geht es, und die Meldung ist weg.
    await tippeSenden(tester);
    await warte(tester);
    expect(text(tester), '');
    expect(zeileMit('Not sent.'), findsNothing);
    expect(kern.verlauf.last.text, 'Bin um acht da');
    expect(st.verlaufVon(kern.partner!).last.text, 'Bin um acht da');
  });

  testWidgets('ZWEIMAL SCHNELL SENDEN SCHICKT EINMAL', (tester) async {
    await hinein(tester);
    await tester.enterText(schreibfeld, 'einmal');
    await tippeSenden(tester);
    await tippeSenden(tester);
    await warte(tester);
    expect(kern.verlauf.where((m) => m.text == 'einmal').length, 1);
  });

  testWidgets('AM HANDY MACHT DIE EINGABETASTE EINE NEUE ZEILE', (tester) async {
    await hinein(tester);
    final f = feld(tester);
    expect(f.textInputAction, TextInputAction.newline);
    expect(f.keyboardType, TextInputType.multiline);
    expect(f.minLines, 1);
    expect(f.maxLines, 5);
    expect(fokus(tester), isFalse,
        reason: 'beim Oeffnen eines Chats soll keine Tastatur aufspringen');

    await tester.enterText(schreibfeld, 'erste\nzweite');
    await tester.testTextInput.receiveAction(TextInputAction.newline);
    await warte(tester);
    expect(kern.verlauf.length, 6, reason: 'die Eingabetaste hat abgeschickt');

    await tippeSenden(tester);
    await warte(tester);
    expect(kern.verlauf.last.text, 'erste\nzweite');
    expect(fokus(tester), isTrue, reason: 'nach dem Senden ging die Tastatur zu');
  });

  testWidgets('/shrug ALS ANTWORT TRAEGT DAS ZITAT, UND DIE LEISTE IST DANACH WEG', (tester) async {
    await hinein(tester);
    await tester.longPress(find.text('Zeile 4'));
    await warte(tester);
    await tester.tap(find.text('Reply'));
    await warte(tester);
    await tester.enterText(schreibfeld, '/shrug na gut');
    await tester.pump();
    await tippeSenden(tester);
    await warte(tester);
    expect(kern.verlauf.last.text, r'na gut ¯\_(ツ)_/¯');
    expect(kern.verlauf.last.antwortAuf, 'z4', reason: 'das Zitat ging verloren');
    expect(find.text('REPLY TO'), findsNothing);
  });

  testWidgets('EIN BEFEHL MIT TIPPFEHLER BLEIBT IM FELD STEHEN', (tester) async {
    await hinein(tester);
    await tester.enterText(schreibfeld, '/timer 5x');
    await tester.pump();
    await tippeSenden(tester);
    await warte(tester);
    expect(text(tester), '/timer 5x');
    expect(kern.verlauf, hasLength(6), reason: 'der Befehl ging als Nachricht hinaus');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('EIN BEFEHL LAESST SICH NICHT PLANEN, DAS SCHULTERZUCKEN SCHON', (tester) async {
    await hinein(tester);
    final knopf = tester.getTopLeft(sendeknopf) + const Offset(6, 24);
    await tester.enterText(schreibfeld, '/timer 1h');
    await tester.pump();
    await tester.longPressAt(knopf);
    await warte(tester);
    expect(find.text('Commands cannot be scheduled.'), findsOneWidget);
    expect(find.byType(DatePickerDialog), findsNothing);
    expect(text(tester), '/timer 1h');
    // Der Hinweis liegt ueber dem Feld, bis er ganz verschwunden ist.
    await tester.pump(const Duration(seconds: 3));
    await warte(tester, 1000);

    await tester.enterText(schreibfeld, '/shrug');
    await tester.pump();
    await tester.longPressAt(knopf);
    await warte(tester);
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  testWidgets('ANTWORTEN MACHT DAS FELD BEREIT, ZURUECK BRICHT ERST DIE ANTWORT AB',
      (tester) async {
    await hinein(tester);
    await tester.longPress(find.text('Zeile 4'));
    await warte(tester);
    await tester.tap(find.text('Reply'));
    await warte(tester);
    expect(find.text('REPLY TO'), findsOneWidget);
    expect(fokus(tester), isTrue, reason: 'nach "Antworten" ging keine Tastatur auf');

    await tester.binding.handlePopRoute();
    await warte(tester);
    expect(find.text('REPLY TO'), findsNothing);
    expect(schreibfeld, findsOneWidget, reason: 'der ganze Chat ging zu');
  });

  group('am Rechner', () {
    testWidgets('EINGABE SCHICKT, DER FOKUS BLEIBT IM FELD', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      try {
        stelleGroesse(tester, const Size(1280, 800));
        await hinein(tester);
        expect(feld(tester).textInputAction, TextInputAction.send);
        expect(fokus(tester), isTrue,
            reason: 'beim Oeffnen des Chats musste man erst ins Feld klicken');

        await tester.enterText(schreibfeld, 'eins');
        await tester.testTextInput.receiveAction(TextInputAction.send);
        await warte(tester);
        expect(kern.verlauf.last.text, 'eins');
        expect(text(tester), '');
        expect(fokus(tester), isTrue,
            reason: 'der naechste Satz ging ins Leere, ein "?" oeffnete die Hilfe');

        // Auch nach einem Klick auf den Knopf.
        await tester.enterText(schreibfeld, 'zwei');
        await tippeSenden(tester, art: PointerDeviceKind.mouse);
        await warte(tester);
        expect(kern.verlauf.last.text, 'zwei');
        expect(fokus(tester), isTrue);

        await tester.enterText(schreibfeld, 'drei');
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(text(tester), 'drei\n');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('ESCAPE BRICHT DIE ANTWORT AB, NICHT DEN CHAT', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      try {
        stelleGroesse(tester, const Size(700, 800));
        await hinein(tester);
        await tester.tap(find.text('Zeile 4'), buttons: kSecondaryButton);
        await warte(tester);
        await tester.tap(find.text('Reply'));
        await warte(tester);
        expect(find.text('REPLY TO'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await warte(tester);
        expect(find.text('REPLY TO'), findsNothing);
        expect(schreibfeld, findsOneWidget);
        expect(fokus(tester), isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}
