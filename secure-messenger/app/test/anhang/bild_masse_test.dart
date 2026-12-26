// bild_masse_test.dart — BitDM kennt die Masse eines Bildes, bevor es
// entpackt wird, und entpackt nichts, was dafuer zu gross ist.

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:bitdm/core/anhang/bild_masse.dart';
import 'package:bitdm/core/qr_aus_bild.dart';
import 'package:bitdm/oberflaeche/geprueftes_bild.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/grosses_png.dart';

/// Eine Datei mit [kopf] vorn und Nullen dahinter, die mitzaehlt, wie viel
/// jemand von ihr will.
class _ZaehlDatei extends Fake implements File {
  _ZaehlDatei(this.kopf, this.laenge);
  final Uint8List kopf;
  final int laenge;
  int gelesen = 0;

  @override
  String get path => '/gross.jpg';
  @override
  Future<int> length() async => laenge;
  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    var fehlt = (end ?? laenge) - (start ?? 0);
    gelesen += fehlt;
    yield kopf;
    fehlt -= kopf.length;
    while (fehlt > 0) {
      final n = fehlt < 1 << 20 ? fehlt : 1 << 20;
      yield Uint8List(n);
      fehlt -= n;
    }
  }

  @override
  Future<Uint8List> readAsBytes() async {
    gelesen += laenge;
    return kopf;
  }
}

Uint8List b(List<int> l) => Uint8List.fromList(l);
List<int> be16(int n) => [n >> 8 & 255, n & 255];
List<int> be32(int n) => [n >> 24 & 255, n >> 16 & 255, n >> 8 & 255, n & 255];
List<int> le16(int n) => be16(n).reversed.toList();
List<int> le24(int n) => [n & 255, n >> 8 & 255, n >> 16 & 255];
List<int> le32(int n) => be32(n).reversed.toList();

Uint8List gif(int breite, int hoehe) =>
    b([...'GIF89a'.codeUnits, ...le16(breite), ...le16(hoehe), 0, 0, 0]);

Uint8List jpeg(int breite, int hoehe, {int sof = 0xC0, int vorweg = 100}) => b([
      0xFF, 0xD8,
      0xFF, 0xE1, ...be16(vorweg + 2), ...List.filled(vorweg, 7), //
      0xFF, sof, ...be16(17), 8, ...be16(hoehe), ...be16(breite), 3,
      ...List.filled(9, 1),
    ]);

Uint8List webp(String art, List<int> daten) => b([
      ...'RIFF'.codeUnits, ...le32(0), ...'WEBP'.codeUnits,
      ...art.codeUnits, ...le32(daten.length), ...daten, //
    ]);

List<int> kasten(String name, List<int> inhalt) =>
    [...be32(8 + inhalt.length), ...name.codeUnits, ...inhalt];
List<int> ispe(int breite, int hoehe) =>
    kasten('ispe', [0, 0, 0, 0, ...be32(breite), ...be32(hoehe)]);

