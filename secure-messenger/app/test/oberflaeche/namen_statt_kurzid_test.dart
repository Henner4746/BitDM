// namen_statt_kurzid_test.dart — wer einem Kontakt einen Namen gegeben hat,
// sieht ihn ueberall, wo es um diesen Kontakt geht (Paket "liste", 22.12.2026).
//
// ANLASS: Beim Verteilen der Teile der zwoelf Woerter, bei der Fernloeschung,
// in Verteilerlisten und an Zahlungskarten stand nur "UBLF…5DR5". Gerade dort
// darf man den Falschen nicht erwischen.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

class FunkAttrappe implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

void main() {
  // DIE STELLEN HINTER EINER ANMELDUNG (Teile verschicken, Fernloeschung) sind
  // im Widget-Test nur ueber viele Umwege zu erreichen. Deshalb hier am
  // Quelltext: eine nackte Kurz-ID darf nur stehen, wo es keinen Namen geben
  // kann oder die ID selbst gemeint ist.
  test('KEINE NACKTE KURZ-ID AN NEUEN STELLEN DER OBERFLAECHE', () {
    const erlaubt = {
      // Die eine Stelle, die Name oder Kurz-ID waehlt.
      'spitznamen.dart': 1,
      // Die eigene ID.
      'einstellungen.dart': 1,
      // Der Name von damals steht davor (b.name).
      'blockieren.dart': 1,
      // Die beiden Anfragekarten: dort prueft man die ID.
      'chatliste.dart': 2,
    };
    final gefunden = <String, int>{};
    for (final f in Directory('lib/oberflaeche/home').listSync().whereType<File>()) {
      final n = RegExp(r'\bshortId\(adresseFormatiert\(')
          .allMatches(f.readAsStringSync())
          .length;
      if (n > 0) gefunden[f.uri.pathSegments.last] = n;
    }
    for (final MapEntry(key: datei, value: n) in gefunden.entries) {
      expect(n, lessThanOrEqualTo(erlaubt[datei] ?? 0),
          reason: '$datei: nimm kontaktTitel oder kontaktEinzeilig (spitznamen.dart)');
    }
  });

  group('auf dem Bildschirm', () {
    late AppState st;

    setUp(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('bitdm/fenster'), (_) async => true);
      st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
      st.dispose();
    });

    Future<void> warte(WidgetTester tester, [int ms = 400]) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(Duration(milliseconds: ms ~/ 2));
      }
    }

    /// Bis in die Chatliste; der erste Kontakt heisst danach "Oma Erna".
    Future<String> starte(WidgetTester tester) async {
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
      await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('CHATS'));
      await warte(tester);
      final id = st.aktiveKontakte.first.id;
      await tester.runAsync(() => st.setzeSpitzname(id, 'Oma Erna'));
      await warte(tester);
      return id;
    }

    testWidgets('in der Verteilerliste', (tester) async {
      final id = await starte(tester);
      await tester.runAsync(() => st.legeVerteilerAn('Familie', [id]));
      await warte(tester);
      await tester.tap(find.text('Familie'));
      await warte(tester);
      expect(find.text('OMA ERNA'), findsOneWidget);
    });

    testWidgets('beim Vorschlag nach "@" — in die Nachricht kommt er nicht',
        (tester) async {
      final id = await starte(tester);
      final g = (await tester.runAsync(() => st.legeGruppeAn('Wanderung', [id])))!;
      await warte(tester);
      await tester.tap(find.byKey(ValueKey('chat-$g')));
      await warte(tester);
      final vorschlag = find.byKey(ValueKey('erwaehne-${AppState.erwaehnungVon(id)}'));
      await tester.enterText(find.byType(TextField).last, 'Hallo @ern');
      await tester.pump();
      expect(vorschlag, findsOneWidget, reason: 'der Name findet sie nicht');
      expect(find.descendant(of: vorschlag, matching: find.textContaining('Oma Erna · ')),
          findsOneWidget);
      await tester.tap(vorschlag);
      await tester.pump();
      final text = tester.widget<TextField>(find.byType(TextField).last).controller!.text;
      expect(text, 'Hallo ${AppState.erwaehnungVon(id)} ');
      expect(text, isNot(contains('Erna')));
    });

    testWidgets('bei der Wahl der Vertrauenskontakte fuer die Fernloeschung',
        (tester) async {
      await starte(tester);
      await tester.tap(find.text('SETTINGS'));
      await warte(tester);
      await oeffneGruppe(tester, 'notfall');
      // "Set up" steht auch an anderen Karten; gemeint ist der in dieser.
      final karte = find
          .ancestor(
              of: find.text(textFuer('en', 'n_einst.fernloeschung')),
              matching: find.byType(Column))
          .at(1);
      final knopf = find
          .descendant(
              of: karte,
              matching: find.text(textFuer('en', 'wipeSetup').toUpperCase()))
          .first;
      await tester.ensureVisible(knopf);
      await tester.pump();
      await tester.tap(knopf);
      await warte(tester);
      expect(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.text('Oma Erna')),
          findsOneWidget);
    });

    testWidgets('in der Frage vor einer Loeschanfrage', (tester) async {
      final id = await starte(tester);
      await tester.tap(find.byKey(ValueKey('chat-$id')));
      await warte(tester);
      await tester.enterText(find.byType(TextField).last, '/wipe');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await warte(tester);
      expect(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.textContaining('Oma Erna · ')),
          findsOneWidget);
    });
  });
}
