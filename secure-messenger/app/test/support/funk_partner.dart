// funk_partner.dart — das andere Telefon, so weit es der Funk sieht.
//
// Es kennt das gemeinsame Geheimnis mit uns und die beiden oeffentlichen
// Schluessel, sonst nichts. Damit kann es, was ein echtes zweites Telefon am
// Funk tut: sein Leuchtfeuer fuer uns aussenden, Rahmen an uns versiegeln,
// unsere Rahmen oeffnen und unsere Probe beantworten.
//
// ES BENUTZT DIESELBEN BAUSTEINE WIE DER NAHBEREICH (leuchtfeuer.dart,
// rahmen.dart), aber nicht dessen Buchfuehrung. Ob die Bausteine selbst
// richtig rechnen, sagen die festen Vektoren in rahmen_test.dart, die aus
// einer unabhaengigen Python-Rechnung stammen.

import 'dart:async';
import 'dart:typed_data';

import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:bitdm/core/nah/nahbereich.dart';
import 'package:bitdm/core/nah/rahmen.dart';
import 'package:flutter/foundation.dart' show listEquals;

import 'funk_attrappe.dart';

class FunkPartner {
  FunkPartner({
    required this.geheimnis,
    required this.seiner,
    required this.unserer,
    this.geraet = 'AA:11',
    this.absender = 'C0:00:00:00:00:01',
  });

  /// X25519 seines privaten mit unserem oeffentlichen Schluessel.
  final Uint8List geheimnis;

  /// Sein oeffentlicher Identitaetsschluessel, 32 Byte.
  final Uint8List seiner;

  /// Unserer, 32 Byte.
  final Uint8List unserer;

  /// Die Adresse, unter der er wirbt. Dorthin gehen unsere Rahmen.
  final String geraet;

  /// Die Adresse, von der seine Rahmen kommen. Bei Android eine ANDERE als
  /// [geraet] — gemessen am 29.07.2026, und der Grund fuer die Marke.
  final String absender;

  /// Ob er Proben beantwortet. Aus heisst: er ist nicht da, oder er ist gar
  /// nicht er (ein aufgezeichnetes Leuchtfeuer).
  bool antwortet = true;

  /// Wie viele Proben er bekommen hat.
  int proben = 0;

  /// Die Frage der letzten Probe. Fuer Tests, die die Antwort selbst bauen.
  Uint8List? letzteFrage;

  /// Sein Leuchtfeuer fuer uns.
  Future<Uint8List> leuchtfeuer(DateTime zeit) => Leuchtfeuer.eigenesFuer(
      geheimnis: geheimnis, eigenerOeffentlicher: seiner, zeit: zeit);

  /// Ein Rahmen von ihm an uns, versiegelt wie in nahbereich.dart.
  Future<Uint8List> rahmen(int typ, Uint8List inhalt, DateTime zeit,
      {List<int>? nonce}) async {
    final f = Leuchtfeuer.fensterFuer(zeit);
    final marke = await Leuchtfeuer.fuerFenster(
        geheimnis: geheimnis, senderOeffentlicher: seiner, fenster: f);
    final k = await Funkrahmen.schluessel(
        geheimnis: geheimnis, von: seiner, an: unserer, fenster: f);
    return Funkrahmen.versiegle(
        schluessel: k, marke: marke, typ: typ, inhalt: inhalt, nonce: nonce);
  }

  /// Oeffnet einen Rahmen von uns an ihn. Null, wenn er nicht von uns an ihn
  /// ist oder nicht echt.
  Future<OffenerRahmen?> oeffne(Uint8List r, DateTime zeit) async {
    final m = Funkrahmen.marke(r);
    if (m == null) return null;
    for (final f in Leuchtfeuer.fensterUmZeit(zeit)) {
      final erwartet = await Leuchtfeuer.fuerFenster(
          geheimnis: geheimnis, senderOeffentlicher: unserer, fenster: f);
      if (!listEquals(erwartet, m)) continue;
      final k = await Funkrahmen.schluessel(
          geheimnis: geheimnis, von: unserer, an: seiner, fenster: f);
      return Funkrahmen.oeffne(schluessel: k, rahmen: r);
    }
    return null;
  }

  /// Haengt ihn an die Funk-Attrappe: Proben an [geraet] beantwortet er
  /// selbst (sie tauchen in `gesendet` nicht auf), alles andere an [geraet]
  /// oeffnet er und schreibt dazu, was drinstand.
  void haengeAn(FunkAttrappe funk, DateTime Function() uhr) {
    funk.mithoerer.add((ziel, umschlag) async {
      if (ziel != geraet) return (schlucken: false, offen: null);
      final o = await oeffne(umschlag, uhr());
      if (o == null || o.typ != Nahtyp.probe) {
        return (schlucken: false, offen: o);
      }
      proben++;
      letzteFrage = o.inhalt;
      if (antwortet) {
        final antwort = await rahmen(Nahtyp.probeAntwort, o.inhalt, uhr());
        // Nicht innerhalb von `sende`: die Antwort kommt ueber eine eigene
        // Verbindung, nachdem die Probe zugestellt ist.
        scheduleMicrotask(() => funk.empfange(Eingegangen(absender, antwort)));
      }
      return (schlucken: true, offen: o);
    });
  }
}