Uint8List heic(List<List<int>> teile, {String marke = 'heic', int davor = 0}) => b([
      ...kasten('ftyp', [...marke.codeUnits, 0, 0, 0, 0, ...'mif1'.codeUnits]),
      if (davor > 0) ...kasten('free', List.filled(davor, 0)),
      ...kasten('meta', [
        0, 0, 0, 0,
        ...kasten('iprp', kasten('ipco', [for (final t in teile) ...t])),
      ]),
    ]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void masse(Uint8List datei, int breite, int hoehe, {required bool zeigbar}) {
    final m = BildMasse.lies(datei)!;
    expect((m.breite, m.hoehe), (breite, hoehe));
    expect(m.zeigbar, zeigbar);
  }

  group('Die Masse stehen im Kopf', () {
    test('PNG', () {
      masse(grossesPng(640, 480), 640, 480, zeigbar: true);
      masse(b([...pngAnfang, ...ihdr(30000, 30000), ...pngStueck('IDAT', [1])]),
          30000, 30000, zeigbar: false);
    });

    test('bewegt gilt eine kleinere Grenze', () {
      List<int> kopf(bool bewegt) => [
            ...pngAnfang, ...ihdr(6000, 4000),
            ...pngStueck('tEXt', List.filled(500, 65)),
            if (bewegt) ...pngStueck('acTL', List.filled(8, 0)),
            ...pngStueck('IDAT', [1]), //
          ];
      masse(b(kopf(false)), 6000, 4000, zeigbar: true);
      masse(b(kopf(true)), 6000, 4000, zeigbar: false);
      masse(gif(800, 600), 800, 600, zeigbar: true);
      masse(gif(6000, 4000), 6000, 4000, zeigbar: false);
    });

    test('JPEG', () {
      masse(jpeg(4000, 3000), 4000, 3000, zeigbar: true);
      masse(jpeg(16320, 12240), 16320, 12240, zeigbar: true);
      masse(jpeg(60000, 60000), 60000, 60000, zeigbar: false);
      masse(jpeg(16320, 12240, sof: 0xC2), 16320, 12240, zeigbar: false);
    });

    test('WebP, alle drei Arten', () {
      masse(webp('VP8X', [0, 0, 0, 0, ...le24(4000 - 1), ...le24(3000 - 1)]), 4000, 3000,
          zeigbar: true);
      masse(webp('VP8X', [2, 0, 0, 0, ...le24(16000 - 1), ...le24(70000 - 1)]), 16000, 70000,
          zeigbar: false);
      masse(webp('VP8L', [0x2F, ...le32((16000 - 1) | (15000 - 1) << 14)]), 16000, 15000,
          zeigbar: false);
      masse(webp('VP8 ', [0, 0, 0, 0x9D, 1, 0x2A, ...le16(1200), ...le16(900)]), 1200, 900,
          zeigbar: true);
    });

    test('BMP', () {
      List<int> bmp(int breite, int hoehe) =>
          [...'BM'.codeUnits, ...List.filled(12, 0), ...le32(40), ...le32(breite), ...le32(hoehe)];
      masse(b(bmp(300, 200)), 300, 200, zeigbar: true);
      masse(b(bmp(300, -200)), 300, 200, zeigbar: true);
      masse(b(bmp(40000, 40000)), 40000, 40000, zeigbar: false);
    });

    test('HEIC und AVIF: das groesste Teilbild zaehlt', () {
      masse(heic([ispe(512, 512), ispe(8064, 6048), ispe(320, 240)]), 8064, 6048,
          zeigbar: true);
      masse(heic([ispe(320, 240), ispe(30000, 30000)], marke: 'avif'), 30000, 30000,
          zeigbar: false);
    });

    test('was sich nicht erkennen laesst, ist kein Bild', () {
      expect(BildMasse.lies(b([])), isNull);
      expect(BildMasse.lies(b(List.filled(300, 9))), isNull);
      expect(BildMasse.lies(b([...pngAnfang, 0, 0])), isNull);
      expect(BildMasse.lies(b([...pngAnfang, ...ihdr(5, 5)])), isNull);
      expect(BildMasse.lies(b([0xFF, 0xD8, 0xFF])), isNull);
      expect(BildMasse.lies(b([0xFF, 0xD8, 0xFF, 0xE1, 0, 0, 0, 0])), isNull);
      expect(BildMasse.lies(heic([])), isNull, reason: 'keine Masse genannt');
      expect(BildMasse.lies(heic([ispe(9, 9)], marke: 'msf1')), isNull);
      expect(BildMasse.lies(b([...be32(3), ...'ftypheic'.codeUnits])), isNull);
    });
  });

  group('Zu gross heisst: der Decoder wird nicht gerufen', () {
    /// Wie oft entpackt wuerde, und ob der Fehlerzweig kam.
    Future<(int, bool)> lade(ImageProvider bild) async {
      var gerufen = 0;
      final schluessel = await bild.obtainKey(ImageConfiguration.empty);
      // ignore: invalid_use_of_protected_member
      final strom = bild.loadImage(schluessel, (puffer, {getTargetSize}) {
        gerufen++;
        return ui.instantiateImageCodecWithSize(puffer, getTargetSize: getTargetSize);
      });
      Object? ergebnis;
      strom.addListener(ImageStreamListener((i, _) {
        ergebnis = i;
        i.dispose();
      }, onError: (e, _) => ergebnis = e));
      for (var i = 0; i < 200 && ergebnis == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(ergebnis, isNotNull);
      return (gerufen, ergebnis is BildZuGross);
    }

    final klein = grossesPng(64, 48);
    final faelle = <String, Uint8List>{
      'PNG': grossesPng(9000, 8000),
      'GIF': gif(9000, 8000),
      'HEIC': heic([ispe(30000, 30000)]),
      'unbekannt': b(List.filled(300, 9)),
    };

    test('aus dem Speicher', () async {
      expect(await lade(GeprueftesSpeicherbild(klein)), (1, false));
      expect(await lade(fuersVollbild(GeprueftesSpeicherbild(klein))), (1, false));
      for (final f in faelle.entries) {
        expect(await lade(GeprueftesSpeicherbild(f.value)), (0, true), reason: f.key);
      }
    });

    test('aus einer Datei, auch wenn der Kopf weit hinten steht', () async {
      final ordner = Directory.systemTemp.createTempSync('bitdm_masse');
      addTearDown(() => ordner.deleteSync(recursive: true));
      final datei = File('${ordner.path}/bild');
      datei.writeAsBytesSync(klein);
      expect(await lade(GeprueftesDateibild(datei)), (1, false));
      for (final f in faelle.entries) {
        datei.writeAsBytesSync(f.value);
        expect(await lade(GeprueftesDateibild(datei)), (0, true), reason: f.key);
      }
      // Erlaubt, also geht es an den Decoder — der HEIC hier nicht kennt.
      datei.writeAsBytesSync(heic([ispe(4000, 3000)], davor: 700 * 1024));
      expect(await lade(GeprueftesDateibild(datei)), (1, false));
    });

    test('eine grosse Datei, die nur so heisst, wird nicht eingelesen', () async {
      final unbekannt = _ZaehlDatei(b([0xFF, 0xD8, 0xFF, 0]), 300 << 20);
      expect(await lade(GeprueftesDateibild(unbekannt)), (0, true));
      expect(unbekannt.gelesen, lessThan(20 << 20));

      // Ein gueltiger Kopf, dahinter Gigabytes.
      final riesig = _ZaehlDatei(jpeg(4000, 3000), 6 << 30);
      expect(await lade(GeprueftesDateibild(riesig)), (0, true));
      expect(riesig.gelesen, lessThan(20 << 20));
    });

    test('auch beim QR-Code aus einem Bild', () async {
      expect((await qrAusBildDatei(grossesPng(9000, 8000))).fehler, QrBildFehler.unlesbar);
      expect((await qrAusBildDatei(klein)).fehler, QrBildFehler.keinCode);
    });
  });
}
