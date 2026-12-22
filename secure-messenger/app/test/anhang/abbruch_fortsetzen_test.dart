// abbruch_fortsetzen_test.dart — mitten im Stueck anhalten, und nach einem
// Funkloch dort weitermachen, wo es abriss (Nachtlauf vom 22.12.2026).
//
// Bis dahin wirkte "Abbrechen" nur ZWISCHEN zwei Stuecken. Ein Stueck fasst
// 32 MiB: jedes Foto, jede Sprachnachricht und jedes kurze Video bestand aus
// genau einem, und der Knopf tat bei ihnen nichts. Und beim Holen begann jeder
// neue Versuch wieder bei null.

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bitdm/core/anhang/anhang_empfang.dart';
import 'package:bitdm/core/anhang/anhang_versand.dart';
import 'package:bitdm/core/anhang/lager_client.dart';
import 'package:flutter_test/flutter_test.dart';

import 'anhang_weg_test.dart' show EchtesLager, MarkenRelay, dateiMit;

/// Ein Lager mit schlechter Leitung: haelt Antworten fest, reisst mitten im
/// Stueck ab, troepfelt.
class WackelLager {
  WackelLager._(this._server);
  final HttpServer _server;
  final bloecke = <String, Uint8List>{};

  /// Solange gesetzt, bekommt ein Ablegen keine Antwort.
  Completer<void>? haelt;

  /// So viele Byte kommen beim Holen an, dann ist die Leitung weg — so oft,
  /// wie [abrisse] sagt.
  int? abrissNach;
  int abrisse = 0;

  /// Pause zwischen zwei Happen beim Holen.
  Duration troepfeln = Duration.zero;

  /// Womit jede Anfrage nach einem Block begann (Range), in der Reihenfolge.
  final ab = <int>[];
  final abgelegt = Completer<void>();

  static Future<WackelLager> starte() async =>
      WackelLager._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0)).._lausche();

  Uri get basis => Uri.parse('http://127.0.0.1:${_server.port}');

  void _lausche() {
    _server.listen((a) async {
      try {
        final k = a.uri.pathSegments[1];
        if (a.uri.pathSegments.first == 'ablegen') {
          final bytes = <int>[];
          await for (final s in a) {
            bytes.addAll(s);
          }
          if (!abgelegt.isCompleted) abgelegt.complete();
          if (haelt != null) await haelt!.future;
          bloecke[k] = Uint8List.fromList(bytes);
          a.response.write('{"ok":true}');
          await a.response.close();
          return;
        }
        if (a.uri.pathSegments.first != 'blob') {
          await a.response.close();
          return;
        }
        final da = bloecke[k]!;
        final bereich = a.headers.value(HttpHeaders.rangeHeader);
        final von = bereich == null
            ? 0
            : int.parse(RegExp(r'bytes=(\d+)-').firstMatch(bereich)!.group(1)!);
        ab.add(von);
        if (von > 0) a.response.statusCode = 206;
        a.response.contentLength = da.length - von;
        a.response.persistentConnection = false;
        // DIE BLANKE LEITUNG: nur so laesst sie sich mitten im Koerper kappen.
        final leitung = await a.response.detachSocket();
        final reisst = abrisse > 0 ? abrissNach : null;
        if (reisst != null) abrisse--;
        var raus = 0;
        const happen = 4096;
        for (var i = von; i < da.length; i += happen) {
          if (reisst != null && raus >= reisst) {
            leitung.destroy();
            return;
          }
          final teil = Uint8List.sublistView(da, i, min(i + happen, da.length));
          leitung.add(teil);
          await leitung.flush();
          raus += teil.length;
          if (troepfeln > Duration.zero) await Future<void>.delayed(troepfeln);
        }
        await leitung.close();
      } catch (_) {
        // Der Client hat aufgelegt — genau darum geht es hier.
      }
    }, onError: (_) {});
  }

  Future<void> stoppe() => _server.close(force: true);
}

