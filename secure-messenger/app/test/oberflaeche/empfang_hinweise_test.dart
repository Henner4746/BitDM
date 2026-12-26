// empfang_hinweise_test.dart — Warnung bei "Sofort sperren", Akku-Hinweis und
// die Texte des Pakets "empfang_hinweise".

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/empfang.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/fenster.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/texte/empfang_hinweise.dart';
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fido/fake_stick.dart';

import '../support/einst.dart';

class _Basis implements SecretStore {
  Uint8List? inhalt = Uint8List.fromList(List.generate(16, (i) => i + 7));
  @override
  Future<Uint8List?> read() async => inhalt;
  @override
  Future<void> write(Uint8List e) async => inhalt = e;
  @override
  Future<void> delete() async => inhalt = null;
}

class _Ablage implements SchluesselAblage {
  final Map<String, String> daten = {};
  @override
  Future<String?> lies(String k) async => daten[k];
  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

void main() {
  group('Logik', () {
    test('Warnung nur bei "sofort" mit Sperre und eingeschaltetem Empfang', () {
      bool w(EmpfangsTakt t, int s, bool f) =>
          sofortSperreWarnen(takt: t, sekunden: s, hatFaktor: f);
      expect(w(EmpfangsTakt.viertelstunde, 0, true), isTrue);
      expect(w(EmpfangsTakt.push, 0, true), isTrue);
      expect(w(EmpfangsTakt.staendig, 0, true), isTrue);
      expect(w(EmpfangsTakt.aus, 0, true), isFalse, reason: 'Empfang ist aus');
      expect(w(EmpfangsTakt.viertelstunde, 60, true), isFalse);
      expect(w(EmpfangsTakt.viertelstunde, 300, true), isFalse);
      expect(w(EmpfangsTakt.viertelstunde, -1, true), isFalse);
      expect(w(EmpfangsTakt.viertelstunde, 0, false), isFalse, reason: 'keine Sperre');
      // Am Rechner empfaengt die App verkleinert auch ohne Takt.
      expect(
          sofortSperreWarnen(
              takt: EmpfangsTakt.aus, sekunden: 0, hatFaktor: true, leitungBleibt: true),
          isTrue);
      expect(
          sofortSperreWarnen(
              takt: EmpfangsTakt.aus, sekunden: 300, hatFaktor: true, leitungBleibt: true),
          isFalse);
    });

    test('Akku-Hinweis nur auf Android und nur mit Empfang', () {
      expect(akkuHinweisZeigen(takt: EmpfangsTakt.viertelstunde, android: true), isTrue);
      expect(akkuHinweisZeigen(takt: EmpfangsTakt.aus, android: true), isFalse);
      expect(akkuHinweisZeigen(takt: EmpfangsTakt.staendig, android: false), isFalse);
    });

    test('Texte: gleiche Schluessel in en und de, alle mit Praefix', () {
      final en = texteEmpfangHinweise['en']!;
      final de = texteEmpfangHinweise['de']!;
      expect(en.keys.toSet(), de.keys.toSet());
      expect(en, isNotEmpty);
      for (final k in en.keys) {
        expect(k, startsWith('empfang_hinweise.'));
        expect(en[k], isNotEmpty);
        expect(de[k], isNotEmpty);
      }
    });

    test('Der Knopf meldet false, wenn der Kanal fehlt (Rechner, Test)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      expect(await FremdeApp.oeffneAkkuEinstellungen(), isFalse);
    });
  });

