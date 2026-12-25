// rucksack.dart — was dieses Telefon fuer andere mit sich traegt.
//
// Reine Buchfuehrung: was liegt drin, wie lange schon, was war schon einmal
// da, und was weicht, wenn es voll ist. Kein Funk, keine Schluessel, keine
// Uhr — die Zeit gibt der Aufrufer herein. Damit ist alles hier ohne ein
// einziges Telefon pruefbar.
//
// ════════════════════════════════════════════════ VIER SORTEN, DREI SCHICKSALE
//
//   fremd      Fuer irgendwen. Weicht, wenn es voll ist, und nach
//              [Reisegrenzen.haltbarkeit].
//   eigen      Von diesem Telefon verschickt. Weicht NIE einem fremden, sonst
//              raeumte ein Nachbar mit genug Paketen unsere Post ab.
//   fuerMich   Hier angekommen, vom Kern aber noch nicht verarbeitet. Bleibt,
//              bis der Kern es quittiert, hoechstens [Reisegrenzen.merkdauer]:
//              ein Absturz dazwischen darf keine Nachricht kosten.
//
// ════════════════════════════════════════════════ WARUM ES EIN GEDAECHTNIS GIBT
//
// JEDES PAKET NUR EINMAL. Ohne Merkliste naehme man ein geloeschtes Paket vom
// naechsten Traeger gleich wieder an, und es liefe zwischen zwei Telefonen hin
// und her. Gemerkt werden Kennung, Schloss und — sobald bekannt — die
// Quittung: wer das Paket spaeter noch einmal anbietet, bekommt sie und kann
// seine Kopie ebenfalls loeschen.
//
// Die Merkdauer ist laenger als die Haltbarkeit, weil ein Paket bei jedem
// Traeger neu altert. Rechnerisch koennte eines mit 20 Uebergaben zu je 48
// Stunden 40 Tage unterwegs sein; gemerkt wird es trotzdem nur 14 Tage.
// Kaeme es danach noch einmal vorbei, truege man es ein zweites Mal, mehr
// nicht. Laenger merken hiesse dagegen laenger wiedererkennbar sein
// (docs/WEITERREICHEN.md). Einen Zeitstempel im Paket, der sein Leben
// begrenzte, gibt es mit Absicht nicht — er sagte jedem Traeger, wie frisch
// die Nachricht ist, und damit, wie nah am Absender er steht.
//
// ════════════════════════════════════════════════════ WAS NICHT GESPEICHERT WIRD
//
// Von wem ein Paket kam. Fuer die faire Verdraengung genuegt "von demselben
// Nachbarn wie jenes", und genau das steht in [Rucksackpaket.gruppe]: eine
// gewuerfelte Zahl. Eine Liste von Bluetooth-Adressen waere ein Tagebuch
// darueber, wem man begegnet ist.

import 'dart:typed_data';

import 'reisepaket.dart';

/// Alle Obergrenzen an einer Stelle.
///
/// DIE ZAHLEN SIND VORSCHLAEGE, keine Messwerte. Was sie auf echten Telefonen
/// kosten (Akku, Zeit je Begegnung), ist nicht gemessen.
class Reisegrenzen {
  const Reisegrenzen({
    this.fremdeBytes = 5 * 1024 * 1024,
    this.eigeneMax = 64,
    this.fuerMichMax = 256,
    this.haltbarkeit = const Duration(hours: 48),
    this.merkdauer = const Duration(days: 14),
    this.gemerktMax = 4096,
    this.jeNachbarUndStunde = 60,
    this.insgesamtUndStunde = 240,
    this.angebotMax = 256,
    this.jeBegegnung = 30,
    this.angebotAbstand = const Duration(seconds: 5),
    this.nochmalNach = const Duration(minutes: 15),
    this.quittungFruehestens = const Duration(seconds: 10),
    this.quittungSpaetestens = const Duration(seconds: 60),
  });

  /// So viel fremde Post hoechstens. 5 MB sind 1280 Pakete.
  final int fremdeBytes;
  int get fremdeMax => fremdeBytes ~/ Reisepaket.groesse;

  final int eigeneMax;
  final int fuerMichMax;

  /// Wie lange ein Paket hier liegt, gerechnet ab der Annahme HIER.
  final Duration haltbarkeit;

  /// Wie lange und wie viele Pakete als "schon gesehen" gemerkt werden.
  final Duration merkdauer;
  final int gemerktMax;

