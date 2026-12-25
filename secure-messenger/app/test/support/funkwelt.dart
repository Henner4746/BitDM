// funkwelt.dart — ein Bluetooth, das verliert, Zeit braucht und abreisst.
//
// ECHT IST HIER ALLES UEBER DEM FUNK: Weiterreichen, Rucksack, Reisepaket mit
// seiner Huelle, die Quittung, das Zerlegen in Haeppchen (stueckelung.dart) und
// die Frage, ob sich eine Verbindung lohnt, sind der Code aus lib/. GESPIELT ist
// die Strecke dazwischen: finden, verbinden, verlieren, abreissen.
//
// DIE ZEIT LAEUFT NICHT WIRKLICH. Drei Stunden Wanderweg dauern Bruchteile
// einer Sekunde; jedes Warten ist ein Termin in [Funkwelt._termine].
//
// ══════════════════════════════════════════════════ WOHER DIE ZAHLEN KOMMEN
//
// [G] gemessen, [Q] im Quelltext gelesen, [A] ANGENOMMEN. Die Annahmen
// entscheiden mit; wer echte Messwerte hat, traegt sie in [Funkwerte] ein.

import 'dart:async';
import 'dart:collection';
import 'dart:math';
import 'dart:typed_data';

import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:bitdm/core/nah/rucksack.dart';
import 'package:bitdm/core/nah/stueckelung.dart';
import 'package:bitdm/core/nah/weiterreichen.dart';

import 'handyfeld.dart' show SpeicherAblage;

/// Wie gut und wie schnell der Funk ist.
class Funkwerte {
  const Funkwerte({
    required this.name,
    required this.reichweite,
    this.scharf = false,
    this.sofort = false,
    this.stueck = 0.05,
    this.abEmpfang = 0,
  });

  final String name;

  /// Bei diesem Abstand kommt noch jedes ZEHNTE Funkpaket durch, beide Handys
  /// in der Hand, freie Sicht. Meter.
  ///
  /// JEDES ZEHNTE, WEIL DIE MESSWERTE ABRISSPUNKTE SIND. "475 m mit einem
  /// Pixel 6" heisst: dort war Schluss. Wer die Zahl als guten Empfang
  /// einsetzt, rechnet sich den Funk anderthalbmal so weit.
  final double reichweite;

  /// Eine Scheibe: innerhalb kommt alles an, ausserhalb nichts. So rechnet die
  /// Vorrechnung weiter.py.
  final bool scharf;

  /// Uebergaben kosten keine Zeit. Auch das wie in weiter.py.
  final bool sofort;

  /// Sekunden fuer ein Haeppchen von 500 Byte bei gutem Empfang. [G] 0,05:
  /// 700 Byte hin und zurueck, also vier Haeppchen, in 202 ms
  /// (docs/NAHBEREICH.md, 26.07.2026, zwei Meter Abstand).
  final double stueck;

  /// Erst verbinden, wenn so viele Funkpakete durchkommen (0 bis 1). 0 heisst:
  /// sobald man eine einzige Werbung gehoert hat. In der App waere das eine
  /// Schwelle fuer die Signalstaerke.
  final double abEmpfang;

  /// Wie schnell das Signal mit dem Abstand nachlaesst. [A] 3: zwischen freiem
  /// Raum (2) und Bodennaehe auf lange Strecke (4).
  static const double exponent = 3;

  /// Wie weich der Rand ist, in dB. [A]
  static const double schwund = 5;

  /// Wie verschieden zwei Begegnungen bei gleichem Abstand sind, in dB:
  /// Haltung, Koerper, Gelaende. [A]
  static const double streuung = 4;

  /// [Q] Alle 0,25 s eine Werbung (INTERVAL_MEDIUM), und gesucht wird in einem
  /// Viertel der Zeit (SCAN_MODE_BALANCED: 183 von 730 ms, ScanManager.java,
  /// Android 15 und 16).
  static const double werbungenJeSekunde = 4;
  static const double suchanteil = 0.25;

