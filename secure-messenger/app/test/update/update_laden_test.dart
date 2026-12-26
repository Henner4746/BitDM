// update_laden_test.dart — Liste und Paket holen, gegen einen echten kleinen Server.
//
// Was hier zaehlt: was in der Anfrage steht, dass ein Abriss nichts kostet, dass nie mehr auf die
// Platte kommt als angekuendigt, und dass nichts am Tor vorbei geht.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/core/anhang/abbruch.dart';
import 'package:bitdm/core/net/netzweg.dart';
import 'package:bitdm/core/update/update_laden.dart';
import 'package:bitdm/core/update/update_liste.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/update_hilfe.dart';

void main() {
  late UpdateServer server;
  late Directory ordner;
  final paket = [for (var i = 0; i < 300000; i++) i * 7 % 251];
  late UpdateDatei soll;
  const name = 'bitdm-linux-x64-3.0.1.tar.gz';

  setUp(() async {
    server = await UpdateServer.starte();
    ordner = Directory.systemTemp.createTempSync('bitdm-update');
    soll = UpdateDatei(name: name, groesse: paket.length, sha256: sha256Von(paket));
    server.lege('3.0.1', name, paket);
  });
  tearDown(() async {
    Netzweg.proxy = null;
    await server.halt();
    ordner.deleteSync(recursive: true);
  });

  UpdateLader lader({Duration stille = const Duration(seconds: 5)}) => UpdateLader(
      basis: server.basis, stille: stille, listenFrist: const Duration(seconds: 2));
  File teil() => File('${ordner.path}/$name.teil');
  Future<File> hole({UpdateDatei? d, Abbruch? abbruch, void Function(double)? fortschritt, UpdateLader? l}) =>
      (l ?? lader()).paket(d ?? soll,
          fassung: '3.0.1', ordner: ordner, abbruch: abbruch, fortschritt: fortschritt);
  List<String> liegt() =>
      [for (final e in ordner.listSync()) e.uri.pathSegments.last]..sort();

  test('GANZ GEHOLT: gleiche Bytes, kein Rest daneben, und der Balken laeuft bis 1', () async {
    final stufen = <double>[];
    final f = await hole(fortschritt: stufen.add);
    expect(f.readAsBytesSync(), paket);
    expect(liegt(), [name]);
    expect(stufen.last, 1.0);
    expect(server.anfragen, ['GET /update/3.0.1/$name']);
  });

  test('IN DER ANFRAGE STEHT NICHTS UEBER DEN NUTZER', () async {
    server.lege('3.0.1', 'liste', [1, 2, 3]);
    await lader().liste('3.0.1');
    await hole();
    // Kein User-Agent, kein Cookie, keine Sprache, keine Kennung.
    for (final k in server.koepfe) {
      expect(k.difference({'host', 'content-length', 'connection'}), isEmpty, reason: '$k');
    }
    expect(server.anfragen, ['GET /update/3.0.1/liste', 'GET /update/3.0.1/$name']);
  });

  test('LIEGT SIE SCHON DA, wird sie geprueft und nicht noch einmal geladen', () async {
    File('${ordner.path}/$name').writeAsBytesSync(paket);
    await hole();
    expect(server.anfragen, isEmpty);
    // Liegt dort etwas anderes, gilt es nicht.
    File('${ordner.path}/$name').writeAsBytesSync([...paket]..[5] ^= 1);
    expect((await hole()).readAsBytesSync(), paket);
    expect(server.anfragen, hasLength(1));
  });

  test('ABGERISSEN UND FORTGESETZT: ab der Stelle, an der es abriss', () async {
    server.antworte = (r) async {
      server.antworte = null;
      final s = await r.response.detachSocket(writeHeaders: false);
      s.write('HTTP/1.1 200 OK\r\ncontent-length: ${paket.length}\r\n\r\n');
      s.add(paket.sublist(0, 100000));
      await s.flush();
      s.destroy();
      return true;
    };
    await expectLater(hole(), throwsA(isA<UpdateNetzfehler>()));
    final da = teil().lengthSync();
    expect(da, inInclusiveRange(1, 100000));
    expect((await hole()).readAsBytesSync(), paket);
    expect(server.bereiche.last, 'bytes=$da-');
  });

  test('DER SERVER KANN NICHT FORTSETZEN: dann eben von vorn', () async {
    server.kannFortsetzen = false;
    teil().writeAsBytesSync(paket.sublist(0, 5000));
    expect((await hole()).readAsBytesSync(), paket);
  });

  test('DER ANFANG WAR FALSCH: einmal von vorn, dann stimmt es', () async {
    teil().writeAsBytesSync(List.filled(5000, 9));
    expect((await hole()).readAsBytesSync(), paket);
    expect(server.bereiche, ['bytes=5000-', null]);
  });

  test('416 auf ein Teilstueck: es kommt weg, und beim naechsten Mal geht es', () async {
    teil().writeAsBytesSync(paket.sublist(0, 5000));
    server.antworte = (r) async {
      server.antworte = null;
      r.response.statusCode = 416;
      await r.response.close();
      return true;
    };
    await expectLater(hole(), throwsA(isA<UpdateNetzfehler>()));
    expect(teil().existsSync(), isFalse);
    expect((await hole()).readAsBytesSync(), paket);
  });

  test('EINE ANDERE DATEI, zweimal: verworfen, und nichts bleibt liegen', () async {
    server.lege('3.0.1', name, [...paket]..[1234] ^= 1);
    await expectLater(hole(), throwsA(isA<UpdateFalscheDatei>()));
    expect(liegt(), isEmpty);
    expect(server.anfragen, hasLength(2));
  });

  test('EIN BYTE ZU VIEL ODER ZU WENIG', () async {
    server.lege('3.0.1', name, [...paket, 0]);
    await expectLater(hole(), throwsA(isA<UpdateFalscheDatei>()));
    expect(liegt(), isEmpty);
    // Zu wenig sieht aus wie ein Abriss: beim naechsten Mal geht es dahinter weiter.
    server.lege('3.0.1', name, paket.sublist(0, paket.length - 1));
    await expectLater(hole(), throwsA(isA<UpdateNetzfehler>()));
  });

  test('ENDLOS VIEL OHNE ANGABE DER LAENGE: beim ersten Byte zu viel ist Schluss', () async {
    server.antworte = (r) async {
      var geschickt = 0;
      r.response.headers.chunkedTransferEncoding = true;
      try {
        while (geschickt < 50000000) {
          r.response.add(List.filled(65536, 1));
          geschickt += 65536;
          await r.response.flush();
        }
        await r.response.close();
      } on Object {
        // Die Gegenseite ging, genau darum geht es.
      }
      return true;
    };
    await expectLater(hole(), throwsA(isA<UpdateFalscheDatei>()));
    expect(liegt(), isEmpty);
    expect(server.anfragen, hasLength(2));
  });

  test('404, UMLEITUNG, SERVERFEHLER: nichts davon gilt als Paket', () async {
    await expectLater(lader().liste('3.0.2'),
        throwsA(isA<UpdateNetzfehler>().having((e) => e.fehlt, 'fehlt', isTrue)));
    for (final status in [301, 302, 307, 500, 503]) {
      server.antworte = (r) async {
        r.response
          ..statusCode = status
          ..headers.set('location', '${server.basis}/update/3.0.1/$name');
        await r.response.close();
        return true;
      };
      server.anfragen.clear();
      await expectLater(hole(), throwsA(isA<UpdateNetzfehler>().having((e) => e.fehlt, 'fehlt', isFalse)),
          reason: '$status');
      expect(server.anfragen, hasLength(1), reason: 'einer Umleitung folgt BitDM nicht');
    }
  });

  test('DER SERVER HAENGT: nach der Frist ist Schluss, nicht nie', () async {
    server.antworte = (r) => Completer<bool>().future;
    await expectLater(lader().liste('3.0.1'), throwsA(isA<UpdateNetzfehler>()));
    await expectLater(hole(l: lader(stille: const Duration(milliseconds: 300))),
        throwsA(isA<UpdateNetzfehler>()));
  });

  test('EINE RIESIGE LISTE laeuft nicht in den Speicher', () async {
    server.lege('3.0.1', 'liste', List.filled(5000000, 65));
    final zuGross = throwsA(
        isA<ListeGiltNicht>().having((e) => e.grund, 'grund', ListenGrund.unterschrift));
    await expectLater(lader().liste('3.0.1'), zuGross);
    // Und wenn der Server die Laenge nicht nennt.
    server.antworte = (r) async {
      r.response.headers.chunkedTransferEncoding = true;
      r.response.add(List.filled(updateListeHoechstens + 1, 65));
      await r.response.close();
      return true;
    };
    await expectLater(lader().liste('3.0.1'), zuGross);
  });

  test('ABBRUCH MITTENDRIN: sofort, und was da ist, bleibt fuer spaeter', () async {
    final a = Abbruch();
    server.antworte = (r) async {
      server.antworte = null;
      r.response.contentLength = paket.length;
      r.response.add(paket.sublist(0, 50000));
      await r.response.flush();
      return Completer<bool>().future; // danach kommt nichts mehr
    };
    final lauf = hole(abbruch: a, fortschritt: (_) => scheduleMicrotask(a.loeseAus));
    await expectLater(lauf.timeout(const Duration(seconds: 3)), throwsA(isA<AnhangAbgebrochen>()));
    expect((await hole()).readAsBytesSync(), paket);
  });

  test('PLATTE VOLL: eine klare Antwort', () async {
    if (!File('/dev/full').existsSync()) return markTestSkipped('ohne /dev/full');
    // Dorthin laesst sich oeffnen und nichts schreiben: ENOSPC, wie auf einer vollen Platte.
    Link(teil().path).createSync('/dev/full');
    await expectLater(hole(), throwsA(isA<UpdateKeinPlatz>()));
  });

  test('KEIN SCHREIBRECHT IM ORDNER: kein Absturz', () async {
    if (Platform.isWindows) return markTestSkipped('Rechte wie unter Linux');
    Process.runSync('chmod', ['500', ordner.path]);
    try {
      await expectLater(hole(), throwsA(isA<UpdateNetzfehler>()));
    } finally {
      Process.runSync('chmod', ['700', ordner.path]);
    }
  });

  test('EINE FASSUNG, DIE KEINE IST, wird nie zu einer Adresse', () async {
    for (final f in ['../..', '3.0.1/../../x', '3.0.1-beta', '']) {
      await expectLater(lader().liste(f), throwsA(isA<UpdateNetzfehler>()));
    }
    expect(server.anfragen, isEmpty);
  });

  test('KLARTEXT NUR IM EIGENEN NETZ', () async {
    await expectLater(UpdateLader(basis: Uri.parse('http://dateien.bitdm.net')).liste('3.0.1'),
        throwsA(isA<UpdateNetzfehler>()));
  });

  group('Ueber Tor', () {
    test('DER PROXY STEHT NICHT: es geht nichts direkt', () async {
      final zu = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      Netzweg.proxy = SocksZiel('127.0.0.1', zu.port);
      await zu.close();
      await expectLater(lader().liste('3.0.1'), throwsA(isA<UpdateNetzfehler>()));
      await expectLater(hole(), throwsA(isA<UpdateNetzfehler>()));
      expect(server.anfragen, isEmpty, reason: 'das ging am Tor vorbei');
    });

    test('STEHT ER, geht alles durch ihn, mit dem Namen statt einer Adresse', () async {
      final verlangt = <String>[];
      final socks = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(socks.close);
      socks.listen((c) {
        final puffer = <int>[];
        Socket? ziel;
        var stufe = 0;
        c.listen((d) async {
          if (ziel != null) return ziel!.add(d);
          puffer.addAll(d);
          if (stufe == 0 && puffer.length >= 3) {
            puffer.removeRange(0, 3);
            c.add([5, 0]);
            stufe = 1;
          }
          if (stufe == 1 && puffer.length >= 5 && puffer.length >= 7 + puffer[4]) {
            stufe = 2;
            verlangt.add(String.fromCharCodes(puffer.sublist(5, 5 + puffer[4])));
            ziel = await Socket.connect(InternetAddress.loopbackIPv4, server.basis.port);
            c.add([5, 0, 0, 1, 0, 0, 0, 0, 0, 0]);
            ziel!.listen(c.add, onDone: c.destroy, onError: (_) => c.destroy());
          }
        }, onDone: () => ziel?.destroy(), onError: (_) => ziel?.destroy());
      });
      Netzweg.proxy = SocksZiel('127.0.0.1', socks.port);
      final l = UpdateLader(basis: Uri.parse('http://localhost:${server.basis.port}'));
      expect((await hole(l: l)).readAsBytesSync(), paket);
      expect(verlangt, ['localhost']);
    });
  });
}
