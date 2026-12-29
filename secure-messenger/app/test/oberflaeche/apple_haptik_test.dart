// apple_haptik_test.dart — das Thema "Glas": was man fuehlt, und was sich NICHT unterscheiden darf.
//
// DAS WICHTIGSTE STEHT ZUERST: nach dem Panik-Wort tippt das Geraet genau wie nach dem richtigen
// Passwort. Echter Tresor und echtes Argon2id.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/oberflaeche/apple_haptik.dart';
import 'package:bitdm/oberflaeche/apple_teile.dart';
import 'package:bitdm/oberflaeche/chat_gesten.dart';
import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide showDialog;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/glas_buehne.dart';
import '../support/uebungsverlauf.dart';

const _echtes = 'Kupfer-Regen-Turm-Zaun-9042', _panik = 'rote Katze im Schnee';

class _Fach implements SchluesselAblage {
  final daten = <String, String>{};
  @override
  Future<String?> lies(String k) async => daten[k];
  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

void main() {
  late Tippschreiber tipp;
  setUp(() => tipp = Tippschreiber()..horche());

  group('ENTSPERREN', () {
    late Directory ordner;
    late AppState st;

    setUp(() {
      ordner = Directory.systemTemp.createTempSync('bitdm-haptik');
      final fach = _Fach();
      st = AppState(
        FakeMessengerCore()..simulateExistingIdentity = true,
        tresor: VaultSecretStore(
            datei: vaultDateiIn(ordner.path),
            basis: InMemorySecretStore()..write(Uint8List.fromList(List.generate(16, (i) => i + 7))),
            jetzt: () => 1000),
        ablagen: (_) => fach,
      );
    });
    tearDown(() {
      st.dispose();
      try {
        ordner.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows gibt Handles verzoegert frei.
      }
    });

    /// Richtet beide Woerter ein, sperrt, gibt [wort] ein und meldet jeden Ruf ans Geraet bis zu
    /// Ende, samt dem, was erst nach dem Aufraeumen kaeme.
    Future<List<String>> fuehle(WidgetTester tester, String wort, {String thema = 'liquidGlass'}) async {
      late List<String> ticks;
      await aufDerBuehne(tester, st, thema: thema, () async {
        await tester.runAsync(() async {
          await st.fuegePasswortHinzu(_echtes);
          expect(await st.bestaetigeMitPasswort(_echtes), isTrue);
          await st.setzePanikPasswort(_panik);
          await st.sperreWieder();
        });
        await warteKurz(tester);
        expect(st.gesperrt, isTrue);
        tipp.nimm();
        await tester.enterText(find.byKey(const ValueKey('sperre-passwort')), wort);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        for (var i = 0; i < 60 && st.gesperrt; i++) {
          await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 100)));
          await tester.pump(const Duration(milliseconds: 50));
          if (tipp.ticks.isNotEmpty) break;
        }
        for (var i = 0; i < 4; i++) {
          await warteKurz(tester);
        }
        ticks = tipp.nimm();
      });
      return ticks;
    }

    testWidgets('DAS RICHTIGE PASSWORT: ein Erfolg', (tester) async {
      expect(await fuehle(tester, _echtes), ['successNotification']);
      expect(st.hatIdentitaet, isTrue);
    });

    testWidgets('DAS PANIK-WORT FUEHLT SICH GENAU SO AN, obwohl danach alles weg ist, auch das Thema',
        (tester) async {
      expect(await fuehle(tester, _panik), ['successNotification']);
      expect(st.hatIdentitaet, isFalse, reason: 'es war nicht das Panik-Wort');
      expect(st.einstellungen.thema, isNot('liquidGlass'));
    });

    testWidgets('EIN FALSCHES: ein Fehler', (tester) async {
      expect(await fuehle(tester, 'daneben'), ['errorNotification']);
      expect(st.gesperrt, isTrue);
    });

