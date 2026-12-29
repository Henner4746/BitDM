// n_leitung_ui_test.dart — sagt die Oberflaeche ehrlich, was mit der
// Verbindung los ist? (Nachttest vom 22.12.2026: t03 Funde 13, 14, 16, t06
// Funde 3, 7, 8)

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/address.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/verbindungstest.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/home.dart' show ohneAdressen;
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/n_dialoge_hilfe.dart';

class _Kern extends FakeMessengerCore {
  static const an = 'abcdefghijklmnopqrstuvwxyz234567abcdefghijklmnopqrstuvwx';

  final bearbeitet = <String>[];

  @override
  Future<List<Contact>> getContacts() async => [
        ...await super.getContacts(),
        Contact(
            id: an,
            addedAt: DateTime.now().toUtc(),
            state: ContactState.outgoingPending),
      ];

  @override
  Future<Message> bearbeite(String contactId, String messageId, String text) {
    bearbeitet.add(text);
    return super.bearbeite(contactId, messageId, text);
  }
}

class _Stand extends AppState {
  _Stand(super.core);

  final unbekannt = <String>{};
  var neu = 0;

  @override
  bool serverKenntNicht(String id) => unbekannt.contains(id);
  @override
  DateTime? get zuletztGehoert =>
      DateTime.now().subtract(const Duration(seconds: 12));
  @override
  Future<void> neuVerbinden() async => neu++;

  void melde([void Function()? f]) {
    f?.call();
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    notifyListeners();
  }
}