  /// [G] 0,48 s vom Verbinden bis zum ersten Haeppchen: 759 ms insgesamt
  /// weniger 202 ms Uebertragung und 77 ms Finden (docs/NAHBEREICH.md).
  static const double aufbau = 0.48;

  /// [G] Nach zehn Sekunden gibt Android einen Verbindungsversuch auf
  /// (Kommentar in NahfunkKanal.kt, "status=147").
  static const double verbindenHoechstens = 10;

  /// [Q] Fuenf Sekunden ohne ein einziges Paket (BTM_BLE_CONN_TIMEOUT_DEF,
  /// Android 16), dann gilt die Verbindung als
  /// abgerissen.
  static const double abrissNach = 5;

  /// Was ein verlorenes Funkpaket an Zeit kostet: der Abstand zweier
  /// Verbindungstermine. [Q] 30 bis 50 ms (BTM_BLE_CONN_INT_MIN_DEF und _MAX_DEF).
  static const double wiederholung = 0.04;

  /// Wie lange zwei Handys nach einem Fehlschlag warten. [A]
  static const double pause = 10;

  /// Eine Verbindung, die so weit weg ist, dass man sie nicht rechnen muss.
  static const double _aussichtslos = -20;
}

/// Koerper und Tasche. [G] 10 bis 20 dB (ETH Zuerich, siehe
/// zuarbeit/nur-handys-andere-apps.md); [A] hier die Mitte.
const double tasche = 15;
const double hand = 0;

class Geraet {
  Geraet._(this.name, this.w, this.ort, this.daempfung);

  final String name;
  final Weiterreichen w;

  /// Meter auf dem Weg zur Sekunde t, oder null, wenn es nicht da ist.
  final double? Function(double t) ort;
  final double daempfung;

  /// Eine Verbindung nach der anderen. [A], vorsichtig: Android kann mehrere.
  bool frei = true;

  /// Wann welche Nachricht ankam bzw. bestaetigt wurde, in Sekunden.
  final angekommen = <double>[];
  final bestaetigt = <double>[];
  int verbindungen = 0;

  /// Ob es je ein Paket gesehen hat.
  bool get hatteEins => w.rucksack.gemerkt.isNotEmpty;
}

/// Was sich zwei Handys gerade zu sagen haben.
class _Paar {
  double schatten = 0;
  double zuletztNah = -1e9;
  double fruehestens = 0;
}

class _Abriss implements Exception {
  const _Abriss();
}

class Funkwelt {
  Funkwelt(this.werte, {int saat = 1, this.grenzen = const Reisegrenzen()})
      : wuerfel = Random(saat);

  final Funkwerte werte;
  final Reisegrenzen grenzen;
  final Random wuerfel;
  final geraete = <Geraet>[];
  final _paare = <(int, int), _Paar>{};

  /// Sekunden seit dem Anfang.
  double t = 0;
  static final _anfang = DateTime.utc(2026, 12, 24, 12);
  DateTime get uhr => _anfang.add(Duration(microseconds: (t * 1e6).round()));

  int abrisse = 0;
  int pakete = 0;
  int zuLangsam = 0;

  final _termine = SplayTreeMap<(double, int), Completer<void>>((a, b) {
    final c = a.$1.compareTo(b.$1);
    return c != 0 ? c : a.$2.compareTo(b.$2);
  });
  int _nr = 0;

  Future<Geraet> dazu(
    String name,
    double? Function(double t) ort, {
    double daempfung = hand,
    bool fuerAndere = true,
    List<NahKontakt> kontakte = const [],
    Uint8List? oeffentlich,
  }) async {
    final w = Weiterreichen(
      ablage: SpeicherAblage(),
      uhr: () => uhr,
      wuerfel: Random(wuerfel.nextInt(1 << 32)),
      grenzen: grenzen,
      fuerAndere: fuerAndere,
    );
    final g = Geraet._(name, w, ort, daempfung);
    w.eingang.listen((p) {
      g.angekommen.add(t);
      w.verarbeitet(p);
    });
    w.zugestellt.listen((_) => g.bestaetigt.add(t));
    await w.starte(
        kontakte: kontakte, eigenerOeffentlicher: oeffentlich ?? Uint8List(32));
    geraete.add(g);
    return g;
  }

