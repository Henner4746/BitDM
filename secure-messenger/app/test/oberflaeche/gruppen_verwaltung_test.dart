// gruppen_verwaltung_test.dart — das Gruppenblatt nach der
// Erstnutzer-Bewertung vom 20.12.2026: Entfernen mit Rueckfrage, die Liste
// "Ausgetreten" mit "Wieder aufnehmen", Anheften/Stumm/Frist im Blatt,
// antippbare Haken in der Gruppe und die Verteilerliste als Weg ueber 20.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/errors.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/woerter_probe_hilfe.dart';

class _FunkAttrappe implements Nahfunk {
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
  late _FristKern kern;
  late AppState st;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = _FristKern();
    st = AppState(kern)..funk = _FunkAttrappe();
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
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CHATS'));
    await warte(tester);
  }

  /// Die beiden aktiven Demo-Kontakte.
  List<String> kontakte() => st.aktiveKontakte
      .map((k) => k.id)
      .where((id) => !st.istNotizen(id))
      .toList();

  /// Legt die Gruppe an, oeffnet sie und dann ihr Blatt.
  Future<String> zumBlatt(WidgetTester tester, String name, List<String> mitglieder) async {
    final gid = (await tester.runAsync(() => st.legeGruppeAn(name, mitglieder)))!;
    await warte(tester);
    await tester.tap(find.text(name).first);
    await warte(tester, 600);
    await tester.tap(find.text('i').last);
    await warte(tester);
    return gid;
  }

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await warte(tester);
  }

  testWidgets('ENTFERNEN: KNOPF MIT TEXT, UND ERST NACH DER RUECKFRAGE',
      (tester) async {
    await zurListe(tester);
    final [a, b] = kontakte();
    final gid = await zumBlatt(tester, 'Verein', [a, b]);

    expect(find.text('×'), findsNothing, reason: 'das stille "×" ist zurueck');
    final knopf = find.byKey(ValueKey('gruppe-entfernen-$a'));
    expect(knopf, findsOneWidget);
    expect(find.descendant(of: knopf, matching: find.text('Remove')), findsOneWidget,
        reason: 'der Knopf sagt, was er tut');

    // Abbrechen laesst alles, wie es war.
    await tippe(tester, knopf);
    expect(find.textContaining('Remove '), findsOneWidget, reason: 'keine Rueckfrage');
    await tester.tap(find.text('Cancel'));
    await warte(tester);
    expect(st.gruppeZu(gid)!.mitglieder, contains(a));

    // Erst das Ja entfernt.
    await tippe(tester, knopf);
    await tester.tap(find.byKey(const ValueKey('gruppe-entfernen-ja')));
    await warte(tester);
    expect(st.gruppeZu(gid)!.mitglieder, isNot(contains(a)));
    expect(find.byKey(ValueKey('gruppe-entfernen-$a')), findsNothing,
        reason: 'das offene Blatt zeigt den Entfernten noch');
  });

  testWidgets('FRIST UMSTELLEN SCHEITERT: das Gruppenblatt sagt es', (tester) async {
    await zurListe(tester);
    await zumBlatt(tester, 'Verein', kontakte());
    kern.kaputt = true;
    await tippe(tester, find.descendant(
        of: find.byKey(const ValueKey('gruppe-frist')), matching: find.text('1 hour')));
    expect(find.text(textFuer('en', 'chat_bedienung.frist_fehler')), findsOneWidget);
    await warte(tester, 2400);
  });

  testWidgets('AUSGETRETEN: EIGENE LISTE, WIEDER AUFNEHMEN NACH RUECKFRAGE',
      (tester) async {
    await zurListe(tester);
    final [a, b] = kontakte();
    final gid = await zumBlatt(tester, 'Verein', [a, b]);
    expect(find.text('LEFT THE GROUP'), findsNothing,
        reason: 'ohne Ausgetretene keine leere Ueberschrift');

    kern.simuliereAustritt(gid, b);
    await warte(tester);
    expect(find.text('LEFT THE GROUP'), findsOneWidget);
    expect(find.byKey(ValueKey('ausgetreten-$b')), findsOneWidget);
    expect(find.byKey(ValueKey('gruppe-entfernen-$b')), findsNothing,
        reason: 'wer ausgetreten ist, ist kein Mitglied mehr');

    final wieder = find.byKey(ValueKey('gruppe-wieder-$b'));
    await tippe(tester, wieder);
    await tester.tap(find.text('Cancel'));
    await warte(tester);
    expect(st.gruppeZu(gid)!.mitglieder, isNot(contains(b)),
        reason: 'Abbrechen hat trotzdem aufgenommen');

    await tippe(tester, wieder);
    await tester.tap(find.byKey(const ValueKey('gruppe-wieder-ja')));
    await warte(tester);
    expect(st.gruppeZu(gid)!.mitglieder, contains(b));
    expect(st.ausgetreteneIn(gid), isEmpty);
    expect(find.byKey(ValueKey('ausgetreten-$b')), findsNothing);
    expect(find.byKey(ValueKey('gruppe-entfernen-$b')), findsOneWidget,
        reason: 'der Aufgenommene steht wieder bei den Mitgliedern');
  });

  testWidgets('ANHEFTEN, STUMM UND FRIST STEHEN IM GRUPPENBLATT', (tester) async {
    await zurListe(tester);
    final gid = await zumBlatt(tester, 'Verein', kontakte());

    await tippe(tester, find.byKey(const ValueKey('gruppe-anheften')));
    expect(st.gruppeZu(gid)!.angeheftet, isTrue);
    await tippe(tester, find.byKey(const ValueKey('gruppe-stumm')));
    expect(st.gruppeZu(gid)!.stumm, isTrue);

    final frist = find.byKey(const ValueKey('gruppe-frist'));
    await tippe(tester, find.descendant(of: frist, matching: find.text('1 hour')));
    expect(st.gruppeZu(gid)!.fristSekunden, 3600);
    await tippe(tester, find.descendant(of: frist, matching: find.text('Default')));
    expect(st.gruppeZu(gid)!.fristSekunden, isNull);

    // Und zurueck — der Schalter zeigt den neuen Stand, ohne neu zu oeffnen.
    await tippe(tester, find.byKey(const ValueKey('gruppe-anheften')));
    expect(st.gruppeZu(gid)!.angeheftet, isFalse);
  });

  testWidgets('DIE HAKEN EINER GRUPPENNACHRICHT ZEIGEN, WER SIE HAT', (tester) async {
    await zurListe(tester);
    final [a, b] = kontakte();
    final gid = await zumBlatt(tester, 'Verein', [a, b]);
    // Das Blatt schliessen. Nicht per Tipp daneben: es kann fast den ganzen
    // Bildschirm hoch sein.
    Navigator.of(tester.element(find.byKey(const ValueKey('gruppe-anheften')))).pop();
    await warte(tester);

    await tester.enterText(find.byType(TextField).last, 'Samstag um neun');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await warte(tester, 800);
    final eigene = st.verlaufVon(gid).where((m) => m.isMine).last;
    final haken = find.byKey(ValueKey('haken-${eigene.id}'));
    expect(haken, findsOneWidget, reason: 'die Haken lassen sich nicht antippen');

    await tester.tap(haken);
    await warte(tester);
    expect(find.text('Delivered to'), findsOneWidget);
    expect(find.byKey(ValueKey('zustellung-$a')), findsOneWidget);
    expect(find.byKey(ValueKey('zustellung-$b')), findsOneWidget);
    // Die Antwort des Entwurfskerns abwarten, damit kein Wecker offen bleibt.
    await warte(tester, 2400);
  });

  testWidgets('VOLLE GRUPPE: HINWEIS AUF DIE VERTEILERLISTE, MIT VORAUSWAHL',
      (tester) async {
    await zurListe(tester);
    final [a, _] = kontakte();
    // 19 weitere, damit es mit mir 20 sind — einer davon ein echter Kontakt.
    final fremde = [
      for (var i = 0; i < 18; i++) 'bitdmVOLL${'q' * 30}${i.toString().padLeft(4, '0')}',
    ];
    await zumBlatt(tester, 'Grosser Verein', [a, ...fremde]);

    expect(find.byKey(const ValueKey('gruppe-verteiler-hinweis')), findsOneWidget);
    expect(find.text('ADD MEMBERS'), findsNothing,
        reason: 'in eine volle Gruppe laesst sich niemand hinzufuegen');

    await tippe(tester, find.text('NEW DISTRIBUTION LIST'));
    expect(find.text('New distribution list'), findsOneWidget, reason: 'kein Dialog');
    final angekreuzt = tester
        .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
        .where((c) => c.value == true)
        .length;
    expect(angekreuzt, 1, reason: 'das Gruppenmitglied unter den Kontakten fehlt');
    expect(find.textContaining('Up to 50 people'), findsOneWidget);
  });

  testWidgets('NEUE GRUPPE: DER DIALOG NENNT DIE VERTEILERLISTE', (tester) async {
    await zurListe(tester);
    await tippe(tester, find.text('+ New group'));
    expect(find.byKey(const ValueKey('gruppe-neu-verteiler-hinweis')), findsOneWidget);
    expect(find.textContaining('distribution list (up to 50)'), findsOneWidget);
  });

  testWidgets('VERTEILERLISTE MIT MEHR ALS 50: FEHLER STATT STILL ABSCHNEIDEN',
      (tester) async {
    await zurListe(tester);
    await tester.runAsync(() async {
      for (var i = 0; i < 51; i++) {
        await kern.addContact('bitdmLISTE${'r' * 20}${i.toString().padLeft(4, '0')}');
      }
      // Der Entwurfskern nimmt jede Anfrage nach 1,2 s an.
      await Future<void>.delayed(const Duration(milliseconds: 1400));
    });
    await warte(tester);
    expect(kontakte().length, greaterThan(Verteiler.maxMitglieder));

    // Die Chatliste ist jetzt lang und baut ihr Ende erst beim Hinscrollen.
    final neu = find.byKey(const ValueKey('verteiler-neu'));
    await tester.scrollUntilVisible(neu, 400,
        scrollable: find
            .descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable))
            .first);
    await tippe(tester, neu);
    await tester.enterText(find.byType(TextField).last, 'Alle');
    for (final c in tester.widgetList<CheckboxListTile>(find.byType(CheckboxListTile))) {
      c.onChanged!(true);
    }
    await tester.pump();
    await tester.tap(find.text('Create'));
    await warte(tester);
    expect(find.text('A list can have at most 50 people.'), findsOneWidget);
    expect(st.verteiler, isEmpty, reason: 'die Liste entstand trotzdem');
  });
}
