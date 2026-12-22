// nicht_angekommen_ui_test.dart — "Nicht angekommen" an der eigenen Nachricht
// und "Erneut senden" darunter.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/woerter_probe_hilfe.dart';

class _Merkt extends AppState {
  _Merkt(super.core);
  final nochmal = <String>[];

  /// Bis wann dieses Geraet seine Post geholt hat; null heisst: gerade eben.
  DateTime? stand;
  @override
  DateTime get relayStand => stand ?? super.relayStand;
  @override
  Future<void> nochmalSenden(String chatId, Message m) async =>
      nochmal.add(m.id);
}

void main() {
  late FakeMessengerCore kern;
  late _Merkt st;

  setUpAll(ladeEchteSchriften);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = FakeMessengerCore();
    st = _Merkt(kern)..updateBenachrichtigen = false;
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

  Message eigene(String chat, String id, {int? vorTagen}) => Message(
      id: id,
      chatId: chat,
      senderId: st.meineAdresse,
      text: 'Kommst du am Samstag mit? $id',
      isMine: true,
      timestamp: DateTime.now().subtract(Duration(days: vorTagen ?? 0)),
      status: MessageStatus.sent,
      beimRelaySeit: vorTagen == null
          ? null
          : DateTime.now().subtract(Duration(days: vorTagen)));

  Future<void> zeige(WidgetTester tester, String chat, List<Message> v) async {
    st.verlaeufe[chat] = v;
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    st.notifyListeners();
    await warte(tester);
  }

  Finder knopf(String lang) =>
      find.text(textFuer(lang, 'relay.nochmal').toUpperCase());

  testWidgets('NUR AN DER ALTEN: Vermerk, "!" statt Haken und der Knopf',
      (tester) async {
    await zurListe(tester);
    await tester.tap(
        find.byWidgetPredicate(
            (w) => w is Text && (w.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await warte(tester, 800);
    final chat = st.offeneUnterhaltung!;

    // SEIT DREI TAGEN OHNE NETZ: die Quittung kann noch beim Relay liegen.
    st.stand = DateTime.now().subtract(const Duration(days: 3));
    await zeige(tester, chat, [eigene(chat, 'alt', vorTagen: 15)]);
    expect(find.byKey(const ValueKey('nicht-da-alt')), findsNothing);
    st.stand = null;

    await zeige(tester, chat, [
      eigene(chat, 'alt', vorTagen: 15),
      eigene(chat, 'neu', vorTagen: 3),
      eigene(chat, 'kopie'),
    ]);
    expect(find.byKey(const ValueKey('nicht-da-alt')), findsOneWidget);
    expect(find.byKey(const ValueKey('nicht-da-neu')), findsNothing);
    expect(find.byKey(const ValueKey('nicht-da-kopie')), findsNothing);
    expect(find.text('!'), findsOneWidget);
    expect(knopf('en'), findsOneWidget);

    await tester.ensureVisible(knopf('en'));
    await tester.tap(knopf('en'));
    await tester.pump();
    expect(st.nochmal, ['alt']);

    // PASST, auch schmal und mit doppelter Schrift.
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final meldungen = <String>[];
    final vorher = FlutterError.onError;
    FlutterError.onError = (d) => meldungen.add(d.toString());
    for (final g in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
      tester.view.physicalSize = g;
      tester.view.devicePixelRatio = 1;
      for (final lang in ['de', 'en']) {
        await tester.runAsync(() async => st.setzeEinstellungen(
            st.einstellungen.copyWith(sprache: lang)));
        for (final s in [1.0, 1.5, 2.0]) {
          tester.platformDispatcher.textScaleFactorTestValue = s;
          await zeige(tester, chat, [eigene(chat, 'alt', vorTagen: 15)]);
          if (meldungen.isNotEmpty) meldungen.insert(0, '$g $lang $s');
        }
      }
    }
    FlutterError.onError = vorher;
    expect(meldungen.join('\n'), isEmpty);
    await warte(tester, 2400);
  });

  testWidgets('GRUPPE: hinter den Haken steht, bei wem sie fehlt',
      (tester) async {
    await zurListe(tester);
    final [a, b] = st.aktiveKontakte
        .map((k) => k.id)
        .where((id) => !st.istNotizen(id))
        .take(2)
        .toList();
    final gid = (await tester.runAsync(() => st.legeGruppeAn('Verein', [a, b])))!;
    await warte(tester);
    await tester.tap(find.text('Verein').first);
    await warte(tester, 600);
    await zeige(tester, gid, [eigene(gid, 'alt', vorTagen: 15)]);
    expect(find.byKey(const ValueKey('nicht-da-alt')), findsNothing,
        reason: 'in der Gruppe haengt es am Mitglied, nicht an der Blase');

    await tester.tap(find.byKey(const ValueKey('haken-alt')));
    await warte(tester);
    for (final x in [a, b]) {
      expect(
          find.descendant(
              of: find.byKey(ValueKey('zustellung-$x')),
              matching: find.text(textFuer('en', 'relay.nichtDa'))),
          findsOneWidget);
    }
    await tester.tap(knopf('en'));
    await warte(tester);
    expect(st.nochmal, ['alt']);
    await warte(tester, 2400);
  });
}
