// freund_einladen_test.dart — das Blatt "Freund einladen" und die Wege dorthin.
//
// Bis 22.12.2026 ging der Knopf auf "Meine ID" sofort in den Teilen-Dialog
// oder in die Zwischenablage. Einen QR-Code, den ein Mensch OHNE BitDM scannen
// kann, gab es nirgends: im einzigen Code der App steht die nackte ID, und eine
// gewoehnliche Kamera zeigt damit nur Buchstaben.
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/dateien.dart';
import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/qr_aus_bild.dart';
import 'package:bitdm/core/qr_bild.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/app_thema.dart';
import 'package:bitdm/oberflaeche/home/einladen_blatt.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/woerter_probe_hilfe.dart';
import '../support/zeichen_finder.dart';

void main() {
  late AppState st;
  late Directory tmp;
  late _SpeicherAttrappe speicher;
  final geteilt = <Map<Object?, Object?>>[];
  String? zwischenablage;
  const pfade = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() {
    geteilt.clear();
    zwischenablage = null;
    tmp = Directory.systemTemp.createTempSync('bitdm_einladen');
    speicher = _SpeicherAttrappe();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(pfade, (_) async => tmp.path);
    m.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (c) async {
      if (c.method == 'teile') geteilt.add(c.arguments as Map<Object?, Object?>);
      return true;
    });
    m.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') {
        zwischenablage = (c.arguments as Map)['text'] as String?;
      }
      return null;
    });
    st = AppState(FakeMessengerCore(), dateien: speicher);
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(pfade, null);
    m.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    m.setMockMethodCallHandler(SystemChannels.platform, null);
    st.dispose();
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> bisId(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('GET STARTED'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 600));
    await bisInDieChats(tester);
    await tester.pump(const Duration(milliseconds: 600));
    // Unten der Reiter: "Freund einladen" steht auf "Meine ID".
    await tester.tap(find.text('MY ID').last);
    // Zweimal: solange die Seiten wechseln, stehen beide im Baum.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('MY ID'), findsWidgets);
  }

  Future<void> blattAuf(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('freund-einladen')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(EinladenBlatt), findsOneWidget);
  }

  /// Druckt auf [schluessel] und wartet, bis eine Meldung dasteht.
  Future<String> druckeUndLies(WidgetTester tester, String schluessel) async {
    await tester.tap(find.byKey(ValueKey(schluessel)));
    final meldung = find.byKey(const ValueKey('einladen-meldung'));
    final ende = DateTime.now().add(const Duration(seconds: 20));
    while (meldung.evaluate().isEmpty) {
      if (DateTime.now().isAfter(ende)) fail('keine Meldung nach $schluessel');
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    return tester.widget<Text>(meldung).data!;
  }

  testWidgets('DAS BLATT ZEIGT DEN LINK ALS QR-CODE, "MEINE ID" WEITER DIE ID',
      (tester) async {
    await bisId(tester);
    // Die nackte ID: 2.0.0 bis 2.2.0 nehmen beim Scannen nichts anderes.
    expect(tester.widget<QrBild>(find.byType(QrBild)).inhalt, st.meineAdresse);
    expect(find.text(textFuer('en', 'n_einladen.nurFuerNutzer')),
        findsOneWidget);

    await blattAuf(tester);
    final qr =
        tester.widget<QrBild>(find.byKey(const ValueKey('einladen-qr')));
    expect(qr.inhalt, einladungsLink(st.meineAdresse));
    expect(geteilt, isEmpty, reason: 'gegeben wird erst auf einen Druck');
    expect(zwischenablage, isNull);
  });

  testWidgets('Android: "Link teilen" gibt einen Satz mit genau einem Link',
      (tester) async {
    await bisId(tester);
    await blattAuf(tester);
    expect(find.byKey(const ValueKey('einladen-mail')), findsNothing,
        reason: 'Mail steht im Teilen-Dialog');
    expect(find.text('SHARE LINK'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('einladen-teilen')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(geteilt, hasLength(1));
    final text = geteilt.single['text'] as String;
    expect(text, endsWith(einladungsLink(st.meineAdresse)));
    expect('https://'.allMatches(text), hasLength(1));
    expect(zwischenablage, isNull);
  });

  testWidgets('Linux: "Einladung kopieren" sagt es im Blatt, Mail ist da',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await bisId(tester);
      await blattAuf(tester);
      expect(find.byKey(const ValueKey('einladen-mail')), findsOneWidget);
      expect(find.text('COPY INVITATION'), findsOneWidget);
      final meldung = await druckeUndLies(tester, 'einladen-teilen');
      expect(meldung, contains('Invitation copied'));
      expect(geteilt, isEmpty);
      expect(zwischenablage, endsWith(einladungsLink(st.meineAdresse)));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('ALS BILD: ein PNG, aus dem sich der Link wieder lesen laesst',
      (tester) async {
    await bisId(tester);
    await blattAuf(tester);
    final meldung = await druckeUndLies(tester, 'einladen-bild');
    expect(meldung, 'Image saved.');
    expect(speicher.name, 'bitdm-invite.png',
        reason: 'keine ID im Dateinamen');
    final gelesen =
        (await tester.runAsync(() => qrAusBildDatei(speicher.daten!)))!;
    expect(gelesen.inhalt, einladungsLink(st.meineAdresse));
    expect(tmp.listSync().where((d) => d.path.endsWith('.png')), isEmpty,
        reason: 'die Zwischenkopie bleibt nicht liegen');
  });

  testWidgets('ALS BILD: abgebrochen sagt nichts, ein Fehler schon',
      (tester) async {
    await bisId(tester);
    await blattAuf(tester);
    speicher.wirft = true;
    expect(await druckeUndLies(tester, 'einladen-bild'),
        textFuer('en', 'n_einladen.blattFehler'));

    speicher
      ..wirft = false
      ..abbrechen = true;
    await tester.tap(find.byKey(const ValueKey('einladen-bild')));
    final ende = DateTime.now().add(const Duration(seconds: 20));
    while (speicher.name == null && DateTime.now().isBefore(ende)) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(speicher.name, isNotNull);
    expect(find.byKey(const ValueKey('einladen-meldung')), findsNothing);
  });

  testWidgets('"Teilen" auf "Meine ID" gibt den Link, "Kopieren" die ID',
      (tester) async {
    await bisId(tester);
    await tester.tap(find.text('SHARE'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(geteilt.single['text'], einladungsLink(st.meineAdresse));

    await tester.tap(find.text('COPY').first);
    await tester.pump(const Duration(milliseconds: 100));
    expect(zwischenablage, adresseFormatiert(st.meineAdresse));
    await tester.pump(const Duration(milliseconds: 1500));
  });

  testWidgets('Linux: die ID bleibt wie bisher kopierbar', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await bisId(tester);
      await tester.tap(find.text('COPY').first);
      await tester.pump(const Duration(milliseconds: 100));
      expect(zwischenablage, adresseFormatiert(st.meineAdresse));
      await tester.pump(const Duration(milliseconds: 1500));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('"Kontakt hinzufügen" fuehrt auch zum Blatt', (tester) async {
    await bisId(tester);
    await tester.tap(find.text('CHATS').last);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(zeichen('+'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester
        .tap(find.text(textFuer('en', 'n_einladen.nochNicht').toUpperCase()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(EinladenBlatt), findsOneWidget);
  });

  // Das Blatt allein, in den Groessen, in denen es eng wird.
  for (final (breite, hoehe) in [(360.0, 640.0), (411.0, 891.0), (1280.0, 800.0)]) {
    for (final schrift in [1.0, 1.5, 2.0]) {
      for (final lang in ['de', 'en']) {
        testWidgets('kein Ueberlauf: ${breite.toInt()}x${hoehe.toInt()}, '
            'Schrift $schrift, $lang', (tester) async {
          tester.view.physicalSize = Size(breite, hoehe);
          tester.view.devicePixelRatio = 1.0;
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.runAsync(() async {
            await st.boot();
            await st.identitaetAnlegen();
            await st.setzeEinstellungen(
                st.einstellungen.copyWith(sprache: lang));
          });
          await tester.pumpWidget(MaterialApp(
            theme: bitThema(anzeigeThema.value.pal),
            home: Builder(
              builder: (ctx) => TextButton(
                onPressed: () =>
                    zeigeEinladenBlatt(ctx, st, perMail: () async => false),
                child: const Text('los'),
              ),
            ),
          ));
          await tester.tap(find.text('los'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Der wichtigste Knopf ist ohne Rollen da, solange die Schrift
          // nicht vergroessert ist.
          final teilen = find.byKey(const ValueKey('einladen-teilen'));
          if (schrift == 1.0) {
            expect(tester.getBottomLeft(teilen).dy, lessThanOrEqualTo(hoehe));
          }
          // Und bis zum letzten Satz laesst sich rollen.
          final fuss = find.text(textFuer(lang, 'n_einladen.blattFuss'));
          await tester.ensureVisible(fuss);
          await tester.pumpAndSettle();
          expect(tester.getBottomLeft(fuss).dy, lessThanOrEqualTo(hoehe));

          final mail = find.byKey(const ValueKey('einladen-mail'));
          await tester.ensureVisible(mail);
          await tester.pumpAndSettle();
          await tester.tap(mail);
          await tester.pumpAndSettle();
          expect(find.text(textFuer(lang, 'freund_einladen.mailFehler')),
              findsOneWidget,
              reason: 'ohne Mailprogramm steht der Ausweg im Blatt');
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('ohne eigene ID geht kein Blatt auf', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => TextButton(
          onPressed: () => zeigeEinladenBlatt(ctx, st),
          child: const Text('los'),
        ),
      ),
    ));
    await tester.tap(find.text('los'));
    await tester.pumpAndSettle();
    expect(find.byType(EinladenBlatt), findsNothing);
  });
}

class _SpeicherAttrappe extends DateiWahl {
  String? name;
  Uint8List? daten;
  bool wirft = false, abbrechen = false;

  @override
  Future<GewaehlteDatei?> waehlen() async => null;
  @override
  Future<void> gibFrei(String zettel) async {}
  @override
  Future<bool> oeffne(String pfad, {String? name}) async => false;
  @override
  Future<String?> speichere(String quelle, String name) async {
    if (wirft) throw const FileSystemException('voll');
    this.name = name;
    daten = File(quelle).readAsBytesSync();
    return abbrechen ? null : name;
  }
}
