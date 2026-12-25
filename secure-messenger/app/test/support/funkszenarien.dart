// funkszenarien.dart — die Lagen, in denen das Weiterreichen etwas taugen
// soll, zum Nachrechnen.
//
// `du` schickt bei Sekunde 0 EINE Nachricht an `freund`. Gefragt ist jedes Mal
// dasselbe: wann kommt sie an, wann ist sie bestaetigt, und was hat es
// gekostet?
//
// Benutzt von test/nah/funkwelt_test.dart (wenige Laeufe, feste Saat) und von
// tool/weiterreichen_simulation.dart (viele Laeufe, Tabellen).

import 'dart:math';
import 'dart:typed_data';

import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:bitdm/core/nah/rucksack.dart';
import 'package:bitdm/core/nah/weiterreichen.dart';

import 'funkwelt.dart';
import 'handyfeld.dart' show umschlag;

/// 4 km/h, wie in weiter.py.
const double gehen = 1.1;

/// Wie in weiter.py: 100 m, scharfer Rand, alles sofort.
const scheibe100 = Funkwerte(
    name: 'Scheibe 100 m, sofort', reichweite: 100, scharf: true, sofort: true);

/// Dasselbe, aber Finden, Verbinden und Uebertragen brauchen Zeit.
const zeit100 =
    Funkwerte(name: 'Scheibe 100 m, mit Zeit', reichweite: 100, scharf: true);

/// 100 m als Punkt, an dem die Verbindung abreisst, mit allen Verlusten davor.
const weich100 = Funkwerte(name: '100 m, mit Verlust', reichweite: 100);

/// Was BitDM heute benutzt: normale Betriebsart, mittlere Leistung. [A] 60 m;
/// der Bericht schaetzt 30 bis 100 m im Freien, gemessen sind nur 2 m.
const heute60 = Funkwerte(name: 'BitDM heute, 60 m', reichweite: 60);

/// Bluetooth lang. [A] 275 m: gerechnet fuer S25 und S10 (messplan), andere
/// Telefone lagen gemessen bei 200 bis 475 m. Ein Haeppchen dauert [A] gut
/// doppelt so lang (125 statt 1000 kbit/s in der Luft).
const lang275 =
    Funkwerte(name: 'Bluetooth lang, 275 m', reichweite: 275, stueck: 0.12);

/// Wie [weich100] und [lang275], aber verbunden wird erst, wenn mindestens die
/// Haelfte der Pakete durchkommt. Eine Regel, die es noch nicht gibt.
const geduld100 = Funkwerte(
    name: '100 m, erst bei gutem Empfang', reichweite: 100, abEmpfang: 0.5);
const geduld275 = Funkwerte(
    name: 'lang 275 m, erst bei gutem Empfang',
    reichweite: 275,
    stueck: 0.12,
    abEmpfang: 0.5);

class Ergebnis {
  Ergebnis(Funkwelt welt, Geraet du, Geraet freund, this.dauer)
      : an = freund.angekommen.firstOrNull,
        doppelt = freund.angekommen.length > 1,
        bestaetigt = du.bestaetigt.firstOrNull,
        traeger = welt.geraete.skip(2).where((g) => g.hatteEins).length,
        verbindungen = welt.geraete.map((g) => g.verbindungen).reduce(max),
        abrisse = welt.abrisse,
        zuLangsam = welt.zuLangsam;

  final double? an;
  final double? bestaetigt;
  final bool doppelt;

  /// Wie viele Fremde eine Kopie hatten.
  final int traeger;

  /// Die meisten Verbindungen, die ein einzelnes Handy aufgebaut hat.
  final int verbindungen;
  final int abrisse;

  /// Sendungen, die vollstaendig hinausgingen und trotzdem verloren sind,
  /// weil sie laenger als 30 Sekunden brauchten.
  final int zuLangsam;
  final double dauer;
}

/// Zwei Leute, die sich kennen. Die Schluessel sind Wuerfe: das Geheimnis
/// braucht hier nur gleich zu sein, dass X25519 es liefert, prueft
/// leuchtfeuer_test.dart.
class _Freundschaft {
  _Freundschaft(Random r)
      : a = _wurf(r),
        b = _wurf(r),
        geheimnis = _wurf(r);
  final Uint8List a, b, geheimnis;
  static Uint8List _wurf(Random r) => umschlag(r, 32);

  List<NahKontakt> get beiDu =>
      [NahKontakt(adresse: 'freund', identitaet: b, geheimnis: geheimnis)];
  List<NahKontakt> get beimFreund =>
      [NahKontakt(adresse: 'du', identitaet: a, geheimnis: geheimnis)];
}

typedef Ort = double? Function(double t);

/// Baut die Welt aus Du, Freund und den Fremden und laesst sie laufen.
Future<Ergebnis> _spiele(
  Funkwerte werte,
  int saat, {
  required Ort du,
  required Ort freund,
  required List<(Ort, double)> Function(Random r) fremde,
  required double dauer,
  bool fremdeTragen = true,
  double duDaempfung = hand,
  double freundDaempfung = hand,
  bool aufBestaetigungWarten = true,
  Reisegrenzen grenzen = const Reisegrenzen(),
}) async {
  final welt = Funkwelt(werte, saat: saat, grenzen: grenzen);
  final r = Random(saat ^ 0x5EED);
  final f = _Freundschaft(r);
  final d = await welt.dazu('du', du,
      kontakte: f.beiDu, oeffentlich: f.a, daempfung: duDaempfung);
  final z = await welt.dazu('freund', freund,
      kontakte: f.beimFreund, oeffentlich: f.b, daempfung: freundDaempfung);
  var i = 0;
  for (final (ort, daempfung) in fremde(r)) {
    await welt.dazu('fremder${i++}', ort,
        daempfung: daempfung, fuerAndere: fremdeTragen);
  }
  final b = await d.w.sende('freund', umschlag(r), 'n');
  if (b != Reisebescheid.unterwegs) throw StateError('$b');
  await welt.laufe(dauer,
      fertig: () => aufBestaetigungWarten
          ? d.bestaetigt.isNotEmpty
          : z.angekommen.isNotEmpty);
  return Ergebnis(welt, d, z, welt.t);
}

