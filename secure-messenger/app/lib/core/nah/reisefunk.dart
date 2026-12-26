// reisefunk.dart — bringt das Weiterreichen auf den Funk.
//
// weiterreichen.dart weiss, WAS sich zwei Handys zu sagen haben, funk.dart
// traegt Bytes. Diese Datei entscheidet, WEN man anruft, WANN, und wann alles
// gesagt ist. Sie laeuft nur, wenn "Fuer andere weiterreichen" an ist.
//
// ═══════════════════════════════════════════════════ WIE EINE BEGEGNUNG LAEUFT
//
//   A sieht B wirbt, der Empfang ist gut, und es lohnt sich
//     A verbindet sich und abonniert B's Postfach
//     A: GRUSS, dann Quittungen und Angebot
//     B: nach dem Gruss dasselbe von seiner Seite
//     Wunsch, Paket, Quittung gehen hin und her
//   Ruhe: A legt auf
//
// HOECHSTENS EINE BEGEGNUNG, DIE WIR AUFBAUEN, UND EINE JE HANDY. Ruft uns
// jemand an, waehrend wir ihn anrufen wollten, lassen wir es: ueber seine
// Verbindung geht alles genauso.
//
// ══════════════════════════════════════════════════════════════ WOZU DER GRUSS
//
// Android zeigt ein Handy unter zwei Adressen: unter der einen wirbt es, von
// der anderen ruft es an. Fuer den Angerufenen waeren das zwei Fremde. Er boete
// demselben Handy alles zweimal an, und eine Bestaetigung, die er spaeter
// bekommt, koennte er niemandem mehr bringen: die Adresse, von der das Paket
// kam, wirbt nirgends.
//
// Der Gruss nennt ein Leuchtfeuer, das der Anrufer in diesem Augenblick
// ohnehin aussendet. Der Angerufene findet es unter dem, was er gerade sieht,
// und weiss: das ist der da drueben. Neues verraet das niemandem, der beide
// Adressen hoert, denn der Anruf kam vom selben Geraet aus derselben Richtung.

import 'dart:async';
import 'dart:typed_data';

import 'funk.dart';
import 'leuchtfeuer.dart' show leuchtfeuerLaenge;
import 'weiterreichen.dart';

/// Zeiten und Schwellen. VORSCHLAEGE, keine Messwerte.
class Reisetakt {
  const Reisetakt({
    this.abSignal = -88,
    this.sichtungen = 2,
    this.sichtFrist = const Duration(seconds: 10),
    this.ruhe = const Duration(milliseconds: 1500),
    this.hoechstens = const Duration(seconds: 60),
    this.pause = const Duration(seconds: 10),
    this.pauseMax = const Duration(minutes: 5),
    this.pauseOhne = const Duration(minutes: 15),
  });

  /// Erst ab dieser Signalstaerke anrufen (dBm). Am Rand der Reichweite
  /// kommen vor allem Abrisse heraus: in der Rechnung 96 je Nachricht ohne
  /// Schwelle, keiner mit, und angekommen ist gleich viel
  /// (docs/WEITERREICHEN.md).
  final int abSignal;

  /// Und erst, wenn man es so oft innerhalb von [sichtFrist] gehoert hat.
  final int sichtungen;
  final Duration sichtFrist;

  /// So lange muss Stille sein, bis wir auflegen.
  final Duration ruhe;

  /// Und spaetestens dann.
  final Duration hoechstens;

  /// Nach einem Fehlschlag; verdoppelt sich je Fehlschlag bis [pauseMax].
  final Duration pause;
  final Duration pauseMax;

  /// So lange lassen wir jemanden in Ruhe, der das Weiterreichen aus hat. Danach
  /// hat er meistens ohnehin eine neue Funkadresse.
  final Duration pauseOhne;
}

class _Sicht {
  final gehoert = <DateTime>[];
  int rssi = -127;
  Set<String> leuchtfeuer = const {};
  DateTime fruehestens = DateTime.fromMillisecondsSinceEpoch(0);
  int fehlschlaege = 0;
}

/// Eine stehende Verbindung mit einem Fremden.
class _Gespraech {
  _Gespraech(this.adresse, {required this.vonUns});

  /// Die Adresse DIESER Verbindung.
  final String adresse;
  final bool vonUns;

  /// Unter welchem Namen ihn der Kern kennt: seine Werbeadresse, soweit wir
  /// sie wissen.
  late String name = adresse;
  bool geboten = false;
  bool gescheitert = false;
  int offen = 0;
  DateTime zuletzt = DateTime.now();
}

class Reisefunk {
  Reisefunk({
    required Nahfunk funk,
    required this.kern,
    required Uint8List? Function() gruss,
    this.takt = const Reisetakt(),
    void Function(String)? panne,
  })  : _funk = funk, // ignore: prefer_initializing_formals
        _gruss = gruss, // ignore: prefer_initializing_formals
        _panne = panne ?? ((_) {});

