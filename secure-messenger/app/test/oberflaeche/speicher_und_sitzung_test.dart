// Was der Nutzer sieht, wenn nichts mehr gespeichert werden kann, und wenn sich
// zwei Geraete nicht mehr lesen koennen (Funktionstest vom 25.12.2026, B-001
// bis B-003). Der Kern dazu: test/net/speicher_voll_test.dart und
// test/net/sitzung_gestoert_test.dart.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart' show demoId;
import '../support/sende_stelle.dart';
import '../support/speicherlage_attrappe.dart';
import '../support/woerter_probe_hilfe.dart';

class _Kern extends FakeMessengerCore {
  final texte = <String>[];
  bool ohneNetz = false;

  @override
  Future<Message> sendMessage(String contactId, String text,
      {String? antwortAuf,
      DateTime? um,
      bool geheim = false,
      bool weitergeleitet = false}) {
    texte.add(text);
    return super.sendMessage(contactId, text,
        antwortAuf: antwortAuf, um: um, geheim: geheim, weitergeleitet: weitergeleitet);
  }

  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name, int? groesse, bool einmal = false, bool weitergeleitet = false}) {
    if (ohneNetz) throw const RelayException('nicht verbunden');
    return super.sendeAnhang(contactId, datei,
        name: name, groesse: groesse, einmal: einmal, weitergeleitet: weitergeleitet);
  }
}

class _Zustand extends AppState {
  _Zustand(super.core, {super.speicherlage});
  String? gestoert;
  bool geht = true;

  @override
  String? gestoertIn(String chatId) => gestoert == 'ja' ? chatId : gestoert;

