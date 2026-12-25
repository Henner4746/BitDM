// anzeige_gesperrt_test.dart — was man von BitDM sieht, solange es zu ist:
// kein Chat in der App-Uebersicht, und der Sperrbildschirm in der gewaehlten
// Sprache, im gewaehlten Thema und so gross und kraeftig wie eingestellt.
//
// DIE FEHLER, DIE DAS ABFAENGT (Nachttest vom 22.12.2026): wer Screenshots
// erlaubte, sah in der Uebersicht den letzten Chat der gesperrten App. Und
// nach jedem Kaltstart war der Sperrbildschirm englisch und dunkel, egal was
// eingestellt war — die Einstellungen liegen in der Datenbank, und die ist
// dann noch zu.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/app_lock.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/fach_ablage.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeBasis implements SecretStore {
  Uint8List? inhalt = Uint8List.fromList(List.generate(16, (i) => i + 3));
  @override
  Future<Uint8List?> read() async => inhalt;
  @override
  Future<void> write(Uint8List e) async => inhalt = e;
  @override
  Future<void> delete() async => inhalt = null;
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

/// Ein Kern, der nach dem Kaltstart zu ist wie der echte.
class ZuerKern extends FakeMessengerCore {
  bool zu = false;
  @override
  Future<bool> initialize() =>
      zu ? Future.error(const LockedException()) : super.initialize();
}

