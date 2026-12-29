// update_karte_test.dart — was von einem Update zu sehen ist: die Karte ueber der Chatliste, die
// Zeilen unter "Ueber BitDM", die Rueckfrage unter Android, und wann "Neu starten" nein sagt.
//
// Der blosse Hinweis (ohne Updater) steht in update_hinweis_test.dart, die Regeln in
// test/update/update_ablauf_test.dart.

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/anhang/offener_versand.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart' show Entwurf;
import 'package:bitdm/core/update/update_ablauf.dart';
import 'package:bitdm/core/update/update_art.dart';
import 'package:bitdm/core/update/update_einrichter.dart';
import 'package:bitdm/core/update/update_laden.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/fassung.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/update_hilfe.dart';

void main() {
  late WegwerfSchluessel ich;
  late AppState st;
  late FakeMessengerCore kern;
  late EinrichterAttrappe einrichter;
  late LaderAttrappe lader;

  setUpAll(() => ich = WegwerfSchluessel.neu());

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = FakeMessengerCore()..simulateExistingIdentity = true;
    einrichter = EinrichterAttrappe();
    lader = LaderAttrappe(ich);
    st = AppState(kern)..updateBenachrichtigen = false;
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> start(WidgetTester tester,
      {UpdateArt art = UpdateArt.linuxOrdner, String sprache = 'en', double schrift = 1}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 1400);
    addTearDown(tester.view.reset);
    einrichter.welche = art;
    st.update = UpdateAblauf(
        einrichter: einrichter,
        lader: lader,
        schluessel: [ich.oeffentlich],
        eigene: '3.0.0',
        probe: true,
        pause: () => const Duration(milliseconds: 50));
    await tester.runAsync(() => st.boot());
    await tester.runAsync(
        () => st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache)));
    await tester.pumpWidget(MediaQuery(
        data: MediaQueryData(
            size: const Size(411, 1400), textScaler: TextScaler.linear(schrift)),
        child: BitApp(state: st)));
    await warte(tester);
  }

  /// Ob der Ablauf mit der Ansage fertig ist: er laedt nicht (es sei denn, der
  /// Lader haelt gerade an), und es steht auch kein Laden von selbst mehr aus.
  bool ausgefuehrt() {
    final u = st.update!;
    if (st.neuesteFassung == null) return u.lage == UpdateLage.nichts;
    return switch (u.lage) {
      UpdateLage.nichts => false,
      UpdateLage.angeboten => !u.still,
      UpdateLage.laedt => lader.haelt != null && lader.geholt.length > 1,
      _ => true,
    };
  }

  /// DIE PAUSE VOR DEM LADEN LAEUFT NACH DER ECHTEN UHR, nicht nach der des
  /// Tests: AppState hoert seit `boot()` zu, und das lief in `runAsync`. Feste
  /// vier Runden waren auf einem schnellen Rechner deshalb manchmal vorbei,
  /// bevor geladen war (GitHub, 27.12.2026).
  Future<void> sageAn(WidgetTester tester, [String? f = '9.9.9']) async {
    kern.simuliereNeuesteFassung(f);
    final uhr = Stopwatch()..start();
    do {
      await warte(tester);
    } while (!ausgefuehrt() && uhr.elapsed < const Duration(seconds: 10));
    expect(ausgefuehrt(), isTrue, reason: '${st.update!.lage}');
  }

  Finder karte(String k) => find.byKey(ValueKey('update-$k'));
  String de(String k) => textFuer('de', k);

  testWidgets('AM RECHNER: bis alles da ist, ist nichts zu sehen; dann "ist bereit"', (tester) async {
    lader.haelt = Completer();
    await start(tester);
    await sageAn(tester);
    expect(st.update!.lage, UpdateLage.laedt);
    for (final k in UpdateKarte.values) {
      expect(karte(k.name), findsNothing, reason: k.name);
    }
    lader.haelt!.complete();
    await warte(tester);
    expect(karte('bereit'), findsOneWidget);
    expect(find.text(textFuer('en', 'n_update.bereit').replaceFirst('{neu}', '9.9.9')), findsOneWidget);
    expect(einrichter.auftraege, isEmpty);
  });

  testWidgets('"SPAETER": die Karte geht, unter "Ueber BitDM" steht der Knopf weiter da',
      (tester) async {
    await start(tester);
    await sageAn(tester);
    await tester.tap(find.text('LATER'));
    await warte(tester);
    expect(karte('bereit'), findsNothing);
    expect((await kern.getPreferences()).fassungSpaeter, isNull,
        reason: 'gemerkt wird es nur bis zum naechsten Start');
    // Noch einmal angemeldet: bleibt weg.
    await sageAn(tester);
    expect(karte('bereit'), findsNothing);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await oeffneGruppe(tester, 'ueber');
    expect(find.text('RESTART'), findsOneWidget);
  });

  testWidgets('"NEU STARTEN": erst ist alles zu, dann endet BitDM. Vorher steht nur der Ring da',
      (tester) async {
    await start(tester);
    await sageAn(tester);
    einrichter
      ..haelt = Completer()
      ..wirft = const EinrichtenGescheitert('Versuch');
    await tester.tap(find.text('RESTART'));
    await warte(tester);
    expect(find.text('UPDATING BITDM'), findsOneWidget);
    expect(find.text('CHATS'), findsNothing, reason: 'in der Zeit faengt niemand etwas Neues an');
    // Es ging nicht: zurueck, wo man war, und es steht da.
    einrichter.haelt!.complete();
    await warte(tester);
    expect(karte('misslungen'), findsOneWidget);
    expect(
        find.text(textFuer('en', 'n_update.misslungen')
            .replaceFirst('{neu}', '9.9.9')
            .replaceFirst('{alt}', appFassung)),
        findsOneWidget);
    expect(st.gesperrt || !st.hatIdentitaet, isFalse);
  });

  testWidgets('"NEU STARTEN" SAGT NEIN, solange etwas laeuft, und nennt den Grund', (tester) async {
    await start(tester);
    await sageAn(tester);
    final chat = st.aktiveKontakte.first.id;
    final faelle = <UpdateHindernis, (void Function(), void Function())>{
      UpdateHindernis.versand: (
        () => st.offeneVersande = [OffenerVersand(chat, const [])],
        () => st.offeneVersande = const []
      ),
      UpdateHindernis.wallet: (() => st.walletSendet = true, () => st.walletSendet = false),
      UpdateHindernis.sicherung: (
        () => st.sicherungLaeuftEin = true,
        () => st.sicherungLaeuftEin = false
      ),
    };
    for (final MapEntry(key: h, value: (an, aus)) in faelle.entries) {
      an();
      expect(st.updateHindernis, h);
      await tester.tap(find.text('RESTART'));
      await warte(tester);
      expect(find.textContaining(textFuer('en', 'n_update.grund_${h.name}')), findsOneWidget,
          reason: h.name);
      expect(einrichter.auftraege, isEmpty);
      expect(st.update!.lage, UpdateLage.bereit);
      aus();
      await tester.pump(const Duration(seconds: 10));
      await warte(tester);
    }
    expect(st.updateHindernis, isNull);
  });

  testWidgets('EINE BEARBEITUNG HAELT AUF', (tester) async {
    await start(tester);
    final chat = st.aktiveKontakte.first.id;
    final m = (await tester.runAsync(() => kern.sendMessage(chat, 'schon geschickt')))!;
    await tester.tap(find.byKey(ValueKey('chat-$chat')));
    await warte(tester);
    expect(st.updateHindernis, isNull);
    await tester.longPress(find.text('schon geschickt').last);
    await warte(tester);
    await tester.tap(find.text(textFuer('en', 'edit')).last);
    await warte(tester);
    expect(st.updateHindernis, UpdateHindernis.bearbeitung, reason: m.id);
  });

  testWidgets('EIN ANGEFANGENER TEXT HAELT NICHT AUF: er wird gesichert',
      (tester) async {
    await start(tester);
    await sageAn(tester);
    final chat = st.aktiveKontakte.first.id;
    await tester.tap(find.byKey(ValueKey('chat-$chat')));
    await warte(tester);
    await tester.enterText(find.byType(TextField).last, 'halb fertig');
    await tester.pump(const Duration(milliseconds: 50));
    expect(st.updateHindernis, isNull);
    // Der Weg von "Neu starten": erst der Entwurf, dann zu.
    final schritte = <String>[];
    await tester.binding.handlePopRoute();
    await warte(tester);
    await tester.runAsync(() => st.update!.einrichten(
        schliesse: () async {
          schritte.add('zu');
          final Entwurf? e = (await kern.getEntwuerfe())[chat];
          schritte.add(e?.text ?? 'nichts');
        },
        beende: () async => schritte.add('ende')));
    expect(schritte, ['zu', 'halb fertig', 'ende']);
  });

  testWidgets('NICHT ZU PRUEFEN: es steht da, und OHNE Weg zur Webseite', (tester) async {
    lader.wirft = const UpdateFalscheDatei();
    await start(tester);
    await sageAn(tester);
    expect(karte('verworfen'), findsOneWidget);
    expect(find.text('TO THE WEBSITE'), findsNothing);
    await tester.tap(find.text('CLOSE'));
    await warte(tester);
    expect(karte('verworfen'), findsNothing);
  });

  testWidgets('KEIN NETZ BEIM STILLEN LADEN: der Hinweis wie bisher', (tester) async {
    lader.wirft = const UpdateNetzfehler('Versuch');
    await start(tester);
    await sageAn(tester);
    expect(karte('hinweis'), findsOneWidget);
    expect(find.text('TO THE WEBSITE'), findsOneWidget);
  });

  testWidgets('ANDROID: laden erst nach einem Ja, das Groesse und Herkunft nennt', (tester) async {
    await start(tester, art: UpdateArt.androidPaket, sprache: 'de');
    await sageAn(tester);
    expect(karte('angeboten'), findsOneWidget);
    expect(lader.geholt, isEmpty);
    await tester.tap(find.text('LADEN'));
    await warte(tester);
    final frage = find.byKey(const ValueKey('update-frage'));
    expect(frage, findsOneWidget);
    expect(find.descendant(of: frage, matching: find.textContaining('60,1 MB')), findsOneWidget);
    expect(find.descendant(of: frage, matching: find.textContaining('nicht aus F-Droid')),
        findsOneWidget);
    expect(lader.geholt, ['liste 9.9.9'], reason: 'das Paket kommt erst nach dem Ja');
    await tester.tap(find.descendant(of: frage, matching: find.text('Abbrechen')));
    await warte(tester);
    expect(lader.geholt, ['liste 9.9.9']);
    expect(karte('angeboten'), findsOneWidget);

    lader.haelt = Completer();
    await tester.tap(find.text('LADEN'));
    await warte(tester);
    await tester.tap(find.descendant(of: frage, matching: find.text('Laden')));
    await warte(tester);
    expect(find.text(de('n_update.laedt').replaceFirst('{neu}', '9.9.9').replaceFirst('{p}', '42')),
        findsOneWidget);
    lader.haelt!.complete();
    await warte(tester);
    expect(find.text('INSTALLIEREN'), findsOneWidget);
    // Android fragt selbst; sagt dort jemand Nein, steht es wieder da.
    einrichter.wirft = const EinrichtenAbgelehnt();
    await tester.tap(find.text('INSTALLIEREN'));
    await warte(tester);
    expect(find.text('INSTALLIEREN'), findsOneWidget);
  });

  testWidgets('MAC: geladen auf Tipp, und dann stehen die drei Schritte da', (tester) async {
    await start(tester, art: UpdateArt.macPaket, sprache: 'de');
    await sageAn(tester);
    await tester.tap(find.text('LADEN'));
    await warte(tester);
    expect(find.textContaining('Dennoch öffnen'), findsOneWidget);
    expect(find.text('PAKET ÖFFNEN'), findsOneWidget);
  });

  testWidgets('NACH DEM UPDATE steht es einmal da', (tester) async {
    st.ebenAktualisiert = true;
    await start(tester);
    expect(find.text('BitDM is now $appFassung.'), findsOneWidget);
    await tester.tap(find.text('CLOSE'));
    await warte(tester);
    expect(karte('fertig'), findsNothing);
  });

  testWidgets('DER SCHALTER: nur wo er wirkt, ab Werk an, gespeichert, und die Suche findet ihn',
      (tester) async {
    await start(tester);
    expect(st.einstellungen.updateVonSelbst, isTrue);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await tester.enterText(find.byKey(const ValueKey('einst-suche')), 'upgrade');
    await warte(tester);
    await tester.tap(find.byKey(const ValueKey('einst-treffer-ueber-update')));
    await warte(tester);
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('Update automatically'));
    await warte(tester);
    expect((await kern.getPreferences()).updateVonSelbst, isFalse);
    // Aus: jetzt laedt nichts mehr von selbst, es ist ein Angebot.
    await sageAn(tester);
    expect(lader.geholt, isEmpty);
    expect(st.update!.lage, UpdateLage.angeboten);
  });

  testWidgets('AM HANDY GIBT ES KEINEN SCHALTER', (tester) async {
    await start(tester, art: UpdateArt.androidPaket);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await oeffneGruppe(tester, 'ueber');
    expect(find.byKey(const ValueKey('update-stand')), findsOneWidget);
    expect(find.byKey(const ValueKey('update-schalter')), findsNothing);
  });

  testWidgets('"NUR IN DER NAEHE" UND TOR: nichts geht von selbst hinaus', (tester) async {
    await start(tester);
    await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(tor: true)));
    await sageAn(tester);
    expect(lader.geholt, isEmpty);
    expect(karte('angeboten'), findsOneWidget);
    await tester.runAsync(
        () => st.setzeEinstellungen(st.einstellungen.copyWith(tor: false, nurNahbereich: true)));
    await warte(tester);
    expect(karte('angeboten'), findsNothing, reason: '"Laden" haette keine Wirkung');
    expect(lader.geholt, isEmpty);
  });

  for (final sprache in ['de', 'en']) {
    testWidgets('JEDE KARTE PASST, auch mit doppelter Schrift ($sprache)', (tester) async {
      await start(tester, sprache: sprache, schrift: 2, art: UpdateArt.macPaket);
      for (final welche in ['angeboten', 'bereit', 'misslungen', 'verworfen']) {
        lader.wirft = welche == 'verworfen' ? const UpdateFalscheDatei() : null;
        await sageAn(tester, null);
        await sageAn(tester);
        if (welche != 'angeboten') {
          await tester.runAsync(() => st.update!.laden());
          await warte(tester);
        }
        if (welche == 'misslungen') {
          einrichter.wirft = const EinrichtenGescheitert('Versuch');
          await tester.runAsync(st.richteUpdateEin);
          await warte(tester);
        }
        expect(karte(welche), findsOneWidget, reason: welche);
        expect(tester.takeException(), isNull, reason: welche);
      }
    });
  }

  test('DER START WARTET AUF NICHTS: weder auf ein haengendes System noch auf den Server', () async {
    final haengt = _HaengenderEinrichter();
    lader.haelt = Completer();
    st.update = UpdateAblauf(
        einrichter: haengt,
        lader: lader,
        schluessel: [ich.oeffentlich],
        eigene: '3.0.0',
        probe: true,
        pause: () => Duration.zero);
    kern.simuliereNeuesteFassung('9.9.9');
    await st.boot().timeout(const Duration(seconds: 2));
    expect(st.hatIdentitaet, isTrue);
    // Sagt das System nie, wie BitDM installiert ist, bleibt es beim Hinweis.
    await Future<void>.delayed(UpdateAblauf.artFrist + const Duration(milliseconds: 200));
    expect(st.updateKarte, UpdateKarte.hinweis);
    expect(lader.geholt, isEmpty);
  });
}

class _HaengenderEinrichter extends EinrichterAttrappe {
  @override
  Future<UpdateArt> art() => Completer<UpdateArt>().future;
}
