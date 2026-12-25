// funk_netz.dart — mehrere Handys an einem gemeinsamen gespielten Funk.
//
// Anders als [FunkAttrappe] steht hier am anderen Ende kein Drehbuch, sondern
// ein zweiter echter Nahbereich. WAS ES VOM ECHTEN FUNK UEBERNIMMT: jedes Handy
// hat zwei Adressen (unter der einen wirbt es, von der anderen ruft es an), und
// angerufen werden kann nur die, unter der es wirbt.

import 'dart:async';
import 'dart:typed_data';

import 'package:bitdm/core/nah/funk.dart';

class FunkNetz {
  final handys = <NetzFunk>[];

  /// Alles, was durch die Luft ging: von, an, Bytes.
  final luft = <({NetzFunk von, NetzFunk an, Uint8List roh})>[];

  /// Zwei Handys, die sich nicht hoeren.
  final _getrennt = <(NetzFunk, NetzFunk)>{};

  /// Wird vor jeder Zustellung gefragt; true laesst die Verbindung abreissen.
  bool Function(NetzFunk von, NetzFunk an, Uint8List roh)? reisstAb;

  /// Meldet beim Abreissen erst den Fehler und das Auflegen danach, so wie
  /// NahfunkKanal.kt. Sonst umgekehrt; beides kommt vor.
  bool fehlerZuerst = false;

  /// So lange braucht eine Sendung ueber eine stehende Verbindung.
  Duration Function(Uint8List roh) sendedauer =
      (_) => const Duration(milliseconds: 1);

  /// Signalstaerke aller Sichtungen.
  int rssi = -50;

  NetzFunk handy(String name) {
    final h = NetzFunk._(this, name);
    handys.add(h);
    return h;
  }

  void trenne(NetzFunk a, NetzFunk b) {
    _getrennt
      ..add((a, b))
      ..add((b, a));
    for (final (x, y) in [(a, b), (b, a)]) {
      x._legeAuf(y);
    }
  }

  void verbinde(NetzFunk a, NetzFunk b) => _getrennt
    ..remove((a, b))
    ..remove((b, a));

  bool hoert(NetzFunk a, NetzFunk b) =>
      !identical(a, b) && !_getrennt.contains((a, b));

  /// Einmal reihum: wer sucht, sieht, wer wirbt.
  void zeige() {
    for (final a in handys) {
      for (final b in handys) {
        if (!hoert(a, b) || !a.sucht || b.werbung == null) continue;
        a._gesehen.add(Gesehen(
            geraet: b.wirbtAls, rssi: rssi, leuchtfeuer: b.werbung!));
      }
    }
  }

  /// Laesst [dauer] lang alle [takt] werben und suchen.
  Future<void> laufe(Duration dauer,
      {Duration takt = const Duration(milliseconds: 10),
      bool Function()? bis}) async {
    final ende = DateTime.now().add(dauer);
    while (DateTime.now().isBefore(ende)) {
      zeige();
      await Future<void>.delayed(takt);
      if (bis?.call() ?? false) return;
    }
  }
}

class _Leitung {
  _Leitung(this.anrufer, this.angerufen);
  final NetzFunk anrufer, angerufen;
}

class NetzFunk implements Nahfunk {
  NetzFunk._(this.netz, this.name);

  final FunkNetz netz;
  final String name;

  String get wirbtAls => '$name-wirbt';
  String get ruftAls => '$name-ruft';

  final _gesehen = StreamController<Gesehen>.broadcast();
  final _eingang = StreamController<Eingegangen>.broadcast();
  final _abonniert = StreamController<String>.broadcast();
  final _zu = StreamController<String>.broadcast();

  List<Uint8List>? werbung;
  bool sucht = false;
  bool postfach = false;
  bool empfaengtFremde = false;

  /// Leitungen nach der Adresse, die DIESES Handy dafuer kennt.
  final _leitungen = <String, _Leitung>{};

  /// Wie oft wir jemanden angerufen haben, und wie viele Leitungen dabei
  /// hoechstens zugleich zum selben Handy standen.
  int anrufe = 0;

  /// Wie oft wir ueber eine stehende Verbindung etwas sagen wollten.
  int ansagen = 0;
  int hoechstensZugleich = 0;

  @override
  Stream<Gesehen> get gesehen => _gesehen.stream;
  @override
  Stream<Eingegangen> get eingang => _eingang.stream;
  @override
  Stream<String> get abonniert => _abonniert.stream;
  @override
  Stream<String> get verbindungZu => _zu.stream;
  @override
  Stream<String> get pannen => const Stream.empty();