  /// Wie viele Pakete ein Nachbar je Stunde hoechstens loswird — und wie viele
  /// er hoechstens bekommt.
  final int jeNachbarUndStunde;

  /// Und wie viele alle zusammen, wieder in beide Richtungen. NOETIG, WEIL EIN NACHBAR KEIN GESICHT HAT:
  /// Bluetooth-Adressen wechseln, und wer will, kommt jede Minute als neuer
  /// Nachbar wieder.
  final int insgesamtUndStunde;

  /// So viele Pakete stehen hoechstens in einem Angebot.
  final int angebotMax;

  /// So viele Pakete auf einmal holt man sich von einem Nachbarn. 30 sind 123
  /// KB und bleiben unter dem, was der native Teil je Verbindung annimmt
  /// (NahfunkKanal.kt, JE_GEGENSTELLE_MAX). Darueber sperrte er ihn.
  final int jeBegegnung;

  /// Haeufigere Angebote desselben Nachbarn werden nicht bearbeitet. Jedes
  /// kostet eine Runde Rechnen ueber die ganze Merkliste.
  final Duration angebotAbstand;

  /// Nach so langer Zeit lohnt es sich, demselben Nachbarn dasselbe Paket noch
  /// einmal anzubieten. Nur ein Fangnetz: Quittungen kommen sonst von selbst
  /// ([Weiterreichen.quittungenFuer]), und jede Begegnung kostet Akku.
  final Duration nochmalNach;

  /// Wie lange der Empfaenger mit seiner Quittung wartet, siehe
  /// weiterreichen.dart.
  final Duration quittungFruehestens;
  final Duration quittungSpaetestens;
}

enum Packart { fremd, eigen, fuerMich }

/// Ein Paket im Rucksack, ohne seine Bytes. Die liegen in der Ablage: 5 MB
/// staendig im Arbeitsspeicher waeren fuer etwas, das man alle paar Minuten
/// einmal braucht, zu viel.
class Rucksackpaket {
  const Rucksackpaket({
    required this.id,
    required this.schloss,
    required this.spruenge,
    required this.art,
    required this.gruppe,
    required this.seit,
    this.kennung,
  });

  final Uint8List id;
  final Uint8List schloss;

  /// Der Zaehlerstand, mit dem es WEITERGEHT. 0: gar nicht mehr.
  final int spruenge;
  final Packart art;

  /// Gleiche Zahl heisst: vom selben Nachbarn. Mehr sagt sie nicht.
  final int gruppe;
  final DateTime seit;

  /// Nur bei eigenen: womit der Kern seine Nachricht wiederfindet.
  final String? kennung;

  Rucksackpaket mit({Packart? art, DateTime? seit}) => Rucksackpaket(
        id: id,
        schloss: schloss,
        spruenge: spruenge,
        art: art ?? this.art,
        gruppe: gruppe,
        seit: seit ?? this.seit,
        kennung: kennung,
      );
}

/// Ein Paket, das schon einmal hier war.
class Gemerkt {
  const Gemerkt({
    required this.id,
    required this.schloss,
    required this.seit,
    this.quittung,
    this.quittungAb,
  });

  final Uint8List id;
  final Uint8List schloss;
  final DateTime seit;

  /// Gesetzt, sobald bekannt ist, dass es ankam.
  final Uint8List? quittung;

  /// Vorher wird die Quittung nicht herausgegeben.
  final DateTime? quittungAb;

  bool quittiert(DateTime jetzt) =>
      quittung != null && !(quittungAb?.isAfter(jetzt) ?? false);

  Gemerkt mit({Uint8List? quittung, DateTime? quittungAb, DateTime? seit}) =>
      Gemerkt(
        id: id,
        schloss: schloss,
        seit: seit ?? this.seit,
        quittung: quittung ?? this.quittung,
        quittungAb: quittungAb ?? this.quittungAb,
      );
}

/// Was sich in einem Schritt aendert. Ganz oder gar nicht.
class Rucksackaenderung {
  final pakete = <(Rucksackpaket, Uint8List)>[];

  /// Nur Art oder Zeit geaendert, die Bytes bleiben.
  final geaendert = <Rucksackpaket>[];
  final weg = <Uint8List>[];
  final gemerkt = <Gemerkt>[];
  final vergessen = <Uint8List>[];

