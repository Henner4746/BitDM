// handyfeld.dart — viele gespielte Handys auf einem Weg, ohne ein einziges
// echtes.
//
// Jedes Handy hat echte Schluessel, einen eigenen Rucksack und einen Ort in
// Metern. Wer nah genug beieinander ist, begegnet sich: beide bieten an, und
// was der andere antwortet, geht hin und her, bis niemand mehr etwas sagt.
//
// WAS HIER NICHT NACHGESPIELT WIRD: der Funk. Eine Uebergabe gelingt immer und
// dauert keine Zeit. Wie weit ein Sprung wirklich reicht und ob eine Begegnung
// im Gehen dafuer genuegt, sagt dieses Feld nicht.

import 'dart:math';
import 'dart:typed_data';

import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:bitdm/core/nah/rucksack.dart';
import 'package:bitdm/core/nah/weiterreichen.dart';
import 'package:cryptography/cryptography.dart';

/// Ein Rucksack, der so lange lebt wie der Test.
class SpeicherAblage implements RucksackAblage {
  final _pakete = <String, (Rucksackpaket, Uint8List)>{};
  final _gemerkt = <String, Gemerkt>{};

  @override
  ({List<Rucksackpaket> pakete, List<Gemerkt> gemerkt}) lade() => (
        pakete: [for (final (p, _) in _pakete.values) p],
        gemerkt: _gemerkt.values.toList(),
      );

  @override
  Uint8List? bytes(Uint8List id) => _pakete[hex(id)]?.$2;

  @override
  void schreibe(Rucksackaenderung a) {
    for (final id in a.weg) {
      _pakete.remove(hex(id));
    }
    for (final id in a.vergessen) {
      _gemerkt.remove(hex(id));
    }
    for (final (p, b) in a.pakete) {
      _pakete[hex(p.id)] = (p, b);
    }
    for (final p in a.geaendert) {
      _pakete[hex(p.id)] = (p, _pakete[hex(p.id)]!.$2);
    }
    for (final g in a.gemerkt) {
      _gemerkt[hex(g.id)] = g;
    }
  }
}