void main() {
  setUpAll(ladeEchteSchriften);

  late _Kern kern;

  Future<_Stand> starte(WidgetTester tester,
      {Size groesse = const Size(411, 891),
      String sprache = 'en',
      double schrift = 1.0,
      bool nurNahe = false}) async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    addTearDown(() => m.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), null));
    setzeGroesse(tester, groesse);
    tester.platformDispatcher.textScaleFactorTestValue = schrift;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    kern = _Kern()..simulateExistingIdentity = true;
    final st = _Stand(kern)..funk = NahfunkAttrappe();
    addTearDown(st.dispose);
    await tester.runAsync(() async {
      await st.boot();
      await st.setzeEinstellungen(st.einstellungen
          .copyWith(sprache: sprache, nurNahbereich: nurNahe));
      // Der Entwurfskern verbindet sich in ECHTER Zeit. Kaeme das erst mitten
      // im Test an, waere "keine Verbindung" gleich wieder vorbei.
      while (kern.connectionState == ConnectionState.connecting) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await tester.pump(const Duration(seconds: 1));
    await warte(tester);
    return st;
  }

  String en(String k) => textFuer('en', k);

  const formate = [
    (Size(360, 640), 1.0),
    (Size(360, 640), 1.5),
    (Size(360, 640), 2.0),
    (Size(411, 891), 1.0),
    (Size(411, 891), 2.0),
    (Size(1280, 800), 1.0),
    (Size(1280, 800), 2.0),
  ];

  // ── Im Chat ───────────────────────────────────────────────────────────────

  testWidgets('KEINE VERBINDUNG STEHT IM CHAT — nach ein paar Sekunden, nicht '
      'sofort', (tester) async {
    final st = await starte(tester);
    final zeile = find.text(en('n_leitung.keineVerbindung'));
    await oeffneDemoChat(tester);
    expect(schreibzeile, findsOneWidget);
    expect(zeile, findsNothing);
    // Eben erst weg: kein Aufblitzen.
    st.melde(() {
      st.verbindung = ConnectionState.disconnected;
      st.ohneNetzSeit = DateTime.now();
    });
    await tester.pump();
    expect(zeile, findsNothing);
    await tester.pump(const Duration(seconds: 7));
    // Die Zeit des Tests ist nicht die der Uhr: seit wann, rueckt mit.
    st.melde(() => st.ohneNetzSeit =
        DateTime.now().subtract(const Duration(seconds: 7)));
    await tester.pump();
    expect(zeile, findsOneWidget);
    // Das Feld behaelt dabei seinen Text und seinen Fokus.
    await tester.enterText(schreibzeile, 'halb fertig');
    st.melde(() {
      st.verbindung = ConnectionState.online;
      st.ohneNetzSeit = null;
    });
    await tester.pump();
    expect(zeile, findsNothing);
    expect(find.text('halb fertig'), findsOneWidget);
  });

  testWidgets('SIE KOMMT VON SELBST, ohne dass sich sonst etwas ruehrt',
      (tester) async {
    final st = await starte(tester);
    await oeffneDemoChat(tester);
    st.melde(() {
      st.verbindung = ConnectionState.disconnected;
      // Fast abgelaufen: der Rest vergeht in echter Zeit.
      st.ohneNetzSeit = DateTime.now().subtract(const Duration(milliseconds: 5800));
    });
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text(en('n_leitung.keineVerbindung')), findsOneWidget);
  });

  testWidgets('WIEDER IM VORDERGRUND FAENGT DIE UHR NEU AN', (tester) async {
    final st = await starte(tester);
    await tester.runAsync(() async {
      st.vordergrund(false);
      st.ohneNetzSeit = DateTime.now().subtract(const Duration(hours: 3));
      st.vordergrund(true);
    });
    final seit = st.ohneNetzSeit;
    expect(
        seit == null ||
            DateTime.now().difference(seit) < const Duration(seconds: 5),
        isTrue);
    await warte(tester);
  });

  // Android trennt im Hintergrund, danach sperrt die App. Wer fuer seine PIN
  // laenger als sechs Sekunden brauchte, sah die Zeile nach dem Entsperren
  // aufblitzen. Der Start geht durch dieselbe Stelle ([AppState._hoereZu]).
  testWidgets('NACH DEM ENTSPERREN FAENGT DIE UHR NEU AN', (tester) async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    addTearDown(() => m.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), null));
    final st = AppState(FakeMessengerCore()..simulateExistingIdentity = true)
      ..ohneNetzSeit = DateTime.now().subtract(const Duration(minutes: 1));
    addTearDown(st.dispose);
    await tester.runAsync(() async {
      await st.boot();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    final seit = st.ohneNetzSeit;
    expect(
        seit == null ||
            DateTime.now().difference(seit) < const Duration(seconds: 5),
        isTrue);
  });

  // ── Nur in der Naehe ──────────────────────────────────────────────────────

  testWidgets('NUR IN DER NAEHE STEHT IN DER LISTE, mit Ausschalter',
      (tester) async {
    final st = await starte(tester, nurNahe: true);
    expect(find.text(en('connOffline').toUpperCase()), findsNothing);
    expect(find.text(en('nearOnly').toUpperCase()), findsOneWidget);
    expect(find.byKey(const ValueKey('nur-nahe-zeile')), findsOneWidget);
    await tester.tap(find.text(en('n_leitung.nurNaheAus').toUpperCase()));
    await warte(tester);
    expect(st.einstellungen.nurNahbereich, isFalse);
    expect(find.byKey(const ValueKey('nur-nahe-zeile')), findsNothing);
  });

  // ── Der Verbindungsstand ──────────────────────────────────────────────────

  testWidgets('ANTIPPEN SAGT, WAS LOS IST, und verbindet neu', (tester) async {
    final st = await starte(tester);
    st.melde(() => st.verbindung = ConnectionState.online);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('verbindungsstand')));
    await warte(tester);
    expect(find.text(en('n_leitung.standDa')), findsOneWidget);
    expect(find.text(en('n_leitung.gehoert').replaceFirst('{n}', '12')),
        findsOneWidget);
    await tester.tap(find.text(en('n_leitung.neuVerbinden').toUpperCase()));
    await warte(tester);
    expect(st.neu, 1);
    st.melde(() => st.verbindung = ConnectionState.disconnected);
    await tester.pump();
    expect(find.text(en('n_leitung.standWeg')), findsOneWidget);
    // Und von hier zum Test.
    await tester.tap(find.text(en('connTest').toUpperCase()));
    await warte(tester);
    expect(find.text(en('connTestAgain').toUpperCase()).evaluate().length +
        find.text(en('connTestStart').toUpperCase()).evaluate().length, 1);
  });

  // ── Unbekannte ID ─────────────────────────────────────────────────────────

  testWidgets('DER SERVER KENNT DIE ID NICHT: in der Liste und im Blatt',
      (tester) async {
    final st = await starte(tester);
    final satz = find.text(en('n_leitung.idUnbekannt'));
    final zeile = find.byKey(const ValueKey('eigene-anfrage-${_Kern.an}'));
    expect(satz, findsNothing);
    st.melde(() => st.unbekannt.add(_Kern.an));
    await tester.pump();
    if (zeile.evaluate().isEmpty) {
      await tester.scrollUntilVisible(zeile, 120,
          scrollable: find
              .descendant(
                  of: find.byType(ListView), matching: find.byType(Scrollable))
              .first);
    }
    expect(satz, findsOneWidget);
    await tester.ensureVisible(zeile);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(zeile);
    await warte(tester);
    expect(satz, findsNWidgets(2));
    // Sobald es geht, ist er weg.
    st.melde(() => st.unbekannt.clear());
    await tester.pump();
    expect(satz, findsNothing);
  });

  // ── Bearbeiten ────────────────────────────────────────────────────────────

  testWidgets('BEARBEITEN OHNE AENDERUNG schickt nichts', (tester) async {
    final st = await starte(tester);
    final chat = demoId(st, demoEins);
    await tester.runAsync(() async {
      await st.unterhaltungOeffnen(chat);
      expect(await st.senden(chat, 'so stand es da'), isTrue);
      final m = st.verlaufVon(chat).lastWhere((m) => m.isMine);
      expect(await st.bearbeite(chat, m.id, ' so stand es da '), isTrue,
          reason: 'sonst bliebe die Schreibzeile im Bearbeiten');
      expect(kern.bearbeitet, isEmpty);
      await st.bearbeite(chat, m.id, 'jetzt anders');
      expect(kern.bearbeitet, ['jetzt anders']);
    });
    await warte(tester);
  });

  // ── Verbindungstest ───────────────────────────────────────────────────────

  Future<void> zumTest(WidgetTester tester, _Stand st) async {
    st.melde(() => st.verbindung = ConnectionState.disconnected);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('verbindungsstand')));
    await warte(tester);
    final k = find.text(
        textFuer(st.einstellungen.sprache ?? 'en', 'connTest').toUpperCase());
    await tester.ensureVisible(k.last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(k.last);
    await warte(tester);
    // Der Entwurfskern prueft nichts; das Ergebnis kommt von hier.
    st.melde(() => st.testSchritte
      ..clear()
      ..addAll(const [
        Schritt('pruefIdentitaet', Befund.gut),
        Schritt('n_leitung.pruefInternet', Befund.gut),
        Schritt('pruefRelay', Befund.schlecht,
            hinweis: 'n_leitung.keineAntwort',
            werte: {'sek': '12'},
            detail: 'Connection refused',
            rat: 'n_leitung.ratServer',
            dauer: Duration(milliseconds: 1234)),
        Schritt('pruefAngemeldet', Befund.uebersprungen),
      ]));
    await warte(tester);
  }

  testWidgets('DAS ERGEBNIS: Grund, Rat, und zum Kopieren ohne eine einzige ID',
      (tester) async {
    final st = await starte(tester);
    String? kopiert;
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') {
        kopiert = (c.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() => m.setMockMethodCallHandler(SystemChannels.platform, null));
    await zumTest(tester, st);
    expect(find.text('No answer within 12 seconds.'), findsOneWidget);
    expect(find.text(en('n_leitung.ratServer')), findsOneWidget);
    expect(find.text('Connection refused'), findsOneWidget);

    // Selbst wenn eine Meldung einmal eine Adresse nennt.
    final eigene = _Kern.an.split('').reversed.join();
    st.letzteTechnischeMeldung = 'x $eigene y ${_Kern.an}';
    final knopf = find.text(en('n_leitung.kopieren').toUpperCase());
    await tester.ensureVisible(knopf);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(knopf);
    await warte(tester, 100);
    expect(kopiert, isNotNull);
    expect(kopiert, contains('OK Internet'));
    expect(kopiert, contains('! ${en('pruefRelay')} · No answer within 12 seconds. (Connection refused)'));
    expect(kopiert, endsWith(': x [ID] y [ID]'));
    expect(find.text(en('copied').toUpperCase()), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  test('NUR ADRESSEN FALLEN HERAUS, keine gewoehnlichen Saetze', () {
    for (final a in [
      _Kern.an,
      _Kern.an.toUpperCase(),
      BitdmAddress.format(_Kern.an),
    ]) {
      expect(ohneAdressen('an $a: weg'), 'an [ID]: weg');
      // Das Wort davor hat genau vier Zeichen, wie eine Gruppe.
      expect(ohneAdressen('from $a to $a'), 'from [ID] to [ID]');
      // Klebt etwas daran, bleibt trotzdem nichts von ihr uebrig.
      expect(ohneAdressen('%2F$a'), endsWith('[ID]'));
    }
    expect(ohneAdressen('from ${BitdmAddress.format(_Kern.an, separator: ' ')}'),
        '[ID]');
    const satz = 'Turn on Bluetooth on this device and allow BitDM to use '
        'nearby devices';
    expect(ohneAdressen(satz), satz);
  });

  // ── Passt es ueberall hin? ────────────────────────────────────────────────

  for (final sprache in ['de', 'en']) {
    for (final (groesse, schrift) in formate) {
      testWidgets(
          'PASST: ${groesse.width.toInt()}x${groesse.height.toInt()}, Schrift '
          '$schrift, $sprache', (tester) async {
        final st = await starte(tester,
            groesse: groesse, schrift: schrift, sprache: sprache, nurNahe: true);
        expect(find.byKey(const ValueKey('nur-nahe-zeile')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('verbindungsstand')));
        await warte(tester);
        expect(find.byKey(const ValueKey('verbindungs-blatt')), findsOneWidget);
        await tester.tapAt(const Offset(5, 5));
        await warte(tester);
        await tester.runAsync(() => st.setzeEinstellungen(
            st.einstellungen.copyWith(nurNahbereich: false)));
        st.melde(() {
          st.unbekannt.add(_Kern.an);
          st.verbindung = ConnectionState.disconnected;
          st.ohneNetzSeit = DateTime.now().subtract(const Duration(minutes: 1));
        });
        await warte(tester);
        await zumTest(tester, st);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('DIE ZEILE IM CHAT PASST, auch klein und mit grosser Schrift',
      (tester) async {
    final st = await starte(tester, sprache: 'de');
    await oeffneDemoChat(tester);
    st.melde(() {
      st.verbindung = ConnectionState.disconnected;
      st.ohneNetzSeit = DateTime.now().subtract(const Duration(minutes: 1));
    });
    for (final (groesse, schrift) in formate) {
      setzeGroesse(tester, groesse);
      tester.platformDispatcher.textScaleFactorTestValue = schrift;
      await warte(tester);
      expect(find.text(textFuer('de', 'n_leitung.keineVerbindung')),
          findsOneWidget);
      expect(tester.takeException(), isNull, reason: '$groesse $schrift');
    }
  });
}