void main() {
  late Directory verzeichnis;
  late FakeBasis basis;
  late FakeAblage ablage;
  late FachAblage zettel;
  final offene = <AppState>[];
  final fenster = <(String, bool)>[];

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    fenster.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (c) async {
      if (c.method.startsWith('setze')) {
        fenster.add((c.method, (c.arguments as Map)['an'] as bool));
      }
      return c.method == 'systemAkzent' ? null : true;
    });
    verzeichnis = Directory.systemTemp.createTempSync('bitdm-anzeige');
    basis = FakeBasis();
    ablage = FakeAblage();
    zettel = AnzeigeMerker.ablageIn(verzeichnis.path);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    for (final s in offene) {
      s.dispose();
    }
    offene.clear();
    anzeigeThema.value = bauThemen().first;
    try {
      verzeichnis.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<AppState> starte({bool zu = false}) async {
    final st = AppState(
      ZuerKern()
        ..simulateExistingIdentity = true
        ..zu = zu,
      tresor: VaultSecretStore(
          datei: vaultDateiIn(verzeichnis.path), basis: basis, jetzt: () => 1000),
      ablagen: (_) => ablage,
    )..anzeigeAblage = zettel;
    offene.add(st);
    await st.ladeAnzeige();
    await st.boot();
    await ruhe();
    return st;
  }

  List<bool> vorschau() => [
        for (final (m, an) in fenster)
          if (m == 'setzeVorschauSperre') an,
      ];

  group('Das Bild in der App-Uebersicht', () {
    test('NUR, WENN BITDM ZU IST ODER BEIM WEGLEGEN ZUGEHT', () async {
      final st = await starte();
      expect(vorschau(), [false], reason: 'ohne Sperre gibt es nichts zu verbergen');
      await st.fuegeBiometrieHinzu();
      expect(vorschau().last, isTrue);
      await st.setzeSperrfrist(-1);
      expect(vorschau().last, isFalse, reason: '"nie sperren" heisst offen');
      await st.setzeSperrfrist(300);
      expect(vorschau().last, isTrue, reason: 'das Bild steht laenger da als fuenf Minuten');
      await st.sperreWieder();
      expect(vorschau().last, isTrue);
    });

    test('ES VERBIETET KEINE SCREENSHOTS, WENN SIE ERLAUBT SIND', () async {
      final st = await starte();
      await st.setzeEinstellungen(st.einstellungen.copyWith(blockScreenshots: false));
      await st.fuegeBiometrieHinzu();
      expect(vorschau().last, isTrue);
      expect(fenster.lastWhere((e) => e.$1 == 'setzeScreenshotSperre').$2, isFalse);
    });

    test('NACH EINEM KALTSTART MIT SPERRE GLEICH VERBORGEN', () async {
      final vorher = await starte();
      await vorher.fuegeBiometrieHinzu();
      fenster.clear();
      final nachher = await starte(zu: true);
      expect(nachher.gesperrt, isTrue);
      expect(vorschau(), [true]);
    });
  });

  group('Sprache und Thema am Sperrbildschirm', () {
    /// Richtet Deutsch, ein Thema und eine Sperre ein.
    Future<AppState> eingerichtet({String sprache = 'de', String thema = 'papier'}) async {
      final st = await starte();
      await st.setzeEinstellungen(
          st.einstellungen.copyWith(sprache: sprache, thema: thema));
      await st.fuegeBiometrieHinzu();
      // Der Zettel wird nebenher geschrieben. Auf einem langsamen Rechner
      // dauert das laenger als [ruhe], und der Kaltstart danach faende keinen.
      final soll = AnzeigeMerker(sprache: sprache, thema: thema);
      final ende = DateTime.now().add(const Duration(seconds: 10));
      while (DateTime.now().isBefore(ende) &&
          !(zettel.existiert() &&
              AnzeigeMerker.ausText(await zettel.lies()) == soll)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await ruhe();
      return st;
    }

    // FUNKTIONSTEST 25.12.2026: mit "Sehr gross" stand der Sperrbildschirm nach
    // einem Neustart wieder klein da. Wer die grosse Schrift braucht, braucht
    // sie dort zuerst.
    testWidgets('KALTSTART: AUCH DIE GROSSE SCHRIFT UND DER HOHE KONTRAST GELTEN SCHON',
        (tester) async {
      Future<(double, Color, String)> bild(AppState st) async {
        await tester.pumpWidget(BitApp(state: st));
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(ruhe);
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(st.gesperrt, isTrue);
        final wort = find.text('GESPERRT');
        final e = tester.element(wort);
        final r = (
          MediaQuery.textScalerOf(e).scale(20),
          Theme.of(e).colorScheme.outline,
          // Die eigenen Texte fragen nicht das Theme, sondern die Palette.
          tester.widgetList<Text>(find.byType(Text)).map((w) => '${w.style?.color}').join(' '),
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
        return r;
      }

      late AppState st;
      await tester.runAsync(() async {
        await eingerichtet();
        st = await starte(zu: true);
      });
      final gewoehnlich = await bild(st);

      late AppState offen;
      await tester.runAsync(() async {
        offen = await starte();
        await offen.setzeEinstellungen(offen.einstellungen.copyWith(
            sprache: 'de', thema: 'papier', schriftGroesse: 'sehrgross', hoherKontrast: true));
        await ruhe();
        await offen.sperreWieder();
      });
      final imLauf = await bild(offen);
      expect(imLauf.$1, greaterThan(gewoehnlich.$1));
      expect(imLauf.$2, isNot(gewoehnlich.$2));
      expect(imLauf.$3, isNot(gewoehnlich.$3));

      await tester.runAsync(() async => st = await starte(zu: true));
      expect(await bild(st), imLauf, reason: 'nach dem Neustart anders als davor');
    });

    test('DER ZETTEL ENTHAELT NUR, WAS DER SPERRBILDSCHIRM ZUM ZEICHNEN BRAUCHT', () async {
      await eingerichtet();
      expect(zettel.existiert(), isTrue);
      expect(jsonDecode(await zettel.lies()), {'sprache': 'de', 'thema': 'papier'});
      const alles = AnzeigeMerker(
          sprache: 'de', thema: 'papier', schrift: 'gross', kontrast: true);
      expect(jsonDecode(alles.alsText()),
          {'sprache': 'de', 'thema': 'papier', 'schrift': 'gross', 'kontrast': true});
      expect(AnzeigeMerker.ausText(alles.alsText()), alles);
    });

    test('OHNE SPERRE GIBT ES KEINEN ZETTEL, und mit der letzten geht er weg', () async {
      final st = await starte();
      await st.setzeEinstellungen(
          st.einstellungen.copyWith(sprache: 'de', thema: 'papier'));
      await ruhe();
      expect(zettel.existiert(), isFalse);
      await st.fuegeBiometrieHinzu();
      await ruhe();
      expect(zettel.existiert(), isTrue);
      expect(await st.bestaetigeMitBiometrie(), isTrue);
      await st.entferneFaktor(st.sichtbareFaktoren.single.id);
      await ruhe();
      expect(zettel.existiert(), isFalse);
    });

    test('"ALLES LOESCHEN" UND DAS PANIK-WORT NEHMEN IHN MIT', () async {
      final st = await eingerichtet();
      await st.allesLoeschen();
      expect(zettel.existiert(), isFalse, reason: 'er verriete, dass hier etwas war');
      expect(st.anzeigeSprache, isNull);
      expect(st.anzeigeThemaId, 'nocturne');
      await ruhe();
      expect(zettel.existiert(), isFalse, reason: 'danach wieder hingelegt');
    });

    test('BEIM LOESCHEN ERFAEHRT ES DIE OBERFLAECHE SOFORT, ohne die alte Sprache', () async {
      // Vorher wartete die App erst auf das System. Ein Bild dazwischen
      // zeichnete die Einstellungen ohne Adresse und stuerzte ab.
      final st = await eingerichtet();
      final gemeldet = <String?>[];
      st.addListener(() {
        if (!st.hatIdentitaet) gemeldet.add(st.anzeigeSprache);
      });
      var zuSpaet = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async {
        if (!st.hatIdentitaet && gemeldet.isEmpty) zuSpaet = true;
        return true;
      });
      await st.allesLoeschen();
      expect(zuSpaet, isFalse, reason: 'erst das System gefragt, dann gemeldet');
      expect(gemeldet.toSet(), {null}, reason: 'die alte Sprache noch einmal gemeldet');
    });

    test('EIN KAPUTTER ZETTEL IST KEINER', () async {
      await zettel.schreibe('{"sprache": 7, kaputt');
      final st = await starte();
      expect(st.anzeigeSprache, isNull);
      expect(AnzeigeMerker.ausText('{"sprache": 7, "thema": "oled"}'),
          const AnzeigeMerker(thema: 'oled'));
    });

    for (final (sprache, wort) in [('de', 'GESPERRT'), ('en', 'LOCKED')]) {
      testWidgets('KALTSTART: DER SPERRBILDSCHIRM KOMMT AUF $sprache IM GEWAEHLTEN THEMA',
          (tester) async {
        // Das Geraet steht auf der jeweils anderen Sprache.
        tester.platformDispatcher.localeTestValue = Locale(sprache == 'de' ? 'en' : 'de');
        addTearDown(tester.platformDispatcher.clearLocaleTestValue);
        late AppState st;
        await tester.runAsync(() async {
          await eingerichtet(sprache: sprache);
          st = await starte(zu: true);
        });
        await tester.pumpWidget(BitApp(state: st));
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(ruhe);
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(st.gesperrt, isTrue);
        expect(find.text(wort), findsOneWidget);
        expect(anzeigeThema.value.id, 'papier');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  });
}

Future<void> ruhe() => Future<void>.delayed(const Duration(milliseconds: 60));
