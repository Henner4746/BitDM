// m3_weiche_test.dart — wer "Material" bekommt und wer behaelt, was er hatte.
//
// NEUE INSTALLATIONEN AUF ANDROID fangen damit an. NIEMANDEM, der BitDM schon hat, wechselt die App
// ungefragt das Aussehen: er bekommt einmal ein Angebot.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/material_farben.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/m3_stil.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/n_dialoge_hilfe.dart' show NahfunkAttrappe;

void main() {
  final vorher = AppState.neuesThemaImTest;
  setUp(() {
    AppState.neuesThemaImTest = null; // hier zaehlt, was wirklich gilt
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    MaterialFarben.instanz = MaterialFarben();
    anzeigeThema.value = bauThemen().first;
  });
  tearDown(() {
    AppState.neuesThemaImTest = vorher;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    anzeigeThema.value = bauThemen().first;
    Glas.instanz = Glas();
  });

  Future<void> warte(WidgetTester tester, [int runden = 5]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  test('DER STANDARD: Material auf Android, sonst bleibt es, wie es war', () {
    for (final (art, thema) in const [
      (TargetPlatform.android, materialAutoId), (TargetPlatform.iOS, 'nocturne'), (TargetPlatform.macOS, 'nocturne'),
      (TargetPlatform.windows, 'nocturne'), (TargetPlatform.linux, 'nocturne'),
    ]) {
      debugDefaultTargetPlatformOverride = art;
      expect(AppState.neuesThema, thema, reason: art.name);
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('NEU EINGERICHTET: Material vom ersten Bildschirm an, ohne Angebot', (tester) async {
    final st = AppState(FakeMessengerCore())..funk = NahfunkAttrappe();
    addTearDown(st.dispose);
    await tester.runAsync(st.boot);
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    expect(anzeigeThema.value.id, materialAutoId, reason: 'der erste Bildschirm');
    await tester.runAsync(st.identitaetAnlegen);
    await warte(tester);
    expect(st.einstellungen.thema, materialAutoId, reason: 'nicht gespeichert');
    expect(st.einstellungen.materialAngeboten, isTrue);
    expect(anzeigeThema.value.id, materialAutoId);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('MIT DEN ZWOELF WOERTERN AUF EINEM NEUEN GERAET: ebenso', (tester) async {
    final st = AppState(FakeMessengerCore())..funk = NahfunkAttrappe();
    addTearDown(st.dispose);
    await tester.runAsync(() async {
      await st.boot();
      expect(await st.identitaetWiederherstellen(List.filled(12, 'apple')), isTrue);
    });
    expect(st.einstellungen.thema, materialAutoId);
    expect(st.einstellungen.sicherungAngebot, isTrue, reason: 'das andere geht dabei nicht verloren');
  });

  group('WER BITDM SCHON HATTE', () {
    test('OHNE JE EIN THEMA GEWAEHLT ZU HABEN, behaelt das alte Grundthema (echte Datenbank)', () async {
      final tmp = Directory.systemTemp.createTempSync('bitdm_m3');
      final schluessel = (await KeyDerivation.fromMnemonic(Bip39.generate())).databaseKey;
      final db = EncryptedDatabase.open('${tmp.path}/t.db', schluessel);
      final chats = ChatRepository(db, SignalStoreRepository(db));
      addTearDown(() {
        db.close();
        try {
          tmp.deleteSync(recursive: true);
        } on FileSystemException {
          // Windows gibt Handles verzoegert frei.
        }
      });
      expect(chats.ladeEinstellungen().thema, 'nocturne');
      expect(chats.ladeEinstellungen().materialAngeboten, isFalse);
      for (final id in ['papier', 'material', 'materialHell', materialAutoId, 'liquidGlass']) {
        chats.speichereEinstellungen(chats.ladeEinstellungen().copyWith(thema: id, materialAngeboten: true));
        expect(chats.ladeEinstellungen().thema, id);
        expect(chats.ladeEinstellungen().materialAngeboten, isTrue);
      }
    });

    for (final alt in ['nocturne', 'papier', 'material', 'materialHell']) {
      testWidgets('BEHAELT SEIN THEMA ($alt), auch nach dem Neustart', (tester) async {
        final st = AppState(FakeMessengerCore()..simulateExistingIdentity = true)..funk = NahfunkAttrappe();
        addTearDown(st.dispose);
        await tester.runAsync(() async {
          await st.boot();
          await st.setzeEinstellungen(st.einstellungen.copyWith(thema: alt));
        });
        await tester.pumpWidget(BitApp(state: st));
        await warte(tester);
        expect(anzeigeThema.value.id, alt);
        expect(anzeigeThema.value.m3 != null, materialIds.contains(alt),
            reason: 'die beiden alten Material-Themen haben jetzt dieselbe Oberflaeche');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      });
    }

    Future<AppState> inDenEinstellungen(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final st = AppState(FakeMessengerCore()..simulateExistingIdentity = true)..funk = NahfunkAttrappe();
      addTearDown(st.dispose);
      await tester.runAsync(st.boot);
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
      await tester.tap(find.text('SETTINGS'));
      await warte(tester);
      return st;
    }

    testWidgets('BEKOMMT EINMAL EIN ANGEBOT, und "Keep mine" ist endgueltig', (tester) async {
      final st = await inDenEinstellungen(tester);
      expect(find.byKey(const ValueKey('material-angebot')), findsOneWidget);
      await tester.tap(find.text('KEEP MINE'));
      await warte(tester);
      expect(find.byKey(const ValueKey('material-angebot')), findsNothing);
      expect(st.einstellungen.thema, 'nocturne');
      expect(st.einstellungen.materialAngeboten, isTrue);
    });

    testWidgets('"Try it" WECHSELT, und zurueck kommt man unter Aussehen', (tester) async {
      final st = await inDenEinstellungen(tester);
      await tester.tap(find.text('TRY IT'));
      await warte(tester);
      expect(st.einstellungen.thema, materialAutoId);
      expect(find.byKey(const ValueKey('material-angebot')), findsNothing);
      await oeffneGruppe(tester, 'aussehen');
      await warte(tester);
      final alt = find.byKey(const ValueKey('thema-nocturne'));
      await tester.ensureVisible(alt);
      await tester.tap(alt);
      await warte(tester);
      expect(st.einstellungen.thema, 'nocturne');
      expect(anzeigeThema.value.m3, isNull);
    });
  });

  testWidgets('DIE KACHEL WAEHLT ALLE DREI, und "Auto" folgt dem System im Lauf', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    final st = AppState(FakeMessengerCore()..simulateExistingIdentity = true)..funk = NahfunkAttrappe();
    addTearDown(st.dispose);
    await tester.runAsync(() async {
      await st.boot();
      await st.setzeEinstellungen(st.einstellungen.copyWith(thema: materialAutoId));
    });
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    expect(anzeigeThema.value.dunkel, isFalse);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await warte(tester);
    expect(anzeigeThema.value.dunkel, isTrue, reason: 'das System wurde dunkel');
    await tester.tap(find.byKey(const ValueKey('reiter-set')));
    await warte(tester);
    await oeffneGruppe(tester, 'aussehen');
    for (final (id, dunkel) in [(materialHellId, false), (materialDunkelId, true), (materialAutoId, true)]) {
      final knopf = find.byKey(ValueKey('thema-$id'));
      await tester.ensureVisible(knopf);
      await tester.tap(knopf);
      await warte(tester);
      expect(st.einstellungen.thema, id);
      expect(anzeigeThema.value.dunkel, dunkel, reason: id);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
