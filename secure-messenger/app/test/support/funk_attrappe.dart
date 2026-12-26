// funk_attrappe.dart — ein Funk, der nichts funkt und alles mitschreibt.
//
// Sie stand zuerst in nahbereich_test.dart. Seit auch der Kern gegen den
// Nahbereich geprueft wird, brauchen zwei Tests dasselbe Gegenstueck — und zwei
// Attrappen fuer dieselbe Schnittstelle waeren zwei Stellen, an denen sich das
// Verhalten auseinanderentwickeln kann, ohne dass es jemandem auffaellt.
//
// SEIT FUNKRAHMEN-FASSUNG 2 KANN SIE MITHOERER TRAGEN. Ein
// Mithoerer ist die Gegenstelle am anderen Ende (funk_partner.dart): er sieht
// jeden Rahmen, der an sein Geraet geht, oeffnet ihn, beantwortet Proben und
// schreibt dazu, was drinstand. Ohne ihn waere jeder Test ueber dem Nahbereich
// blind: die Rahmen sind versiegelt, und am Typbyte ist nichts mehr zu sehen.

import 'dart:async';
import 'dart:typed_data';

import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/nah/rahmen.dart';

/// Ein Rahmen, wie er hinausging — und, falls ein Mithoerer ihn oeffnen
/// konnte, was drinstand.
class GesendeterRahmen {
  GesendeterRahmen(this.geraet, this.umschlag, this.offen);
  final String geraet;
  final Uint8List umschlag;
  final OffenerRahmen? offen;
}

/// Was ein Mithoerer mit einem gesendeten Rahmen tut. `schlucken` heisst: er
/// hat ihn selbst erledigt (eine Probe), in [FunkAttrappe.gesendet] taucht er
/// nicht auf.
typedef Mithoerer = Future<({bool schlucken, OffenerRahmen? offen})> Function(
    String geraet, Uint8List umschlag);

class FunkAttrappe implements Nahfunk {
  final _gesehen = StreamController<Gesehen>.broadcast();
  final _eingang = StreamController<Eingegangen>.broadcast();

  final werbungen = <List<Uint8List>>[];
  final gesendet = <GesendeterRahmen>[];
  final mithoerer = <Mithoerer>[];
  bool postfachOffen = false;
  bool suchtGerade = false;
  bool allesAusGerufen = false;

  /// Wenn gesetzt, wirft das naechste `sende`, das kein Mithoerer schluckt.
  FunkFehler? sendeFehler;

  @override
  Stream<Gesehen> get gesehen => _gesehen.stream;
  @override
  Stream<Eingegangen> get eingang => _eingang.stream;
  @override
  Stream<String> get pannen => const Stream.empty();

  // Begegnungen mit Fremden (reisefunk.dart). Diese Attrappe hat keine; dafuer
  // gibt es funk_netz.dart.
  @override
  Stream<String> get abonniert => const Stream.empty();
  @override
  Stream<String> get verbindungZu => const Stream.empty();

  void sieh(Gesehen g) => _gesehen.add(g);
  void empfange(Eingegangen e) => _eingang.add(e);

  @override
  void horcheAuf() {}
  @override
  Future<void> werbeAn(List<Uint8List> l) async {
    werbungen.add(l);
    await werbeTor?.future;
  }

  /// Wenn gesetzt, bleibt [werbeAn] stehen, bis der Test es weiterlaesst.
  Completer<void>? werbeTor;

  @override
  Future<void> werbeAus() async {}
  @override
  Future<void> sucheAn() async => suchtGerade = true;
  @override
  Future<void> sucheAus() async => suchtGerade = false;
  @override
  Future<void> postfachAuf({bool begegnungen = false}) async =>
      postfachOffen = true;
  @override
  Future<void> postfachZu() async => postfachOffen = false;

  @override
  Future<void> sende(String geraet, Uint8List umschlag) async {
    OffenerRahmen? offen;
    for (final m in mithoerer) {
      final r = await m(geraet, umschlag);
      if (r.schlucken) return;
      offen ??= r.offen;
    }
    final f = sendeFehler;
    sendeFehler = null;
    if (f != null) throw f;
    gesendet.add(GesendeterRahmen(geraet, umschlag, offen));
  }

  /// Wenn gesetzt, laesst sich das Telefon mit dem Abschalten so lange Zeit.
  Completer<void>? ausTor;

  @override
  Future<void> allesAus() async {
    await ausTor?.future;
    allesAusGerufen = true;
    postfachOffen = false;
    suchtGerade = false;
  }

  @override
  Future<void> dispose() async {
    await _gesehen.close();
    await _eingang.close();
  }

  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}