void main() {
  late Directory ordner;

  setUp(() async => ordner = await Directory.systemTemp.createTemp('bitdm-abbruch'));
  tearDown(() async {
    try {
      await ordner.delete(recursive: true);
    } catch (_) {}
  });

  File ziel(String name) => File('${ordner.path}${Platform.pathSeparator}$name');

  group('Abbrechen MITTEN im Stueck', () {
    test('BEIM SENDEN: EIN EINZIGES STUECK, UND DER KNOPF WIRKT SOFORT', () async {
      final lager = await WackelLager.starte();
      lager.haelt = Completer<void>(); // antwortet nie
      final client = LagerClient(basis: lager.basis);
      final versand = AnhangVersand(relay: MarkenRelay(), lager: client);
      final abbruch = Abbruch();

      final uhr = Stopwatch()..start();
      final fertig = versand.schicke(await dateiMit(ordner, 100000), abbruch: abbruch);
      unawaited(lager.abgelegt.future.then((_) => abbruch.loeseAus()));
      await expectLater(fertig, throwsA(isA<AnhangAbgebrochen>()));
      expect(uhr.elapsed, lessThan(const Duration(seconds: 5)),
          reason: 'der Abbruch wartete auf das Ende des Stuecks');
      expect(lager.bloecke, isEmpty);
      client.schliesse();
      await lager.stoppe();
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('BEIM HOLEN: SOFORT, UND KEINE HALBE DATEI BLEIBT LIEGEN', () async {
      final lager = await WackelLager.starte();
      final client = LagerClient(basis: lager.basis);
      final rezept = await AnhangVersand(relay: MarkenRelay(), lager: client)
          .schicke(await dateiMit(ordner, 400000));
      lager.troepfeln = const Duration(milliseconds: 50); // rund 5 Sekunden

      final abbruch = Abbruch();
      final uhr = Stopwatch()..start();
      final fertig = AnhangEmpfang(lager: client).hole(rezept, ziel('halb.bin'),
          abbruch: abbruch,
          fortschritt: (s) {
            if (s.fertigeBytes > 20000) abbruch.loeseAus();
          });
      await expectLater(fertig, throwsA(isA<AnhangAbgebrochen>()));
      expect(uhr.elapsed, lessThan(const Duration(seconds: 3)));
      expect(ziel('halb.bin').existsSync(), isFalse);
      expect(ziel('halb.bin.teil').existsSync(), isFalse);

      // UND NOCH EINMAL VON VORN GEHT ES: nichts ist verbraucht.
      lager.troepfeln = Duration.zero;
      await AnhangEmpfang(lager: client).hole(rezept, ziel('ganz.bin'));
      expect(await ziel('ganz.bin').length(), 400000);
      client.schliesse();
      await lager.stoppe();
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('SCHON VORHER ABGEBROCHEN: ES GEHT GAR NICHT ERST LOS', () async {
      final lager = await EchtesLager.starte();
      final client = LagerClient(basis: lager.basis);
      final relay = MarkenRelay();
      final abbruch = Abbruch()..loeseAus();
      await expectLater(
          AnhangVersand(relay: relay, lager: client)
              .schicke(await dateiMit(ordner, 5000), abbruch: abbruch),
          throwsA(isA<AnhangAbgebrochen>()));
      expect(relay.ausgestellt, isEmpty);
      expect(lager.bloecke, isEmpty);
      client.schliesse();
      await lager.stoppe();
    });
  });

  test('NACH EINEM FUNKLOCH GEHT ES DORT WEITER, WO ES ABRISS', () async {
    final lager = await WackelLager.starte();
    final client = LagerClient(basis: lager.basis);
    final quelle = await dateiMit(ordner, 300000);
    final rezept =
        await AnhangVersand(relay: MarkenRelay(), lager: client).schicke(quelle);
    lager
      ..abrissNach = 100000
      ..abrisse = 2;

    await AnhangEmpfang(lager: client).hole(rezept, ziel('zurueck.bin'));

    expect(await ziel('zurueck.bin').readAsBytes(), await quelle.readAsBytes());
    expect(lager.ab, hasLength(3));
    expect(lager.ab[0], 0);
    expect(lager.ab[1], greaterThan(50000), reason: 'begann wieder von vorn: ${lager.ab}');
    expect(lager.ab[2], greaterThan(lager.ab[1]));
    client.schliesse();
    await lager.stoppe();
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('EIN LANGES FUNKLOCH: AUCH NACH SECHS ABRISSEN GEHT ES WEITER', () async {
    // Mit vier Versuchen war nach sieben Sekunden Schluss, und der naechste
    // Tipp holte alles von vorn (Geraetetest vom 22.12.2026).
    final lager = await WackelLager.starte();
    final client = LagerClient(basis: lager.basis);
    final quelle = await dateiMit(ordner, 300000);
    final rezept =
        await AnhangVersand(relay: MarkenRelay(), lager: client).schicke(quelle);
    lager
      ..abrissNach = 20000
      ..abrisse = 6;

    await AnhangEmpfang(lager: client, ersteGeduld: const Duration(milliseconds: 5))
        .hole(rezept, ziel('lang.bin'));

    expect(await ziel('lang.bin').readAsBytes(), await quelle.readAsBytes());
    expect(lager.ab, hasLength(7));
    client.schliesse();
    await lager.stoppe();
  }, timeout: const Timeout(Duration(seconds: 60)));
}