    for (final wort in [_echtes, _panik, 'daneben']) {
      testWidgets('IN EINEM ANDEREN THEMA NICHTS (${wort.split(' ').first})', (tester) async {
        expect(await fuehle(tester, wort, thema: 'nocturne'), isEmpty);
      });
    }
  });

  group('IM CHAT', () {
    late AppState st;
    late FakeMessengerCore kern;

    setUp(() {
      kern = FakeMessengerCore()..simulateExistingIdentity = true;
      st = AppState(kern);
    });
    tearDown(() => st.dispose());

    Future<void> beiBen(WidgetTester tester, Future<void> Function() pruefe,
            {TargetPlatform art = TargetPlatform.android}) =>
        aufDerBuehne(tester, st, art: art, () async {
          await tester.runAsync(() => Uebungsverlauf(st, kern).fuelle());
          await warteKurz(tester);
          await tester.tap(find.text('Ben Hartmann').first);
          await warteKurz(tester);
          tipp.nimm();
          await pruefe();
        });

    /// Am unteren Rand: in einer Debug-Fassung liegt der Sprungknopf ueber der Mitte.
    Offset senden(WidgetTester tester) =>
        tester.getRect(find.byKey(const ValueKey('senden-knopf'))).bottomCenter - const Offset(0, 5);

    testWidgets('WISCHEN ZUM ANTWORTEN: ein Stoss, sobald es weit genug ist, auch beim Zittern',
        (tester) async {
      await beiBen(tester, () async {
        final blase = find
            .byWidgetPredicate((w) => w is WischZumAntworten && w.onAntworten != null)
            .hitTestable()
            .last;
        final finger = await tester.startGesture(tester.getCenter(blase));
        await finger.moveBy(const Offset(25, 0));
        await finger.moveBy(const Offset(40, 0));
        expect(tipp.ticks, isEmpty);
        await finger.moveBy(const Offset(30, 0));
        await finger.moveBy(const Offset(-30, 0));
        await finger.moveBy(const Offset(30, 0));
        expect(tipp.ticks, ['lightImpact']);
        await finger.up();
        await warteKurz(tester);
        expect(tipp.ticks, hasLength(1));
      });
    });

    testWidgets('SENDEN: ein Stoss; was danach ankommt, fuehlt man nicht', (tester) async {
      await beiBen(tester, () async {
        await tester.enterText(find.byType(TextField).last, 'Bis gleich');
        await warteKurz(tester);
        await tester.tapAt(senden(tester));
        await warteKurz(tester);
        await warteKurz(tester);
        expect(tipp.ticks, ['lightImpact']);
      });
    });

    for (final (art, ruf) in [
      (TargetPlatform.android, 'vibrate'),
      (TargetPlatform.iOS, 'mediumImpact'),
    ]) {
      testWidgets('GEDRUECKT HALTEN: das eigene Zeichen des Systems (${art.name})', (tester) async {
        await beiBen(tester, art: art, () async {
          await tester.longPress(find
              .byWidgetPredicate((w) => w is WischZumAntworten && w.onAntworten != null)
              .hitTestable()
              .last);
          await warteKurz(tester);
          expect(tipp.ticks, [ruf]);
        });
      });
    }

    testWidgets('DAS ZEITRAD TICKT AUCH UNTER ANDROID', (tester) async {
      await beiBen(tester, () async {
        await tester.enterText(find.byType(TextField).last, 'Später');
        await warteKurz(tester);
        await tester.longPressAt(senden(tester));
        await warteKurz(tester);
        expect(tipp.nimm(), ['vibrate']);
        await tester.drag(find.byType(CupertinoPicker).first, const Offset(0, -40));
        await warteKurz(tester);
        expect(tipp.ticks, isNotEmpty);
        expect(tipp.ticks.toSet(), {'selectionClick'});
      });
    });
  });

  for (final (warnend, ticks) in [(true, ['warningNotification']), (false, <String>[])]) {
    testWidgets('BESTAETIGEN, DASS ETWAS WEG SOLL: eine Warnung (warnend: $warnend)', (tester) async {
      final st = AppState(FakeMessengerCore()..simulateExistingIdentity = true);
      await aufDerBuehne(tester, st, () async {
        final ctx = tester.element(find.byType(Scaffold).first);
        showDialog<void>(
          context: ctx,
          builder: (c) => Rueckfrage(warnend: warnend, title: const Text('Weg damit?'), actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Nein')),
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Ja')),
          ]),
        ).ignore();
        await warteKurz(tester);
        expect(tipp.ticks, isEmpty, reason: 'ein Fenster geht auf, getan hat noch niemand etwas');
        await tester.tap(find.text('Ja'));
        await warteKurz(tester);
        expect(tipp.ticks, ticks);
      });
      st.dispose();
    });
  }

  test('WINDOWS UND LINUX: nichts, der Mac nur beim Ziehen', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final (art, ticks) in [
      (TargetPlatform.windows, <String>[]),
      (TargetPlatform.linux, <String>[]),
      (TargetPlatform.macOS, ['trackpad']),
    ]) {
      debugDefaultTargetPlatformOverride = art;
      for (final f in [
        AppleHaptik.auswahl, AppleHaptik.rastet, AppleHaptik.walze, AppleHaptik.gehalten,
        AppleHaptik.stoss, AppleHaptik.erfolg, AppleHaptik.fehler, AppleHaptik.warnung,
      ]) {
        f();
      }
      await Future<void>.delayed(Duration.zero);
      expect(tipp.nimm(), ticks, reason: art.name);
    }
    debugDefaultTargetPlatformOverride = null;
  });
}