  final Nahfunk _funk;
  final Weiterreichen kern;

  /// Ein Leuchtfeuer, das wir gerade aussenden.
  final Uint8List? Function() _gruss;
  final Reisetakt takt;
  final void Function(String) _panne;

  /// Die fuenfte Art neben den vieren in weiterreichen.dart. Der Kern sieht sie
  /// nie.
  static const int artGruss = 5;

  static const int _sichtMax = 64;

  final _sichten = <String, _Sicht>{};
  final _gespraeche = <String, _Gespraech>{};
  bool _rufeAn = false;
  bool _laeuft = false;
  StreamSubscription<String>? _abo;
  StreamSubscription<String>? _zu;

  /// Ob gerade jemand am Apparat ist. Fuer Tests.
  bool get beschaeftigt => _rufeAn || _gespraeche.isNotEmpty;

  void starte() {
    _laeuft = true;
    _abo ??= _funk.abonniert.listen(_angerufen);
    _zu ??= _funk.verbindungZu.listen(_aufgelegt);
  }

  /// Hoert SOFORT auf: ab hier wird nichts mehr gesagt und nichts mehr gehoert.
  /// Was gerade hinausgeht, bricht mit dem Abschalten des Funks ab.
  void halt() {
    _laeuft = false;
    unawaited(_abo?.cancel());
    _abo = null;
    unawaited(_zu?.cancel());
    _zu = null;
    _sichten.clear();
    _gespraeche.clear();
  }

  /// Ob [roh] ueberhaupt etwas fuer uns ist. Fragt nur nach der Form.
  static bool istReise(Uint8List roh) =>
      roh.length > 2 &&
      roh[0] == Weiterreichen.kennung &&
      roh[1] >= Weiterreichen.artAngebot &&
      roh[1] <= artGruss;

  /// Jede Sichtung, auch von Fremden.
  void sah(Gesehen g) {
    if (!_laeuft) return;
    final jetzt = DateTime.now();
    var s = _sichten.remove(g.geraet);
    if (s == null) {
      while (_sichten.length >= _sichtMax) {
        _sichten.remove(_sichten.keys.first);
      }
      s = _Sicht();
    }
    _sichten[g.geraet] = s
      ..rssi = g.rssi
      ..leuchtfeuer = {for (final l in g.leuchtfeuer) _hex(l)};
    s.gehoert
      ..removeWhere((t) => jetzt.difference(t) > takt.sichtFrist)
      ..add(jetzt);
    if (s.gehoert.length > 16) s.gehoert.removeAt(0);
    _vielleicht(g.geraet, s, jetzt);
  }

  void _vielleicht(String geraet, _Sicht s, DateTime jetzt) {
    if (_rufeAn ||
        s.rssi < takt.abSignal ||
        s.gehoert.length < takt.sichtungen ||
        jetzt.isBefore(s.fruehestens) ||
        _gespraeche.values.any((x) => x.name == geraet) ||
        !kern.lohnt(geraet)) {
      return;
    }
    unawaited(_rufe(geraet, s));
  }

  Future<void> _rufe(String geraet, _Sicht s) async {
    _rufeAn = true;
    var ohne = false;
    final x = _Gespraech(geraet, vonUns: true);
    try {
      await _funk.begegne(geraet);
      if (!_laeuft) return;
      _gespraeche[geraet] = x;
      final g = _gruss();
      if (g != null) {
        await _sage(x, Uint8List.fromList([Weiterreichen.kennung, artGruss, ...g]));
      }
      await _biete(x);
      await _bisRuhe(x);
      s.fehlschlaege = x.gescheitert ? s.fehlschlaege + 1 : 0;
    } on FunkFehler catch (e) {
      _panne('Begegnung mit $geraet: $e');
      // SONST GAELTE DAS GESPRAECH ALS GEFUEHRT ([_schluss]): geboten ist, und
      // offen ist nach dem Fehler nichts mehr.
      x.gescheitert = true;
      ohne = e.code == 'GEHT_NICHT';
      if (!ohne) s.fehlschlaege++;
    } finally {
      if (ohne) {
        s.fruehestens = DateTime.now().add(takt.pauseOhne);
      } else if (s.fehlschlaege > 0) {
        final n = takt.pause * (1 << (s.fehlschlaege - 1).clamp(0, 8));
        s.fruehestens =
            DateTime.now().add(n > takt.pauseMax ? takt.pauseMax : n);
      }
      _schluss(x);
      try {
        await _funk.begegnungEnde(geraet);
      } on FunkFehler {
        // Schon zu.
      }
      _rufeAn = false;
    }
  }

