// fotos_senden_test.dart — mehrere Fotos, Kamerafoto und Bildunterschrift
// (Paket "fotos", Erstnutzer-Bewertung vom 20.12.2026).
//
// DAS WICHTIGSTE ZUERST: jeder neue Weg muss durch die Bereinigung. "Fotos
// auswaehlen" und "Foto aufnehmen" enden beide in AppState.bilderSenden, und
// das schickt jedes Foto ueber anhangSenden. Geprueft wird an dem, was beim
// Kern ankommt — nicht an dem, was die Oberflaeche anzeigt. Steht dort noch
// "TestCam" oder ein Ort, waere das Versprechen gebrochen, egal wie die
// Blase aussieht.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/anhang/anhang_versand.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/kamera_foto_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Schreibt mit, was der Kern zum Senden bekommt — die Bytes, bevor die
/// bereinigte Kopie wieder geloescht wird.
class MerkKern extends FakeMessengerCore {
  final gesendet = <({String name, Uint8List bytes})>[];

  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false}) async {
    gesendet.add((name: name ?? '', bytes: await datei.readAsBytes()));
    return super.sendeAnhang(contactId, datei,
        name: name,
        groesse: groesse,
        einmal: einmal,
        weitergeleitet: weitergeleitet);
  }
}

Uint8List probe(String name) =>
    File('test/anhang/proben/$name').readAsBytesSync();

bool enthaelt(Uint8List b, String text) {
  final t = text.codeUnits;
  aussen:
  for (var i = 0; i + t.length <= b.length; i++) {
    for (var k = 0; k < t.length; k++) {
      if (b[i + k] != t[k]) continue aussen;
    }
    return true;
  }
  return false;
}

/// FF D8 und danach kein Abschnitt: ein JPEG, das sich nicht zerlegen laesst
/// (dieselbe Probe wie in sperre_zustand_test.dart).
Uint8List kaputtesJpeg() =>
    Uint8List.fromList([0xFF, 0xD8, 0x12, 0x34, ...List.filled(300, 0x55)]);

