// Was es nur am Mac gibt, von der Oberflaeche aus: der Schalter fuer die
// Menueleiste, die Sperrfrist bei verstecktem Fenster, Touch ID in den Zeilen
// der Sperre und das Kamerafenster fuer QR-Codes.
//
// Fenster, Chip und Kamera selbst prueft nur ein echter Mac
// (tools/apple_lauf.sh mit BITDM_PHASEN=hand).

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/fenster.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/qr_kamera.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/texte/n_apple.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';

/// Meldet mit [still] nie etwas zur Verbindung.
class _Kern extends FakeMessengerCore {
  bool still = false;
  @override
  Future<void> connect() async => still ? null : super.connect();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const fenster = MethodChannel('bitdm/fenster');
  const qr = MethodChannel('bitdm/qr');

  Future<Object?> vomMac(MethodChannel k, String was, Object? mit) async {
    Object? antwort;
    await bote.handlePlatformMessage(
        k.name,
        const StandardMethodCodec().encodeMethodCall(MethodCall(was, mit)),
        (b) => antwort = b == null ? null : const StandardMethodCodec().decodeEnvelope(b));
    return antwort;
  }

  group('Oberflaeche', () {
    late AppState st;
    final leiste = <Map<Object?, Object?>>[];

    setUp(() {
      leiste.clear();
      Fenster.vergissLeiste();
      bote.setMockMethodCallHandler(fenster, (c) async {
        if (c.method == 'menueleiste') {
          leiste.add(c.arguments as Map);
          return null;
        }
        return false;
      });
      st = AppState(FakeMessengerCore()..simulateExistingIdentity = true);
    });
    tearDown(() {
      bote.setMockMethodCallHandler(fenster, null);
      st.dispose();
    });

    Future<void> warte(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    Future<void> auf(WidgetTester tester, TargetPlatform plattform,
        Future<void> Function() pruefe) async {
      debugDefaultTargetPlatformOverride = plattform;
      try {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(1280, 5000);
        addTearDown(tester.view.reset);
        await tester.runAsync(() => st.boot());
        await tester.pumpWidget(BitApp(state: st));
        await warte(tester);
        await pruefe();
        await warte(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    }

    final titel = texteNApple['en']!['n_apple.leiste']!;

    testWidgets('Menueleiste: ab Werk an, abschaltbar, gemerkt', (tester) async {
      await auf(tester, TargetPlatform.macOS, () async {
        expect(leiste.single['an'], isTrue);
        await tester.tap(find.text('SETTINGS').last);
        await warte(tester);
        await oeffneGruppe(tester, 'meldungen');
        expect(find.text(texteNApple['en']!['n_apple.empfangMac']!), findsOneWidget);
        await tester.tap(find.text(titel));
        await warte(tester);
        expect(leiste.last['an'], isFalse);
        expect((await st.core.getPreferences()).menueleiste, isFalse);
        expect(find.text(texteNApple['en']!['n_apple.empfangMac']!), findsNothing);
      });
    });

    testWidgets('unter Linux: kein Schalter, kein Ruf', (tester) async {
      await auf(tester, TargetPlatform.linux, () async {
        await tester.tap(find.text('SETTINGS').last);
        await warte(tester);
        await oeffneGruppe(tester, 'meldungen');
        expect(find.text(titel), findsNothing);
        expect(leiste, isEmpty);
      });
    });

    testWidgets('VERDECKT IST NICHT WEGGELEGT: ein anderes Fenster liegt darueber und geht wieder',
        (tester) async {
      await auf(tester, TargetPlatform.macOS, () async {
        // Der Mac meldet nichts, das Fenster ist ja da. Nur Flutter sagt `hidden`,
        // sobald nichts mehr davon zu sehen ist, und danach `inactive`.
        for (final z in [
          AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.inactive,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(z);
          expect(st.weggelegt, isFalse, reason: 'die Sperrfrist liefe bei ${z.name} an');
        }
        // Sperrt jemand den Mac, meldet es der Kanal (FensterKanal.swift).
        await vomMac(fenster, 'sichtbar', false);
        expect(st.weggelegt, isTrue);
      });
    });

    testWidgets('FENSTER WEG HEISST WEGGELEGT, auch wenn Flutter "da" sagt',
        (tester) async {
      await auf(tester, TargetPlatform.macOS, () async {
        expect(st.weggelegt, isFalse);
        await vomMac(fenster, 'sichtbar', false);
        expect(st.weggelegt, isTrue, reason: 'daran haengt die Sperrfrist');
        // Cmd+Tab auf BitDM, waehrend das Fenster im Dock liegt.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        expect(st.weggelegt, isTrue);
        await vomMac(fenster, 'sichtbar', true);
        expect(st.weggelegt, isFalse);
      });
    });
  });

  group('Das Zeichen in der Menueleiste sagt, wenn nichts ankommt', () {
    late Directory ordner;
    late _Kern kern;
    late AppState st;
    final leiste = <Map<Object?, Object?>>[];

    setUp(() {
      leiste.clear();
      Fenster.vergissLeiste();
      bote.setMockMethodCallHandler(fenster, (c) async {
        if (c.method == 'menueleiste') leiste.add(c.arguments as Map);
        return null;
      });
      ordner = Directory.systemTemp.createTempSync('bitdm_leiste');
      final tresor = VaultSecretStore(
          datei: vaultDateiIn(ordner.path),
          basis: InMemorySecretStore(Uint8List(16)),
          jetzt: () => 1);
      kern = _Kern()..simulateExistingIdentity = true;
      st = AppState(kern, tresor: tresor)..verbindungImHintergrund = true;
    });
    tearDown(() {
      bote.setMockMethodCallHandler(fenster, null);
      st.dispose();
      ordner.deleteSync(recursive: true);
    });

    testWidgets('gesperrt mit Schloss und Grund, entsperrt wieder ohne', (tester) async {
      const pw = 'ein ziemlich langes Passwort 123';
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        await tester.runAsync(() async {
          await st.boot();
          await st.fuegePasswortHinzu(pw);
          await st.setzeSperrfrist(0);
        });
        await tester.pumpWidget(BitApp(state: st));
        await tester.pump(const Duration(seconds: 1));
        expect(leiste.last, containsPair('gesperrt', false));
        expect(leiste.last['hinweis'], isNull);

        // Das Fenster geht zu, und die Frist ist sofort um. Von hier an zeichnet
        // Flutter nichts mehr.
        await vomMac(fenster, 'sichtbar', false);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        expect(st.gesperrt, isTrue);
        expect(leiste.last, containsPair('an', true));
        expect(leiste.last, containsPair('gesperrt', true));
        expect(leiste.last['hinweis'], texteNApple['en']!['n_apple.leisteGesperrt']);

        await vomMac(fenster, 'sichtbar', true);
        await tester.runAsync(() => st.entsperreMitPasswort(pw));
        await tester.pump(const Duration(seconds: 1));
        expect(st.gesperrt, isFalse);
        expect(leiste.last, containsPair('gesperrt', false));
        expect(leiste.last['hinweis'], isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('NACH EINER MINUTE STEHT ES VON SELBST DA, ohne eine Meldung vom Kern',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        kern.still = true;
        await tester.runAsync(() => st.boot());
        await tester.pumpWidget(BitApp(state: st));
        // Was der Start noch nachreicht (Wallet, Sprache), meldet sich auch.
        for (var i = 0; i < 8; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump(const Duration(milliseconds: 300));
        }
        // Das Fenster ist zu: von hier an zeichnet Flutter nichts mehr.
        tester.binding
          ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
          ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        // Der Relay lehnt ab: danach meldet AppState 15 bis 20 Minuten nichts.
        void fastEineMinute() {
          st.ohneNetzSeit = DateTime.now().subtract(const Duration(milliseconds: 59700));
          st.notifyListeners();
          expect(leiste.last['hinweis'], isNull);
        }

        Future<void> dieMinuteIstUm() async {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
          await tester.pump(const Duration(seconds: 1));
        }

        fastEineMinute();
        await dieMinuteIstUm();
        expect(leiste.last['hinweis'], startsWith('No connection since '));

        // Wieder verbunden, bevor die Minute um ist.
        fastEineMinute();
        st.ohneNetzSeit = null;
        st.notifyListeners();
        await dieMinuteIstUm();
        expect(leiste.last['hinweis'], isNull);
      } finally {
        tester.binding
          ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
          ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('ohne Verbindung steht dort, seit wann', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        await tester.runAsync(() => st.boot());
        await tester.pumpWidget(BitApp(state: st));
        await tester.pump(const Duration(seconds: 1));
        st.ohneNetzSeit = DateTime.now().subtract(const Duration(seconds: 20));
        st.notifyListeners();
        expect(leiste.last['hinweis'], isNull, reason: 'ein kurzer Aussetzer');
        st.ohneNetzSeit = DateTime.now().subtract(const Duration(minutes: 3));
        st.notifyListeners();
        expect(leiste.last['hinweis'], startsWith('No connection since '));
        st.ohneNetzSeit = null;
        st.notifyListeners();
        expect(leiste.last['hinweis'], isNull);
        await tester.pump(const Duration(seconds: 1));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  test('MIT SPERRE STEHT DA, dass auch der gesperrte Mac den Empfang beendet', () {
    for (final k in ['leisteSubFrist', 'leisteSubSofort', 'pwLeiste']) {
      expect(texteNApple['de']!['n_apple.$k'], contains('sperrst du den Mac'), reason: k);
      expect(texteNApple['en']!['n_apple.$k'], contains('lock the Mac'), reason: k);
    }
  });

  group('QR-Kamera', () {
    tearDown(() => bote.setMockMethodCallHandler(qr, null));

    Future<({String? code, QrKameraHindernis? hindernis})> scanne() => QrKamera.scanne(
        titel: 't', hinweis: 'h', abbrechen: 'a', fremderCode: 'f', passt: (s) => s == 'gut');

    test('ob ein Code passt, entscheidet BitDM', () async {
      final urteile = <Object?>[];
      bote.setMockMethodCallHandler(qr, (c) async {
        expect((c.arguments as Map)['fremderCode'], 'f');
        urteile.add(await vomMac(qr, 'gelesen', 'WLAN'));
        urteile.add(await vomMac(qr, 'gelesen', 'gut'));
        return 'gut';
      });
      expect(await scanne(), (code: 'gut', hindernis: null));
      expect(urteile, [false, true]);
    });

    test('abgebrochen, keine Kamera, kein Zugriff, kein Mac', () async {
      bote.setMockMethodCallHandler(qr, (_) async => null);
      expect(await scanne(), (code: null, hindernis: null));
      bote.setMockMethodCallHandler(
          qr, (_) async => throw PlatformException(code: 'KEINE_KAMERA'));
      expect((await scanne()).hindernis, QrKameraHindernis.keineKamera);
      bote.setMockMethodCallHandler(
          qr, (_) async => throw PlatformException(code: 'RECHTE'));
      expect((await scanne()).hindernis, QrKameraHindernis.keinZugriff);
      bote.setMockMethodCallHandler(qr, null);
      expect((await scanne()).hindernis, QrKameraHindernis.keineKamera);
      await QrKamera.schliesse();
    });
  });
}
