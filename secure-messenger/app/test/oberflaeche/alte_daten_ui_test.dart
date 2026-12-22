// alte_daten_ui_test.dart — die Rueckfragen, bevor alte Nachrichten geloescht
// werden, und der Ausweg bei einem Schluesselspeicher, der nicht aufgeht.
//
// Der Kern dahinter: test/core/alte_daten_test.dart.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/errors.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';

String en(String k) => textFuer('en', k);

/// Wirft [AlteDatenException], bis die Oberflaeche es zum zweiten Mal
/// versucht. (Die Zustimmung selbst reicht AppState nur an den echten Kern
/// weiter; dass sie dort ankommt, prueft der Kern-Test.)
class _Kern extends FakeMessengerCore {
  bool alteDaten = false;
  bool speicherZu = false;
  int angelegt = 0;
  int wiederhergestellt = 0;
  int geloescht = 0;

  void _pruefe(int male) {
    if (alteDaten && male == 1) throw const AlteDatenException();
  }

  @override
  Future<bool> initialize() async {
    if (speicherZu) throw const SchluesselspeicherException('zu');
    return super.initialize();
  }

  @override
  Future<List<String>> createIdentity() async {
    _pruefe(++angelegt);
    return super.createIdentity();
  }

  @override
  Future<String> restoreIdentity(List<String> words) async {
    _pruefe(++wiederhergestellt);
    return super.restoreIdentity(words);
  }

  @override
  Future<void> wipeEverything() async {
    geloescht++;
    speicherZu = false;
    return super.wipeEverything();
  }
}

class _UnlesbareAblage extends SpeicherWalletAblage {
  @override
  Future<String?> lies() async => throw PlatformException(code: 'Exception');
}