final neutral = RegExp(r'^bild-[0-9a-f]{4}\.(jpg|png|webp)$');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late MerkKern kern;
  late AppState st;
  late String an;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_fotos');
    // Die bereinigte Kopie entsteht im Zwischenspeicher (getTemporaryDirectory).
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => tmp.path);
    kern = MerkKern();
    st = AppState(kern);
    await st.boot();
    await st.identitaetAnlegen();
    an = (await kern.getContacts())
        .firstWhere((k) => k.state == ContactState.active)
        .id;
    // Fotos gehen aus einer offenen Unterhaltung hinaus. Ohne das Oeffnen
    // kennt der Verlauf nur die Vorschau aus der Chatliste.
    await st.unterhaltungOeffnen(an);
  });

  tearDown(() {
    st.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'), null);
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  ({File datei, String name, int groesse}) bild(String name, Uint8List bytes,
      {int? groesse}) {
    final f = File('${tmp.path}${Platform.pathSeparator}$name')
      ..writeAsBytesSync(bytes);
    return (datei: f, name: name, groesse: groesse ?? bytes.length);
  }

  group('Jedes Foto geht bereinigt hinaus', () {
    test('MEHRERE AUF EINMAL: KEIN ORT, KEINE KAMERA, NEUTRALE NAMEN', () async {
      final r = await st.bilderSenden(an, [
        bild('PXL_20260925_123456.jpg', probe('mit_gps.jpg')),
        bild('Screenshot_Henrik.png', probe('mit_text.png')),
        bild('IMG-WA0001.webp', probe('mit_exif.webp')),
      ]);
      expect(r.gesendet, 3);
      expect(st.letzterFehler, isNull);
      expect(kern.gesendet, hasLength(3));
      for (final g in kern.gesendet) {
        for (final spur in [
          'TestCam', 'Geheim 3000', '2026:09:25', 'Kommentar mit Ort',
          'Henrik Geheim', '52.52',
        ]) {
          expect(enthaelt(g.bytes, spur), isFalse,
              reason: '"$spur" ging mit ${g.name} hinaus');
        }
        expect(g.name, matches(neutral),
            reason: 'der Originalname (Telefon, Sekunde) ging mit');
      }
      final namen = st.verlaufVon(an).reversed.take(3).map((m) => m.text);
      expect(namen.every(neutral.hasMatch), isTrue,
          reason: 'im eigenen Verlauf steht noch ein Originalname: $namen');
    });

    test('KAMERAFOTO: DERSELBE WEG, DIESELBE BEREINIGUNG', () async {
      // So liegt eine Aufnahme von camera_android_camerax im Zwischenspeicher.
      final r = await st.bilderSenden(
          an, [bild('CAP-123456789.jpg', probe('mit_gps.jpg'))],
          unterschrift: 'Gerade eben');
      expect(r.gesendet, 1);
      final g = kern.gesendet.single;
      expect(enthaelt(g.bytes, 'TestCam'), isFalse);
      expect(enthaelt(g.bytes, 'Kommentar mit Ort'), isFalse);
      expect(g.name, matches(neutral));
    });

    test('LAESST SICH EINS NICHT BEREINIGEN UND KEINER FRAGT: KEINS GEHT', () async {
      // Ohne Oberflaeche gibt es keine Rueckfrage — dann geht das Foto nicht
      // hinaus, und die folgenden auch nicht (es ist ein Fehler, kein Nein).
      final r = await st.bilderSenden(an, [
        bild('kaputt.jpg', kaputtesJpeg()),
        bild('gut.jpg', probe('mit_gps.jpg')),
      ], unterschrift: 'Hallo');
      expect(r.gesendet, 0);
      expect(r.unterschriftGesendet, isFalse);
      expect(kern.gesendet, isEmpty, reason: 'still mit Metadaten verschickt');
      expect(st.letzterFehler, 'metaNichtEntfernt');
    });

    test('EIN NEIN BEI DER RUECKFRAGE LAESST NUR DIESES EINE WEG', () async {
      final gruende = <String>[];
      st.frageOhneBereinigung = (g) async {
        gruende.add(g);
        return false;
      };
      final r = await st.bilderSenden(an, [
        bild('kaputt.jpg', kaputtesJpeg()),
        bild('gut.jpg', probe('mit_gps.jpg')),
      ], unterschrift: 'Nur das gute');
      expect(gruende, ['metaFehler']);
      expect(r.gesendet, 1);
      expect(kern.gesendet.single.name, matches(neutral));
      expect(enthaelt(kern.gesendet.single.bytes, 'TestCam'), isFalse);
      expect(r.unterschriftGesendet, isTrue);
      expect(st.letzterFehler, isNull, reason: 'ein Nein ist kein Fehler');
    });
  });

  group('Die Bildunterschrift', () {
    test('KOMMT ALS EIGENE NACHRICHT DIREKT NACH DEN FOTOS', () async {
      await st.unterhaltungOeffnen(an);
      final vorher = st.verlaufVon(an).length;
      final r = await st.bilderSenden(an, [
        bild('a.jpg', probe('mit_gps.jpg')),
        bild('b.png', probe('mit_text.png')),
      ], unterschrift: '  Urlaub am See  ');
      expect(r, (gesendet: 2, unterschriftGesendet: true));
      final neu = st.verlaufVon(an).sublist(vorher);
      expect(neu, hasLength(3));
      expect(neu[0].kind, MessageKind.anhang);
      expect(neu[1].kind, MessageKind.anhang);
      expect(neu[2].kind, isNot(MessageKind.anhang));
      expect(neu[2].text, 'Urlaub am See');
    });

    test('OHNE UNTERSCHRIFT NUR DIE FOTOS', () async {
      await st.unterhaltungOeffnen(an);
      final vorher = st.verlaufVon(an).length;
      final r = await st.bilderSenden(an, [bild('a.jpg', probe('mit_gps.jpg'))]);
      expect(r, (gesendet: 1, unterschriftGesendet: false));
      expect(st.verlaufVon(an).length, vorher + 1);
    });

    test('OHNE GESENDETES FOTO KEINE UNTERSCHRIFT', () async {
      final vorher = st.verlaufVon(an).length;
      final r = await st.bilderSenden(an, [
        bild('riesig.jpg', probe('mit_gps.jpg'),
            groesse: AnhangVersand.hoechstGroesse + 1),
      ], unterschrift: 'Siehst du das?');
      expect(r, (gesendet: 0, unterschriftGesendet: false));
      expect(st.verlaufVon(an).length, vorher,
          reason: 'die Unterschrift stand allein im Verlauf');
      expect(st.letzterFehler, startsWith('anhangZuGross:'));
    });
  });

  group('Abbrechen und der Stand auf der Karte', () {
    test('DER KNOPF AUF DER KARTE HAELT AUCH ALLE FOLGENDEN AUF', () async {
      final vorher = st.verlaufVon(an).length;
      st.addListener(() {
        final k = st.schwebendeKennung;
        if (k != null && st.fortschritt[k] != null) st.brichAnhangAb();
      });
      final r = await st.bilderSenden(an, [
        bild('a.jpg', probe('mit_gps.jpg')),
        bild('b.png', probe('mit_text.png')),
        bild('c.webp', probe('mit_exif.webp')),
      ], unterschrift: 'Drei Bilder');
      expect(r, (gesendet: 0, unterschriftGesendet: false));
      expect(kern.gesendet, hasLength(1),
          reason: 'nach dem Abbruch gingen weitere Fotos los');
      expect(st.verlaufVon(an).length, vorher);
      expect(st.letzterFehler, isNull, reason: 'Abbrechen ist kein Fehler');
      expect(st.schwebendeKennung, isNull);
      expect(st.stapel, isNull);
    });

    test('DIE KARTE SAGT, DAS WIEVIELTE FOTO GERADE GEHT', () async {
      final gesehen = <({int nr, int zahl})>{};
      st.addListener(() {
        final s = st.stapel;
        if (s != null && st.schwebendeKennung != null) gesehen.add(s);
      });
      await st.bilderSenden(an, [
        bild('a.jpg', probe('mit_gps.jpg')),
        bild('b.png', probe('mit_text.png')),
        bild('c.webp', probe('mit_exif.webp')),
      ]);
      expect(gesehen, {(nr: 1, zahl: 3), (nr: 2, zahl: 3), (nr: 3, zahl: 3)});
      expect(st.stapel, isNull, reason: 'nach dem Senden bleibt nichts stehen');
    });

    test('BEI EINEM FOTO KEIN "1 VON 1"', () async {
      final gesehen = <({int nr, int zahl})?>[];
      st.addListener(() => gesehen.add(st.stapel));
      await st.bilderSenden(an, [bild('a.jpg', probe('mit_gps.jpg'))]);
      expect(gesehen.whereType<({int nr, int zahl})>(), isEmpty);
    });
  });

  group('Wie ein Anhang ausging', () {
    test('gesendet, zu gross, abgelehnt', () async {
      expect(await st.anhangSenden(an, bild('a.jpg', probe('mit_gps.jpg')).datei),
          AnhangAusgang.gesendet);
      expect(
          await st.anhangSenden(an, bild('b.jpg', probe('mit_gps.jpg')).datei,
              groesse: AnhangVersand.hoechstGroesse + 1),
          AnhangAusgang.fehler);
      st.frageOhneBereinigung = (_) async => false;
      expect(await st.anhangSenden(an, bild('c.jpg', kaputtesJpeg()).datei),
          AnhangAusgang.abgelehnt);
    });

    test('die Grenze vor dem Senden ist dieselbe wie beim Senden', () {
      expect(AppState.anhangHoechstGroesse, AnhangVersand.hoechstGroesse);
      expect(AppState.passtInsLager(AnhangVersand.hoechstGroesse), isTrue);
      expect(AppState.passtInsLager(AnhangVersand.hoechstGroesse + 1), isFalse);
    });
  });

  group('Kamera', () {
    test('NUR IN DER ANDROID-APP UND AUF DEM IPHONE', () {
      for (final pl in TargetPlatform.values) {
        expect(kameraFotoMoeglich(imBrowser: false, plattform: pl),
            pl == TargetPlatform.android || pl == TargetPlatform.iOS,
            reason: pl.name);
        expect(kameraFotoMoeglich(imBrowser: true, plattform: pl), isFalse,
            reason: 'im Browser (${pl.name}) gibt es den Anhang-Weg nicht');
      }
    });

    test('LIEGENGEBLIEBENE AUFNAHMEN GEHEN WEG, ANDERES BLEIBT', () async {
      final d = Directory('${tmp.path}${Platform.pathSeparator}zwischen')
        ..createSync();
      File f(String n) =>
          File('${d.path}${Platform.pathSeparator}$n')..writeAsBytesSync([1, 2, 3]);
      final weg = [
        f('CAP123456.jpg'), f('CAP-98765.jpg'),
        // So heissen sie auf dem iPhone.
        f('CAP_0F8FAD5B-D9CB-469F-A165-70867728950E.jpg'),
      ];
      final bleibt = [
        f('CAP.jpg'), f('CAP12.png'), f('bild-ab12.jpg'), f('anhang-d0.bin'),
        f('bitdm-rein-1-bild-0001.jpg'),
      ];
      expect(await raeumeKameraResteAuf(d), 3);
      for (final x in weg) {
        expect(x.existsSync(), isFalse, reason: x.path);
      }
      for (final x in bleibt) {
        expect(x.existsSync(), isTrue, reason: x.path);
      }
    });

    test('OHNE ORDNER KEIN ABSTURZ', () async {
      expect(
          await raeumeKameraResteAuf(
              Directory('${tmp.path}${Platform.pathSeparator}gibtsnicht')),
          0);
    });
  });
}
