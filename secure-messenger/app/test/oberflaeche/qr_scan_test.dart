// qr_scan_test.dart — der QR-Scanner auf "Kontakt hinzufügen".
//
// DER ANLASS (Nachttest vom 22.12.2026). Zwei Sackgassen:
//   * Ein QR-Code mit Einladungslink wurde uebersehen, ohne ein Wort. Der
//     Leser nahm nur die rohe ID.
//   * Auf einem Geraet ohne Kamera drehte sich der Kreis fuer immer: gefangen
//     wurde nur CameraException, CameraX wirft dort aber PlatformException.
//
// Ob eine echte Kamera etwas sieht, kann ein Widget-Test nicht sagen.

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/qr_scan_screen.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/woerter_probe_hilfe.dart';

void main() {
  group('der Scanner selbst', () {
    String? ergebnis;

    Future<void> oeffne(WidgetTester tester,
        {required Future<List<CameraDescription>> Function() kameras}) async {
      ergebnis = 'unberuehrt';
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () async {
              ergebnis = await Navigator.of(ctx).push<String>(MaterialPageRoute(
                builder: (_) => QrScanScreen(
                  titel: 'Scannen',
                  hinweis: 'Halte die Kamera drauf',
                  keineKamera: 'Keine Kamera',
                  keinZugriff: 'Nicht erlaubt',
                  stattdessen: 'Nimm Einfügen',
                  fremderCode: 'Falscher Code',
                  abbrechen: 'Abbrechen',
                  istGueltig: (s) => s == 'gut',
                  kameras: kameras,
                ),
              ));
            },
            child: const Text('los'),
          ),
        ),
      ));
      await tester.tap(find.text('los'));
      // Nicht pumpAndSettle: der Kreis dreht sich.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    final kreis = find.byType(CircularProgressIndicator);

    for (final (name, fehler) in <(String, Object)>[
      ('CameraX ohne Kamera', PlatformException(code: 'InitializationException')),
      ('kein Plugin', MissingPluginException()),
      ('Kamera kaputt', CameraException('irgendwas', 'internal details')),
    ]) {
      testWidgets('$name: eine Meldung mit Ausweg, kein endloser Kreis',
          (tester) async {
        await oeffne(tester, kameras: () async => throw fehler);
        expect(kreis, findsNothing);
        expect(find.textContaining('Keine Kamera'), findsOneWidget);
        expect(find.textContaining('Nimm Einfügen'), findsOneWidget);
        expect(find.textContaining('internal'), findsNothing,
            reason: 'der Satz des Plugins ist nur fuer Entwickler');
        expect(find.text('Halte die Kamera drauf'), findsNothing,
            reason: 'ohne Kamera gibt es nichts draufzuhalten');
        await tester.tap(find.text('ABBRECHEN'));
        await tester.pumpAndSettle();
        expect(ergebnis, isNull);
      });
    }

    testWidgets('leere Liste: dieselbe Meldung', (tester) async {
      await oeffne(tester, kameras: () async => const []);
      expect(kreis, findsNothing);
      expect(find.textContaining('Nimm Einfügen'), findsOneWidget);
    });

    testWidgets('Zugriff verweigert: das steht da, nicht "keine Kamera"',
        (tester) async {
      await oeffne(tester,
          kameras: () async => throw CameraException(
              'CameraAccessDenied', 'Camera access permission was denied.'));
      expect(find.textContaining('Nicht erlaubt'), findsOneWidget);
      expect(find.textContaining('Keine Kamera'), findsNothing);
      expect(find.textContaining('Nimm Einfügen'), findsOneWidget);
    });

    testWidgets('KOMMT KEINE ANTWORT, steht nach 8 Sekunden der Ausweg da',
        (tester) async {
      final nie = Completer<List<CameraDescription>>();
      await oeffne(tester, kameras: () => nie.future);
      expect(kreis, findsOneWidget);
      expect(find.textContaining('Nimm Einfügen'), findsNothing);
      await tester.pump(const Duration(seconds: 8));
      expect(find.textContaining('Nimm Einfügen'), findsOneWidget);
      expect(kreis, findsOneWidget,
          reason: 'es wird weiter gewartet: vielleicht steht noch die Frage '
              'nach der Erlaubnis offen');
      await tester.tap(find.text('ABBRECHEN'));
      await tester.pumpAndSettle();
      expect(ergebnis, isNull);
    });

    testWidgets('ein fremder QR-Code: das steht da, und es geht weiter',
        (tester) async {
      final nie = Completer<List<CameraDescription>>();
      await oeffne(tester, kameras: () => nie.future);
      final leser = tester.state(find.byType(QrScanScreen)) as dynamic;
      leser.nimmText('WIFI:S:Gast;;');
      await tester.pump();
      expect(find.text('Falscher Code'), findsOneWidget);
      leser.nimmText('gut');
      await tester.pumpAndSettle();
      expect(ergebnis, 'gut');
    });

    testWidgets('grosse Schrift auf kleinem Bildschirm: nichts laeuft ueber',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(MaterialApp(
        home: QrScanScreen(
          titel: textFuer('de', 'scan'),
          hinweis: textFuer('de', 'scanHint'),
          keineKamera: textFuer('de', 'scanNoCamera'),
          keinZugriff: textFuer('de', 'n_einladen.scanKeinZugriff'),
          stattdessen: textFuer('de', 'n_einladen.scanStattdessen'),
          abbrechen: textFuer('de', 'cancel'),
          istGueltig: (_) => false,
          kameras: () async => throw CameraException('CameraAccessDenied', ''),
        ),
      ));
      await tester.pumpAndSettle();
      final text = find.textContaining(
          textFuer('de', 'n_einladen.scanStattdessen').substring(0, 20));
      expect(text, findsOneWidget);
      final knopf = find.text(textFuer('de', 'cancel').toUpperCase());
      final rollt = find.byType(SingleChildScrollView);
      expect(tester.getBottomLeft(rollt).dy,
          lessThan(tester.getTopLeft(knopf).dy),
          reason: 'die Meldung darf sich nicht ueber den Knopf legen');
      // Und ihr Ende ist erreichbar.
      await tester.drag(rollt, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(text).dy,
          lessThanOrEqualTo(tester.getBottomLeft(rollt).dy + 1));
      expect(tester.takeException(), isNull);
    });
  });

  group('auf "Kontakt hinzufügen"', () {
    late AppState st;

    /// Eine gueltige Adresse fuer den Uebungskern, die noch niemand hat.
    const neu = 'abcdefghijklmnopqrstuvwxyz0123456789';

    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('bitdm/fenster'), (_) async => true);
      st = AppState(FakeMessengerCore());
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
      st.dispose();
    });

    testWidgets('EIN QR-CODE MIT EINLADUNGSLINK fuellt das Feld',
        (tester) async {
      await tester.runAsync(() async => st.boot());
      await tester.pumpWidget(BitApp(state: st));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('CREATE IDENTITY'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.runAsync(() async => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 600));
      await woerterNotiert(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('SKIP FOR NOW'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('CHATS').first);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('+'));
      await tester.pump(const Duration(milliseconds: 600));

      await tester.tap(find.text(textFuer('en', 'scan').toUpperCase()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final scanner = tester.widget<QrScanScreen>(find.byType(QrScanScreen));
      expect(scanner.istGueltig(neu), isTrue, reason: 'die rohe ID wie bisher');
      expect(scanner.istGueltig(adresseFormatiert(neu)), isTrue);
      expect(scanner.istGueltig('WIFI:S:Gast;;'), isFalse);
      expect(scanner.istGueltig('https://example.com/add#$neu'), isFalse);

      final link = '${einladungsLinkFuerQr(neu)}&n=Lisa';
      (tester.state(find.byType(QrScanScreen)) as dynamic).nimmText(link);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(QrScanScreen), findsNothing);
      final feld = tester.widget<TextField>(find
          .byWidgetPredicate((w) => w is TextField && w.maxLines == 3)
          .last);
      expect(feld.controller!.text, adresseFormatiert(neu));
      expect(st.kontakte.map((k) => k.id), isNot(contains(neu)),
          reason: 'gescannt ist noch nicht angefragt');
      await tester.pump(const Duration(seconds: 2));
    });
  });
}
