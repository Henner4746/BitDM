// sprach_spieler_test.dart — anhalten, weiter, Stand und Tempo einer
// Sprachnachricht (lib/core/sprach_spieler.dart). Der Kanal ist nachgebildet;
// was MediaPlayer daraus macht, prueft ein Geraet.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/core/sprach_spieler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const kanal = MethodChannel('bitdm/sprache');
  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<String> rufe;
  Map<String, Object?>? stand;
  late bool spielt;
  late int gefragt;
  Completer<void>? bereitet;

  /// Wie SprachKanal.kt: das Tempo bleibt gemerkt, auch ueber das Ende hinaus.
  late double nativesTempo;
  late SprachSpieler s;
  final datei = File('ton.m4a');

  setUp(() {
    rufe = [];
    stand = {'ms': 5000, 'dauer': 20000};
    spielt = true;
    gefragt = 0;
    bereitet = null;
    nativesTempo = 1;
    s = SprachSpieler();
    bote().setMockMethodCallHandler(kanal, (c) async {
      if (c.method == 'stand') {
        gefragt++;
        return stand;
      }
      if (c.method == 'tempo') nativesTempo = (c.arguments as Map)['wert'] as double;
      rufe.add(c.method == 'tempo' ? 'tempo ${(c.arguments as Map)['wert']}' : c.method);
      if (c.method == 'spiele') await bereitet?.future;
      return c.method == 'spiele' ? spielt : null;
    });
  });
  tearDown(() {
    s.dispose();
    bote().setMockMethodCallHandler(kanal, null);
  });

  test('STAND UND DAUER KOMMEN AN, ANHALTEN UND WEITER AUCH', () async {
    expect(await s.spiele('a', datei), isTrue);
    expect(s.istDran('a'), isTrue);
    expect(s.stand, const Duration(seconds: 5));
    expect(s.dauer, const Duration(seconds: 20));
    expect(s.anteil, 0.25);

    await s.pauseOderWeiter();
    expect(s.pausiert, isTrue);
    await s.pauseOderWeiter();
    expect(s.pausiert, isFalse);
    expect(rufe, ['spiele', 'pause', 'weiter']);
  });

  test('ZU ENDE: DER KNOPF WIRD WIEDER EIN ABSPIELKNOPF', () async {
    await s.spiele('a', datei);
    stand = null;
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(s.istDran('a'), isFalse);
  });

  test('EINE ZWEITE HAELT DIE ERSTE AN', () async {
    await s.spiele('a', datei);
    await s.spiele('b', datei);
    expect(s.istDran('a'), isFalse);
    expect(s.istDran('b'), isTrue);
    expect(rufe, ['spiele', 'halt', 'spiele']);
  });

  test('TEMPO: 1, 1,5, 2 UND WIEDER 1 — UND ES GILT FUER DIE NAECHSTE', () async {
    await s.spiele('a', datei);
    await s.naechstesTempo();
    expect(s.tempo, 1.5);
    await s.naechstesTempo();
    expect(s.tempo, 2);
    await s.spiele('b', datei);
    expect(rufe, ['spiele', 'tempo 1.5', 'tempo 2.0', 'halt', 'spiele', 'tempo 2.0']);
    await s.naechstesTempo();
    expect(s.tempo, 1);
  });

  test('NACH DEM ENDE UMGESCHALTET: DIE NAECHSTE LAEUFT SO, WIE ES DASTEHT', () async {
    await s.spiele('a', datei);
    await s.naechstesTempo();
    await s.naechstesTempo();
    await s.halt();
    await s.naechstesTempo();
    expect(s.tempo, 1);
    await s.spiele('b', datei);
    expect(nativesTempo, 1, reason: 'es stand 1x da, und sie lief doppelt so schnell');
  });

  test('DOPPELT GETIPPT: EIN START, UND DANACH FRAGT NIEMAND MEHR NACH', () async {
    expect(await Future.wait([s.spiele('a', datei), s.spiele('a', datei)]), [true, true]);
    expect(rufe, ['spiele']);
    await s.halt();
    final bisher = gefragt;
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(gefragt, bisher, reason: 'ein Zeitgeber lief weiter, fuer immer');
  });

  test('ZWEI VERSCHIEDENE FAST ZUGLEICH: DIE ZWEITE GILT, OHNE FEHLER', () async {
    expect(await Future.wait([s.spiele('a', datei), s.spiele('b', datei)]), [true, true]);
    expect(s.istDran('b'), isTrue);
    expect(rufe.last, 'spiele');
    await s.halt();
    final bisher = gefragt;
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(gefragt, bisher);
  });

  test('GESPERRT, WAEHREND SIE ANLAEUFT: SIE LAEUFT NICHT WEITER', () async {
    bereitet = Completer<void>();
    final start = s.spiele('a', datei);
    await Future<void>.delayed(Duration.zero);
    expect(rufe, ['spiele']);
    await s.halt();
    bereitet!.complete();
    expect(await start, isFalse, reason: 'gehoert hat sie niemand');
    expect(rufe, ['spiele', 'halt']);
    expect(s.istDran('a'), isFalse);
  });

  test('KEIN SPIELER (PC, BROWSER): FALSE, NICHT "LAEUFT"', () async {
    bote().setMockMethodCallHandler(kanal, null);
    expect(await s.spiele('a', datei), isFalse);
    expect(s.istDran('a'), isFalse);
  });

  test('NICHT ABZUSPIELEN: FALSE', () async {
    spielt = false;
    expect(await s.spiele('a', datei), isFalse);
    expect(s.istDran('a'), isFalse);
  });
}