  /// Jemand hat uns angerufen und hoert zu.
  void _angerufen(String adresse) {
    if (!_laeuft) return;
    _gespraeche[adresse] = _Gespraech(adresse, vonUns: false);
    // GEBOTEN WIRD NACH DEM GRUSS. Vorher wissen wir nicht, wer das ist, und
    // boeten ihm womoeglich an, was er laengst hat.
  }

  void _aufgelegt(String adresse) {
    final x = _gespraeche[adresse];
    if (x == null) return;
    if (x.vonUns) {
      // Das raeumt [_rufe] auf; hier nur merken, dass es nicht rund lief, wenn
      // noch etwas unterwegs war.
      if (x.offen > 0) x.gescheitert = true;
      x.zuletzt = DateTime.fromMillisecondsSinceEpoch(0);
      return;
    }
    _schluss(x);
  }

  void _schluss(_Gespraech x) {
    if (!identical(_gespraeche.remove(x.adresse), x)) return;
    // NUR EIN GESPRAECH, IN DEM ALLES DRUEBEN ANKAM, GILT ALS GEFUEHRT. Sonst
    // boete man ein Paket nie wieder an, das im Abriss verloren ging.
    if (!x.gescheitert && x.offen == 0 && x.geboten) kern.abgeschlossen(x.name);
  }

  /// Nimmt eine Nachricht von einem Fremden. [istReise] ist geprueft.
  Future<void> nimm(Eingegangen e) async {
    if (!_laeuft) return;
    final x = _gespraeche[e.geraet];
    // Ohne stehende Verbindung gibt es niemanden, dem man antworten koennte.
    // Wer so schreibt, spricht eine andere Fassung oder probiert etwas aus.
    if (x == null) return;
    x.zuletzt = DateTime.now();
    if (e.umschlag[1] == artGruss) {
      if (x.vonUns || x.geboten || e.umschlag.length != 2 + leuchtfeuerLaenge) {
        return;
      }
      final l = _hex(Uint8List.sublistView(e.umschlag, 2));
      for (final MapEntry(:key, :value) in _sichten.entries) {
        if (value.leuchtfeuer.contains(l)) x.name = key;
      }
      await _versuche(x, () => _biete(x));
      return;
    }
    final antworten = await kern.nimm(x.name, e.umschlag);
    for (final a in antworten) {
      await _versuche(x, () => _sage(x, a));
    }
  }

  /// Quittungen und Angebot, soweit es etwas gibt.
  ///
  /// NUR EINMAL JE HANDY, auch wenn sich beide im selben Augenblick anrufen und
  /// zwei Verbindungen stehen. Ein zweites Angebot machte das erste ungueltig
  /// (der Kern beantwortet nur Wuensche zum letzten), und keines kaeme durch.
  Future<void> _biete(_Gespraech x) async {
    if (_gespraeche.values
        .any((y) => !identical(x, y) && y.name == x.name && y.geboten)) {
      return;
    }
    x.geboten = true;
    if (!kern.lohnt(x.name)) return;
    final q = kern.quittungenFuer(x.name);
    if (q != null) await _sage(x, q);
    final a = kern.angebot(x.name);
    if (a != null) await _sage(x, a);
  }

  Future<void> _versuche(_Gespraech x, Future<void> Function() was) async {
    try {
      await was();
    } on FunkFehler catch (e) {
      x.gescheitert = true;
      _panne('an ${x.adresse}: $e');
    }
  }

  Future<void> _sage(_Gespraech x, Uint8List roh) async {
    if (!_laeuft) throw const FunkFehler('NICHT_DA', 'Funk angehalten');
    x.offen++;
    try {
      await _funk.sageAuf(x.adresse, roh);
      x.zuletzt = DateTime.now();
    } finally {
      x.offen--;
    }
  }

  /// Wartet, bis niemand mehr etwas sagt.
  Future<void> _bisRuhe(_Gespraech x) async {
    final schluss = DateTime.now().add(takt.hoechstens);
    while (_laeuft && identical(_gespraeche[x.adresse], x)) {
      // AUCH EINE NACHRICHT AN EINEN KONTAKT geht ueber diese Verbindung
      // (funk.dart, `sende`). Mitten darin wird nicht aufgelegt.
      if (_funk.sagtGerade(x.adresse)) x.zuletzt = DateTime.now();
      final jetzt = DateTime.now();
      if (jetzt.isAfter(schluss) && !_funk.sagtGerade(x.adresse)) return;
      final gehoert = _funk.zuletztGehoert(x.adresse);
      final zuletzt =
          gehoert != null && gehoert.isAfter(x.zuletzt) ? gehoert : x.zuletzt;
      final still = jetzt.difference(zuletzt);
      if (x.offen == 0 && still >= takt.ruhe) return;
      final rest = takt.ruhe - still;
      await Future<void>.delayed(rest > const Duration(milliseconds: 20)
          ? rest
          : const Duration(milliseconds: 20));
    }
  }

  static String _hex(Uint8List b) =>
      b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
}
