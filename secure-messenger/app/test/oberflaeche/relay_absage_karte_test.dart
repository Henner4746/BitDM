// relay_absage_karte_test.dart — was der Nutzer sieht, wenn der Server ihn
// nicht hereinlaesst: den Grund und was zu tun ist, statt "keine Verbindung".

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart' show ConnectionState;
import 'package:bitdm/core/net/relay_client.dart' show RelayAbsage;
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/woerter_probe_hilfe.dart';

class _Abgewiesen extends AppState {
  _Abgewiesen() : super(FakeMessengerCore());

  RelayAbsage? absage;
  DateTime? naechster;
  var versuche = 0;

  @override
  RelayAbsage? get relayAbsage => absage;
  @override
  DateTime? get naechsterVersuch => naechster;
  @override
  Future<void> verbindeJetzt() async => versuche++;
}

void main() {
  late _Abgewiesen st;
  const karte = ValueKey('relay-absage');

  setUpAll(ladeEchteSchriften);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = _Abgewiesen()..updateBenachrichtigen = false;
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

  Future<void> bisZurListe(WidgetTester tester) async {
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

  Future<void> zeige(WidgetTester tester, ConnectionState v,
      [RelayAbsage? a]) async {
    st
      ..absage = a
      ..verbindung = v
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      ..notifyListeners();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('KEIN NETZ IST KEINE ABSAGE: keine Karte', (tester) async {
    await bisZurListe(tester);
    await zeige(tester, ConnectionState.error);
    expect(find.byKey(karte), findsNothing);
    expect(find.text(textFuer('en', 'connError').toUpperCase()), findsOneWidget);
    // Und eine alte Absage bleibt nicht stehen, wenn alles wieder laeuft.
    await zeige(tester, ConnectionState.online, RelayAbsage.gebremst);
    expect(find.byKey(karte), findsNothing);
  });

  testWidgets('JEDE ABSAGE HAT EIGENE WORTE, oben kurz und unten ganz',
      (tester) async {
    await bisZurListe(tester);
    final kurz = <String>{};
    final lang = <String>{};
    for (final a in RelayAbsage.values) {
      await zeige(tester, ConnectionState.error, a);
      expect(find.text(textFuer('en', 'connError').toUpperCase()), findsNothing,
          reason: '$a sieht aus wie ein Funkloch');
      lang.add(tester
          .widget<Text>(find.descendant(
              of: find.byKey(karte), matching: find.byType(Text)).first)
          .data!);
      kurz.add(switch (a) {
        RelayAbsage.geraeteVoll => textFuer('en', 'connGeraeteVoll'),
        RelayAbsage.relayVoll => textFuer('en', 'relay.kurzRelayVoll'),
        RelayAbsage.gebremst => textFuer('en', 'relay.kurzGebremst'),
        RelayAbsage.neueKonten => textFuer('en', 'relay.kurzNeueKonten'),
        RelayAbsage.gesperrt => textFuer('en', 'relay.kurzGesperrt'),
        RelayAbsage.ueberlastet => textFuer('en', 'relay.kurzUeberlastet'),
      });
      expect(find.text(kurz.last.toUpperCase()), findsOneWidget);
    }
    expect(kurz, hasLength(RelayAbsage.values.length));
    expect(lang, hasLength(RelayAbsage.values.length));
  });

  testWidgets('WANN ES WEITERGEHT, und "Jetzt versuchen"', (tester) async {
    await bisZurListe(tester);
    st.naechster = DateTime.now().add(const Duration(minutes: 40));
    await zeige(tester, ConnectionState.error, RelayAbsage.neueKonten);
    expect(find.textContaining('Next try at '), findsOneWidget);
    await tester.tap(find.text(textFuer('en', 'relay.jetzt').toUpperCase()));
    await tester.pump(const Duration(milliseconds: 200));
    expect(st.versuche, 1);
    // Bei der Bremse kein Knopf: sie gibt in Sekunden nach.
    st.naechster = DateTime.now().add(const Duration(seconds: 6));
    await zeige(tester, ConnectionState.error, RelayAbsage.gebremst);
    expect(find.textContaining('Next try at '), findsNothing);
    expect(find.text(textFuer('en', 'relay.jetzt').toUpperCase()), findsNothing);
  });

  for (final (breite, hoehe) in [(360.0, 640.0), (411.0, 891.0), (1280.0, 800.0)]) {
    testWidgets('PASST auf $breite x $hoehe, auch mit doppelter Schrift',
        (tester) async {
      await bisZurListe(tester);
      tester.view.physicalSize = Size(breite, hoehe);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      st.naechster = DateTime.now().add(const Duration(minutes: 40));
      for (final sprache in ['de', 'en']) {
        await tester.runAsync(() async => st.setzeEinstellungen(
            st.einstellungen.copyWith(sprache: sprache)));
        await tester.pump(const Duration(milliseconds: 200));
        for (final schrift in [1.0, 1.5, 2.0]) {
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
          for (final a in RelayAbsage.values) {
            await zeige(tester, ConnectionState.error, a);
            expect(tester.takeException(), isNull,
                reason: '$sprache, Schrift $schrift, $a');
            expect(find.byKey(karte), findsOneWidget);
          }
        }
      }
    });
  }
}
