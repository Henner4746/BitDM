// senden_teilen_tor_test.dart — erst zeigen, dann senden; Dateien aus anderen
// Apps; Reste im Zwischenspeicher; Tor an, Orbot aus (Nachttest 22.12.2026).

import 'dart:io';

import 'package:bitdm/core/anhang/sende_reste.dart';
import 'package:bitdm/core/dateien.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart' hide ConnectionState;
import 'package:bitdm/core/messenger_core.dart' as kern show ConnectionState;
import 'package:bitdm/core/teilen.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/app_state.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/tor_hinweis.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Wahl extends DateiWahl {
  GewaehlteDatei? waehlt;
  int frei = 0;
  @override
  Future<GewaehlteDatei?> waehlen() async => waehlt;
  @override
  Future<void> gibFrei(String zettel) async => frei++;
  @override
  Future<bool> oeffne(String pfad, {String? name}) async => true;
  @override
  Future<String?> speichere(String quelle, String name) async => null;
}

class _Kern extends FakeMessengerCore {
  final gesendet = <({String name, bool einmal})>[];

  /// true: es kommt nie eine Verbindung zustande.
  bool ohneNetz = false;
  @override
  Future<void> connect() async {
    if (!ohneNetz) await super.connect();
  }

  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name, int? groesse, bool einmal = false, bool weitergeleitet = false}) {
    gesendet.add((name: name ?? '', einmal: einmal));
    return super.sendeAnhang(contactId, datei,
        name: name, groesse: groesse, einmal: einmal, weitergeleitet: weitergeleitet);
  }
}

