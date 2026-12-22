// melden_test.dart — Missbrauch melden in der Oberflaeche (Paket "melden",
// winget-Richtlinie 2.12).
//
// Was hier zaehlt: "Melden" steht an der Anfrage, im Blatt einer Unterhaltung
// und im Menue an der Chatliste. Ohne Grund geht nichts hinaus. Ohne Auswahl
// enthaelt die Meldung nur ID und Grund; angehakte Nachrichten gehen genau so
// mit, keine andere. Klappt das Mailprogramm nicht, liegt der Text in der
// Zwischenablage. "Melden und blockieren" erscheint nur, wenn es eine
// Blockier-Funktion gibt — und ruft sie dann auch. Ab Werk ist das
// AppState.blockiere (Paket "blockieren").

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/meldung.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/data.dart';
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
  late List<Uri> geoeffnet;
  var mailDa = true;
  String? ablage;

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() async {
    ablage = null;
    geoeffnet = [];
    mailDa = true;
    bote().setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') {
        ablage = (c.arguments as Map)['text'] as String?;
      } else if (c.method == 'Clipboard.getData') {
        return ablage == null ? null : <String, dynamic>{'text': ablage};
      }
      return null;
    });
    bote().setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore())
      ..funk = FunkAttrappe()
      ..mailAttrappe = (u) async {
        geoeffnet.add(u);
        return mailDa;
      };
  });

  tearDown(() {
    bote().setMockMethodCallHandler(SystemChannels.platform, null);
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  String en(String k) => textFuer('en', k);

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f, warnIfMissed: false);
    await warte(tester);
  }

  /// Durchs Onboarding bis in die Chatliste.
  Future<void> inDieChatliste(WidgetTester tester) async {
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
    await tester.tap(find.text('CHATS').last);
    await tester.pump(const Duration(milliseconds: 400));
  }

  Finder zeileAlice() => find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? '').contains('2L-X'));

  String alice() => st.aktiveKontakte.firstWhere((k) => k.id.endsWith('q2lx')).id;

  /// Laesst den Einbrennschutz-Wecker auslaufen, wie die anderen Tests.
  Future<void> ende(WidgetTester tester) => warte(tester, 2400);

  testWidgets('ANFRAGE: ohne Grund geht nichts hinaus, danach nur ID und Grund',
      (tester) async {
    // Ohne Blockier-Funktion (ab Werk ist sie mit AppState.blockiere
    // verbunden): dann darf das Blatt auch keinen Schalter zeigen.
    st.meldenUndBlockieren = null;
    await inDieChatliste(tester);
    // Der Entwurfskern meldet die Anfrage gut eine Sekunde nach dem Verbinden.
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 600)));
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(st.offeneAnfragen, isNotEmpty, reason: 'keine Anfrage da');
    final id = st.offeneAnfragen.first.id;

    await tippe(tester, find.byKey(ValueKey('anfrage-melden-$id')));
    expect(find.byKey(const ValueKey('melden-id')), findsOneWidget,
        reason: 'das Meldeblatt ging nicht auf');
    expect(
        tester.widget<SelectableText>(find.byKey(const ValueKey('melden-id'))).data,
        adresseFormatiert(id),
        reason: 'die gemeldete ID steht nicht im Blatt');
    // Eine Anfrage hat keinen Verlauf: nichts zum Mitschicken.
    expect(find.text(en('melden.nachrichten').toUpperCase()), findsNothing);
    expect(find.text(en('melden.umfang0')), findsOneWidget);
    // Keine Blockier-Funktion da, also auch kein Versprechen.
    expect(find.byKey(const ValueKey('melden-blockieren')), findsNothing);

    // Ohne Grund: Hinweis, kein Mailprogramm.
    await tippe(tester, find.byKey(const ValueKey('melden-senden')));
    expect(find.byKey(const ValueKey('melden-grund-fehlt')), findsOneWidget);
    expect(geoeffnet, isEmpty, reason: 'ohne Grund ging trotzdem etwas hinaus');

    await tippe(tester, find.byKey(const ValueKey('melden-grund-betrug')));
    await tippe(tester, find.byKey(const ValueKey('melden-senden')));

    expect(geoeffnet, hasLength(1), reason: 'das Mailprogramm wurde nicht gefragt');
    final link = geoeffnet.single;
    expect(link.scheme, 'mailto');
    expect(link.path, meldeAdresse);
    expect(link.queryParameters['subject'], meldeBetreff);
    final erwartet = meldeText(t: en, id: id, grund: MeldeGrund.betrug);
    expect(link.queryParameters['body'], erwartet.replaceAll('\n', '\r\n'));
    expect(erwartet.split('\n'), hasLength(3),
        reason: 'ohne Auswahl gehoert nur ID und Grund hinein');
    expect(ablage, isNull, reason: 'die Mail ging auf, die Ablage bleibt leer');
    expect(find.text(en('melden.mailOffen')), findsOneWidget);
    // Melden aendert an der Anfrage nichts.
    expect(st.offeneAnfragen.map((k) => k.id), contains(id));
    await ende(tester);
  });

  testWidgets('CHAT: genau die angehakte Nachricht geht mit, keine andere',
      (tester) async {
    await inDieChatliste(tester);
    await tester.tap(zeileAlice().first, warnIfMissed: false);
    await warte(tester, 600);
    final cid = alice();
    final verlauf = st.verlaufVon(cid);
    final frage = verlauf.firstWhere((m) => m.text == 'Did you get the file?');
    final antwort = verlauf.firstWhere((m) => m.text == 'Yes, everything arrived.');

    // Das Blatt der Unterhaltung, dort "Melden".
    await tester.tap(find.textContaining('DETAILS').first, warnIfMissed: false);
    await warte(tester);
    await tippe(tester, find.byKey(const ValueKey('chat-melden')));
    expect(find.byKey(const ValueKey('melden-id')), findsOneWidget,
        reason: 'das Meldeblatt ging nicht auf');

    // Ab Werk ist nichts angehakt.
    expect(find.byKey(ValueKey('melden-wahl-${frage.id}-aus')), findsOneWidget);
    expect(find.byKey(ValueKey('melden-wahl-${antwort.id}-aus')), findsOneWidget);
    expect(find.text(en('melden.umfang0')), findsOneWidget);

    await tippe(tester, find.byKey(ValueKey('melden-nachricht-${frage.id}')));
    expect(find.byKey(ValueKey('melden-wahl-${frage.id}-an')), findsOneWidget);
    expect(find.text(en('melden.umfang1')), findsOneWidget);

    await tippe(tester, find.byKey(const ValueKey('melden-grund-belaestigung')));
    await tippe(tester, find.byKey(const ValueKey('melden-kopieren')));

    expect(geoeffnet, isEmpty, reason: 'Kopieren darf keine Mail oeffnen');
    final erwartet = meldeText(t: en, id: cid, grund: MeldeGrund.belaestigung, nachrichten: [
      MeldeNachricht(zeit: frage.timestamp, vonMir: false, text: frage.text),
    ]);
    expect(ablage, erwartet);
    expect(ablage, contains('Did you get the file?'));
    expect(ablage, isNot(contains('Yes, everything arrived.')),
        reason: 'eine NICHT angehakte Nachricht ging mit');
    // Der Hinweis bleibt stehen, mit der Adresse.
    expect(find.byKey(const ValueKey('melden-ergebnis')), findsOneWidget);
    expect(find.text(meldeAdresse), findsWidgets);
    await ende(tester);
  });

  testWidgets('MENUE: melden und blockieren, ohne Mailprogramm in die Ablage',
      (tester) async {
    final blockiert = <String>[];
    st.meldenUndBlockieren = (id) async => blockiert.add(id);
    mailDa = false;
    await inDieChatliste(tester);
    final cid = alice();

    await tester.longPress(zeileAlice().first, warnIfMissed: false);
    await warte(tester);
    await tippe(tester, find.text(en('melden.knopf')));
    expect(find.byKey(const ValueKey('melden-blockieren')), findsOneWidget,
        reason: 'mit Blockier-Funktion fehlt der Schalter');

    await tippe(tester, find.byKey(const ValueKey('melden-blockieren')));
    await tippe(tester, find.byKey(const ValueKey('melden-grund-illegal')));
    await tippe(tester, find.byKey(const ValueKey('melden-senden')));

    expect(blockiert, [cid], reason: 'blockiert wurde nicht (oder wer anderes)');
    expect(geoeffnet, hasLength(1));
    expect(ablage, meldeText(t: en, id: cid, grund: MeldeGrund.illegal),
        reason: 'ohne Mailprogramm gehoert der Text in die Zwischenablage');
    expect(find.text(en('melden.keinMail')), findsOneWidget);
    await ende(tester);
  });

  testWidgets('MELDEN UND BLOCKIEREN ab Werk: die Adresse landet auf der Sperrliste',
      (tester) async {
    // Kein eigener Haken: die Bruecke zum Paket "blockieren" ist ab Werk da.
    expect(st.meldenUndBlockieren, isNotNull,
        reason: 'der Haken ist nicht mit blockiere verbunden');
    await inDieChatliste(tester);
    final cid = alice();

    await tester.longPress(zeileAlice().first, warnIfMissed: false);
    await warte(tester);
    await tippe(tester, find.text(en('melden.knopf')));
    expect(find.byKey(const ValueKey('melden-blockieren')), findsOneWidget,
        reason: 'ab Werk fehlt der Schalter "Melden und blockieren"');
    await tippe(tester, find.byKey(const ValueKey('melden-blockieren')));
    await tippe(tester, find.byKey(const ValueKey('melden-grund-betrug')));
    await tippe(tester, find.byKey(const ValueKey('melden-senden')));

    expect(st.istBlockiert(cid), isTrue, reason: 'nicht auf der Sperrliste');
    expect(st.aktiveKontakte.where((k) => k.id == cid), isEmpty,
        reason: 'der blockierte Kontakt steht noch in der Liste');
    expect(geoeffnet, hasLength(1), reason: 'die Meldung ging nicht hinaus');
    await ende(tester);
  });

  testWidgets('ohne angehakten Schalter wird nicht blockiert', (tester) async {
    final blockiert = <String>[];
    st.meldenUndBlockieren = (id) async => blockiert.add(id);
    await inDieChatliste(tester);

    await tester.longPress(zeileAlice().first, warnIfMissed: false);
    await warte(tester);
    await tippe(tester, find.text(en('melden.knopf')));
    await tippe(tester, find.byKey(const ValueKey('melden-grund-sonstiges')));
    await tippe(tester, find.byKey(const ValueKey('melden-senden')));

    expect(geoeffnet, hasLength(1));
    expect(blockiert, isEmpty, reason: 'blockiert, obwohl nicht gewaehlt');
    await ende(tester);
  });
}