  /// Laesst die Zeit bis [bis] laufen, oder bis [fertig] ja sagt.
  Future<void> laufe(double bis, {bool Function()? fertig}) async {
    unawaited(_umschau(bis));
    while (_termine.isNotEmpty) {
      final erster = _termine.firstKey()!;
      if (erster.$1 > bis) break;
      final c = _termine.remove(erster)!;
      t = erster.$1;
      c.complete();
      // Einmal durch die Ereignisschleife: alles, was an diesem Termin haengt,
      // laeuft jetzt bis zu seinem naechsten Warten.
      await Future<void>.delayed(Duration.zero);
      if (fertig?.call() ?? false) break;
    }
    _termine.clear();
  }

  Future<void> _schlafe(double s) {
    if (s <= 0) return Future<void>.value();
    final c = Completer<void>();
    _termine[(t + s, _nr++)] = c;
    return c.future;
  }

  /// Jede Sekunde: wer sieht wen, und lohnt sich eine Verbindung?
  Future<void> _umschau(double bis) async {
    while (t < bis) {
      await _schlafe(1);
      final da = <(int, double)>[
        for (var i = 0; i < geraete.length; i++)
          if (geraete[i].ort(t) case final x?) (i, x),
      ];
      for (var a = 0; a < da.length; a++) {
        for (var b = a + 1; b < da.length; b++) {
          _pruefe(da[a].$1, da[b].$1, (da[a].$2 - da[b].$2).abs());
        }
      }
    }
  }

  void _pruefe(int i, int j, double abstand) {
    final a = geraete[i], b = geraete[j];
    if (abstand > werte.reichweite * 5) return;
    final paar = _paare[(i, j)] ??= _Paar();
    if (t - paar.zuletztNah > 90) {
      // Eine neue Begegnung: neue Haltung, neues Gelaende.
      paar.schatten = werte.scharf ? 0 : _glocke() * Funkwerte.streuung;
    }
    final p = _treffer(a, b, paar);
    if (p <= 0) return;
    paar.zuletztNah = t;
    if (!a.frei || !b.frei || t < paar.fruehestens) return;
    if (!a.w.lohnt(b.name) && !b.w.lohnt(a.name)) return;
    // GEFUNDEN? Je Sekunde faellt im Schnitt eine Werbung ins Suchfenster.
    final gehoert =
        1 - pow(1 - p, Funkwerte.werbungenJeSekunde * Funkwerte.suchanteil);
    if (!werte.sofort && wuerfel.nextDouble() > gehoert) return;
    if (p < werte.abEmpfang) return;
    unawaited(_begegne(a, b, paar));
  }

  Future<void> _begegne(Geraet a, Geraet b, _Paar paar) async {
    a.frei = b.frei = false;
    a.verbindungen++;
    b.verbindungen++;
    try {
      await _verbinde(a, b, paar);
      for (final (x, y) in [(a, b), (b, a)]) {
        final quittungen = x.w.quittungenFuer(y.name);
        if (quittungen != null) await _trage(x, y, quittungen, paar);
        final angebot = x.w.angebot(y.name);
        if (angebot != null) await _trage(x, y, angebot, paar);
      }
      a.w.abgeschlossen(b.name);
      b.w.abgeschlossen(a.name);
    } on _Abriss {
      abrisse++;
      paar.fruehestens = t + Funkwerte.pause;
    } finally {
      a.frei = b.frei = true;
    }
  }

