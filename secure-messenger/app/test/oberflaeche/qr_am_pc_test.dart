// qr_am_pc_test.dart — "Kontakt hinzufügen" am PC und im Browser.
//
// DER ANLASS (Erstnutzer-Tests, 20.12.2026). Den QR-Scan gab es nur auf
// Android. Am PC blieb nur, 56 Zeichen einzufuegen — und "Einfügen" nahm den
// Text, wie er war: ein Einladungslink endete beim Senden als "keine gueltige
// BitDM-ID", obwohl die ID darin stand.
//
// Hier geprueft:
//   * "Einfügen" holt die ID aus einem Link oder einer ganzen Einladung und
//     sagt, wenn in der Zwischenablage keine ist;
//   * ein Link, der direkt ins Feld kam (Strg+V), wird erst zur ID im Feld
//     und geht erst beim naechsten "Anfrage senden" hinaus;
//   * "QR-Bild öffnen" gibt es am PC (und nicht dort, wo der Scanner ist oder
//     keine Dateiwahl), liest ein echtes PNG ueber die Dateiwahl und gibt den
//     Zugang zur Datei immer zurueck.
// Der Browser-Zweig (kIsWeb) ist im Widget-Test nicht setzbar, siehe
// anhang_knopf_test.dart.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/dateien.dart';
import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/qr_png.dart';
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

/// Eine Dateiwahl, die eine vorbereitete Datei "waehlt" und mitschreibt,
/// was zurueckgegeben wurde.
class BildWahl extends DateiWahl {
  File? datei;
  int gewaehlt = 0;
  final freigegeben = <String>[];

  @override
  Future<GewaehlteDatei?> waehlen() async {
    gewaehlt++;
    final d = datei;
    if (d == null) return null;
    return GewaehlteDatei(
        pfad: d.path,
        name: 'qr.png',
        groesse: d.lengthSync(),
        zettel: 'zettel-$gewaehlt',
        kopiert: false);
  }

  @override
  Future<void> gibFrei(String zettel) async => freigegeben.add(zettel);

  @override
  Future<bool> oeffne(String pfad, {String? name}) async => false;
}

