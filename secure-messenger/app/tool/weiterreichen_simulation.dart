// weiterreichen_simulation.dart — viele Laeufe der Szenarien aus
// test/support/funkszenarien.dart, als Tabelle.
//
// Aus dem Ordner app/:
//
//   dart --packages=.dart_tool/package_config.json \
//       tool/weiterreichen_simulation.dart [laeufe] [arbeiter] [teil ...]
//
// Teile: weg, huetteweg, kette, huette, gruppe, vergleich (dieselbe Rechnung
// wie die Vorrechnung weiter.py). Ohne Angabe alle.
//
// (`dart run` ginge auch, baut aber vorher die nativen Bibliotheken der App,
// die hier niemand braucht.)

import 'dart:io';
import 'dart:isolate';

import '../test/support/funkszenarien.dart';
import '../test/support/funkwelt.dart';

typedef Lauf = Future<Ergebnis> Function(int saat);

/// Teil, Zeilenname, Rechnung.
final zeilen = <(String, String, Lauf)>[
  for (final p in [1.0, 2.0, 5.0, 10.0])
    for (final (w, wo, d) in [
      (scheibe100, 'Hand', hand),
      (zeit100, 'Hand', hand),
      (weich100, 'Hand', hand),
      (weich100, 'Tasche', tasche),
      (geduld100, 'Tasche', tasche),
      (heute60, 'Tasche', tasche),
      (lang275, 'Tasche', tasche),
      (geduld275, 'Tasche', tasche),
    ])
      (
        'weg',
        '${p.round()} je h | ${w.name}, Fremde: $wo',
        (s) => wanderweg(w, s, jeStunde: p, fremde: d)
      ),
  for (final p in [1.0, 2.0, 5.0, 10.0])
    (
      'vergleich',
      '${p.round()} je h | ${scheibe100.name}',
      (s) => wanderweg(scheibe100, s, jeStunde: p, stunden: 3)
    ),
  for (final p in [1.0, 2.0, 5.0])
    for (final w in [weich100, lang275])
      (
        'huetteweg',
        '${p.round()} je h | ${w.name}, Tasche, dazu ein Handy in der Mitte',
        (s) => wanderweg(w, s, jeStunde: p, fremde: tasche, huette: true)
      ),
  for (final (w, n) in [
    for (final n in [9, 12, 19]) (scheibe100, n),
    for (final n in [9, 12, 15, 19]) (weich100, n),
    for (final n in [3, 4, 5, 7]) (lang275, n),
  ])
    (
      'kette',
      '$n Fremde (alle ${(1000 / (n + 1)).round()} m) | ${w.name}',
      (s) => kette(w, s, fremde: n)
    ),
  for (final w in [heute60, weich100, lang275])
    for (final (rast, wo, d) in [
      (0.0, 'vorbeigehen, Tasche', tasche),
      (0.0, 'vorbeigehen, Hand', hand),
      (300.0, '5 min Rast, Tasche', tasche),
    ])
      ('huette', '$wo | ${w.name}', (s) => huette(w, s, rast: rast, leute: d)),
  for (final w in [heute60, weich100, lang275])
    for (final a in [30.0, 60.0, 120.0])
      for (final tragen in [false, true])
        (
          'gruppe',
          '${a.round()} m Abstand, ${tragen ? 'weiterreichen' : 'nur direkt'} | ${w.name}',
          (s) => gruppe(w, s, abstand: a, tragen: tragen)
        ),
];

typedef Zahlen = ({
  double? an,
  double? bestaetigt,
  bool doppelt,
  int traeger,
  int verbindungen,
  int abrisse,
  int zuLangsam
});

Future<List<Zahlen>> _rechne(int zeile, int von, int bis) async => [
      for (var s = von; s < bis; s++)
        await zeilen[zeile].$3(s + 1).then((e) => (
              an: e.an,
              bestaetigt: e.bestaetigt,
              doppelt: e.doppelt,
              traeger: e.traeger,
              verbindungen: e.verbindungen,
              abrisse: e.abrisse,
              zuLangsam: e.zuLangsam,
            )),
    ];

String _prozent(Iterable<double?> x, num minuten, int n) =>
    '${(100 * x.where((v) => v != null && v <= minuten * 60).length / n).round()} %';

/// Der Median ueber ALLE Laeufe. Kommt die Haelfte nie an, gibt es keinen.
String _median(List<double?> x) {
  final s = [for (final v in x) v ?? double.infinity]..sort();
  final m = s[s.length ~/ 2];
  if (m.isInfinite) return '–';
  return m < 120 ? '${m.round()} s' : '${(m / 60).round()} min';
}

Future<void> main(List<String> args) async {
  final laeufe = args.isEmpty ? 400 : int.parse(args[0]);
  final arbeiter = args.length < 2 ? 4 : int.parse(args[1]);
  final teile = args.skip(2).toSet();
  final arbeit = <(int, int, int)>[
    for (var z = 0; z < zeilen.length; z++)
      if (teile.isEmpty || teile.contains(zeilen[z].$1))
        for (var v = 0; v < laeufe; v += 25)
          (z, v, v + 25 > laeufe ? laeufe : v + 25),
  ];
  final ergebnis = <int, List<Zahlen>>{};
  var naechste = 0;
  await Future.wait([
    for (var i = 0; i < arbeiter; i++)
      () async {
        while (naechste < arbeit.length) {
          final (z, von, bis) = arbeit[naechste++];
          final teil = await Isolate.run(() => _rechne(z, von, bis));
          (ergebnis[z] ??= []).addAll(teil);
        }
      }(),
  ]);
  String? letzter;
  for (final z in ergebnis.keys.toList()..sort()) {
    final (teil, name, _) = zeilen[z];
    if (teil != letzter) {
      stdout.writeln('\n### $teil ($laeufe Laeufe je Zeile)\n\n'
          '| Lage | Funk | 1 min | 5 min | 15 min | 30 min | 60 min | am Ende '
          '| Mitte | bestätigt am Ende | Kopien | Verbindungen | Abrisse '
          '| zu langsam |\n'
          '|---|---|---|---|---|---|---|---|---|---|---|---|---|---|');
      letzter = teil;
    }
    final e = ergebnis[z]!, n = e.length;
    final an = [for (final x in e) x.an];
    double mittel(num Function(Zahlen) f) =>
        e.map(f).fold<double>(0, (a, b) => a + b) / n;
    if (e.any((x) => x.doppelt)) stdout.writeln('DOPPELT ANGEKOMMEN: $name');
    stdout.writeln('| $name '
        '| ${[for (final m in [1, 5, 15, 30, 60, 1e9]) _prozent(an, m, n)].join(' | ')} '
        '| ${_median(an)} '
        '| ${_prozent(e.map((x) => x.bestaetigt), 1e9, n)} '
        '| ${mittel((x) => x.traeger).toStringAsFixed(1)} '
        '| ${mittel((x) => x.verbindungen).round()} '
        '| ${mittel((x) => x.abrisse).round()} '
        '| ${mittel((x) => x.zuLangsam).toStringAsFixed(2)} |');
  }
}
