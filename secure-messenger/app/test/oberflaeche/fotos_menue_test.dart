// fotos_menue_test.dart — "Foto aufnehmen", "Fotos auswaehlen", die Vorschau
// mit Bildunterschrift und die sichtbare Groessengrenze (Paket "fotos",
// Erstnutzer-Bewertung vom 20.12.2026: "Fotos schicken ist heute umstaendlich").
//
// Der Weg bis ins Plus-Menue ist derselbe wie in anhang_knopf_test.dart.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/dateien.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart';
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

final neutral = RegExp(r'^bild-[0-9a-f]{4}\.(jpg|png)$');

void main() {
  late AppState st;
  late Directory tmp;
  late List<MethodCall> aufrufe;
  late List<String> freigegeben;
  // Was 'waehlenMehrere' antwortet. Null: wie ein abgebrochener Dialog.
  Map<String, Object?>? antwort;

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    aufrufe = [];
    freigegeben = [];
    antwort = null;
    tmp = Directory.systemTemp.createTempSync('bitdm_fotos_menue');
    bote().setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    bote().setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => tmp.path);
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/dateien'),
        (aufruf) async {
      aufrufe.add(aufruf);
      if (aufruf.method == 'gibFrei') {
        freigegeben.add((aufruf.arguments as Map)['zettel'] as String);
        return null;
      }
      if (aufruf.method == 'waehlenMehrere') return antwort;
      return null;
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/dateien'), null);
    bote().setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), null);
    st.dispose();
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Finder textEgalWie(String teil) => find.byWidgetPredicate((w) =>
      w is Text && (w.data ?? '').toUpperCase().contains(teil.toUpperCase()));

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  /// Bis ins Plus-Menue der ersten Unterhaltung des Entwurfskerns. Gibt die
  /// Kennung der Unterhaltung zurueck.
  Future<String> insPlusMenue(WidgetTester tester) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
    }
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
    await tester.tap(
        find.byWidgetPredicate(
            (w) => w is Text && (w.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await warte(tester, 600);
    final cid = st.offeneUnterhaltung ??
        st.aktiveKontakte.firstWhere((k) => k.id.isNotEmpty).id;
    await tester.tap(find.text('+').last);
    await warte(tester);
    return cid;
  }

  InkWell eintrag(WidgetTester tester, String text) => tester.widget<InkWell>(
      find.ancestor(of: textEgalWie(text), matching: find.byType(InkWell)).first);

  group('Im Plus-Menue', () {
    testWidgets('ANDROID: KAMERA, FOTOS, UND DIE GRENZE STEHT DA', (tester) async {
      st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
      await insPlusMenue(tester);
      expect(eintrag(tester, 'Take a photo').onTap, isNotNull);
      expect(eintrag(tester, 'Choose photos').onTap, isNotNull);
      expect(find.byKey(const ValueKey('anhang-grenze')), findsOneWidget);
      expect(textEgalWie('Up to 5 GB per file'), findsOneWidget,
          reason: 'die Grenze stand erst in der Fehlermeldung danach');
    });

    for (final pl in [TargetPlatform.windows, TargetPlatform.linux]) {
      testWidgets('${pl.name}: KEINE KAMERA, FOTOS AUSWAEHLEN GEHT', (tester) async {
        debugDefaultTargetPlatformOverride = pl;
        try {
          st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
          await insPlusMenue(tester);
          expect(textEgalWie('Take a photo'), findsNothing,
              reason: 'am PC gibt es keine Kamera — dann auch keinen Knopf');
          expect(eintrag(tester, 'Choose photos').onTap, isNotNull);
          expect(textEgalWie('Up to 5 GB per file'), findsOneWidget);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }

    testWidgets('IM BROWSER: KEINE KAMERA, FOTOS GRAU', (tester) async {
      st = AppState(FakeMessengerCore(),
          dateien: const SystemDateiWahl(imBrowser: true))
        ..funk = FunkAttrappe();
      await insPlusMenue(tester);
      // kameraFotoMoeglich() schaut auf kIsWeb, und das ist im Test false —
      // der Browser selbst steht in fotos_senden_test.dart. Hier zaehlt, dass
      // "Fotos auswaehlen" denselben Grund wie "Datei anhaengen" hat.
      expect(eintrag(tester, 'Choose photos').onTap, isNull);
      expect(find.byKey(const ValueKey('anhang-grenze')), findsNothing,
          reason: 'wo nichts geht, gehoert auch keine Grenze hin');
      expect(textEgalWie('That does not work in the browser'), findsOneWidget);
    });
  });

  group('Fotos auswaehlen', () {
    Map<String, Object?> zweiFotos() {
      File f(String n, String probe) =>
          File('${tmp.path}${Platform.pathSeparator}$n')
            ..writeAsBytesSync(File('test/anhang/proben/$probe').readAsBytesSync());
      final a = f('PXL_20260925_123456.jpg', 'mit_gps.jpg');
      final b = f('Screenshot_Henrik.png', 'mit_text.png');
      return {
        'dateien': [
          {'pfad': a.path, 'name': 'PXL_20260925_123456.jpg',
            'groesse': a.lengthSync(), 'zettel': 'd0', 'kopiert': false},
          {'pfad': b.path, 'name': 'Screenshot_Henrik.png',
            'groesse': b.lengthSync(), 'zettel': 'd1', 'kopiert': true},
        ],
        'ausgelassen': 1,
        'zuViele': 0,
      };
    }

    testWidgets('ABBRECHEN: NICHTS GEHT HINAUS, JEDER ZUGANG WIRD FREIGEGEBEN',
        (tester) async {
      st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
      final cid = await insPlusMenue(tester);
      antwort = zweiFotos();
      final vorher = st.verlaufVon(cid).length;
      await tester.tap(textEgalWie('Choose photos'));
      await warte(tester);

      final frage = aufrufe.firstWhere((a) => a.method == 'waehlenMehrere');
      expect((frage.arguments as Map)['nurBilder'], isTrue);
      expect((frage.arguments as Map)['hoechstens'], AppState.hoechstBilder);

      expect(find.byKey(const ValueKey('foto-vorschau')), findsOneWidget);
      expect(textEgalWie('Send 2 photos'), findsOneWidget);
      expect(
          tester.widget<Text>(find.byKey(const ValueKey('foto-grenze'))).data,
          contains('Up to 5 GB per file'));
      expect(textEgalWie('Could not be opened and are left out: 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('foto-unterschrift')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('foto-abbrechen')));
      await warte(tester);
      expect(find.byKey(const ValueKey('foto-vorschau')), findsNothing);
      expect(freigegeben.toSet(), {'d0', 'd1'},
          reason: 'eine Dateikennung blieb offen');
      expect(st.verlaufVon(cid).length, vorher);
    });

    testWidgets('SENDEN: BEIDE FOTOS BEREINIGT, DANN DIE BILDUNTERSCHRIFT',
        (tester) async {
      st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
      final cid = await insPlusMenue(tester);
      antwort = zweiFotos();
      final vorher = st.verlaufVon(cid).length;
      await tester.tap(textEgalWie('Choose photos'));
      await warte(tester);

      await tester.enterText(
          find.byKey(const ValueKey('foto-unterschrift')), 'Urlaub am See');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('foto-senden')));
      // Echte Dateien (Bereinigung) und die Uhr des Entwurfskerns, im Wechsel.
      for (var i = 0; i < 600; i++) {
        await tester.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
        final neu = st.verlaufVon(cid).skip(vorher);
        if (neu.any((m) => m.text == 'Urlaub am See') &&
            st.schwebendeKennung == null &&
            freigegeben.length >= 2) {
          break;
        }
      }

      final eigene =
          st.verlaufVon(cid).skip(vorher).where((m) => m.isMine).toList();
      expect(eigene.map((m) => m.kind).toList(),
          [MessageKind.anhang, MessageKind.anhang, isNot(MessageKind.anhang)]);
      expect(eigene[0].text, matches(neutral),
          reason: 'der Originalname (Telefon, Sekunde) ging mit');
      expect(eigene[1].text, matches(neutral));
      expect(eigene[2].text, 'Urlaub am See');
      expect(freigegeben.toSet(), {'d0', 'd1'});
      expect(st.letzterFehler, isNull);
      // Die Antwort des Entwurfskerns auf die Unterschrift abwarten.
      await warte(tester, 2400);
    });

    testWidgets('EIN FOTO WEGLASSEN: ES GEHT NICHT HINAUS, FREI WIRD ES TROTZDEM',
        (tester) async {
      st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
      final cid = await insPlusMenue(tester);
      antwort = zweiFotos();
      final vorher = st.verlaufVon(cid).length;
      await tester.tap(textEgalWie('Choose photos'));
      await warte(tester);

      await tester.tap(find.byKey(
          const ValueKey('foto-weglassen:PXL_20260925_123456.jpg')));
      await tester.pump();
      expect(textEgalWie('Send photo'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('foto-senden')));
      for (var i = 0; i < 60; i++) {
        await tester.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
        if (st.verlaufVon(cid).length > vorher &&
            st.schwebendeKennung == null &&
            freigegeben.length >= 2) {
          break;
        }
      }
      final eigene =
          st.verlaufVon(cid).skip(vorher).where((m) => m.isMine).toList();
      expect(eigene, hasLength(1));
      expect(eigene.single.kind, MessageKind.anhang);
      expect(eigene.single.text, matches(RegExp(r'^bild-[0-9a-f]{4}\.png$')),
          reason: 'das weggelassene Foto ging trotzdem');
      expect(freigegeben.toSet(), {'d0', 'd1'});
      // Die Wecker des Entwurfskerns (Zustellhaken) ablaufen lassen.
      await warte(tester, 1200);
    });
  });
}