void main() {
  late Directory tmp;
  late _Kern k;
  late _Wahl wahl;
  late AppState st;
  Map<String, Object?>? geteilt;
  final kanalrufe = <String>[];
  const pfade = MethodChannel('plugins.flutter.io/path_provider');
  const teilen = MethodChannel('bitdm/teilen');
  final echteProbe = TorHinweis.antwortet;

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('bitdm_rest');
    geteilt = null;
    kanalrufe.clear();
    bote()
      ..setMockMethodCallHandler(pfade, (_) async => tmp.path)
      ..setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true)
      ..setMockMethodCallHandler(teilen, (c) async {
        kanalrufe.add(c.method);
        if (c.method != 'hole') return null;
        final g = geteilt;
        geteilt = null;
        return g;
      });
    k = _Kern()..simulateExistingIdentity = true;
    wahl = _Wahl();
    st = AppState(k, dateien: wahl);
  });

  tearDown(() {
    TorHinweis.antwortet = echteProbe;
    bote()
      ..setMockMethodCallHandler(pfade, null)
      ..setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null)
      ..setMockMethodCallHandler(teilen, null);
    st.dispose();
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> warte(WidgetTester t, [int runden = 5]) async {
    for (var i = 0; i < runden; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> starte(WidgetTester t,
      {Size groesse = const Size(420, 1400), double schrift = 1, String sprache = 'en'}) async {
    await t.binding.setSurfaceSize(groesse);
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(() => st.boot());
    await t.runAsync(
        () => st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache)));
    await t.pumpWidget(MediaQuery(
        data: MediaQueryData(size: groesse, textScaler: TextScaler.linear(schrift)),
        child: BitApp(state: st)));
    await warte(t);
  }

  GewaehlteDatei datei(String name, List<int> inhalt, {int? groesse}) {
    final f = File('${tmp.path}/wahl-$name')..writeAsBytesSync(inhalt);
    return GewaehlteDatei(
        pfad: f.path, name: name, groesse: groesse ?? inhalt.length, zettel: 'z', kopiert: false);
  }

  /// Oeffnet den ersten Chat und das Plus-Menue und tippt [punkt] an.
  Future<String> imMenue(WidgetTester t, String punkt) async {
    final id = st.aktiveKontakte.firstWhere((c) => !st.istNotizen(c.id)).id;
    await t.tap(find.byKey(ValueKey('chat-$id')));
    await warte(t);
    await t.tap(find.text('+').last);
    await warte(t);
    await t.tap(find.text(textFuer('en', punkt)));
    await warte(t);
    return id;
  }

  group('ERST ZEIGEN, DANN SENDEN', () {
    testWidgets('eine Datei: Name, Groesse und Empfaenger; Abbrechen sendet nicht',
        (t) async {
      wahl.waehlt = datei('Vertrag.txt', List.filled(2000, 65));
      await starte(t);
      await imMenue(t, 'attach');
      expect(find.byKey(const ValueKey('datei-vorschau')), findsOneWidget);
      expect(find.text('Vertrag.txt'), findsOneWidget);
      expect(find.byKey(const ValueKey('datei-vorschau-an')), findsOneWidget);
      expect(k.gesendet, isEmpty, reason: 'ging schon mit dem Antippen hinaus');

      await t.tap(find.byKey(const ValueKey('datei-abbrechen')));
      await warte(t);
      expect(k.gesendet, isEmpty);
      expect(wahl.frei, 1, reason: 'der Zugang zur Datei blieb offen');
    });

    testWidgets('... und Senden sendet', (t) async {
      wahl.waehlt = datei('Vertrag.txt', List.filled(2000, 65));
      await starte(t);
      await imMenue(t, 'attach');
      await t.tap(find.byKey(const ValueKey('datei-senden')));
      for (var i = 0; i < 20 && k.gesendet.isEmpty; i++) {
        await warte(t);
      }
      expect(k.gesendet.single.name, 'Vertrag.txt');
      // Bis der Versand durch ist: sonst laeuft sein Fortschritt am Testende noch.
      await warte(t, 8);
    });

    testWidgets('ein Einmal-Foto: das Bild und was "einmal" heisst', (t) async {
      wahl.waehlt = datei(
          'foto.png', File('test/anhang/proben/mit_text.png').readAsBytesSync());
      await starte(t);
      await imMenue(t, 'attachOnce');
      expect(find.byKey(const ValueKey('datei-vorschau-bild')), findsOneWidget);
      expect(find.text(textFuer('en', 'n_rest.einmalHinweis')), findsOneWidget);
      expect(k.gesendet, isEmpty);
      await t.tap(find.byKey(const ValueKey('datei-senden')));
      // Das Bild geht vorher durch die Bereinigung, das dauert.
      for (var i = 0; i < 20 && k.gesendet.isEmpty; i++) {
        await warte(t);
      }
      expect(k.gesendet.single.einmal, isTrue);
      // Bis der Versand durch ist: sonst laeuft sein Fortschritt am Testende noch.
      await warte(t, 8);
    });

    testWidgets('zu gross: das steht da, und Senden geht nicht', (t) async {
      wahl.waehlt = datei('film.mkv', [1, 2, 3], groesse: 6 * 1024 * 1024 * 1024);
      await starte(t);
      await imMenue(t, 'attach');
      expect(find.textContaining('Too large'), findsOneWidget);
      expect(
          t.widget<TextButton>(find.byKey(const ValueKey('datei-senden'))).onPressed, isNull);
    });
  });

  group('AUS ANDEREN APPS', () {
    Map<String, Object?> pdf() {
      final f = File('${tmp.path}/geteilt-0.bin')..writeAsBytesSync(List.filled(50, 1));
      return {
        'bilder': [
          {'pfad': f.path, 'name': 'Rechnung.pdf', 'groesse': 50, 'bild': false}
        ],
        'uebersprungen': 0,
      };
    }

    testWidgets('ein PDF: mit Namen, ohne es als Bild zu lesen, und es geht hinaus',
        (t) async {
      geteilt = pdf();
      await starte(t);
      expect(find.text(textFuer('en', 'n_rest.eineDatei')), findsOneWidget);
      expect(find.textContaining('Rechnung.pdf'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      final id = st.aktiveKontakte.firstWhere((c) => !st.istNotizen(c.id)).id;
      final ziel = find.byKey(ValueKey('teilen-ziel-$id'));
      await t.ensureVisible(ziel);
      await t.tap(ziel);
      await warte(t);
      expect(k.gesendet, isEmpty);
      expect(find.text(textFuer('en', 'n_rest.dateiBereit')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('teilen-senden')));
      await warte(t, 12);
      expect(k.gesendet.single.name, 'Rechnung.pdf');
    });

    testWidgets('DAUERT DAS KOPIEREN, steht das da; Abbrechen haelt es an', (t) async {
      geteilt = {'kommtNoch': true};
      await starte(t);
      expect(find.byKey(const ValueKey('teilen-kommt-noch')), findsOneWidget);
      expect(find.byWidgetPredicate((w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('teilen-ziel-')), findsNothing);
      await t.tap(find.text('CANCEL').last);
      await warte(t);
      expect(kanalrufe, contains('brichAb'));
      expect(find.byKey(const ValueKey('teilen-kommt-noch')), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('zu gross und kein Platz: die Grenze steht da', (t) async {
      geteilt = {'zuGross': 1, 'keinPlatz': 2, 'uebersprungen': 0};
      await starte(t);
      expect(find.textContaining('up to 1 GB per file'), findsOneWidget);
      expect(find.textContaining('Not enough free space on this device: 2.'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
    });

    test('was der Kanal liefert', () {
      final g = Geteiltes.ausKanal({
        'bilder': [
          {'pfad': '/c/geteilt-1.bin', 'name': 'film.mp4', 'groesse': 900000000, 'bild': false},
          {'pfad': '/c/geteilt-2.bin', 'name': 'riesig.jpg', 'groesse': 900000000, 'bild': true},
          {'pfad': '/c/geteilt-3.bin', 'name': 'a.jpg', 'groesse': 9},
        ],
        'zuGross': 1,
      })!;
      expect([for (final b in g.bilder) b.vorschauMoeglich], [false, false, true],
          reason: 'zum Zeigen laege die ganze Datei im Speicher');
      expect(g.zuGross, 1);
      expect(Geteiltes.ausKanal({'zuGross': 1})!.leer, isTrue);
      expect(Geteiltes.ausKanal({'kommtNoch': true})!.kommtNoch, isTrue);
    });
  });

  group('RESTE IM ZWISCHENSPEICHER', () {
    test('beim Start geht die bereinigte Kopie eines frueheren Laufs weg', () async {
      final rest = File('${tmp.path}/bitdm-rein-123-bild-0a1b.jpg')..writeAsBytesSync([1]);
      final fremd = File('${tmp.path}/urlaub.jpg')..writeAsBytesSync([1]);
      await st.boot();
      for (var i = 0; i < 50 && rest.existsSync(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(rest.existsSync(), isFalse, reason: 'ein Foto blieb im Klartext liegen');
      expect(fremd.existsSync(), isTrue);
    });

    test('Kamera-Aufnahmen nur unter Android', () async {
      final auf = File('${tmp.path}/CAP-12.jpg')..writeAsBytesSync([1]);
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      expect(await raeumeSendeResteAuf(tmp), 0);
      expect(auf.existsSync(), isTrue);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(await raeumeSendeResteAuf(tmp), 1);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('TOR AN, NIEMAND ANTWORTET', () {
    final karte = find.byKey(const ValueKey('tor-stumm'));

    Future<void> mitTor(WidgetTester t, {String sprache = 'en', Size? groesse, double schrift = 1}) async {
      k.ohneNetz = true;
      await starte(t, sprache: sprache, groesse: groesse ?? const Size(420, 1400), schrift: schrift);
      await t.runAsync(
          () => st.setzeEinstellungen(st.einstellungen.copyWith(tor: true)));
      expect(st.verbindung, isNot(kern.ConnectionState.online));
      await t.pump();
      await t.pump();
    }

    testWidgets('der Grund steht in der Chatliste und geht wieder', (t) async {
      var da = false;
      TorHinweis.antwortet = (z) async {
        expect((z.host, z.port), ('127.0.0.1', 9050));
        return da;
      };
      await mitTor(t);
      expect(karte, findsOneWidget);
      expect(find.text(textFuer('en', 'n_rest.torKarte')), findsOneWidget);
      da = true;
      await t.pump(TorHinweis.takt);
      await t.pump();
      expect(karte, findsNothing);
      await t.pump(const Duration(seconds: 3));
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('antwortet der Proxy, steht nichts da', (t) async {
      TorHinweis.antwortet = (_) async => true;
      await mitTor(t);
      expect(karte, findsNothing);
      await t.pump(const Duration(seconds: 3));
    });

    testWidgets('AM PC ist nicht von Orbot die Rede', (t) async {
      TorHinweis.antwortet = (_) async => false;
      await mitTor(t);
      expect(karte, findsOneWidget);
      expect(find.descendant(of: karte, matching: find.textContaining('Orbot')), findsNothing);
      expect(find.descendant(of: karte, matching: find.textContaining('9050')), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    for (final sprache in const ['de', 'en']) {
      testWidgets('AUF DEM iPHONE ist weder von Orbot noch von einem Rechner die Rede ($sprache)',
          (t) async {
        TorHinweis.antwortet = (_) async => false;
        await mitTor(t, sprache: sprache);
        expect(karte, findsOneWidget);
        for (final wort in ['Orbot', 'Rechner', 'computer', 'Starte Tor', 'Start Tor']) {
          expect(find.descendant(of: karte, matching: find.textContaining(wort)), findsNothing);
        }
        expect(find.descendant(of: karte, matching: find.textContaining('iPhone')), findsWidgets);
        await t.pump(const Duration(seconds: 3));
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    for (final (g, s) in const [
      (Size(360, 640), 2.0),
      (Size(411, 891), 1.5),
      (Size(1280, 800), 1.0),
    ]) {
      for (final sprache in ['de', 'en']) {
        testWidgets('kein Ueberlauf: ${g.width.toInt()}, Schrift $s, $sprache', (t) async {
          TorHinweis.antwortet = (_) async => false;
          await mitTor(t, sprache: sprache, groesse: g, schrift: s);
          expect(karte, findsOneWidget);
          expect(t.takeException(), isNull);
          await t.pump(const Duration(seconds: 3));
        });
      }
    }
  });
}