void main() {
  setUpAll(ladeAppSchriften);

  late _Kern kern;
  late AppState st;

  final anlegen = find.text(en('create').toUpperCase());
  final wiederherstellen = find.text(en('restoreDo').toUpperCase());
  final erneut = find.text(en('keyStoreRetry').toUpperCase());

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = _Kern();
    st = AppState(kern)..walletAblage = SpeicherWalletAblage();
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  // Lange genug, dass auch die Wecker des Uebungskerns ablaufen.
  Future<void> warte(WidgetTester tester, [int ms = 2400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 4));
    }
  }

  /// Der Uebungskern kennt keine Datenbank; was AppState beim Start vom
  /// echten Kern erfragt, steht hier von Hand.
  Future<void> zeigeAlteDaten(WidgetTester tester) async {
    st.alteDaten = kern.alteDaten;
    tester.element(find.byType(Home)).markNeedsBuild();
    await tester.pump();
  }

  Future<void> starte(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // OHNE boot() VORWEG: Home startet selbst, und ein zweiter Lauf zaehlte
    // hier als zweiter Fehlversuch.
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await zeigeAlteDaten(tester);
  }

  Finder s(String k) => find.byKey(ValueKey(k));

  group('IDENTITAET ERSTELLEN, und hier liegen noch Nachrichten', () {
    setUp(() => kern.alteDaten = true);

    testWidgets('der Startbildschirm sagt es, und Abbrechen loescht nichts', (tester) async {
      await starte(tester);
      expect(s('alte-daten-hinweis'), findsOneWidget);
      await tester.tap(anlegen);
      await warte(tester);
      expect(s('alte-daten-frage'), findsOneWidget);
      await tester.tap(find.text(en('cancel')));
      await warte(tester);
      expect(kern.angelegt, 1, reason: 'der eine Versuch, der nur gefragt hat');
      expect(anlegen, findsOneWidget);
      expect(st.hatIdentitaet, isFalse);
    });

    testWidgets('"Mit 12 Woertern" fuehrt zum Wiederherstellen', (tester) async {
      await starte(tester);
      await tester.tap(anlegen);
      await warte(tester);
      await tester.tap(s('alte-daten-woerter'));
      await warte(tester);
      expect(wiederherstellen, findsOneWidget);
      expect(find.text(en('n_sicher.alteDatenWoerter')), findsOneWidget);
      expect(st.hatIdentitaet, isFalse);
    });

    testWidgets('"Loeschen und neu anfangen" legt an', (tester) async {
      await starte(tester);
      await tester.tap(anlegen);
      await warte(tester);
      await tester.tap(s('alte-daten-loeschen'));
      await warte(tester);
      expect(kern.angelegt, 2);
      expect(st.hatIdentitaet, isTrue);
      expect(find.text(en('phraseTitle').toUpperCase()), findsOneWidget);
    });
  });

  testWidgets('WIEDERHERSTELLEN mit Woertern, die nicht passen: erst fragen', (tester) async {
    kern.alteDaten = true;
    await starte(tester);
    await tester.tap(find.text(en('restoreLink').toUpperCase()));
    await warte(tester);
    await tester.enterText(find.byType(TextField), Bip39.generate().join(' '));
    await tester.pump();
    await tester.ensureVisible(wiederherstellen);
    await tester.tap(wiederherstellen);
    await warte(tester);
    expect(s('fremde-daten-frage'), findsOneWidget);
    await tester.tap(find.text(en('n_sicher.woerterPruefen')));
    await warte(tester);
    expect(find.text(en('n_sicher.fremdeDatenPruefen')), findsOneWidget);
    expect(st.hatIdentitaet, isFalse);

    // Noch einmal, diesmal mit Zustimmung.
    kern.wiederhergestellt = 0;
    await tester.ensureVisible(wiederherstellen);
    await tester.tap(wiederherstellen);
    await warte(tester);
    await tester.tap(s('fremde-daten-frage-ja'));
    await warte(tester);
    expect(st.hatIdentitaet, isTrue);
  });

  group('SCHLUESSELSPEICHER GEHT NICHT AUF', () {
    setUp(() => kern
      ..speicherZu = true
      ..simulateExistingIdentity = true);

    Future<void> bisZumAusweg(WidgetTester tester) async {
      await starte(tester);
      expect(s('schluesselspeicher-zu'), findsOneWidget);
      expect(s('speicher-mit-woertern'), findsNothing, reason: 'erst noch einmal versuchen');
      await tester.tap(erneut);
      await warte(tester);
      expect(s('speicher-mit-woertern'), findsOneWidget);
    }

    testWidgets('mit den zwoelf Woertern geht es weiter, zurueck geht auch', (tester) async {
      await bisZumAusweg(tester);
      await tester.tap(s('speicher-mit-woertern'));
      await warte(tester);
      expect(wiederherstellen, findsOneWidget);
      await tester.tap(find.text('‹'));
      await warte(tester);
      expect(s('schluesselspeicher-zu'), findsOneWidget);

      kern.simulateExistingIdentity = false;
      await tester.tap(s('speicher-mit-woertern'));
      await warte(tester);
      await tester.enterText(find.byType(TextField), Bip39.generate().join(' '));
      await tester.pump();
      await tester.ensureVisible(wiederherstellen);
      await tester.tap(wiederherstellen);
      await warte(tester);
      expect(st.bereit, isTrue);
      // Wie nach jedem Wiederherstellen: erst die Frage nach dem Schutz.
      expect(st.hatIdentitaet, isTrue);
      expect(find.text(textFuer('en', 'secureTitle').toUpperCase()), findsOneWidget);
    });

    testWidgets('ohne Woerter: erst nach der Rueckfrage wird geloescht', (tester) async {
      await bisZumAusweg(tester);
      final verweis = find.descendant(
          of: s('speicher-ohne-woerter'),
          matching: find.text(en('n_sicher.ohneWoerter').toUpperCase()));
      await tester.tap(verweis);
      await warte(tester);
      expect(s('speicher-verwerfen'), findsOneWidget);
      await tester.tap(find.text(en('cancel')));
      await warte(tester);
      expect(kern.geloescht, 0);
      expect(s('schluesselspeicher-zu'), findsOneWidget);

      await tester.tap(verweis);
      await warte(tester);
      await tester.tap(s('speicher-verwerfen-ja'));
      await warte(tester);
      expect(kern.geloescht, 1);
      expect(anlegen, findsOneWidget);
    });

    testWidgets('UNTER LINUX kein Ausweg: dort ist nur der Schluesselbund zu', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      await starte(tester);
      await tester.tap(erneut);
      await warte(tester);
      await tester.tap(erneut);
      await warte(tester);
      expect(s('speicher-mit-woertern'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  testWidgets('WALLET NICHT LESBAR: kein "Neue Wallet anlegen"', (tester) async {
    kern.simulateExistingIdentity = true;
    st.walletAblage = _UnlesbareAblage();
    await starte(tester);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await tester.ensureVisible(s('wallet-zeile'));
    await tester.pump();
    await tester.tap(s('wallet-zeile'));
    await warte(tester);
    expect(s('wallet-unlesbar'), findsOneWidget);
    expect(find.text(en('walletCreate').toUpperCase()), findsNothing);
    expect(find.text(en('walletRestore').toUpperCase()), findsNothing);
  });

  // ─── Passt alles auf den Schirm? ─────────────────────────────────────────

  for (final sprache in const ['en', 'de']) {
    for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
      for (final schrift in const [1.0, 1.5, 2.0]) {
        testWidgets('KEIN UEBERLAUF: $sprache ${groesse.width.toInt()}x'
            '${groesse.height.toInt()} Schrift $schrift', (tester) async {
          String t(String k) => textFuer(sprache, k);
          if (groesse.width > 1000) debugDefaultTargetPlatformOverride = TargetPlatform.windows;
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = groesse;
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
          tester.platformDispatcher.localeTestValue = Locale(sprache);
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          kern.alteDaten = true;
          await tester.pumpWidget(BitApp(state: st));
          await warte(tester);
          await zeigeAlteDaten(tester);
          expect(find.text(t('n_sicher.alteDaten')), findsOneWidget);

          Future<void> tippe(Finder f) async {
            await tester.ensureVisible(f);
            await tester.pump();
            await tester.tap(f);
            await warte(tester);
            expect(tester.takeException(), isNull);
          }

          await tippe(find.text(t('create').toUpperCase()));
          expect(s('alte-daten-frage'), findsOneWidget);
          await tippe(s('alte-daten-woerter'));
          await tester.enterText(find.byType(TextField), Bip39.generate().join(' '));
          await tester.pump();
          await tippe(find.text(t('restoreDo').toUpperCase()));
          expect(s('fremde-daten-frage'), findsOneWidget);
          await tippe(find.text(t('n_sicher.woerterPruefen')));

          // Der andere Bildschirm: der Speicher geht nicht auf.
          final st2 = AppState(_Kern()..speicherZu = true);
          addTearDown(st2.dispose);
          await tester.runAsync(() async => st2.boot());
          await tester.pumpWidget(BitApp(key: UniqueKey(), state: st2));
          await warte(tester);
          expect(tester.takeException(), isNull);
          await tippe(find.text(t('n_sicher.ohneWoerter').toUpperCase()));
          expect(s('speicher-verwerfen'), findsOneWidget);
          debugDefaultTargetPlatformOverride = null;
        });
      }
    }
  }
}
