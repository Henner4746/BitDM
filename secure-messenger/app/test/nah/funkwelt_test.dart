// funkwelt_test.dart — Weiterreichen ueber einen Funk, der verliert, Zeit
// braucht und abreisst.
//
// WENIGE LAEUFE MIT FESTER SAAT. Hier steht, was gelten MUSS; wie oft und wie
// schnell etwas ankommt, rechnet tool/weiterreichen_simulation.dart mit
// Hunderten von Laeufen, und die Ergebnisse stehen in docs/WEITERREICHEN.md.
//
// WAS HIER GRUEN IST, IST GERECHNET, NICHT GEMESSEN. Kein echtes Handy war
// beteiligt.

import 'dart:math';
import 'dart:typed_data';

import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/funkszenarien.dart';
import '../support/funkwelt.dart';
import '../support/handyfeld.dart' show umschlag;

Future<List<Ergebnis>> laeufe(int n, Future<Ergebnis> Function(int) f) async =>
    [for (var s = 1; s <= n; s++) await f(s)];

int angekommen(List<Ergebnis> e, [double binnen = double.infinity]) =>
    e.where((x) => x.an != null && x.an! <= binnen).length;

int bestaetigt(List<Ergebnis> e) =>
    e.where((x) => x.bestaetigt != null).length;

void main() {
  group('Die Attrappe selbst', () {
    test('je weiter, desto schlechter; am Rand kommt noch jedes zehnte an', () {
      final w = Funkwelt(weich100);
      expect(w.aussicht(100), closeTo(0.1, 0.001));
      expect(w.aussicht(10), greaterThan(0.99));
      var vorher = 1.0;
      for (var m = 5.0; m < 400; m += 5) {
        final p = w.aussicht(m);
        expect(p, lessThanOrEqualTo(vorher));
        vorher = p;
      }
      expect(w.aussicht(300), lessThan(0.01));
    });

    test('eine Tasche kostet zwei Drittel der Reichweite, zwei neun Zehntel',
        () {
      final w = Funkwelt(weich100);
      expect(w.aussicht(100 * 0.316, daempfung: tasche), closeTo(0.1, 0.01));
      expect(w.aussicht(100 * 0.1, daempfung: 2 * tasche), closeTo(0.1, 0.01));
    });

    /// Zwei Handys, eine Nachricht vom ersten an das zweite.
    Future<(Funkwelt, Geraet, Geraet)> zwei(Funkwerte werte,
        double? Function(double) a, double? Function(double) b) async {
      final r = Random(4);
      final ka = umschlag(r, 32), kb = umschlag(r, 32), g = umschlag(r, 32);
      final w = Funkwelt(werte, saat: 9);
      final x = await w.dazu('a', a,
          oeffentlich: ka,
          kontakte: [NahKontakt(adresse: 'b', identitaet: kb, geheimnis: g)]);
      final y = await w.dazu('b', b,
          oeffentlich: kb,
          kontakte: [NahKontakt(adresse: 'a', identitaet: ka, geheimnis: g)]);
      await x.w.sende('b', Uint8List(364), 'n');
      return (w, x, y);
    }

    test('nah beieinander: in wenigen Sekunden drueben, dann Ruhe', () async {
      final (w, a, b) = await zwei(weich100, (_) => 0, (_) => 2);
      await w.laufe(3600);
      expect(b.angekommen.single, inInclusiveRange(1, 10));
      expect(a.bestaetigt.single, inInclusiveRange(10, 90));
      expect(a.verbindungen, 2,
          reason: 'einmal das Paket, einmal die Bestaetigung, sonst nichts');
      expect(w.abrisse, 0);
    });

    test('wer aus der Reichweite laeuft, verliert die Verbindung', () async {
      // Ein langsamer Funk, damit das Weglaufen mitten in das Paket faellt.
      const langsam = Funkwerte(name: 'langsam', reichweite: 100, stueck: 2);
      final (w, _, b) = await zwei(
          langsam, (_) => 0, (t) => t < 10 ? 5 : 5 + (t - 10) * 100);
      await w.laufe(600);
      expect(w.abrisse, greaterThan(0));
      expect(b.angekommen, isEmpty);
    });

    test('ausser Reichweite passiert gar nichts', () async {
      final (w, a, b) = await zwei(weich100, (_) => 0, (_) => 600);
      await w.laufe(3600);
      expect(a.verbindungen, 0);
      expect(b.angekommen, isEmpty);
    });
  });

  test('WANDERWEG: die Zahlen passen zur Vorrechnung weiter.py', () async {
    // weiter.py, 100 m, 5 Leute je Stunde und Richtung: 80 % in 30 Minuten,
    // 99 % in 60. Bei 60 Laeufen sind 15 Punkte Abweichung Zufall.
    final e = await laeufe(60, (s) => wanderweg(scheibe100, s, jeStunde: 5));
    expect(angekommen(e, 1800) / 60, closeTo(0.80, 0.15));
    expect(angekommen(e, 3600) / 60, greaterThan(0.9));
  });

  test('WANDERWEG: mit Verlust und Handy in der Tasche kommt es auch an',
      () async {
    final e = await laeufe(
        20, (s) => wanderweg(weich100, s, jeStunde: 10, fremde: tasche));
    expect(angekommen(e), 20);
    expect(e.where((x) => x.doppelt), isEmpty);
  });

  test('STEHENDE KETTE: alle 50 m ein Handy traegt einen Kilometer weit, '
      'und die Bestaetigung kommt zurueck', () async {
    final e = await laeufe(10, (s) => kette(weich100, s, fremde: 19));
    expect(angekommen(e), 10);
    expect(bestaetigt(e), greaterThanOrEqualTo(9));
    expect(e.where((x) => x.doppelt), isEmpty);
  });

  test('HUETTE: ein liegendes Handy ueberbrueckt zwei Stunden, auch im '
      'Vorbeigehen', () async {
    for (final w in [heute60, weich100, lang275]) {
      final e = await laeufe(10, (s) => huette(w, s, leute: tasche));
      expect(angekommen(e), 10, reason: w.name);
      expect(e.every((x) => x.an! > 3600), isTrue,
          reason: 'vorher ist der Freund nicht da');
      expect(e.where((x) => x.doppelt), isEmpty);
    }
    // Gerechnet wird viel: allein auf dem Linode 27 s, neben anderen Laeufen mehr als die
    // ueblichen 30.
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('GRUPPE VON VIER: weiterreichen hilft gegen nur direkt', () async {
    final mit = await laeufe(20, (s) => gruppe(lang275, s, abstand: 60));
    final ohne =
        await laeufe(20, (s) => gruppe(lang275, s, abstand: 60, tragen: false));
    expect(angekommen(mit), greaterThan(angekommen(ohne) + 5));
  });
}
