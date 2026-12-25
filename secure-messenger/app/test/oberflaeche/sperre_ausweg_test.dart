// sperre_ausweg_test.dart — der Sperrbildschirm fuer jemanden, der nicht
// hineinkommt: der Weg ueber die zwoelf Woerter, das Zuruecksetzen, das
// Passwortfeld gleich auf dem Bild — und die Schutzseite beim Einrichten.
//
// Dass aus den Woertern derselbe Datenbankschluessel entsteht, beweist
// test/lock/woerter_ausweg_test.dart am echten Kern. Hier geht es um das, was
// man sieht und antippt.
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/geraete_fach.dart' show AnmeldungFehlgeschlagen;
import 'package:bitdm/core/lock/key_vault.dart'
    show EntsperrenAbgebrochen, UnlockFailedException;
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_teile.dart' show Rueckfrage;
import 'package:bitdm/oberflaeche/home.dart' show Home;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

class _Ablage implements SchluesselAblage {
  final Map<String, String> daten = {};
  bool ungueltig = false;

  /// Der Nutzer tippt im Anmeldedialog auf "Abbrechen".
  bool abbruch = false;

  /// Das Geraet erkennt den Finger nicht.
  bool falsch = false;
  @override
  Future<String?> lies(String k) async {
    if (abbruch) {
      throw const AnmeldungFehlgeschlagen('abgebrochen', abgebrochen: true);
    }
    if (falsch) throw const AnmeldungFehlgeschlagen('fremd');
    if (ungueltig && daten.containsKey(k)) throw const FachschluesselUngueltig();
    return daten[k];
  }

