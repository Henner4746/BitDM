// passwort_aendern_test.dart — das App-Passwort aendern, ohne es erst zu
// entfernen, und was beim Entfernen der letzten Methode dabeisteht.
//
// DER FEHLER, DEN DAS ABFAENGT: ein neues Passwort ging nur ueber Entfernen und
// neu Einrichten. War es die letzte Methode, verschwand dabei das Panik-Wort,
// und niemand erfuhr davon. Wer sich darauf verliess, stand ohne da.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/errors.dart' show SchluesselspeicherException;
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/geraetespeicher.dart' show NichtFestgeschrieben;
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/messenger_core.dart' show PanikGleichException;
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/n_notfall_hilfe.dart';

class FakeBasis implements SecretStore {
  Uint8List? inhalt = Uint8List.fromList(List.generate(16, (i) => i + 9));

  /// Android nimmt an und bringt es nicht auf die Platte.
  bool voll = false;
  @override
  Future<Uint8List?> read() async => inhalt;
  @override
  Future<void> write(Uint8List e) async => inhalt = e;
  @override
  Future<void> delete() async {
    if (voll) {
      throw const SchluesselspeicherException('nicht loeschbar', NichtFestgeschrieben());
    }
    inhalt = null;
  }
}

class FakeAblage implements SchluesselAblage {
  final Map<String, String> daten = {};
  @override
  Future<String?> lies(String k) async => daten[k];
  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

const _altes = 'Kupfer-Regen-Turm-Zaun-9042';
const _neues = 'Birke-Sofa-Komet-Leiter-3817';
const _panik = 'Moewe-Anker-Salz-Kran-7715';

void main() {
  late Directory verzeichnis;
  late FakeAblage ablage;
  late FakeBasis basis;
  late AppState st;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    verzeichnis = Directory.systemTemp.createTempSync('bitdm-pwneu');
    ablage = FakeAblage();
    basis = FakeBasis();
    st = AppState(
      FakeMessengerCore()..simulateExistingIdentity = true,
      tresor: VaultSecretStore(
          datei: vaultDateiIn(verzeichnis.path), basis: basis, jetzt: () => 1000),
      ablagen: (_) => ablage,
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

  Future<void> warte(WidgetTester tester, [int runden = 4]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Argon2id laeuft in echter Zeit.
  Future<void> bis(WidgetTester tester, bool Function() fertig) async {
    for (var i = 0; i < 80 && !fertig(); i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> starte(WidgetTester tester, {Size groesse = const Size(420, 1400)}) async {
    await tester.binding.setSurfaceSize(groesse);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await tester.runAsync(() async {
      await st.fuegePasswortHinzu(_altes);
      expect(await st.bestaetigeMitPasswort(_altes), isTrue);
      await st.setzePanikPasswort(_panik);
    });
    await warte(tester);
    await tester.tap(find.text('SETTINGS').first);
    await warte(tester);
    await oeffneGruppe(tester, 'sperre');
  }

  Future<void> tippePasswortZeile(WidgetTester tester) async {
    await tester.ensureVisible(find.text('App password').first);
    await warte(tester, 1);
    await tester.tap(find.text('App password').first);
    await warte(tester);
    expect(find.byKey(const ValueKey('methode-frage')), findsOneWidget);
  }

  Future<void> weiseAus(WidgetTester tester) async {
    await bis(tester, () => find.text('Confirm it is you').evaluate().isNotEmpty);
    // Das Blatt faehrt noch herein; sonst trifft der Tipp daneben.
    await warte(tester);
    await tester.enterText(find.byType(TextField).last, _altes);
    await tester.tap(find.text('Confirm'));
  }

  Future<void> tippeNeu(WidgetTester tester, String pw) async {
    // Das Blatt faehrt ein.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byKey(const ValueKey('passwort-eins')), pw);
    await tester.enterText(find.byKey(const ValueKey('passwort-zwei')), pw);
    await tester.tap(find.text('SAVE').last);
  }

  // Auf Android stand hier der Name des Fehlers samt Pfad (25.12.2026).
  testWidgets('GERAET VOLL: ES GIBT KEINE SPERRE, UND EIN SATZ SAGT, WARUM', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await tester.tap(find.text('SETTINGS').first);
    await warte(tester);
    await oeffneGruppe(tester, 'sperre');
    basis.voll = true;
    await tester.ensureVisible(find.text('App password').first);
    await warte(tester, 1);
    await tester.tap(find.text('App password').first);
    await warte(tester);
    Future<void> richteEin() async {
      await tester.enterText(find.byKey(const ValueKey('passwort-eins')), _altes);
      await tester.enterText(find.byKey(const ValueKey('passwort-zwei')), _altes);
      // Mit dem Satz darueber rutscht der Knopf nach unten.
      await tester.ensureVisible(find.text('SET UP').last);
      await warte(tester, 2);
      await tester.tap(find.text('SET UP').last);
    }

    final satz = find.text(textFuer('en', 'n_sperre.keinPlatz'));
    await richteEin();
    await bis(tester, () => satz.evaluate().isNotEmpty);
    expect(satz, findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
    expect(st.sichtbareFaktoren, isEmpty);

    basis.voll = false;
    await richteEin();
    await bis(tester, () => st.sichtbareFaktoren.isNotEmpty);
    expect(st.sichtbareFaktoren, hasLength(1));
    expect(basis.inhalt, isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('PASSWORT AENDERN: DAS NEUE GILT, DAS ALTE NICHT, DAS PANIK-WORT BLEIBT',
      (tester) async {
    await starte(tester);
    await tippePasswortZeile(tester);
    await tester.tap(find.byKey(const ValueKey('passwort-aendern')));
    await weiseAus(tester);
    await bis(tester, () => find.byKey(const ValueKey('passwort-eins')).evaluate().isNotEmpty);
    expect(find.text('NEW APP PASSWORD'), findsOneWidget);

    // Das eigene Panik-Wort als Passwort: das naechste Entsperren loeschte alles.
    await tippeNeu(tester, _panik);
    await bis(tester, () => find.textContaining('This is your panic word').evaluate().isNotEmpty);
    expect(find.textContaining('This is your panic word'), findsWidgets);

    await tippeNeu(tester, _neues);
    await bis(tester, () => find.byKey(const ValueKey('passwort-eins')).evaluate().isEmpty);
    expect(find.text('Password changed'), findsOneWidget);
    expect(st.sichtbareFaktoren, hasLength(1));
    expect(st.hatPanikPasswort, isTrue, reason: 'das Panik-Wort ging beim Aendern verloren');

    await tester.runAsync(() async {
      await st.sperreWieder();
      await expectLater(st.entsperreMitPasswort(_altes), throwsA(anything));
      expect(await st.entsperreMitPasswort(_neues), isTrue);
      await st.sperreWieder();
      await st.entsperreMitPasswort(_panik);
    });
    expect(st.hatIdentitaet, isFalse, reason: 'das Panik-Wort wirkte nicht mehr');
    await warte(tester, 12);
  });

  testWidgets('DIE LETZTE METHODE ENTFERNEN: DAS PANIK-WORT STEHT DABEI, ABBRECHEN AENDERT NICHTS',
      (tester) async {
    await starte(tester);
    await tippePasswortZeile(tester);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('methode-frage')),
            matching: find.textContaining('BitDM opens without asking')),
        findsOneWidget);
    expect(find.textContaining('Your panic word is removed too'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await warte(tester);
    expect(st.sichtbareFaktoren, hasLength(1));
    expect(st.hatPanikPasswort, isTrue);

    await tippePasswortZeile(tester);
    await tester.tap(find.byKey(const ValueKey('methode-entfernen')));
    await weiseAus(tester);
    await bis(tester, () => st.faktoren.isEmpty);
    expect(st.faktoren, isEmpty);
    await warte(tester, 12);
  });

  testWidgets('BLEIBT EINE ANDERE METHODE, STEHT VOM PANIK-WORT NICHTS DA', (tester) async {
    await starte(tester);
    await tester.runAsync(() async {
      expect(await st.bestaetigeMitPasswort(_altes), isTrue);
      await st.fuegeBiometrieHinzu();
    });
    await warte(tester);
    await tippePasswortZeile(tester);
    expect(find.textContaining('panic word'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await warte(tester);
  });

  test('OHNE FRISCHEN NACHWEIS VERRAET DAS AENDERN NICHT, WAS DAS PANIK-WORT IST', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await st.boot();
    await st.fuegePasswortHinzu(_altes);
    expect(await st.bestaetigeMitPasswort(_altes), isTrue);
    await st.setzePanikPasswort(_panik);
    await expectLater(
        st.ersetzePasswort(_panik), throwsA(isNot(isA<PanikGleichException>())));
    expect(await st.bestaetigeMitPasswort(_altes), isTrue);
    await expectLater(st.ersetzePasswort(_panik), throwsA(isA<PanikGleichException>()));
    expect(st.sichtbareFaktoren, hasLength(1));
  });

  for (final sprache in ['en', 'de']) {
    for (final schrift in [1.0, 1.5, 2.0]) {
      testWidgets('DIE FRAGE PASST AUF 360x640, $sprache, Schrift $schrift', (tester) async {
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.binding.setSurfaceSize(const Size(420, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.runAsync(() async {
          await st.boot();
          await st.fuegePasswortHinzu(_altes);
          expect(await st.bestaetigeMitPasswort(_altes), isTrue);
          await st.setzePanikPasswort(_panik);
          await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache));
        });
        await tester.pumpWidget(BitApp(state: st));
        await warte(tester);
        await tester.tap(find.text(textFuer(sprache, 'settings').toUpperCase()).last);
        await warte(tester);
        await oeffneGruppe(tester, 'sperre');
        await tester.binding.setSurfaceSize(const Size(360, 640));
        await stelleSchrift(tester, schrift);
        final zeile = find.text(textFuer(sprache, 'pw'));
        await tester.ensureVisible(zeile);
        await warte(tester, 1);
        await tester.tap(zeile);
        await warte(tester);
        expect(find.byKey(const ValueKey('methode-frage')), findsOneWidget);
        expect(find.byKey(const ValueKey('passwort-aendern')).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(textFuer(sprache, 'cancel')));
        await warte(tester);
      });
    }
  }
}
