// dateien_mehrere_test.dart — "Fotos auswaehlen": mehrere Dateien aus einem
// Dialog (Paket "fotos").
//
// Der Dialog selbst gehoert Android und wird hier nicht geprueft (siehe
// DateiWahl in lib/core/dateien.dart). Geprueft wird die Dart-Seite des
// Kanals: was gefragt wird, wie die Antwort gelesen wird, und dass es dort,
// wo der Kanal nur eine Datei kennt (am PC), trotzdem geht.

import 'package:bitdm/core/dateien.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Eine Dateiwahl, die nur [waehlen] kennt — wie jede Attrappe von vorher.
class NurEine extends DateiWahl {
  NurEine(this.datei);
  final GewaehlteDatei? datei;
  @override
  Future<GewaehlteDatei?> waehlen() async => datei;
  @override
  Future<void> gibFrei(String zettel) async {}
  @override
  Future<bool> oeffne(String pfad, {String? name}) async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const kanal = MethodChannel('bitdm/dateien');
  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => bote().setMockMethodCallHandler(kanal, null));

  test('MEHRERE: JEDE DATEI MIT EIGENEM ZETTEL, DAZU WAS WEGBLIEB', () async {
    final fragen = <MethodCall>[];
    bote().setMockMethodCallHandler(kanal, (c) async {
      fragen.add(c);
      return {
        'dateien': [
          {'pfad': '/proc/self/fd/7', 'name': 'PXL_1.jpg', 'groesse': 10,
            'zettel': 'd0', 'kopiert': false},
          {'pfad': '/data/cache/anhang-d1.bin', 'name': 'PXL_2.png',
            'groesse': 6000000000, 'zettel': 'd1', 'kopiert': true},
        ],
        'ausgelassen': 1,
        'zuViele': 2,
      };
    });
    final w = await Dateien.waehlenMehrere(nurBilder: true, hoechstens: 3);
    expect(fragen.single.method, 'waehlenMehrere');
    expect(fragen.single.arguments, {'nurBilder': true, 'hoechstens': 3});
    expect(w!.dateien.map((d) => d.zettel), ['d0', 'd1']);
    expect(w.dateien.map((d) => d.name), ['PXL_1.jpg', 'PXL_2.png']);
    expect(w.dateien[0].kopiert, isFalse);
    expect(w.dateien[1].kopiert, isTrue);
    expect(w.dateien[1].groesse, 6000000000,
        reason: 'ueber 2 GiB darf die Zahl nicht umbrechen');
    expect(w.ausgelassen, 1);
    expect(w.zuViele, 2);
  });

  test('ABGEBROCHEN: NULL', () async {
    bote().setMockMethodCallHandler(kanal, (_) async => null);
    expect(await Dateien.waehlenMehrere(nurBilder: true), isNull);
  });

  test('AM PC OHNE MEHRFACHAUSWAHL: EINE DATEI WIE BISHER', () async {
    // datei_kanal.cpp/.cc antworten auf 'waehlenMehrere' mit "nicht
    // umgesetzt" — das kommt als MissingPluginException an.
    final methoden = <String>[];
    bote().setMockMethodCallHandler(kanal, (c) async {
      methoden.add(c.method);
      if (c.method == 'waehlenMehrere') throw MissingPluginException();
      return {'pfad': r'C:\Bilder\a.jpg', 'name': 'a.jpg', 'groesse': 5,
        'zettel': '', 'kopiert': false};
    });
    final w = await Dateien.waehlenMehrere(nurBilder: true);
    expect(methoden, ['waehlenMehrere', 'waehlen']);
    expect(w!.dateien.single.name, 'a.jpg');
    expect(w.ausgelassen, 0);
    expect(w.zuViele, 0);
  });

  test('AM PC ABGEBROCHEN: NULL', () async {
    bote().setMockMethodCallHandler(kanal, (c) async {
      if (c.method == 'waehlenMehrere') throw MissingPluginException();
      return null;
    });
    expect(await Dateien.waehlenMehrere(), isNull);
  });

  test('EIN FEHLER DES KANALS IST KEIN ABSTURZ', () async {
    bote().setMockMethodCallHandler(kanal, (_) async {
      throw PlatformException(code: 'laeuft');
    });
    expect(await Dateien.waehlenMehrere(), isNull);
  });

  test('SYSTEMDATEIWAHL FRAGT DEN KANAL NACH MEHREREN', () async {
    final methoden = <String>[];
    bote().setMockMethodCallHandler(kanal, (c) async {
      methoden.add(c.method);
      return null;
    });
    await const SystemDateiWahl(imBrowser: false)
        .waehlenMehrere(nurBilder: true, hoechstens: 30);
    expect(methoden, ['waehlenMehrere']);
  });

  test('EINE DATEIWAHL OHNE MEHRFACHAUSWAHL GIBT EINE', () async {
    const eine = GewaehlteDatei(
        pfad: '/x/a.jpg', name: 'a.jpg', groesse: 3, zettel: 'z', kopiert: false);
    final w = await NurEine(eine).waehlenMehrere(nurBilder: true);
    expect(w!.dateien.single.zettel, 'z');
    expect(await NurEine(null).waehlenMehrere(), isNull);
  });
}
