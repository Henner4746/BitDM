// glas_sperre_test.dart — im Thema "Glas" kommt am Sperrbildschirm jeder hinein, egal womit er
// entsperrt. Die Seite stammt vom iPhone, und dort gibt es weder Geraetesperre noch
// Sicherheitsschluessel.
//
// Echter Tresor und echtes Argon2id, der Stick aus test/fido/fake_stick.dart.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart';
import 'package:bitdm/oberflaeche/glas_eigen.dart';
import 'package:bitdm/oberflaeche/glas_guete.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fido/fake_stick.dart';

class _Ablage implements SchluesselAblage {
  final daten = <String, String>{};
  @override
  Future<String?> lies(String k) async => daten[k];
  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

const _pw = 'Kupfer-Regen-Turm-Zaun-9042';
String _t(String k) => textFuer('de', k);

void main() {
  late Directory ordner;
  late AppState st;

  setUp(() {
    Glas.instanz = Glas();
    GlasGuete.nimm('');
    GlasGuete.stufe.value = GlasStufe.brechend;
    ordner = Directory.systemTemp.createTempSync('bitdm-glas-sperre');
    final ablage = _Ablage();
    final stick = FakeStick();
    st = AppState(
      FakeMessengerCore()..simulateExistingIdentity = true,
      tresor: VaultSecretStore(
          datei: vaultDateiIn(ordner.path),
          basis: InMemorySecretStore()..write(Uint8List.fromList(List.generate(16, (i) => i + 7))),
          jetzt: () => 1000),
      ablagen: (_) => ablage,
      stickZugang: (_) async => stick,
    );
  });

  tearDown(() {
    GlasGuete.halt();
    Glas.instanz = Glas();
    debugDefaultTargetPlatformOverride = null;
    st.dispose();
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// Startet im Thema "Glas", richtet [ein] und sperrt.
  Future<void> gesperrt(WidgetTester tester, Future<void> Function() ein, Future<void> Function() pruefe,
      {TargetPlatform art = TargetPlatform.android,
      Size groesse = const Size(412, 915),
      double schrift = 1}) async {
    debugDefaultTargetPlatformOverride = art;
    try {
      final hand = art == TargetPlatform.android;
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = groesse;
      tester.platformDispatcher.textScaleFactorTestValue = schrift;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      Glas.instanz.stand.value =
          GlasStand(moeglich: true, eigen: true, hand: hand, systemDeckt: hand, buendig: true);
      await tester.runAsync(() async {
        await EigeneGlasEbene.lade();
        await GlasSchriften.lade();
        await st.boot();
        await st.setzeEinstellungen(st.einstellungen
            .copyWith(thema: liquidGlassId, sprache: 'de', entschluesseln: false));
      });
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
      await tester.runAsync(() async {
        await ein();
        await st.sperreWieder();
      });
      await warte(tester);
      expect(st.gesperrt, isTrue);
      expect(find.text(_t('locked')), findsOneWidget);
      expect(AppleStil.von(tester.element(find.byType(Scaffold).first)), isNotNull,
          reason: 'nicht im Thema "Glas"');
      await pruefe();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  Future<void> bisOffen(WidgetTester tester) async {
    for (var i = 0; i < 60 && st.gesperrt; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(st.gesperrt, isFalse);
    await warte(tester);
  }

  testWidgets('NUR GERAETESPERRE: der Knopf steht da und oeffnet', (tester) async {
    await gesperrt(tester, st.fuegeGeraetePinHinzu, () async {
      expect(find.text(_t('lockedNoFactor')), findsNothing,
          reason: 'die Sperre ist heil, gesagt wurde das Gegenteil');
      expect(find.text(_t('n_sperre.anders')), findsOneWidget);
      await tester.tap(find.text(_t('unlockDevPin')));
      await bisOffen(tester);
    });
  });

  testWidgets('NUR SICHERHEITSSCHLUESSEL: Knopf, Einstecken oder Auflegen, und er oeffnet',
      (tester) async {
    await gesperrt(tester, () => st.fuegeStickHinzu(pin: '123456'), () async {
      expect(find.text(_t('lockedNoFactor')), findsNothing);
      await tester.tap(find.text(_t('stickNfc')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(_t('stickUsb')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(_t('unlockStick')));
      for (var i = 0; i < 60 && find.byType(TextField).evaluate().isEmpty; i++) {
        await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.enterText(find.byType(TextField).last, '123456');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('geheimnis-fertig')));
      await bisOffen(tester);
    });
  });

  testWidgets('NUR PASSWORT, QUER, GROSSE SCHRIFT: das Feld ist zu sehen, ohne zu rollen',
      (tester) async {
    for (final groesse in const [Size(667, 375), Size(874, 402)]) {
      await gesperrt(tester, () => st.fuegePasswortHinzu(_pw), groesse: groesse, schrift: 1.5,
          () async {
        final feld = find.byKey(const ValueKey('sperre-passwort'));
        expect(feld.hitTestable(), findsOneWidget, reason: '$groesse');
        expect(tester.getRect(feld).bottom, lessThan(groesse.height));
        expect(find.byKey(const ValueKey('sperre-erklaerung')), findsOneWidget);
      });
      break;
    }
  });

  testWidgets('NUR FINGERABDRUCK: nur dieser Knopf, wie bisher', (tester) async {
    await gesperrt(tester, st.fuegeBiometrieHinzu, () async {
      expect(find.text(_t('unlockDevPin')), findsNothing);
      expect(find.text(_t('unlockStick')), findsNothing);
      await tester.tap(find.text(_t('unlockBio')));
      await bisOffen(tester);
    });
  });

  // Die Seite am Rechner stammt vom Mac. Eingerichtet wird dort nur das Passwort; steht doch
  // etwas anderes in der Fachdatei, muss es da sein.
  for (final (name, art, groesse, schrift) in [
    ('Android', TargetPlatform.android, const Size(412, 915), 1.0),
    ('Android klein, grosse Schrift', TargetPlatform.android, const Size(360, 640), 2.0),
    ('Android quer', TargetPlatform.android, const Size(915, 412), 1.3),
    ('Linux', TargetPlatform.linux, const Size(1280, 720), 1.0),
  ]) {
    testWidgets('ALLE VIER ARTEN STEHEN DA UND SIND ERREICHBAR: $name', (tester) async {
      await gesperrt(tester, () async {
        await st.fuegeBiometrieHinzu();
        expect(await st.bestaetigeMitBiometrie(), isTrue);
        await st.fuegeGeraetePinHinzu();
        expect(await st.bestaetigeMitBiometrie(), isTrue);
        await st.fuegePasswortHinzu(_pw);
        expect(await st.bestaetigeMitBiometrie(), isTrue);
        await st.fuegeStickHinzu(pin: '123456');
      }, () async {
        expect(st.faktoren, hasLength(4));
        for (final k in ['unlockBio', 'unlockDevPin', 'unlockPw', 'unlockStick', 'stickUsb', 'stickNfc']) {
          await tester.ensureVisible(find.text(_t(k)));
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text(_t(k)).hitTestable(), findsOneWidget, reason: k);
        }
        await tester.ensureVisible(find.byKey(const ValueKey('sperre-anders')));
        expect(find.text(_t('lockedNoFactor')), findsNothing);
        expect(tester.takeException(), isNull);
      }, art: art, groesse: groesse, schrift: schrift);
    });
  }
}