  @override
  Future<void> schreibe(String k, String v) async {
    if (abbruch) {
      throw const AnmeldungFehlgeschlagen('abgebrochen', abgebrochen: true);
    }
    ungueltig = false;
    daten[k] = v;
  }

  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

const echtes = 'Kupfer-Regen-Turm-Zaun-9042';
const neues = 'Lampe-Feder-Moos-Kran-7315';

/// Die Groessen, in denen nichts ueberlaufen darf.
const groessen = [Size(360, 640), Size(411, 891), Size(1280, 800)];
const schriften = [1.0, 1.5, 2.0];

void main() {
  late Directory verzeichnis;
  late FakeMessengerCore kern;
  late _Ablage ablage;
  late AppState st;
  final entropie = Uint8List.fromList(List.generate(16, (i) => i + 7));
  final woerter = Bip39.entropyToMnemonic(entropie);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    verzeichnis = Directory.systemTemp.createTempSync('bitdm-ausweg');
    kern = FakeMessengerCore()..simulateExistingIdentity = true;
    ablage = _Ablage();
    st = AppState(
      kern,
      tresor: VaultSecretStore(
        datei: vaultDateiIn(verzeichnis.path),
        basis: InMemorySecretStore(entropie),
        jetzt: () => 1000,
      ),
      ablagen: (_) => ablage,
    );
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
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

  /// Argon2id laeuft in echter Zeit, nicht in der Testzeit.
  Future<void> bis(WidgetTester tester, bool Function() erfuellt,
      {int runden = 80}) async {
    for (var i = 0; i < runden && !erfuellt(); i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await warte(tester);
  }

  Future<void> starte(WidgetTester tester,
      {Size groesse = const Size(420, 1400)}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = groesse;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(() => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
  }

  Future<void> gesperrtMitPasswort(WidgetTester tester,
      {Size groesse = const Size(420, 1400),
      double schrift = 1,
      String sprache = 'en'}) async {
    await starte(tester, groesse: groesse);
    await tester.runAsync(
        () => st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache)));
    await tester.runAsync(() => st.fuegePasswortHinzu(echtes));
    await tester.runAsync(() => st.sperreWieder());
    // Erst jetzt: geprueft wird das Sperrbild, nicht die Chatliste davor.
    tester.platformDispatcher.textScaleFactorTestValue = schrift;
    await warte(tester);
    expect(st.gesperrt, isTrue);
  }

  Future<void> tippe(WidgetTester tester, Finder was) async {
    await tester.ensureVisible(was);
    await tester.pump();
    await tester.tap(was);
    await warte(tester);
  }

  final hilfe = find.byKey(const ValueKey('sperr-hilfe'));
  final anders = find.byKey(const ValueKey('sperre-anders'));
  final feld = find.byKey(const ValueKey('sperre-passwort'));
  final neueSperre = find.byKey(const ValueKey('neue-sperre'));

  Future<void> mitWoertern(WidgetTester tester, List<String> eingabe) async {
    await tippe(tester, anders);
    expect(hilfe, findsOneWidget);
    await tester.enterText(
        find.descendant(of: hilfe, matching: find.byType(TextField)), eingabe.join(' '));
    await tester.pump();
    await tippe(tester, find.text('OPEN WITH THE 12 WORDS'));
  }

  // Nachttest r10 vom 22.12.2026: der Erklaertext fuellte den ganzen Schirm.
  testWidgets('KLEIN MIT GROSSER SCHRIFT: das Passwortfeld ist ohne Wischen da',
      (tester) async {
    await gesperrtMitPasswort(tester,
        groesse: const Size(360, 640), schrift: 2, sprache: 'de');
    expect(tester.getRect(feld).bottom, lessThan(640));
    final satz = find.byKey(const ValueKey('sperre-erklaerung'));
    expect(satz, findsOneWidget);
    expect(tester.getRect(satz).top, greaterThan(tester.getRect(feld).bottom));
  });

  testWidgets('NORMAL steht der Satz weiter ueber dem Feld', (tester) async {
    await gesperrtMitPasswort(tester, groesse: const Size(400, 800));
    expect(
        tester.getRect(find.byKey(const ValueKey('sperre-erklaerung'))).bottom,
        lessThan(tester.getRect(feld).top));
  });

  // Nachttest r4 vom 22.12.2026: es blieb stehen, mit dem Auge sogar lesbar.
  testWidgets('WEGGELEGT: EIN HALBES PASSWORT IST DANACH WEG', (tester) async {
    await gesperrtMitPasswort(tester);
    Future<void> kurzWeg() async {
      for (final z in [
        AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused,
        AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(z);
      }
      await warte(tester);
    }

    await tester.enterText(feld, 'fast fert');
    await kurzWeg();
    expect(tester.widget<TextField>(feld).controller!.text, isEmpty);

    // Die Woerter bleiben kurz: manche holen sie aus einer anderen App.
    await tippe(tester, anders);
    final woerterFeld = find.descendant(of: hilfe, matching: find.byType(TextField));
    await tester.enterText(woerterFeld, 'abandon ability');
    await kurzWeg();
    expect(tester.widget<TextField>(woerterFeld).controller!.text, 'abandon ability');
  });

  // Das Feld wurde auch vorher leer. Zaehler und Kaestchen darunter blieben stehen, mit allen
  // Woertern lesbar, bis jemand zurueckging.
  for (final (name, art, browser) in [
    ('Android', TargetPlatform.android, false),
    ('iPhone', TargetPlatform.iOS, false),
    ('Mac', TargetPlatform.macOS, false),
    ('Windows', TargetPlatform.windows, false),
    ('Linux', TargetPlatform.linux, false),
    ('Browser am Rechner', TargetPlatform.linux, true),
    ('Browser am Handy', TargetPlatform.android, true),
  ]) {
    testWidgets('WEGGELEGT: ELF WOERTER SIND NACH ZWEI MINUTEN GANZ WEG: $name', (tester) async {
      var jetzt = DateTime(2026, 12, 25, 12);
      Home.jetzt = () => jetzt;
      addTearDown(() => Home.jetzt = DateTime.now);
      debugDefaultTargetPlatformOverride = art;
      if (browser) imBrowserFuerTests = true;
      try {
        Future<void> weg(Duration d) async {
          if (art == TargetPlatform.macOS) {
            // Dort zaehlt, was FensterKanal.swift sagt, nicht Flutter.
            for (final da in [false, true]) {
              await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
                  'bitdm/fenster',
                  const StandardMethodCodec().encodeMethodCall(MethodCall('sichtbar', da)),
                  (_) {});
              await tester.pump(const Duration(milliseconds: 50));
              if (!da) jetzt = jetzt.add(d);
            }
          } else {
            for (final z in [
              AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused,
              AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed,
            ]) {
              if (z == AppLifecycleState.paused) jetzt = jetzt.add(d);
              tester.binding.handleAppLifecycleStateChanged(z);
            }
          }
          await warte(tester);
        }

        await gesperrtMitPasswort(tester);
        await tippe(tester, anders);
        final woerterFeld = find.descendant(of: hilfe, matching: find.byType(TextField));
        final elf = woerter.take(11).toList();
        await tester.enterText(woerterFeld, elf.join(' '));
        await warte(tester);

        /// Welche Woerter gerade irgendwo stehen, ausser im Feld selbst.
        List<String> zuSehen() => [
              for (final t in tester.widgetList<Text>(find.byType(Text)))
                for (var i = 0; i < 11; i++)
                  if (t.data == '${i + 1} ${elf[i]}') elf[i],
            ];
        expect(zuSehen(), hasLength(11));

        await weg(const Duration(seconds: 90));
        expect(tester.widget<TextField>(woerterFeld).controller!.text, elf.join(' '),
            reason: 'wer sie einzeln aus einer anderen App holt, braucht ein wenig Zeit');
        expect(zuSehen(), hasLength(11));

        await weg(const Duration(minutes: 2));
        expect(tester.widget<TextField>(woerterFeld).controller!.text, isEmpty);
        expect(zuSehen(), isEmpty, reason: 'das Feld ist leer, die Woerter stehen noch darunter');
        expect(find.textContaining(RegExp(r'\b11 ?/ ?12\b')), findsNothing);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      } finally {
        debugDefaultTargetPlatformOverride = null;
        imBrowserFuerTests = null;
      }
    });
  }

  group('Mit den zwoelf Woertern', () {
    testWidgets('OEFFNET, UND DANACH GIBT ES EIN NEUES PASSWORT', (tester) async {
      await gesperrtMitPasswort(tester);
      await mitWoertern(tester, woerter);
      await bis(tester, () => neueSperre.evaluate().isNotEmpty);
      expect(st.gesperrt, isFalse);
      expect(neueSperre, findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('neue-sperre-pw')));
      await warte(tester);
      await tester.enterText(find.byKey(const ValueKey('passwort-eins')), neues);
      await tester.enterText(find.byKey(const ValueKey('passwort-zwei')), neues);
      // DIE EINGABETASTE SPEICHERT.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await bis(tester,
          () => find.byKey(const ValueKey('passwort-zwei')).evaluate().isEmpty);

      await tester.runAsync(() => st.sperreWieder());
      expect(
          await tester.runAsync(() => st
              .entsperreMitPasswort(echtes)
              .onError<UnlockFailedException>((_, _) => false)),
          isFalse,
          reason: 'das vergessene Passwort oeffnet immer noch');
      expect(await tester.runAsync(() => st.entsperreMitPasswort(neues)), isTrue);
    });

    testWidgets('FALSCHE WOERTER AENDERN NICHTS', (tester) async {
      await gesperrtMitPasswort(tester);
      final fremd = Bip39.entropyToMnemonic(
          Uint8List.fromList(List.generate(16, (i) => i + 90)));
      final inhalt = <String, String>{
        for (final f in verzeichnis.listSync().whereType<File>())
          f.path: f.readAsStringSync(),
      };
      expect(inhalt, isNotEmpty);
      await mitWoertern(tester, fremd);
      final meldung = find.text(textFuer('en', 'n_sperre.woerterFremd'));
      await bis(tester, () => meldung.evaluate().isNotEmpty);
      expect(meldung, findsOneWidget);
      expect(st.gesperrt, isTrue);
      expect({
        for (final f in verzeichnis.listSync().whereType<File>())
          f.path: f.readAsStringSync(),
      }, inhalt);
      expect(await tester.runAsync(() => st.entsperreMitPasswort(echtes)), isTrue);
    });

    testWidgets('ZURUECK FUEHRT ZUM SPERRBILD, DIE WOERTER SIND WEG', (tester) async {
      await gesperrtMitPasswort(tester);
      await tippe(tester, anders);
      await tester.enterText(
          find.descendant(of: hilfe, matching: find.byType(TextField)), 'abandon ability');
      await tester.binding.handlePopRoute();
      await warte(tester);
      expect(hilfe, findsNothing);
      expect(find.text('LOCKED'), findsOneWidget);
      await tippe(tester, anders);
      expect(find.text('abandon ability'), findsNothing);
    });
  });

  group('Quer mit offener Tastatur', () {
    for (final (sprache, unlock) in [('en', 'UNLOCK'), ('de', 'ENTSPERREN')]) {
      for (final schrift in [1.0, 1.5, 2.0]) {
        testWidgets('NACH DEM FALSCHEN PASSWORT bleibt der Knopf ueber der Tastatur '
            '($sprache, Schrift $schrift)', (tester) async {
          await gesperrtMitPasswort(tester,
              groesse: const Size(800, 360), schrift: schrift, sprache: sprache);
          await tester.ensureVisible(feld);
          await tester.tap(feld);
          tester.view.viewInsets = const FakeViewPadding(bottom: 200);
          await warte(tester);
          final knopf = find.text(unlock);
          for (var versuch = 0; versuch < 2; versuch++) {
            await tester.enterText(feld, 'falsch');
            await warte(tester);
            expect(tester.getRect(knopf).bottom, lessThanOrEqualTo(160),
                reason: 'vor Versuch ${versuch + 1}');
            await tester.tap(knopf);
            await bis(tester, () => find.text(textFuer(sprache, 'unlockFailed')).evaluate().isNotEmpty);
            await warte(tester);
            final r = tester.getRect(knopf);
            expect(r.bottom, lessThanOrEqualTo(160), reason: 'er liegt unter der Tastatur');
            expect(r.top, greaterThanOrEqualTo(0));
            expect(knopf.hitTestable(), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('EIN WORT, ZWEI WOERTER: der Satz stimmt in der Zahl', (tester) async {
    kern.simulateExistingIdentity = false;
    await starte(tester);
    await tester.runAsync(
        () => st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'de')));
    await warte(tester);
    await tippe(tester, find.text('ICH HABE SCHON 12 WÖRTER'));
    for (final (eingabe, satz) in [
      ('abandon', 'Das ist ein Wort, es braucht 12.'),
      ('abandon ability', 'Das sind 2 Wörter, es braucht 12.'),
    ]) {
      await tester.enterText(find.byType(TextField), eingabe);
      await tester.pump();
      await tippe(tester, find.text('WIEDERHERSTELLEN'));
      expect(find.text(satz), findsOneWidget);
    }
    expect(textFuer('en', 'restoreCountOne'), 'That is one word, it needs {soll}.');
  });

  group('Sich ausweisen, quer mit offener Tastatur', () {
    /// Bis zur Frage nach Passwort oder Woertern; liefert das Feld darin.
    Future<Finder> frage(WidgetTester tester, {required bool woerterFrage}) async {
      await gesperrtMitPasswort(tester);
      if (woerterFrage) {
        await mitWoertern(tester, woerter);
        await bis(tester, () => neueSperre.evaluate().isNotEmpty);
        await tester.binding.handlePopRoute();
      } else {
        await tester.runAsync(() => st.entsperreMitPasswort(echtes));
      }
      await warte(tester);
      await tester.tap(find.text('SETTINGS').first);
      await warte(tester);
      await oeffneGruppe(tester, 'sperre');
      await tippe(tester, find.text('App password').first);
      await tester.tap(find.byKey(const ValueKey('passwort-aendern')));
      await warte(tester);
      final wahl = find.byKey(ValueKey(woerterFrage ? 'frisch-n_sperre.nachweisWoerter' : 'frisch-pw'));
      if (wahl.evaluate().isNotEmpty) {
        await tester.tap(wahl);
        await warte(tester);
      }
      return find.descendant(
          of: find.byType(AlertDialog).last, matching: find.byType(EditableText));
    }

    void lerntNicht(WidgetTester tester, Finder f) {
      final e = tester.widget<EditableText>(f);
      expect(e.enableIMEPersonalizedLearning, isFalse);
      expect(e.enableSuggestions, isFalse);
    }

    testWidgets('DIE TASTATUR LERNT NICHTS aus Passwort und Woertern', (tester) async {
      final woerterFeld = await frage(tester, woerterFrage: true);
      expect(find.byKey(const ValueKey('nachweis-woerter')), findsOneWidget);
      lerntNicht(tester, woerterFeld);
      await tester.tap(find.text('Cancel').last);
      await warte(tester);

      await tester.runAsync(() => st.sperreWieder());
      await warte(tester);
      lerntNicht(tester, find.descendant(of: feld, matching: find.byType(EditableText)));
    });

    testWidgets('auch beim Wiederherstellen', (tester) async {
      kern.simulateExistingIdentity = false;
      await starte(tester);
      await tippe(tester, find.text('I ALREADY HAVE 12 WORDS'));
      lerntNicht(tester, find.byType(EditableText));
    });

    for (final (woerterFrage, schrift) in [(false, 1.0), (false, 1.5), (true, 1.0), (true, 1.5)]) {
      testWidgets('${woerterFrage ? 'ZWOELF WOERTER' : 'PASSWORT'}, Schrift $schrift: man sieht, wohin man tippt',
          (tester) async {
        final eingabe = await frage(tester, woerterFrage: woerterFrage);
        expect(eingabe, findsOneWidget);
        tester.view.physicalSize = const Size(800, 360);
        tester.platformDispatcher.textScaleFactorTestValue = schrift;
        await warte(tester);
        tester.view.viewInsets = const FakeViewPadding(bottom: 200);
        await warte(tester);
        await tester.enterText(eingabe, 'abandon');
        await warte(tester);
        // DIE SCHREIBMARKE, nicht die Mitte des Feldes: das der zwoelf Woerter
        // ist mit grosser Schrift hoeher als der ganze Platz.
        final feld = tester.state<EditableTextState>(eingabe).renderEditable;
        final marke = feld.localToGlobal(
            feld.getLocalRectForCaret(const TextPosition(offset: 7)).center);
        expect(marke.dy, inInclusiveRange(0, 160), reason: 'sie liegt unter der Tastatur');
        expect(tester.hitTestOnBinding(marke).path.map((e) => e.target), contains(feld),
            reason: 'sie liegt hinter Titel oder Knoepfen');
        final knopf = find.descendant(
            of: find.byType(AlertDialog).last, matching: find.byType(TextButton));
        expect(tester.getRect(knopf.last).bottom, lessThanOrEqualTo(160));
        await tester.pumpWidget(const SizedBox());
        await warte(tester);
      });
    }
  });

  group('Dieses Geraet zuruecksetzen', () {
    final knopf = find.byKey(const ValueKey('sperre-zuruecksetzen'));
    final eins = find.byKey(const ValueKey('zuruecksetzen-1'));
    final zwei = find.byKey(const ValueKey('zuruecksetzen-2'));
    final ja = find.byKey(const ValueKey('zuruecksetzen-ja'));

    testWidgets('ERST NACH ZWEI RUECKFRAGEN', (tester) async {
      await gesperrtMitPasswort(tester);
      await tippe(tester, anders);
      await tippe(tester, knopf);
      expect(eins, findsOneWidget);
      await tippe(tester, ja);
      expect(zwei, findsOneWidget);
      expect(tester.widget<Rueckfrage>(zwei).warnend, isTrue, reason: '"Endgültig löschen" war blau');
      expect(st.hatIdentitaet, isTrue, reason: 'nach EINER Rueckfrage geloescht');

      // Abbrechen bei der zweiten laesst alles, wie es ist.
      await tippe(tester, find.text(textFuer('en', 'cancel')));
      expect(st.hatIdentitaet, isTrue);
      expect(st.gesperrt, isTrue);

      await tippe(tester, knopf);
      await tippe(tester, ja);
      await tippe(tester, ja);
      await bis(tester, () => !st.hatIdentitaet);
      expect(st.hatIdentitaet, isFalse);
      expect(st.gesperrt, isFalse);
      expect(find.text('CREATE IDENTITY'), findsOneWidget);
    });

    testWidgets('DER SATZ DANACH KOMMT IN DER GEWAEHLTEN SPRACHE', (tester) async {
      // Das Testgeraet steht auf Englisch, in der App ist Deutsch gewaehlt.
      await gesperrtMitPasswort(tester, sprache: 'de');
      await tippe(tester, anders);
      await tippe(tester, knopf);
      await tippe(tester, ja);
      await tippe(tester, ja);
      await bis(tester, () => !st.hatIdentitaet);
      expect(find.textContaining(textFuer('de', 'wiped')), findsOneWidget);
    });
  });

  group('Nur ein Passwort: das Feld steht gleich da', () {
    testWidgets('HANDY QUER MIT TASTATUR: Feld und "Entsperren" sind beide zu sehen',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await gesperrtMitPasswort(tester, groesse: const Size(667, 375));
        await tester.showKeyboard(feld);
        tester.view.viewInsets = const FakeViewPadding(bottom: 200);
        addTearDown(tester.view.reset);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        final auf = find.text(textFuer('en', 'unlock').toUpperCase());
        expect(feld.hitTestable(), findsOneWidget);
        expect(auf.hitTestable(), findsOneWidget, reason: 'der Knopf lag hinter der Tastatur');
        expect(tester.getRect(auf).bottom, lessThan(375 - 200));
        await tester.pumpWidget(const SizedBox());
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('AM RECHNER VORGEWAEHLT, EINGABETASTE ENTSPERRT', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        await gesperrtMitPasswort(tester, groesse: const Size(1280, 800));
        await tester.pump(const Duration(milliseconds: 200));
        expect(feld, findsOneWidget);
        expect(tester.widget<TextField>(feld).focusNode!.hasFocus, isTrue,
            reason: 'tippen ginge ins Leere');
        expect(find.text(textFuer('en', 'n_sperre.empfangGesperrt')), findsOneWidget);

        final fehler = find.text(textFuer('en', 'unlockFailed'));
        tester.testTextInput.enterText('Falsch-Falsch-Falsch-0000');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await bis(tester, () => fehler.evaluate().isNotEmpty);
        expect(fehler, findsOneWidget);
        expect(tester.widget<TextField>(feld).focusNode!.hasFocus, isTrue);

        // OHNE NEU HINEINZUKLICKEN weitertippen. Die Meldung steht UEBER dem
        // Feld; ohne festen Schluessel baute Flutter das Feld dabei neu, und
        // die Eingabe riss ab — nach dem Fehlversuch und noch einmal nach dem
        // ersten Zeichen.
        expect(tester.testTextInput.hasAnyClients, isTrue,
            reason: 'nach dem Fehlversuch ging Tippen ins Leere');
        tester.testTextInput.enterText('K');
        await tester.pump();
        expect(fehler, findsNothing);
        expect(tester.testTextInput.hasAnyClients, isTrue,
            reason: 'nach dem ersten Zeichen ging Tippen ins Leere');
        tester.testTextInput.enterText(echtes);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await bis(tester, () => !st.gesperrt);
        expect(st.gesperrt, isFalse);
        // Der falsche Kern meldet kurz nach dem Verbinden eine Anfrage.
        await tester.pump(const Duration(seconds: 2));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('AM TELEFON NICHT VORGEWAEHLT, das Auge zeigt das Passwort',
        (tester) async {
      await gesperrtMitPasswort(tester);
      expect(tester.widget<TextField>(feld).focusNode!.hasFocus, isFalse);
      expect(tester.widget<TextField>(feld).obscureText, isTrue);
      await tester.tap(find.byKey(const ValueKey('passwort-auge')));
      await tester.pump();
      expect(tester.widget<TextField>(feld).obscureText, isFalse);
    });

    testWidgets('mit Fingerabdruck bleibt es beim Knopf', (tester) async {
      await starte(tester);
      await tester.runAsync(() => st.fuegePasswortHinzu(echtes));
      await tester.runAsync(() => st.bestaetigeMitPasswort(echtes));
      await tester.runAsync(() => st.fuegeBiometrieHinzu());
      await tester.runAsync(() => st.sperreWieder());
      await warte(tester);
      expect(feld, findsNothing);
      expect(find.text(textFuer('en', 'unlockPw').toUpperCase()), findsOneWidget);
    });
  });

  group('Die Frage des Geraets selbst abgebrochen', () {
    final fehlschlag = find.textContaining(textFuer('en', 'unlockFailed'));

    testWidgets('AM SPERRBILDSCHIRM STEHT DANACH NICHTS, nach einem fremden Finger schon',
        (tester) async {
      await starte(tester);
      await tester.runAsync(() => st.fuegeBiometrieHinzu());
      await tester.runAsync(() => st.sperreWieder());
      await warte(tester);
      final bio = find.text(textFuer('en', 'unlockBio').toUpperCase());
      ablage.abbruch = true;
      await tippe(tester, bio);
      await warte(tester);
      expect(st.gesperrt, isTrue);
      expect(fehlschlag, findsNothing, reason: 'er hat es selbst abgebrochen');
      ablage
        ..abbruch = false
        ..falsch = true;
      await tippe(tester, bio);
      await warte(tester);
      expect(fehlschlag, findsOneWidget);
    });

    testWidgets('BEIM BESTAETIGEN IN DEN EINSTELLUNGEN ebenso', (tester) async {
      await starte(tester);
      await tester.runAsync(() => st.fuegeBiometrieHinzu());
      ablage.abbruch = true;
      await expectLater(tester.runAsync(() async {
        try {
          return await st.bestaetigeMitBiometrie();
        } on EntsperrenAbgebrochen {
          return null;
        }
      }), completion(isNull));
      ablage
        ..abbruch = false
        ..falsch = true;
      expect(await tester.runAsync(() => st.bestaetigeMitBiometrie()), isFalse);
      await warte(tester);
      await warte(tester);
    });
  });

  group('Neuer Finger am Geraet', () {
    testWidgets('DER GRUND STEHT DA, UND DER WEG UEBER DIE WOERTER', (tester) async {
      await starte(tester);
      await tester.runAsync(() => st.fuegeBiometrieHinzu());
      await tester.runAsync(() => st.sperreWieder());
      await warte(tester);
      ablage.ungueltig = true;
      final bio = find.text(textFuer('en', 'unlockBio').toUpperCase());
      await tippe(tester, bio);
      await warte(tester);
      expect(find.textContaining(textFuer('en', 'n_sperre.bioUngueltig')), findsOneWidget);
      expect(find.textContaining(textFuer('en', 'n_sperre.bioWoerter')), findsOneWidget);
      expect(st.gesperrt, isTrue);
      expect(anders, findsOneWidget);
    });

    testWidgets('BILDSCHIRMSPERRE WAR AUS: eigener Grund, und danach laesst '
        'sie sich neu einrichten', (tester) async {
      await starte(tester);
      await tester.runAsync(() => st.fuegeGeraetePinHinzu());
      await tester.runAsync(() => st.sperreWieder());
      await warte(tester);
      ablage.ungueltig = true;
      await tippe(tester, find.text(textFuer('en', 'unlockDevPin').toUpperCase()));
      await warte(tester);
      expect(find.textContaining(textFuer('en', 'n_sperre.geraetUngueltig')), findsOneWidget);
      expect(find.textContaining(textFuer('en', 'n_sperre.geraetWoerter')), findsOneWidget);
      expect(find.textContaining(textFuer('en', 'n_sperre.bioUngueltig')), findsNothing);

      await mitWoertern(tester, woerter);
      await bis(tester, () => neueSperre.evaluate().isNotEmpty);
      await tester.tap(find.byKey(const ValueKey('neue-sperre-devpin')));
      final fertig = find.text(textFuer('en', 'n_sperre.geraetFertig'));
      await bis(tester, () => fertig.evaluate().isNotEmpty);
      expect(fertig, findsOneWidget);
      expect(st.ungueltigeFaktoren, isEmpty);
      await tester.runAsync(() => st.sperreWieder());
      expect(await tester.runAsync(() => st.entsperreMitGeraetePin()), isTrue);
    });

    testWidgets('NEBEN DEM PANIK-WORT stehen die Woerter dabei — "entsperre '
        'anders" allein fuehrte zum Loeschen', (tester) async {
      await starte(tester);
      await tester.runAsync(() => st.fuegeBiometrieHinzu());
      await tester.runAsync(() => st.bestaetigeMitBiometrie());
      await tester.runAsync(() => st.setzePanikPasswort('rote katze'));
      await tester.runAsync(() => st.sperreWieder());
      await warte(tester);
      ablage.ungueltig = true;
      await tippe(tester, find.text(textFuer('en', 'unlockBio').toUpperCase()));
      await warte(tester);
      expect(find.textContaining(textFuer('en', 'n_sperre.bioAnderer')), findsOneWidget);
      for (final s in ['en', 'de']) {
        expect(textFuer(s, 'n_sperre.bioAnderer'), contains('12 '));
        expect(textFuer(s, 'n_sperre.geraetAnderer'), contains('12 '));
      }
    });
  });

  group('Fingerabdruck neu einrichten, gleich nach den Woertern', () {
    // OHNE den Finger vorher probiert zu haben: die App weiss dann gar nicht,
    // ob er ungueltig ist.
    final fertig = find.text(textFuer('en', 'n_sperre.bioFertig'));

    Future<void> bisZumFinger(WidgetTester tester) async {
      await starte(tester);
      await tester.runAsync(() => st.fuegeBiometrieHinzu());
      await tester.runAsync(() => st.sperreWieder());
      await warte(tester);
      await mitWoertern(tester, woerter);
      await bis(tester, () => neueSperre.evaluate().isNotEmpty);
    }

    testWidgets('ABGEBROCHEN HEISST NICHT GEKLAPPT', (tester) async {
      await bisZumFinger(tester);
      ablage.abbruch = true;
      await tester.tap(find.byKey(const ValueKey('neue-sperre-bio')));
      await bis(tester, () => fertig.evaluate().isNotEmpty, runden: 10);
      expect(neueSperre, findsNothing);
      expect(fertig, findsNothing);
    });

    testWidgets('geklappt sagt die App es', (tester) async {
      await bisZumFinger(tester);
      await tester.tap(find.byKey(const ValueKey('neue-sperre-bio')));
      await bis(tester, () => fertig.evaluate().isNotEmpty);
      expect(fertig, findsOneWidget);
    });
  });

  group('Passwort einrichten', () {
    final eins = find.byKey(const ValueKey('passwort-eins'));
    final zwei = find.byKey(const ValueKey('passwort-zwei'));

    // Bis 22.12.2026 schrieben dann zwei Laeufe gleichzeitig dieselbe
    // Fachdatei: je nach Tempo gab es zwei Faecher, oder der zweite Lauf
    // scheiterte und zeigte "PathNotFoundException: Cannot rename file …".
    testWidgets('ZWEIMAL GETIPPT LEGT NUR EINES AN', (tester) async {
      await starte(tester);
      await tippe(tester, find.text('SETTINGS'));
      await oeffneGruppe(tester, 'sperre');
      await tippe(tester, find.text(textFuer('en', 'unlockPw')).first);
      await tester.enterText(eins, echtes);
      await tester.enterText(zwei, echtes);
      final knopf = find.text(textFuer('en', 'add').toUpperCase()).last;
      await tester.tap(knopf);
      await tester.tap(knopf);
      await bis(tester, () => eins.evaluate().isEmpty);
      // Auch einem zweiten Lauf Zeit lassen, fertig zu werden.
      await bis(tester, () => false, runden: 20);
      expect(st.sichtbareFaktoren, hasLength(1),
          reason: 'das zweite bliebe nach dem Entfernen des ersten stehen');
      expect(find.textContaining('Exception'), findsNothing);
      expect(eins, findsNothing);
    });

    testWidgets('DAS PANIK-WORT WIRD ABGELEHNT, mit Grund', (tester) async {
      const panik = 'Moewe-Anker-Salz-Kran-7715';
      await starte(tester);
      await tester.runAsync(() => st.fuegePasswortHinzu(echtes));
      await tester.runAsync(() => st.bestaetigeMitPasswort(echtes));
      await tester.runAsync(() => st.setzePanikPasswort(panik));
      await tester.runAsync(() => st.sperreWieder());
      await warte(tester);
      await mitWoertern(tester, woerter);
      await bis(tester, () => neueSperre.evaluate().isNotEmpty);
      await tester.tap(find.byKey(const ValueKey('neue-sperre-pw')));
      await warte(tester);
      await tester.enterText(eins, panik);
      await tester.enterText(zwei, panik);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      final grund = find.text(textFuer('en', 'n_notfall.pwIstPanik'));
      await bis(tester, () => grund.evaluate().isNotEmpty || eins.evaluate().isEmpty);
      expect(grund, findsOneWidget);
      expect(st.hatIdentitaet, isTrue);
    });
  });

  group('Zugriff in den Einstellungen', () {
    testWidgets('NUR FINGERABDRUCK: eine zweite Methode wird empfohlen', (tester) async {
      await starte(tester);
      await tester.runAsync(() => st.fuegeBiometrieHinzu());
      await tippe(tester, find.text('SETTINGS'));
      await oeffneGruppe(tester, 'sperre');
      expect(find.text(textFuer('en', 'n_sperre.jedeAllein')), findsOneWidget);
      expect(find.text(textFuer('en', 'n_sperre.nurBio')), findsOneWidget);

      await tester.runAsync(() => st.bestaetigeMitBiometrie());
      await tester.runAsync(() => st.fuegePasswortHinzu(echtes));
      await warte(tester);
      expect(find.text(textFuer('en', 'n_sperre.nurBio')), findsNothing);
    });

    testWidgets('PASSWORTBLATT: vorgewaehlt, Meldung verschwindet beim Tippen',
        (tester) async {
      await starte(tester);
      await tippe(tester, find.text('SETTINGS'));
      await oeffneGruppe(tester, 'sperre');
      await tippe(tester, find.text(textFuer('en', 'unlockPw')).first);
      final eins = find.byKey(const ValueKey('passwort-eins'));
      final zwei = find.byKey(const ValueKey('passwort-zwei'));
      expect(eins, findsOneWidget);
      expect(tester.widget<TextField>(eins).focusNode!.hasFocus, isTrue);

      tester.testTextInput.enterText('Sommer2026!');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      expect(tester.widget<TextField>(zwei).focusNode!.hasFocus, isTrue);
      tester.testTextInput.enterText('Sommer2026!');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      final zuSchwach = find.text(textFuer('en', 'passwort_staerke.zuSchwach'));
      await bis(tester, () => zuSchwach.evaluate().isNotEmpty);
      expect(zuSchwach, findsOneWidget);
      expect(st.faktoren, isEmpty);

      await tester.enterText(eins, 'x');
      await tester.pump();
      expect(zuSchwach, findsNothing);

      // ABBRECHEN NIMMT DIE MELDUNG MIT: sie stand sonst auf der Seite darunter.
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.enterText(zwei, 'x');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await bis(tester, () => zuSchwach.evaluate().isNotEmpty);
      expect(zuSchwach, findsOneWidget);
      await tippe(tester, find.text(textFuer('en', 'cancel').toUpperCase()));
      expect(eins, findsNothing);
      expect(zuSchwach, findsNothing);
    });
  });

  // OHNE takeException: ein Ueberlauf laesst den Test von selbst scheitern,
  // und dann steht auch da, WELCHES Widget es war.
  group('Nichts laeuft ueber', () {
    for (final groesse in groessen) {
      for (final schrift in schriften) {
        for (final sprache in ['de', 'en']) {
          final was = '${groesse.width.toInt()}x${groesse.height.toInt()}, '
              'Schrift $schrift, $sprache';
          final plattform =
              groesse.width > 1000 ? TargetPlatform.windows : TargetPlatform.android;

          testWidgets('Sperrbild und Ausweg — $was', (tester) async {
            debugDefaultTargetPlatformOverride = plattform;
            try {
              await gesperrtMitPasswort(tester,
                  groesse: groesse, schrift: schrift, sprache: sprache);
              expect(feld, findsOneWidget);
              await tippe(tester, anders);
              expect(hilfe, findsOneWidget);
              await tippe(tester, find.byKey(const ValueKey('sperre-zuruecksetzen')));
              expect(find.byKey(const ValueKey('zuruecksetzen-1')), findsOneWidget);
              expect(
                  find.byKey(const ValueKey('zuruecksetzen-ja')).hitTestable(),
                  findsOneWidget);
            } finally {
              debugDefaultTargetPlatformOverride = null;
            }
          });

          testWidgets('Schutzseite: Knoepfe erreichbar — $was', (tester) async {
            debugDefaultTargetPlatformOverride = plattform;
            try {
              final frisch = AppState(FakeMessengerCore());
              addTearDown(frisch.dispose);
              // Gross anlegen, dann klein machen: geprueft wird die
              // Schutzseite, nicht der Weg dorthin.
              tester.view.devicePixelRatio = 1;
              tester.view.physicalSize = const Size(900, 2400);
              addTearDown(tester.view.reset);
              addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
              await tester.runAsync(() => frisch.boot());
              await tester.pumpWidget(BitApp(state: frisch));
              await warte(tester);
              await tester.tap(find.text('CREATE IDENTITY'));
              await tester.pump(const Duration(milliseconds: 600));
              await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
              await tester.pump(const Duration(milliseconds: 600));
              await woerterNotiert(tester);
              await tester.pump(const Duration(milliseconds: 400));
              await tester.runAsync(() => frisch.setzeEinstellungen(
                  frisch.einstellungen.copyWith(sprache: sprache)));
              tester.view.physicalSize = groesse;
              tester.platformDispatcher.textScaleFactorTestValue = schrift;
              await warte(tester);

              final spaeter = find.text(textFuer(sprache, 'secureSkip').toUpperCase());
              final weiter = find.text(textFuer(sprache, 'secureDone').toUpperCase());
              if (plattform == TargetPlatform.android) {
                // OHNE SCROLLEN zu sehen und zu treffen.
                expect(spaeter.hitTestable(), findsOneWidget);
                expect(weiter.hitTestable(), findsOneWidget);
              } else {
                await tester.ensureVisible(weiter);
                await tester.pump();
              }
              // Und das Ende des Inhalts ist erreichbar.
              await tester.ensureVisible(find.text(textFuer(sprache, 'secureFoot')));
              await tester.pump();
              await tester.ensureVisible(spaeter);
              await tester.pump();
              await tester.tap(spaeter);
              await warte(tester);
              expect(find.byKey(const ValueKey('ohne-schutz-weiter')).hitTestable(),
                  findsOneWidget);
            } finally {
              debugDefaultTargetPlatformOverride = null;
            }
          });
        }
      }
    }
  });
}