  group('Oberflaeche', () {
    late Directory verzeichnis;
    late AppState st;
    final aufrufe = <String>[];

    setUp(() {
      aufrufe.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (c) async {
        aufrufe.add(c.method);
        return true;
      });
      verzeichnis = Directory.systemTemp.createTempSync('bitdm-empfang-hinweise');
      final kern = FakeMessengerCore()..simulateExistingIdentity = true;
      final ablage = _Ablage();
      st = AppState(
        kern,
        tresor: VaultSecretStore(
          datei: vaultDateiIn(verzeichnis.path),
          basis: _Basis(),
          jetzt: () => 1000,
        ),
        ablagen: (_) => ablage,
        stickZugang: (_) async => FakeStick(),
      );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
      st.dispose();
      try {
        verzeichnis.deleteSync(recursive: true);
      } catch (_) {}
    });

    Future<void> warte(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    Future<void> starte(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.runAsync(() => st.boot());
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
    }

    testWidgets('"Sofort" warnt; Abbrechen laesst die Frist, wie sie war', (tester) async {
      await starte(tester);
      await tester.runAsync(() => st.fuegePasswortHinzu('Kupfer-Regen-Turm-Zaun-9042'));
      await tester.runAsync(() => st.setzeSperrfrist(60));
      await tester.runAsync(() => st.setzeEmpfangsTakt(EmpfangsTakt.viertelstunde));
      await warte(tester);
      await tester.tap(find.text('SETTINGS'));
      await warte(tester);
      await oeffneGruppe(tester, 'sperre');

      await tester.ensureVisible(find.text('Instantly'));
      await tester.tap(find.text('Instantly'));
      await warte(tester);
      expect(find.byKey(const ValueKey('sofort-warnung')), findsOneWidget);
      expect(find.text('Lock instantly?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await warte(tester);
      expect(find.byKey(const ValueKey('sofort-warnung')), findsNothing);
      expect(st.sperrfristAlsZahl, 60, reason: 'Abbrechen hat die Frist doch geaendert');
    });

    testWidgets('ohne Hintergrundempfang keine Warnung bei "Sofort"', (tester) async {
      await starte(tester);
      await tester.runAsync(() => st.fuegePasswortHinzu('Kupfer-Regen-Turm-Zaun-9042'));
      await tester.runAsync(() => st.setzeSperrfrist(60));
      await tester.runAsync(() => st.setzeEmpfangsTakt(EmpfangsTakt.aus));
      await warte(tester);
      await tester.tap(find.text('SETTINGS'));
      await warte(tester);
      await oeffneGruppe(tester, 'sperre');

      await tester.ensureVisible(find.text('Instantly'));
      await tester.tap(find.text('Instantly'));
      await warte(tester);
      expect(find.byKey(const ValueKey('sofort-warnung')), findsNothing);
    });

    testWidgets('AM RECHNER: "Sofort" warnt immer, und die Einstellung verspricht nichts',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        await starte(tester);
        await tester.runAsync(() => st.fuegePasswortHinzu('Kupfer-Regen-Turm-Zaun-9042'));
        await tester.runAsync(() => st.setzeSperrfrist(300));
        await warte(tester);
        await tester.tap(find.text('SETTINGS'));
        await warte(tester);
        await oeffneGruppe(tester, 'meldungen');

        // Die Wahl gibt es hier nicht — sie tat am Rechner nichts.
        expect(find.text('Receive in the background'), findsNothing);
        expect(find.byKey(const ValueKey('empfang-rechner')), findsOneWidget);
        expect(find.text(textFuer('en', 'n_sperre.empfangFenster')), findsOneWidget);
        expect(find.text(textFuer('en', 'n_sperre.empfangFrist')), findsOneWidget);

        await zurUebersicht(tester);
        await oeffneGruppe(tester, 'sperre');

        await tester.ensureVisible(find.text('Instantly'));
        await tester.tap(find.text('Instantly'));
        await warte(tester);
        expect(find.byKey(const ValueKey('sofort-warnung')), findsOneWidget);
        expect(find.text(textFuer('en', 'n_sperre.sofortText')), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await warte(tester);
        expect(st.sperrfristAlsZahl, 300);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('AUF DEM iPHONE fragt "Sofort" nichts: im Hintergrund kommt dort ohnehin '
        'nichts an', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await starte(tester);
        await tester.runAsync(() => st.fuegePasswortHinzu('Kupfer-Regen-Turm-Zaun-9042'));
        await tester.runAsync(() => st.setzeSperrfrist(300));
        await warte(tester);
        await tester.tap(find.text('SETTINGS'));
        await warte(tester);
        await oeffneGruppe(tester, 'sperre');
        await tester.ensureVisible(find.text('Instantly'));
        await tester.tap(find.text('Instantly'));
        await warte(tester);
        expect(find.byKey(const ValueKey('sofort-warnung')), findsNothing);
        expect(find.text(textFuer('en', 'n_sperre.sofortText')), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('Akku-Hinweis mit Knopf zur Systemeinstellung (Android)', (tester) async {
      await starte(tester);
      await tester.runAsync(() => st.setzeEmpfangsTakt(EmpfangsTakt.viertelstunde));
      await warte(tester);
      await tester.tap(find.text('SETTINGS'));
      await warte(tester);
      await oeffneGruppe(tester, 'meldungen');

      expect(find.byKey(const ValueKey('akku-hinweis')), findsOneWidget);
      await tester.ensureVisible(find.text('OPEN BATTERY SETTINGS'));
      await tester.tap(find.text('OPEN BATTERY SETTINGS'));
      await warte(tester);
      expect(aufrufe, contains('oeffneAkkuEinstellungen'));
    });

    testWidgets('Akku-Hinweis fehlt, wenn der Empfang aus ist', (tester) async {
      await starte(tester);
      await tester.runAsync(() => st.setzeEmpfangsTakt(EmpfangsTakt.aus));
      await warte(tester);
      await tester.tap(find.text('SETTINGS'));
      await warte(tester);
      await oeffneGruppe(tester, 'meldungen');
      expect(find.byKey(const ValueKey('akku-hinweis')), findsNothing);
    });
  });
}