  bool get leer =>
      pakete.isEmpty &&
      geaendert.isEmpty &&
      weg.isEmpty &&
      gemerkt.isEmpty &&
      vergessen.isEmpty;
}

/// Wo der Rucksack einen Neustart uebersteht. Die echte Ablage ist
/// store/rucksack_ablage.dart, in der verschluesselten Datenbank.
abstract interface class RucksackAblage {
  ({List<Rucksackpaket> pakete, List<Gemerkt> gemerkt}) lade();
  Uint8List? bytes(Uint8List id);
  void schreibe(Rucksackaenderung a);
}

class Rucksack {
  Rucksack(this._ablage, {this.grenzen = const Reisegrenzen()}) {
    _lade();
  }

  void _lade() {
    final stand = _ablage.lade();
    _pakete.clear();
    _gemerkt.clear();
    _nachSchloss.clear();
    for (final p in stand.pakete) {
      _pakete[_hex(p.id)] = p;
    }
    for (final g in stand.gemerkt) {
      _merke(g);
    }
  }

  final RucksackAblage _ablage;
  final Reisegrenzen grenzen;

  final _pakete = <String, Rucksackpaket>{};
  final _gemerkt = <String, Gemerkt>{};

  /// Schloss → Kennungen. MEHRERE sind moeglich: eine unterwegs verdorbene
  /// Kopie ist ein eigenes Paket mit demselben Schloss, und die Quittung
  /// raeumt sie mit weg.
  final _nachSchloss = <String, Set<String>>{};

  Iterable<Rucksackpaket> get pakete => _pakete.values;
  Iterable<Gemerkt> get gemerkt => _gemerkt.values;

  int zahl(Packart art) => _pakete.values.where((p) => p.art == art).length;

  bool kennt(Uint8List id) => _gemerkt.containsKey(_hex(id));

  Reisepaket? paket(Uint8List id) {
    final p = _pakete[_hex(id)];
    final b = p == null ? null : _ablage.bytes(id);
    return b == null ? null : Reisepaket.lies(b);
  }

  /// Legt ein Paket hinein. Falsch, wenn es schon einmal da war oder fuer
  /// diese Sorte kein Platz ist.
  ///
  /// [paket] traegt schon den Zaehlerstand, mit dem es weitergehen soll.
  bool lege(Reisepaket paket,
      {required Packart art,
      required int gruppe,
      required DateTime jetzt,
      String? kennung}) {
    if (kennt(paket.id)) return false;
    final a = Rucksackaenderung();
    switch (art) {
      case Packart.eigen:
        if (zahl(art) >= grenzen.eigeneMax) return false;
      case Packart.fuerMich:
        if (zahl(art) >= grenzen.fuerMichMax) return false;
      case Packart.fremd:
        if (grenzen.fremdeMax < 1) return false;
        while (zahl(art) >= grenzen.fremdeMax) {
          _nimmHeraus(_werWeicht(), a);
        }
    }
    final p = Rucksackpaket(
      id: paket.id,
      schloss: Uint8List.fromList(paket.schloss),
      spruenge: paket.spruenge,
      art: art,
      gruppe: gruppe,
      seit: jetzt,
      kennung: kennung,
    );
    _pakete[_hex(p.id)] = p;
    a.pakete.add((p, paket.bytes));
    _merkeNeu(p.id, p.schloss, jetzt, a);
    _schreibe(a);
    return true;
  }

  /// Merkt sich ein Paket, ohne es zu tragen.
  void merkeNur(Reisepaket paket, DateTime jetzt) {
    if (kennt(paket.id)) return;
    final a = Rucksackaenderung();
    _merkeNeu(paket.id, Uint8List.fromList(paket.schloss), jetzt, a);
    _schreibe(a);
  }

  /// Der Kern hat das Paket verarbeitet, und [quittung] gilt ab [ab].
  ///
  /// [weitertragen]: es bleibt bis dahin als fremdes im Rucksack. Wer es
  /// sofort herausnaehme, zeigte jedem Nachbarn, der es gerade uebergeben hat,
  /// dass es hier am Ziel ist.
  void verarbeitet(Uint8List id, Uint8List quittung,
      {required DateTime ab, required bool weitertragen}) {
    final h = _hex(id);
    final p = _pakete[h];
    if (p == null || p.art != Packart.fuerMich) return;
    final a = Rucksackaenderung();
    if (weitertragen && p.spruenge > 0) {
      final neu = p.mit(art: Packart.fremd);
      _pakete[h] = neu;
      a.geaendert.add(neu);
    } else {
      _nimmHeraus(p, a);
    }
    final g = _gemerkt[h];
    if (g != null) {
      final neu = g.mit(quittung: quittung, quittungAb: ab);
      _merke(neu);
      a.gemerkt.add(neu);
    }
    _schreibe(a);
  }