  @override
  Future<bool> erneuereVerschluesselung(String adresse) async {
    if (geht) gestoert = null;
    notifyListeners();
    return geht;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Kern kern;
  late Lage lage;
  late _Zustand st;
  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  String en(String k) => textFuer('en', k);

  setUp(() {
    bote.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = _Kern();
    lage = Lage();
    st = _Zustand(kern, speicherlage: lage);
  });
  tearDown(() {
    bote.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Future<void> inDieListe(WidgetTester tester) async {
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
    await warte(tester);
  }

  Future<void> inDenChat(WidgetTester tester) async {
    await tester.tap(
        find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await warte(tester, 600);
  }

  Future<void> voll(WidgetTester tester, bool ja) async {
    if (ja) {
      lage.voll();
      await tester.runAsync(() async => lage.bisAllesFest!());
    } else {
      lage.wiederPlatz();
    }
    await warte(tester);
  }

  testWidgets('VOLL: es steht in der Liste und im Chat, und Senden behaelt den Text',
      (tester) async {
    await inDieListe(tester);
    await voll(tester, true);
    expect(find.byKey(const ValueKey('speicher-voll')), findsOneWidget);
    await inDenChat(tester);
    expect(find.byKey(const ValueKey('speicher-voll-chat')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('schreibfeld')), 'geht nicht');
    await warte(tester);
    await tippeMikro(tester, 'senden-knopf');
    await warte(tester);
    expect(kern.texte, isEmpty);
    expect(find.text('geht nicht'), findsOneWidget, reason: 'der Text bleibt stehen');
    expect(find.text(en('n_browser.speicherVollNicht')), findsOneWidget);

    await voll(tester, false);
    expect(find.byKey(const ValueKey('speicher-voll-chat')), findsNothing);
    expect(find.text(en('n_browser.speicherVollNicht')), findsNothing);
    await tippeMikro(tester, 'senden-knopf');
    await warte(tester, 2400);
    expect(kern.texte, ['geht nicht']);
  });

  // "Du und Oma Erika · BITD…2L-X koennt ..." las sich nicht wie ein Satz.
  testWidgets('GESTOERT: im Satz steht der Name, sonst die Kurz-ID, in der Gruppe das Mitglied',
      (tester) async {
    String satz() => tester
        .widgetList<Text>(find.descendant(
            of: find.byKey(const ValueKey('sitzung-gestoert')), matching: find.byType(Text)))
        .first
        .data!;
    await inDieListe(tester);
    await inDenChat(tester);
    final cid = demoId(st, '2L-X');
    st
      ..gestoert = 'ja'
      ..setzeEinstellungen(st.einstellungen);
    await warte(tester);
    expect(satz(), startsWith('You and BITD…2L-X cannot read'));

    await tester.runAsync(() => st.setzeSpitzname(cid, 'Oma Erika'));
    await warte(tester);
    expect(satz(), startsWith('You and Oma Erika cannot read'));
    expect(satz(), isNot(contains('2L-X')));

    await tester.runAsync(
        () => st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'de')));
    await warte(tester);
    expect(satz(), startsWith('Du und Oma Erika könnt eure Nachrichten'));

    // In der Gruppe geht es um eine Person darin, nicht um die Gruppe.
    st.gestoert = null;
    await tester.runAsync(() => st.legeGruppeAn('Wanderung', [cid]));
    await tester.runAsync(() => st.unterhaltungOeffnen(st.gruppen.single.id));
    st
      ..gestoert = cid
      ..setzeEinstellungen(st.einstellungen);
    await tester.binding.handlePopRoute();
    await warte(tester);
    await tester.tap(find.text('Wanderung').first);
    await warte(tester);
    expect(satz(), startsWith('Du und Oma Erika könnt eure Nachrichten'));
  });

  testWidgets('GESTOERT: der Chat sagt es, und der Knopf darin erneuert', (tester) async {
    await inDieListe(tester);
    await inDenChat(tester);
    expect(find.byKey(const ValueKey('sitzung-gestoert')), findsNothing);
    st
      ..gestoert = 'ja'
      ..geht = false
      ..setzeEinstellungen(st.einstellungen);
    await warte(tester);
    expect(find.byKey(const ValueKey('sitzung-gestoert')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('sitzung-gestoert')));
    await warte(tester);
    expect(find.text(en('n_zustellung.erneuernGehtNicht')), findsOneWidget);
    expect(find.byKey(const ValueKey('sitzung-gestoert')), findsOneWidget);

    st.geht = true;
    await tester.tap(find.byKey(const ValueKey('sitzung-gestoert')));
    await warte(tester);
    expect(find.text(en('n_zustellung.erneuert')), findsOneWidget);
    expect(find.byKey(const ValueKey('sitzung-gestoert')), findsNothing);
  });

  // Zwei-Browser-Test vom 25.12.2026: am Rechner ging der Hinweis im Knoten der
  // ganzen Seite auf. Zu sehen war der Knopf, eine Vorlesehilfe fand ihn nicht.
  for (final wo in [TargetPlatform.android, TargetPlatform.linux]) {
    testWidgets('DIE HINWEISE SIND FUER DIE VORLESEHILFE EIGENE HALTE [${wo.name}]',
        (tester) async {
      debugDefaultTargetPlatformOverride = wo;
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(1280, 860);
      final griff = tester.ensureSemantics();
      void halt(String key, String text) {
        final knoten =
            find.semantics.byPredicate((n) => n.getSemanticsData().label.contains(text));
        expect(knoten, findsOne, reason: text);
        final n = knoten.evaluate().single;
        final kasten = tester.getSize(find.byKey(ValueKey(key)));
        expect(n.rect.height, lessThanOrEqualTo(kasten.height),
            reason: '$key: ${n.getSemanticsData().label}');
        expect(n.rect.width, lessThanOrEqualTo(kasten.width), reason: key);
      }

      try {
        // JEDER FUER SICH: stehen zwei da, trennt Flutter sie ohnehin.
        await inDieListe(tester);
        await voll(tester, true);
        halt('speicher-voll', en('n_browser.speicherVoll'));
        await voll(tester, false);
        await inDenChat(tester);
        st
          ..gestoert = 'ja'
          ..setzeEinstellungen(st.einstellungen);
        await warte(tester);
        halt('sitzung-gestoert', en('n_zustellung.erneuern'));
      } finally {
        griff.dispose();
        tester.view.reset();
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  // B-002: "Wird weitergeleitet …", danach nichts. Die Meldung stand nur im
  // Zielchat, und die Datei war weg.
  testWidgets('EINE DATEI OHNE NETZ WEITERLEITEN: es steht da, und sie wartet drueben',
      (tester) async {
    final tmp = Directory.systemTemp.createTempSync('bitdm_weiter');
    addTearDown(() => tmp.deleteSync(recursive: true));
    await inDieListe(tester);
    await inDenChat(tester);
    final hier = st.offeneUnterhaltung!;
    final ziel = st.weiterleitZiele(hier).single;
    late Message bild;
    await tester.runAsync(() async {
      final f = File('${tmp.path}/notiz.txt')..writeAsStringSync('Inhalt');
      expect(await st.anhangSenden(hier, f, name: 'notiz.txt'), AnhangAusgang.gesendet);
      bild = st.verlaufVon(hier).last;
    });
    kern.ohneNetz = true;
    await warte(tester);

    await tester.longPress(find.text('notiz.txt').last);
    await warte(tester);
    await tester.tap(find.text('Forward'));
    await warte(tester);
    await tester.tap(find.byKey(ValueKey('weiterleiten-ziel-$ziel')));
    await warte(tester);
    await tester.tap(find.byKey(const ValueKey('weiterleiten-ja')));
    for (var i = 0; i < 30 && find.textContaining('Not forwarded to').evaluate().isEmpty; i++) {
      await warte(tester, 200);
    }

    expect(find.textContaining('Not forwarded to'), findsOneWidget);
    expect(st.offeneVersande.single.chatId, ziel);
    kern.ohneNetz = false;
    await tester.runAsync(() async => st.versende(st.offeneVersande.single));
    final neu = st.verlaufVon(ziel).last;
    expect(neu.weitergeleitet, isTrue);
    expect(neu.id, isNot(bild.id));
    expect(st.offeneVersande, isEmpty);
    await warte(tester, 2400);
  });

  test('B-003: der Grund fuer die fehlende Kopie haengt an der Groesse', () {
    final s = File('lib/oberflaeche/home/anhaenge.dart').readAsStringSync();
    expect(s, contains("a.groesse > eigeneKopieBis ? 'n_anhang.ohneKopie' : 'n_anhang.ohneKopiePlatz'"));
  });
}