  Future<void> _verbinde(Geraet a, Geraet b, _Paar paar) async {
    if (werte.sofort) return;
    // Jede Werbung ist eine Gelegenheit. Sie muss gehoert werden, und der Ruf
    // zurueck auch.
    for (var wartet = 0.0;; wartet += 1 / Funkwerte.werbungenJeSekunde) {
      if (wartet >= Funkwerte.verbindenHoechstens) throw const _Abriss();
      await _schlafe(1 / Funkwerte.werbungenJeSekunde);
      final p = _treffer(a, b, paar);
      if (wuerfel.nextDouble() < p * p) break;
    }
    await _funke(a, b, paar, Funkwerte.aufbau, 10);
  }

  /// Traegt eine Nachricht hinueber, Haeppchen fuer Haeppchen, und alle
  /// Antworten zurueck.
  Future<void> _trage(Geraet von, Geraet an, Uint8List roh, _Paar paar) async {
    final sammler = Sammler(uhr: () => uhr);
    Uint8List? fertig;
    for (final s in zerlege(roh,
        sendungsnummer: wuerfel.nextInt(0x10000),
        nutzlastJeStueck: 500 - Rahmen.laenge)) {
      // Drei Funkpakete je Haeppchen: zwei Haelften und die Bestaetigung.
      await _funke(von, an, paar, werte.stueck * s.length / 500, 3);
      fertig = sammler.nimm(s);
    }
    if (fertig == null) {
      // KEIN FEHLER DER ATTRAPPE: der Sammler aus lib/ wirft eine angefangene
      // Sendung nach 30 Sekunden weg. Am Rand der Reichweite dauert ein Paket
      // laenger, und dann ist jedes Haeppchen bestaetigt und das Ganze
      // trotzdem verloren. Der Sender merkt davon nichts.
      zuLangsam++;
      return;
    }
    if (roh[1] == Weiterreichen.artPaket) pakete++;
    for (final antwort in await an.w.nimm(von.name, fertig)) {
      await _trage(an, von, antwort, paar);
    }
  }

  /// Bringt [zahl] Funkpakete durch, die bei gutem Empfang zusammen [dauer]
  /// Sekunden brauchen. Verlorenes wird wiederholt; reisst ab, wenn zu lange
  /// keines ankommt.
  Future<void> _funke(
      Geraet a, Geraet b, _Paar paar, double dauer, int zahl) async {
    if (werte.sofort) return;
    final je = dauer / zahl;
    var summe = 0.0;
    for (var i = 0; i < zahl; i++) {
      final p = _treffer(a, b, paar);
      final u = 1 - wuerfel.nextDouble();
      final verloren = p >= 1
          ? 0.0
          : p <= 0
              ? double.infinity
              : (log(u) / log(1 - p)).floorToDouble();
      if (verloren * Funkwerte.wiederholung >= Funkwerte.abrissNach) {
        await _schlafe(summe + Funkwerte.abrissNach);
        throw const _Abriss();
      }
      summe += verloren * Funkwerte.wiederholung + je;
    }
    await _schlafe(summe);
  }

  /// Die Aussicht eines einzelnen Funkpakets, jetzt, an diesen Orten.
  double _treffer(Geraet a, Geraet b, _Paar paar) {
    final xa = a.ort(t), xb = b.ort(t);
    if (xa == null || xb == null) return 0;
    return aussicht((xa - xb).abs(),
        daempfung: a.daempfung + b.daempfung, schatten: paar.schatten);
  }

  double aussicht(double abstand, {double daempfung = 0, double schatten = 0}) {
    if (werte.scharf) return abstand <= werte.reichweite ? 1 : 0;
    final reserve = 10 *
            Funkwerte.exponent *
            log(werte.reichweite / max(abstand, 1)) /
            ln10 -
        daempfung +
        schatten;
    if (reserve < Funkwerte._aussichtslos) return 0;
    return 1 / (1 + 9 * exp(-1.7 * reserve / Funkwerte.schwund));
  }

  double _glocke() {
    final u = 1 - wuerfel.nextDouble(), v = wuerfel.nextDouble();
    return sqrt(-2 * log(u)) * cos(2 * pi * v);
  }
}