  /// Der Kern konnte mit dem Paket nichts anfangen: es kam an, liess sich aber
  /// nicht lesen. Es bleibt hier wie ein fremdes, OHNE Quittung — die hiesse
  /// "angekommen", und das waere gelogen.
  void nichtLesbar(Uint8List id, {required bool weitertragen}) {
    final h = _hex(id);
    final p = _pakete[h];
    if (p == null || p.art != Packart.fuerMich) return;
    final a = Rucksackaenderung();
    if (weitertragen && p.spruenge > 0) {
      final neu = p.mit(art: Packart.fremd);
      _pakete[h] = neu;
      a.geaendert.add(neu);
    } else {
      _nimmHeraus(p, a);
    }
    _schreibe(a);
  }

  /// Nimmt eine Quittung an. Gibt zurueck, welche Pakete sie betrifft und
  /// welche eigenen damit zugestellt sind.
  ///
  /// NUR, WENN SIE ZU EINEM BEKANNTEN SCHLOSS PASST. Eine erfundene passt zu
  /// keinem und bewirkt nichts; eine echte zu einem Paket, das nie hier war,
  /// wird nicht aufgehoben — sonst liesse sich die Merkliste mit Quittungen
  /// fluten.
  ({List<Uint8List> betrifft, List<Rucksackpaket> zugestellt}) nimmQuittung(
      Uint8List quittung, DateTime jetzt) {
    final ids = _nachSchloss[_hex(Reisepaket.schlossZu(quittung))];
    if (ids == null) return (betrifft: const [], zugestellt: const []);
    final a = Rucksackaenderung();
    final betrifft = [for (final h in ids) _gemerkt[h]!.id];
    final zugestellt = <Rucksackpaket>[];
    for (final h in ids.toList()) {
      final g = _gemerkt[h]!;
      if (!g.quittiert(jetzt)) {
        final neu = g.mit(quittung: quittung, quittungAb: jetzt);
        _merke(neu);
        a.gemerkt.add(neu);
      }
      final p = _pakete[h];
      // Was hier ankam und noch nicht verarbeitet ist, bleibt liegen, egal
      // was andere behaupten.
      if (p == null || p.art == Packart.fuerMich) continue;
      if (p.art == Packart.eigen) zugestellt.add(p);
      _nimmHeraus(p, a);
    }
    _schreibe(a);
    return (betrifft: betrifft, zugestellt: zugestellt);
  }

  /// Wirft hinaus, was zu alt oder quittiert ist.
  void raeumeAuf(DateTime jetzt) {
    final a = Rucksackaenderung();
    for (final p in _pakete.values.toList()) {
      final offen = p.art == Packart.fuerMich;
      // Auch was auf den Kern wartet, wartet nicht ewig: ist der Kontakt
      // inzwischen geloescht, holt es niemand mehr ab.
      final frist = offen ? grenzen.merkdauer : grenzen.haltbarkeit;
      final angekommen = _gemerkt[_hex(p.id)]?.quittiert(jetzt) ?? false;
      if (jetzt.difference(p.seit) > frist || (!offen && angekommen)) {
        _nimmHeraus(p, a);
      } else if (p.seit.isAfter(jetzt)) {
        // DIE UHR IST ZURUECKGESPRUNGEN. Ohne diese Zeile laege ein Paket aus
        // der "Zukunft" so lange hier, bis die Uhr es eingeholt hat.
        final neu = p.mit(seit: jetzt);
        _pakete[_hex(p.id)] = neu;
        a.geaendert.add(neu);
      }
    }
    final vergessen = jetzt.subtract(grenzen.merkdauer);
    for (final g in _gemerkt.values.toList()) {
      if (g.seit.isBefore(vergessen) && !_pakete.containsKey(_hex(g.id))) {
        _vergiss(g, a);
      } else if (g.seit.isAfter(jetzt)) {
        final neu = g.mit(seit: jetzt);
        _merke(neu);
        a.gemerkt.add(neu);
      }
    }
    _schreibe(a);
  }