/// Wanderer, die zufaellig von beiden Seiten kommen, wie in weiter.py:
/// [jeStunde] JE RICHTUNG, 4 km/h, 600 m vor dem Weg losgegangen.
List<(Ort, double)> _wanderer(
    Random r, double laenge, double jeStunde, double dauer, double daempfung) {
  const vorlauf = 2500 / gehen;
  return [
    for (final hin in [true, false])
      for (var n = _poisson(r, jeStunde / 3600 * (dauer + vorlauf)); n > 0; n--)
        () {
          final los = r.nextDouble() * (dauer + vorlauf) - vorlauf;
          double? ort(double t) {
            final weg = gehen * (t - los) - 600;
            if (weg < -600 || weg > laenge + 600) return null;
            return hin ? weg : laenge - weg;
          }

          return (ort, daempfung);
        }(),
  ];
}

int _poisson(Random r, double mittel) {
  var n = 0;
  for (var s = -log(1 - r.nextDouble()); s < mittel;) {
    n++;
    s += -log(1 - r.nextDouble());
  }
  return n;
}

/// 1 km Weg, Du an einem Ende, Freund am anderen, beide warten.
Future<Ergebnis> wanderweg(Funkwerte werte, int saat,
        {required double jeStunde,
        double fremde = hand,
        bool huette = false,
        double stunden = 3}) =>
    _spiele(werte, saat,
        du: (_) => 0,
        freund: (_) => 1000,
        dauer: stunden * 3600,
        fremde: (r) => [
              ..._wanderer(r, 1000, jeStunde, stunden * 3600, fremde),
              if (huette) ((_) => 500, hand),
            ]);

/// Handys, die stehen: [fremde] Stueck gleichmaessig auf dem Kilometer.
Future<Ergebnis> kette(Funkwerte werte, int saat,
        {required int fremde, double daempfung = hand}) =>
    _spiele(werte, saat,
        du: (_) => 0,
        freund: (_) => 1000,
        dauer: 1800,
        fremde: (_) => [
              for (var i = 1; i <= fremde; i++)
                ((_) => 1000 * i / (fremde + 1), daempfung),
            ]);

/// Ein altes Handy liegt in der Huette (bei 0 m). Du kommst vorbei, der Freund
/// zwei Stunden spaeter aus der Gegenrichtung, du nach fuenf Stunden wieder.
///
/// [rast]: so viele Sekunden bleibt jeder an der Huette stehen.
Future<Ergebnis> huette(Funkwerte werte, int saat,
    {double rast = 0, double leute = tasche}) {
  Ort vorbei(double um, bool hin) => (t) {
        final s = t - um;
        final weg = s <= 0
            ? gehen * s
            : s <= rast
                ? 0.0
                : gehen * (s - rast);
        if (weg.abs() > 1500) return null;
        return hin ? weg : -weg;
      };
  final duHin = vorbei(1500, true), duZurueck = vorbei(5 * 3600, false);
  return _spiele(werte, saat,
      du: (t) => duHin(t) ?? duZurueck(t),
      freund: vorbei(2 * 3600, false),
      duDaempfung: leute,
      freundDaempfung: leute,
      dauer: 5.5 * 3600 + rast,
      fremde: (_) => [((_) => 0, hand)]);
}

/// Vier Leute wandern in dieselbe Richtung, Du vorn, der Freund hinten. Die
/// Abstaende schwanken: mal rueckt die Gruppe zusammen, mal zieht sie sich
/// auseinander.
///
/// [abstand]: Meter zwischen zwei Nachbarn im Mittel. [tragen]: ob die zwei in
/// der Mitte weiterreichen; aus heisst, es zaehlt nur die direkte Begegnung.
Future<Ergebnis> gruppe(Funkwerte werte, int saat,
    {required double abstand, bool tragen = true, double daempfung = tasche}) {
  const dauer = 1800.0;
  final r = Random(saat ^ 0x6709);
  // Je Person eine traege Zufallsbewegung um ihren Platz, alle 10 s ein Wert.
  // [A] Schwankung halb so gross wie der Abstand, Traegheit fuenf Minuten.
  List<double> schwanken() {
    var x = _normal(r);
    const halten = 1 - 10 / 300;
    return [
      for (var i = 0; i <= dauer ~/ 10 + 1; i++)
        (x = x * halten + _normal(r) * sqrt(1 - halten * halten)) * abstand / 2,
    ];
  }

  Ort person(int platz) {
    final s = schwanken();
    return (t) => gehen * t - platz * abstand + s[min(t ~/ 10, s.length - 1)];
  }

  final orte = [for (var i = 0; i < 4; i++) person(i)];
  return _spiele(werte, saat,
      du: orte[0],
      freund: orte[3],
      duDaempfung: daempfung,
      freundDaempfung: daempfung,
      fremdeTragen: tragen,
      dauer: dauer,
      fremde: (_) => [(orte[1], daempfung), (orte[2], daempfung)]);
}

double _normal(Random r) =>
    sqrt(-2 * log(1 - r.nextDouble())) * cos(2 * pi * r.nextDouble());
