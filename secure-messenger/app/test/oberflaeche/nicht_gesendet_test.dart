// nicht_gesendet_test.dart — was nicht hinausging, steht wieder im Feld.
//
// GEFUNDEN im Nachttest vom 22.12.2026 (t14-linux Fund 1): das Eingabefeld
// wird VOR dem Senden geleert, und jeder Fehler ausser "zu lang" flog
// unbeobachtet weg. Der Text war weg, und nirgends stand etwas.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/texte/n_verlauf.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/woerter_probe_hilfe.dart';

/// Ein Kern, der auf Wunsch nicht speichern kann.
class _KlemmenderKern extends FakeMessengerCore {
  Object? fehler;

  @override
  Future<Message> sendMessage(String contactId, String text,
      {String? antwortAuf,
      DateTime? um,
      bool geheim = false,
      bool weitergeleitet = false}) async {
    final f = fehler;
    if (f != null) throw f;
    return super.sendMessage(contactId, text,
        antwortAuf: antwortAuf,
        um: um,
        geheim: geheim,
        weitergeleitet: weitergeleitet);
  }
}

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
  late _KlemmenderKern kern;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = _KlemmenderKern();
    st = AppState(kern)..funk = FunkAttrappe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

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
    // "Senden" auf der Tastatur nimmt den Fokus weg; enterText allein holt
    // ihn beim zweiten Mal nicht zurueck (flutter_test merkt sich das Feld).
    tester.binding.focusedEditable = null;
    await tester.enterText(find.byType(TextField).last, text);
    await tester.pump();
  }

  Future<void> sende(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await warte(tester);
  }

  int anzahl() => st.verlaeufe.values.first.length;

  final hinweis = texteNVerlauf['en']!['n_verlauf.nichtGesendet']!;

  testWidgets('DER TEXT KOMMT ZURUECK UND ES STEHT DA, WARUM', (tester) async {
    await inDieUnterhaltung(tester);
    final vorher = anzahl();
    kern.fehler = StateError('Datenbank veraltet');
    await tippe(tester, 'Wichtige Nachricht');
    await sende(tester);

    expect(feld(tester), 'Wichtige Nachricht');
    expect(find.text(hinweis), findsOneWidget);
    expect(anzahl(), vorher);

    // Geht es wieder, geht genau dieser Text hinaus, und der Hinweis ist weg.
    kern.fehler = null;
    await tippe(tester, 'Wichtige Nachricht!');
    expect(find.text(hinweis), findsNothing);
    expect(tester.testTextInput.hasAnyClients, isTrue,
        reason: 'mit dem Hinweis verschwand der Fokus aus dem Feld');
    await sende(tester);
    expect(feld(tester), '');
    expect(anzahl(), vorher + 1);
    await warte(tester, 2400);
  });

  testWidgets('ZU LANG: auch der bleibt zum Kuerzen stehen', (tester) async {
    await inDieUnterhaltung(tester);
    final lang = 'x' * (kMaxTextBytes + 1);
    await tippe(tester, lang);
    await sende(tester);
    expect(feld(tester), lang);
    await warte(tester, 2400);
  });

  test('senden() sagt, ob es ging, und wirft nicht', () async {
    await st.boot();
    if (!st.hatIdentitaet) await st.identitaetAnlegen();
    kern.fehler = StateError('voll');
    final id = st.aktiveKontakte.first.id;
    expect(await st.senden(id, 'hallo'), isFalse);
    expect(st.letzterFehler, 'nichtGesendet');
    kern.fehler = null;
    expect(await st.senden(id, 'hallo'), isTrue);
  });
}