  /// Nimmt eigene Pakete heraus, die niemand mehr braucht. Gemerkt bleiben
  /// sie. Was andere schon tragen, holt das nicht zurueck.
  void zieheZurueck(bool Function(String kennung) nochNoetig) {
    final a = Rucksackaenderung();
    for (final p in _pakete.values.toList()) {
      if (p.art == Packart.eigen && !nochNoetig(p.kennung ?? '')) {
        _nimmHeraus(p, a);
      }
    }
    _schreibe(a);
  }

  /// Leert die fremden Pakete. Gemerkt bleiben sie.
  void leereFremde() {
    final a = Rucksackaenderung();
    for (final p in _pakete.values.toList()) {
      if (p.art == Packart.fremd) _nimmHeraus(p, a);
    }
    _schreibe(a);
  }

  /// Leert, was im Arbeitsspeicher steht. In der Ablage bleibt alles liegen.
  void vergiss() {
    _pakete.clear();
    _gemerkt.clear();
    _nachSchloss.clear();
  }

  /// Wer Platz macht: das aelteste Paket DES NACHBARN, DER AM MEISTEN
  /// BEIGETRAGEN HAT.
  ///
  /// Nicht einfach das aelteste von allen: wer den Rucksack vollschuettet,
  /// verdraengte damit die Post aller anderen. So verdraengt er zuerst seine
  /// eigene.
  Rucksackpaket _werWeicht() {
    final jeGruppe = <int, int>{};
    final fremde = _pakete.values.where((p) => p.art == Packart.fremd);
    for (final p in fremde) {
      jeGruppe[p.gruppe] = (jeGruppe[p.gruppe] ?? 0) + 1;
    }
    return fremde.reduce((x, y) {
      final gx = jeGruppe[x.gruppe]!, gy = jeGruppe[y.gruppe]!;
      if (gx != gy) return gx > gy ? x : y;
      return y.seit.isBefore(x.seit) ? y : x;
    });
  }

  void _nimmHeraus(Rucksackpaket p, Rucksackaenderung a) {
    _pakete.remove(_hex(p.id));
    a.weg.add(p.id);
  }

  void _merkeNeu(
      Uint8List id, Uint8List schloss, DateTime jetzt, Rucksackaenderung a) {
    while (_gemerkt.length >= grenzen.gemerktMax) {
      // Das aelteste, dessen Paket NICHT mehr hier liegt. Ein Paket im
      // Rucksack ohne Merkzettel naehme man ein zweites Mal an.
      Gemerkt? aeltestes;
      for (final g in _gemerkt.values) {
        if (_pakete.containsKey(_hex(g.id))) continue;
        if (aeltestes == null || g.seit.isBefore(aeltestes.seit)) aeltestes = g;
      }
      if (aeltestes == null) break;
      _vergiss(aeltestes, a);
    }
    final g = Gemerkt(id: id, schloss: schloss, seit: jetzt);
    _merke(g);
    a.gemerkt.add(g);
  }

  void _merke(Gemerkt g) {
    final h = _hex(g.id);
    _gemerkt[h] = g;
    (_nachSchloss[_hex(g.schloss)] ??= {}).add(h);
  }

  void _vergiss(Gemerkt g, Rucksackaenderung a) {
    final h = _hex(g.id), s = _hex(g.schloss);
    _gemerkt.remove(h);
    final ids = _nachSchloss[s]?..remove(h);
    if (ids != null && ids.isEmpty) _nachSchloss.remove(s);
    a.vergessen.add(g.id);
  }

  /// SCHEITERT DAS SCHREIBEN, GILT WIEDER, WAS IN DER ABLAGE STEHT. Sonst
  /// hielte der Speicher ein Paket fuer hineingelegt, dessen Bytes nirgends
  /// liegen: der naechste Versuch hiesse "schon unterwegs", und die Nachricht
  /// ginge bis zum Neustart nicht hinaus. Der Aufrufer bekommt den Fehler.
  void _schreibe(Rucksackaenderung a) {
    if (a.leer) return;
    try {
      _ablage.schreibe(a);
    } catch (_) {
      _lade();
      rethrow;
    }
  }

  static String _hex(Uint8List b) =>
      b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
}