void main() {
  late AppState st;
  late BildWahl wahl;
  late Directory ordner;
  String? ablage;

  /// Eine gueltige Adresse fuer den Uebungskern, die noch niemand hat.
  const neu = 'abcdefghijklmnopqrstuvwxyz0123456789';

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    ablage = null;
    wahl = BildWahl();
    ordner = Directory.systemTemp.createTempSync('qr_am_pc_');
    bote().setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    bote().setMockMethodCallHandler(SystemChannels.platform, (aufruf) async {
      if (aufruf.method == 'Clipboard.getData') {
        return ablage == null ? null : <String, Object?>{'text': ablage};
      }
      return null;
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    bote().setMockMethodCallHandler(SystemChannels.platform, null);
    st.dispose();
    ordner.deleteSync(recursive: true);
  });

  String en(String k) => textFuer('en', k, telefon: true);

  Finder textEgalWie(String teil) => find.byWidgetPredicate((w) =>
      w is Text && (w.data ?? '').toUpperCase() == teil.toUpperCase());

  /// Das Feld "BitDM-ID" (das einzige dreizeilige auf dem Bildschirm).
  String feld(WidgetTester tester) => tester
      .widget<TextField>(find
          .byWidgetPredicate((w) => w is TextField && w.maxLines == 3)
          .last)
      .controller!
      .text;

  Future<void> warte(WidgetTester tester, [int runden = 4]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Bis zum Hinzufuegen-Bildschirm. Am Schreibtisch in einem Fenster wie
  /// dort (anhang_knopf_test.dart: in 800x600 laegen Knoepfe ausserhalb).
  Future<void> zumHinzufuegen(WidgetTester tester) async {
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
    await warte(tester);
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('CHATS').last);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('+').first);
    await tester.pump(const Duration(milliseconds: 600));
    expect(textEgalWie(en('addTitle')), findsWidgets);
  }

  /// Zum Schluss: Meldung und die Annahme des Uebungskerns auslaufen lassen.
  Future<void> ausklingen(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
  }

  group('Einfügen', () {
    setUp(() => st = AppState(FakeMessengerCore()));

    testWidgets('eine ganze Einladung mit Link: die ID kommt ins Feld',
        (tester) async {
      await zumHinzufuegen(tester);
      ablage = 'Schreib mir auf BitDM: ${einladungsLink(neu)}\n'
          'Die App: https://bitdm.net/';
      await tester.tap(textEgalWie(en('paste')));
      await warte(tester);

      expect(feld(tester), adresseFormatiert(neu));
      expect(find.text(en('qr_am_pc.keineIdInAblage')), findsNothing);
      await ausklingen(tester);
    });

    testWidgets('der App-Link und die rohe ID gehen genauso', (tester) async {
      await zumHinzufuegen(tester);
      ablage = einladungsAppLink(neu);
      await tester.tap(textEgalWie(en('paste')));
      await warte(tester);
      expect(feld(tester), adresseFormatiert(neu));

      ablage = '  $neu  ';
      await tester.tap(textEgalWie(en('paste')));
      await warte(tester);
      expect(feld(tester), adresseFormatiert(neu));
      await ausklingen(tester);
    });

    testWidgets('OHNE ID: das Feld bleibt, und da steht, warum',
        (tester) async {
      await zumHinzufuegen(tester);
      ablage = 'Hallo, wie geht es dir?';
      await tester.tap(textEgalWie(en('paste')));
      await warte(tester);

      expect(feld(tester), isEmpty,
          reason: 'vorher kam der Text ungeprueft ins Feld');
      expect(find.text(en('qr_am_pc.keineIdInAblage')), findsOneWidget);
      await ausklingen(tester);

      // Leere Zwischenablage: dieselbe Auskunft statt Schweigen.
      ablage = null;
      await tester.tap(textEgalWie(en('paste')));
      await warte(tester);
      expect(find.text(en('qr_am_pc.keineIdInAblage')), findsOneWidget);
      await ausklingen(tester);
    });

    testWidgets('EIN LINK DIREKT IM FELD (Strg+V): erst die ID zeigen, '
        'gesendet wird beim zweiten Druck', (tester) async {
      await zumHinzufuegen(tester);
      await tester.enterText(
          find.byWidgetPredicate((w) => w is TextField && w.maxLines == 3).last,
          'Schreib mir: ${einladungsLink(neu)}');
      await tester.pump();
      await tester.tap(textEgalWie(en('sendReq')));
      await warte(tester);

      expect(find.text(en('badAddress')), findsNothing);
      expect(feld(tester), adresseFormatiert(neu),
          reason: 'das Feld zeigt, an wen die Anfrage gehen wird');
      expect(find.text(en('qr_am_pc.idAusText')), findsOneWidget);
      expect(find.text(en('reqSentNote')), findsNothing,
          reason: 'bis 21.12.2026 ging die Anfrage schon im ersten Druck');
      expect(st.kontakte.map((k) => k.id.toLowerCase()), isNot(contains(neu)));
      await ausklingen(tester);

      await tester.tap(textEgalWie(en('sendReq')));
      await warte(tester);
      expect(find.text(en('reqSentNote')), findsOneWidget);
      expect(st.kontakte.map((k) => k.id.toLowerCase()), contains(neu));
      await ausklingen(tester);
    });
  });

  group('QR-Bild öffnen', () {
    testWidgets('ANDROID: der Scanner, kein Bildknopf', (tester) async {
      st = AppState(FakeMessengerCore(), dateien: wahl);
      await zumHinzufuegen(tester);
      expect(textEgalWie(en('scan')), findsOneWidget);
      expect(textEgalWie(en('qr_am_pc.bildOeffnen')), findsNothing);
      await ausklingen(tester);
    });

    testWidgets('iPhone: der Scanner, kein Bildknopf', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        st = AppState(FakeMessengerCore(), dateien: wahl);
        await zumHinzufuegen(tester);
        expect(textEgalWie(en('scan')), findsOneWidget);
        expect(textEgalWie(en('qr_am_pc.bildOeffnen')), findsNothing);
        await ausklingen(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('ohne Dateiwahl (fuchsia): kein Knopf, der nichts tut',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
      try {
        st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
        await zumHinzufuegen(tester);
        expect(textEgalWie(en('qr_am_pc.bildOeffnen')), findsNothing);
        expect(textEgalWie(en('scan')), findsNothing);
        await ausklingen(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    for (final pl in [
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.macOS,
    ]) {
      testWidgets('${pl.name}: ein Bildschirmfoto mit Einladungslink fuellt '
          'das Feld', (tester) async {
        debugDefaultTargetPlatformOverride = pl;
        try {
          st = AppState(FakeMessengerCore(), dateien: wahl)
            ..funk = FunkAttrappe();
          final png =
              (await tester.runAsync(() => qrPng(einladungsLink(neu))))!;
          final datei = File('${ordner.path}/qr.png')..writeAsBytesSync(png);
          wahl.datei = datei;

          await zumHinzufuegen(tester);
          // Der Mac hat ein eigenes Kamerafenster (core/qr_kamera.dart), und
          // "QR-Bild öffnen" bleibt daneben stehen.
          expect(textEgalWie(en('scan')),
              pl == TargetPlatform.macOS ? findsOneWidget : findsNothing,
              reason: 'unter Windows und Linux gibt es keinen Kamera-Scanner');
          await tester.tap(textEgalWie(en('qr_am_pc.bildOeffnen')));
          for (var i = 0; i < 100 && feld(tester).isEmpty; i++) {
            await warte(tester, 1);
          }

          expect(feld(tester), adresseFormatiert(neu));
          expect(wahl.freigegeben, ['zettel-1'],
              reason: 'der Zugang zur Datei geht immer zurueck');
          // Nur das Feld, keine Anfrage: senden muss der Mensch.
          expect(st.kontakte.map((k) => k.id), isNot(contains(neu)));
          await ausklingen(tester);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }

    testWidgets('ein Bild ohne Code: das Feld bleibt, und da steht, warum',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        st = AppState(FakeMessengerCore(), dateien: wahl)
          ..funk = FunkAttrappe();
        final png = (await tester.runAsync(() => leeresPng(400, 300)))!;
        wahl.datei = File('${ordner.path}/leer.png')..writeAsBytesSync(png);

        await zumHinzufuegen(tester);
        await tester.tap(textEgalWie(en('qr_am_pc.bildOeffnen')));
        final meldung = find.text(en('qr_am_pc.keinQrImBild'));
        for (var i = 0; i < 100 && meldung.evaluate().isEmpty; i++) {
          await warte(tester, 1);
        }

        expect(meldung, findsOneWidget);
        expect(feld(tester), isEmpty);
        expect(wahl.freigegeben, ['zettel-1']);
        await ausklingen(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('Abbrechen im Dialog: nichts passiert, keine Meldung',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        st = AppState(FakeMessengerCore(), dateien: wahl)
          ..funk = FunkAttrappe();
        await zumHinzufuegen(tester);
        await tester.tap(textEgalWie(en('qr_am_pc.bildOeffnen')));
        await warte(tester);

        expect(wahl.gewaehlt, 1);
        expect(feld(tester), isEmpty);
        expect(find.byType(SnackBar), findsNothing);
        await ausklingen(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}