  NetzFunk _werWirbtAls(String adresse) {
    for (final h in netz.handys) {
      if (h.wirbtAls == adresse && netz.hoert(this, h) && h.postfach) return h;
    }
    throw FunkFehler('VOR_SENDEN', '$adresse geht nicht ran');
  }

  @override
  void horcheAuf() {}
  @override
  Future<void> werbeAn(List<Uint8List> l) async => werbung = l;
  @override
  Future<void> werbeAus() async => werbung = null;
  @override
  Future<void> sucheAn() async => sucht = true;
  @override
  Future<void> sucheAus() async => sucht = false;
  @override
  Future<void> postfachAuf({bool begegnungen = false}) async {
    postfach = true;
    empfaengtFremde = begegnungen;
  }
  @override
  Future<void> postfachZu() async => postfach = false;

  @override
  Future<void> sende(String geraet, Uint8List umschlag) async {
    if (_leitungen.containsKey(geraet)) return sageAuf(geraet, umschlag);
    final an = _werWirbtAls(geraet);
    await Future<void>.delayed(Duration.zero);
    netz.luft.add((von: this, an: an, roh: umschlag));
    an._eingang.add(Eingegangen(ruftAls, umschlag));
  }

  @override
  Future<void> begegne(String geraet) async {
    if (_leitungen.containsKey(geraet)) {
      throw const FunkFehler('BESETZT', 'schon verbunden');
    }
    final an = _werWirbtAls(geraet);
    anrufe++;
    await Future<void>.delayed(const Duration(milliseconds: 1));
    if (!an.empfaengtFremde) {
      throw const FunkFehler('GEHT_NICHT', 'kein Weiterreichen drueben');
    }
    final l = _Leitung(this, an);
    _leitungen[geraet] = l;
    an._leitungen[ruftAls] = l;
    final jetzt = _leitungen.values
        .where((x) => identical(x.anrufer, this) && identical(x.angerufen, an))
        .length;
    if (jetzt > hoechstensZugleich) hoechstensZugleich = jetzt;
    an._abonniert.add(ruftAls);
  }

  final _sagt = <String, int>{};
  @override
  bool sagtGerade(String geraet) => (_sagt[geraet] ?? 0) > 0;

  @override
  bool verbunden(String geraet) => _leitungen.containsKey(geraet);

  @override
  Future<void> sageAuf(String geraet, Uint8List nachricht) async {
    ansagen++;
    final l = _leitungen[geraet];
    if (l == null) throw FunkFehler('NICHT_DA', 'keine Verbindung mit $geraet');
    final an = identical(l.anrufer, this) ? l.angerufen : l.anrufer;
    _sagt.update(geraet, (n) => n + 1, ifAbsent: () => 1);
    try {
      await Future<void>.delayed(netz.sendedauer(nachricht));
    } finally {
      _sagt.update(geraet, (n) => n - 1);
    }
    if (netz.reisstAb?.call(this, an, nachricht) ?? false) {
      if (netz.fehlerZuerst) {
        Timer(const Duration(milliseconds: 5), () => _reisse(l));
      } else {
        _reisse(l);
      }
      throw const FunkFehler('FUNK', 'Verbindung zu (8)');
    }
    if (!_leitungen.containsKey(geraet)) {
      throw const FunkFehler('FUNK', 'Verbindung zu (19)');
    }
    netz.luft.add((von: this, an: an, roh: nachricht));
    an._eingang.add(Eingegangen(
        identical(l.anrufer, this) ? ruftAls : l.angerufen.wirbtAls, nachricht));
  }

  void _reisse(_Leitung l) {
    if (l.anrufer._leitungen.remove(l.angerufen.wirbtAls) != null) {
      l.anrufer._zu.add(l.angerufen.wirbtAls);
    }
    if (l.angerufen._leitungen.remove(l.anrufer.ruftAls) != null) {
      l.angerufen._zu.add(l.anrufer.ruftAls);
    }
  }

  void _legeAuf(NetzFunk an) {
    for (final l in _leitungen.values.toList()) {
      if (identical(l.angerufen, an) || identical(l.anrufer, an)) _reisse(l);
    }
  }

  @override
  Future<void> begegnungEnde(String geraet) async {
    final l = _leitungen[geraet];
    if (l != null && identical(l.anrufer, this)) _reisse(l);
  }

  @override
  DateTime? zuletztGehoert(String geraet) => null;

  @override
  Future<void> allesAus() async {
    werbung = null;
    sucht = false;
    postfach = false;
    for (final l in _leitungen.values.toList()) {
      _reisse(l);
    }
  }

  @override
  Future<void> dispose() async {
    await _gesehen.close();
    await _eingang.close();
    await _abonniert.close();
    await _zu.close();
  }

  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}