String hex(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

class Handy {
  Handy._(this.name, this._paar, this.oeffentlich, this.ablage);

  static Future<Handy> neu(String name, {RucksackAblage? ablage}) async {
    final paar = await X25519().newKeyPair();
    final pub = await paar.extractPublicKey();
    return Handy._(
        name, paar, Uint8List.fromList(pub.bytes), ablage ?? SpeicherAblage());
  }

  final String name;
  final SimpleKeyPair _paar;
  final Uint8List oeffentlich;
  RucksackAblage ablage;

  late Weiterreichen w;
  final kontakte = <NahKontakt>[];

  double ort = 0;

  /// Unter welcher Adresse der Funk es gerade zeigt.
  late String funkadresse = 'funk-$name';

  /// Ob der Kern Post gleich verarbeitet. Aus: er stuerzt vorher ab.
  bool verarbeitet = true;

  final angekommen = <Reisepost>[];
  final zugestellt = <String>[];

  int get traegtFremde => w.rucksack.zahl(Packart.fremd);
  int get traegt => w.rucksack.pakete.length;

  Future<void> kennt(Handy anderer) async {
    kontakte.add(NahKontakt(
      adresse: anderer.name,
      identitaet: anderer.oeffentlich,
      geheimnis: await Leuchtfeuer.gemeinsamesGeheimnis(
          eigenerSchluessel: _paar, fremderOeffentlicher: anderer.oeffentlich),
    ));
  }
}

/// Eine Nachricht in der Luft. Das ist alles, was ein Mithoerer hat.
typedef Funkspruch = ({Handy von, Handy an, int art, Uint8List roh});

class Feld {
  Feld({int saat = 1, this.reichweite = 100, this.grenzen = const Reisegrenzen()})
      : wuerfel = Random(saat);

  final Random wuerfel;
  final double reichweite;
  final Reisegrenzen grenzen;
  DateTime zeit = DateTime.utc(2026, 12, 24, 12);
  final handys = <Handy>[];
  final luft = <Funkspruch>[];

  Future<Handy> handy(String name,
      {double ort = 0,
      bool fuerAndere = true,
      RucksackAblage? ablage,
      Reisegrenzen? grenzen}) async {
    final h = await Handy.neu(name, ablage: ablage);
    h.ort = ort;
    await starte(h, fuerAndere: fuerAndere, grenzen: grenzen);
    handys.add(h);
    return h;
  }

  /// Startet die App auf [h] — oder startet sie neu: der alte Zustand im
  /// Speicher ist weg, uebrig ist nur, was in der Ablage liegt.
  Future<void> starte(Handy h,
      {bool fuerAndere = true, Reisegrenzen? grenzen}) async {
    h.w = Weiterreichen(
      ablage: h.ablage,
      uhr: () => zeit,
      wuerfel: Random(wuerfel.nextInt(1 << 32)),
      grenzen: grenzen ?? this.grenzen,
      fuerAndere: fuerAndere,
    );
    final w = h.w;
    w.eingang.listen((p) {
      h.angekommen.add(p);
      if (h.verarbeitet) w.verarbeitet(p);
    });
    w.zugestellt.listen(h.zugestellt.add);
    await w.starte(kontakte: h.kontakte, eigenerOeffentlicher: h.oeffentlich);
    await Future<void>.delayed(Duration.zero);
  }

  /// Macht zwei Handys zu Kontakten.
  Future<void> freunde(Handy a, Handy b) async {
    await a.kennt(b);
    await b.kennt(a);
    for (final h in [a, b]) {
      await h.w.starte(kontakte: h.kontakte, eigenerOeffentlicher: h.oeffentlich);
    }
  }

  bool inReichweite(Handy a, Handy b) => (a.ort - b.ort).abs() <= reichweite;

  /// Eine Begegnung: Quittungen, Angebote, dann geht es hin und her.
  Future<void> begegne(Handy a, Handy b) async {
    for (final (x, y) in [(a, b), (b, a)]) {
      final quittungen = x.w.quittungenFuer(y.funkadresse);
      if (quittungen != null) await trage(x, y, quittungen);
      final angebot = x.w.angebot(y.funkadresse);
      if (angebot != null) await trage(x, y, angebot);
    }
    a.w.abgeschlossen(b.funkadresse);
    b.w.abgeschlossen(a.funkadresse);
    // Die Stroeme melden erst im naechsten Schritt der Ereignisschleife.
    await Future<void>.delayed(Duration.zero);
  }

  /// Traegt [roh] von [von] zu [an] und alle Antworten zurueck.
  Future<void> trage(Handy von, Handy an, Uint8List roh) async {
    luft.add((von: von, an: an, art: roh.length > 1 ? roh[1] : 0, roh: roh));
    for (final antwort in await an.w.nimm(von.funkadresse, roh)) {
      await trage(an, von, antwort);
    }
  }

  /// Laesst die Zeit laufen. Alle [takt] begegnet sich, wer in Reichweite ist.
  Future<void> laufe(Duration dauer,
      {Duration takt = const Duration(seconds: 10),
      void Function(Duration vergangen)? bewege}) async {
    for (var t = takt; t <= dauer; t += takt) {
      zeit = zeit.add(takt);
      bewege?.call(t);
      for (var i = 0; i < handys.length; i++) {
        for (var j = i + 1; j < handys.length; j++) {
          if (inReichweite(handys[i], handys[j])) {
            await begegne(handys[i], handys[j]);
          }
        }
      }
    }
  }

  Iterable<Funkspruch> paketeInDerLuft() =>
      luft.where((f) => f.art == Weiterreichen.artPaket);
}

/// Bytes, die wie ein Signal-Umschlag aussehen: Zufall in passender Laenge.
Uint8List umschlag(Random r, [int laenge = 364]) =>
    Uint8List.fromList([for (var i = 0; i < laenge; i++) r.nextInt(256)]);

/// Ob [teil] irgendwo in [ganzes] vorkommt.
bool enthaelt(List<int> ganzes, List<int> teil) {
  outer:
  for (var i = 0; i + teil.length <= ganzes.length; i++) {
    for (var j = 0; j < teil.length; j++) {
      if (ganzes[i + j] != teil[j]) continue outer;
    }
    return true;
  }
  return false;
}

/// Ob zwei Bytefolgen irgendwo [laenge] Byte am Stueck gemeinsam haben.
bool gemeinsamesStueck(List<int> a, List<int> b, int laenge) {
  final stuecke = {
    for (var i = 0; i + laenge <= a.length; i++) hex(a.sublist(i, i + laenge)),
  };
  for (var i = 0; i + laenge <= b.length; i++) {
    if (stuecke.contains(hex(b.sublist(i, i + laenge)))) return true;
  }
  return false;
}
