// n_geraete_ui_test.dart — das Code-Fenster, die Geraeteliste und die Frage
// "Warst du das?" (Paket "geraete", 22.12.2026).
//
// GEGEN DEN ECHTEN KERN mit der Relay-Attrappe, wie geraete_seite_test.dart.
// Was der Kern dahinter tut, misst test/net/n_geraete_test.dart am echten
// Relay; hier geht es darum, was der Mensch sieht.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/crypto/signal_identity.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/net/geraeteliste.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/geraete_seite.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libsignal/libsignal.dart';

import '../support/relay_attrappe.dart';
import '../support/signal_hilfe.dart';

GeraeteStil _stil(String lang) => GeraeteStil(
      p: palDark,
      t: (k) => textFuer(lang, k, telefon: false),
      text: (g, f, {fett = false}) => TextStyle(fontSize: g, color: f),
      titel: (g, f) => TextStyle(fontSize: g, color: f),
      hinweis: (s, {warnend = true}) => Text(s),
    );

String _t(String k) => textFuer('de', k, telefon: false);

void main() {
  late Directory ordner;
  late Relaylage lage;
  late RealMessengerCore kern;
  late AppState st;
  late SignalIdentity ich;
  late StreamSubscription<Object?> hoert;

  /// Ein Kern, dessen Adresse schon eine Liste mit [andere] Geraeten hat.
  Future<void> aufbau(WidgetTester tester,
      {int andere = 1, bool mitglied = true}) async {
    await tester.runAsync(() async {
      ordner = await Directory.systemTemp.createTemp('bitdm-n-geraete-ui');
      await signalBereit();
      lage = Relaylage()
        ..liste = []
        ..kenntListen = true;
      kern = RealMessengerCore(
        secretStore: SpeicherImKopf(),
        databasePath: '${ordner.path}${Platform.pathSeparator}k.db',
        relayUri: Uri.parse('http://127.0.0.1:1'),
        relayFactory: (uri, id) {
          final r = RelayAttrappe(id, lage);
          lage.gebaut.add(r);
          return r;
        },
      );
      await kern.initialize();
      final woerter = await kern.createIdentity();
      ich = SignalIdentityBridge.fromDerived(
          await KeyDerivation.fromMnemonic(woerter),
          registrationId: 1);
      final schluessel = [for (var i = 0; i < andere; i++) PrivateKey.generate()];
      lage.listen[kern.myId] = Geraeteliste.unterschreibe(
        identitaet: ich,
        geraeteschluessel: schluessel.first,
        epoche: 1,
        geraete: [
          for (final (i, s) in schluessel.indexed)
            GeraeteEintrag(99 + i, rohOeffentlich(s), '')
        ],
        unterzeichner: 99,
      ).alsJson();
      await kern.connect();
      if (mitglied) {
        await kern.setzeZurueck();
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      st = AppState(kern);
      // Ohne boot() hoert die App dem Kern nicht zu (app_state.dart,
      // _hoereZu) — das eine, worauf es hier ankommt, von Hand.
      hoert = kern.geraeteGeaendert.listen(
          // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
          (_) => st.notifyListeners());
    });
    addTearDown(() async {
      await hoert.cancel();
      st.dispose();
      await kern.dispose();
      try {
        await ordner.delete(recursive: true);
      } catch (_) {
        // Windows gibt Handles verzoegert frei.
      }
    });
  }

  /// Ein Geraet mit denselben Woertern fragt, mit irgendeinem anderen Code.
  Future<void> fremdeAnfrage(WidgetTester tester) => tester.runAsync(() async {
        lage.beitritte[kern.myId] = [
          Beitrittsanfrage.unterschreibe(
            identitaet: ich,
            geraeteschluessel: PrivateKey.generate(),
            deviceId: 77,
            info: '',
            code: Beitrittscode.neu(),
          ).alsJson()
        ];
        // Der Kern baut auch Relays nur fuer eine Anfrage; hinein kommt etwas
        // nur ueber den verbundenen.
        for (final r in lage.gebaut.where((r) => r.verbunden)) {
          r.herein(const RelayBeitritt());
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });

  Future<void> warte(WidgetTester tester, [int ms = 100]) async {
    await tester.runAsync(
        () => Future<void>.delayed(Duration(milliseconds: ms)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Widget rahmen(Widget kind, {double schrift = 1.0}) => MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(schrift)),
            child: Scaffold(body: SingleChildScrollView(child: kind)),
          ),
        ),
        builder: (context, kind) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(schrift)),
          child: kind!,
        ),
      );

  Future<void> oeffneCode(WidgetTester tester, String lang,
      {double schrift = 1.0}) async {
    await tester.pumpWidget(rahmen(
        GeraeteKachel(st: st, stil: _stil(lang)),
        schrift: schrift));
    await tester.tap(find.byKey(const ValueKey('geraete-verwalten')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(find.byKey(const ValueKey('geraet-hinzufuegen')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('geraet-hinzufuegen')));
    await warte(tester);
  }

  Future<void> schliesseAlles(WidgetTester tester) async {
    kern.beendeHinzufuegen();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('DAS CODE-FENSTER: bleibt offen, sagt die Restzeit, meldet den '
      'falschen Code und gibt einen neuen', (tester) async {
    await aufbau(tester);
    await oeffneCode(tester, 'de');
    final dialog = find.byKey(const ValueKey('beitrittscode-dialog'));
    expect(dialog, findsOneWidget);
    expect(find.text(_t('n_geraete.codeOffen')), findsOneWidget);
    expect(find.byKey(const ValueKey('code-rest')), findsOneWidget);
    expect(find.byKey(const ValueKey('code-falsch')), findsNothing);

    // DANEBEN TIPPEN schloss es, und der Code galt nicht mehr.
    await tester.tapAt(const Offset(4, 4));
    await warte(tester);
    expect(dialog, findsOneWidget);
    final code = kern.beitrittscode;
    expect(code, isNotNull);

    await fremdeAnfrage(tester);
    await warte(tester);
    expect(find.byKey(const ValueKey('code-falsch')), findsOneWidget,
        reason: 'am alten Geraet stand weiter nur "Warte …"');
    expect(kern.beitrittscode, code, reason: 'er gilt weiter');

    await tester.tap(find.byKey(const ValueKey('code-neu')));
    await warte(tester);
    expect(kern.beitrittscode, isNot(code));
    expect(find.text(kern.beitrittscode!), findsOneWidget);
    expect(find.byKey(const ValueKey('code-falsch')), findsNothing);

    // ABGELAUFEN: der alte Code verschwindet.
    kern.beendeHinzufuegen();
    await warte(tester);
    expect(find.byKey(const ValueKey('code-abgelaufen')), findsOneWidget);
    expect(find.byKey(const ValueKey('beitrittscode')), findsNothing);
    expect(find.byKey(const ValueKey('code-neu')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('code-schliessen')));
    await warte(tester);
    await warte(tester);
    expect(dialog, findsNothing);
    await schliesseAlles(tester);
  });

  testWidgets('EIN GERAET UMBENENNEN', (tester) async {
    await aufbau(tester);
    await tester.pumpWidget(rahmen(GeraeteKachel(st: st, stil: _stil('de'))));
    await tester.tap(find.byKey(const ValueKey('geraete-verwalten')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(ValueKey('umbenennen-${kern.geraetId}')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(
        find.byKey(const ValueKey('geraetename-eingabe')), 'Wohnzimmer');
    await tester.tap(find.byKey(const ValueKey('geraetename-speichern')));
    await warte(tester);
    expect(find.text('Wohnzimmer'), findsOneWidget);
    expect(kern.eigeneGeraete.single.eigenerName, 'Wohnzimmer');

    // LEER GESPEICHERT: der eigene Name ist wieder weg, die Art steht da.
    await tester.tap(find.byKey(ValueKey('umbenennen-${kern.geraetId}')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(
        find.byKey(const ValueKey('geraetename-eingabe')), '  ');
    await tester.tap(find.byKey(const ValueKey('geraetename-speichern')));
    await warte(tester);
    expect(find.text('Wohnzimmer'), findsNothing);
    expect(kern.eigeneGeraete.single.eigenerName, isNull);
    await schliesseAlles(tester);
  });

  for (final (sprache, schrift) in [('de', 1.0), ('en', 1.0), ('de', 1.5), ('de', 2.0)]) {
    testWidgets('UMBENENNEN QUER MIT TASTATUR: das Feld ist zu sehen ($sprache, $schrift)',
        (tester) async {
      await aufbau(tester);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 360);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
          rahmen(GeraeteKachel(st: st, stil: _stil(sprache)), schrift: schrift));
      await tester.tap(find.byKey(const ValueKey('geraete-verwalten')));
      await tester.pump(const Duration(milliseconds: 400));
      final knopf = find.byKey(ValueKey('umbenennen-${kern.geraetId}'));
      await tester.ensureVisible(knopf);
      await tester.pump();
      await tester.tap(knopf);
      await tester.pump(const Duration(milliseconds: 400));
      final feld = find.byKey(const ValueKey('geraetename-eingabe'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(feld, 'Wohnzimmer');
      // Das Feld rollt von selbst heran, in ein paar Bildern.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.descendant(of: feld, matching: find.byType(EditableText)).hitTestable(),
          findsOneWidget,
          reason: 'die Schreibstelle liegt hinter Titel oder Knoepfen');
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('geraetename-speichern')));
      await warte(tester);
      expect(kern.eigeneGeraete.single.eigenerName, 'Wohnzimmer');
      await schliesseAlles(tester);
    });
  }

  testWidgets('UNBESTAETIGT: keine Knoepfe, die nur scheitern koennen',
      (tester) async {
    await aufbau(tester, mitglied: false);
    expect(kern.geraeteStand, ListenStand.beitrittNoetig);
    await tester.pumpWidget(rahmen(GeraeteKachel(st: st, stil: _stil('de'))));
    await tester.tap(find.byKey(const ValueKey('geraete-verwalten')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('geraet-99')), findsOneWidget);
    expect(find.byKey(const ValueKey('abmelden-99')), findsNothing);
    expect(find.text(_t('n_geraete.nichtInListe')), findsOneWidget);
    await schliesseAlles(tester);
  });

  testWidgets('DAS SECHSTE GERAET: die Karte sagt, was zuerst zu tun ist',
      (tester) async {
    await aufbau(tester, andere: 5, mitglied: false);
    await tester.pumpWidget(rahmen(BeitrittsKarte(st: st, stil: _stil('de'))));
    expect(find.byKey(const ValueKey('beitritt-voll')), findsOneWidget);
    await schliesseAlles(tester);
  });

  testWidgets('"WARST DU DAS?" — und der Weg zu Code und Geraeten',
      (tester) async {
    await aufbau(tester);
    await tester.pumpWidget(rahmen(ListenableBuilder(
        listenable: st,
        builder: (_, _) => st.neuesGeraetDa
            ? NeuesGeraetKarte(st: st, stil: _stil('de'))
            : const SizedBox())));
    final karte = find.byKey(const ValueKey('neues-geraet-karte'));
    expect(karte, findsNothing);
    await fremdeAnfrage(tester);
    await warte(tester);
    expect(karte, findsOneWidget);
    expect(find.text(_t('n_geraete.neuTitel')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('neues-geraet-nein-knopf')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(_t('n_geraete.neuNeinText')), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('neues-geraet-nein')),
        matching: find.text(_t('geraeteVerwalten'))));
    await warte(tester);
    expect(find.byKey(const ValueKey('geraete-dialog')), findsOneWidget);
    expect(karte, findsNothing, reason: 'beantwortet ist beantwortet');
    await schliesseAlles(tester);
  });

  for (final lang in const ['de', 'en']) {
    testWidgets('NICHTS LAEUFT UEBER ($lang)', (tester) async {
      await aufbau(tester, andere: 5, mitglied: false);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
        for (final schrift in const [1.0, 1.5, 2.0]) {
          await tester.binding.setSurfaceSize(groesse);
          await tester.pumpWidget(rahmen(
              Column(children: [
                BeitrittsKarte(st: st, stil: _stil(lang)),
                NeuesGeraetKarte(st: st, stil: _stil(lang)),
              ]),
              schrift: schrift));
          await tester.pump();
          expect(tester.takeException(), isNull,
              reason: 'Karten $groesse x$schrift');
          await tester.pumpWidget(const SizedBox());
        }
      }
      await tester.runAsync(() => kern.setzeZurueck());
      for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
        for (final schrift in const [1.0, 1.5, 2.0]) {
          await tester.binding.setSurfaceSize(groesse);
          await oeffneCode(tester, lang, schrift: schrift);
          lage.beitritte.clear();
          await fremdeAnfrage(tester);
          await warte(tester);
          expect(find.byKey(const ValueKey('code-falsch')), findsOneWidget);
          expect(tester.takeException(), isNull,
              reason: 'Code-Fenster $groesse x$schrift');
          await schliesseAlles(tester);
        }
      }
    });
  }

  testWidgets('AM RECHNER sagt der Startbildschirm, wie man mitbenutzt',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final (plattform, da) in const [
      (TargetPlatform.windows, true),
      (TargetPlatform.android, false),
    ]) {
      debugDefaultTargetPlatformOverride = plattform;
      final zustand = AppState(FakeMessengerCore());
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      await tester.runAsync(() => zustand.boot());
      await tester.pumpWidget(BitApp(key: UniqueKey(), state: zustand));
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.byKey(const ValueKey('start-mitbenutzen')),
          da ? findsOneWidget : findsNothing,
          reason: '$plattform');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      zustand.dispose();
    }
    debugDefaultTargetPlatformOverride = null;
  });
}
