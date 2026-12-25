// weiterreichen.dart — Du → Fremder → Freund, ohne Server und ohne Funk.
//
// OHNE FUNK heisst: hier gehen Bytes hinein und hinaus, und wer sie traegt,
// ist dieser Datei egal. Auf den Funk bringt sie reisefunk.dart, an die
// Nachrichten der Kern (real_messenger_core.dart, "Weiterreichen").
//
// ═══════════════════════════════════════════════ WAS BEI EINER BEGEGNUNG LAEUFT
//
//   ANGEBOT    "Das haette ich dabei": Kurzkennungen, keine Pakete.
//   WUNSCH     "Davon kenne ich diese noch nicht."
//   PAKET      Das Paket selbst. Nur auf Wunsch; ungebetene fallen weg.
//   QUITTUNG   Antwort auf ein Angebot: "Das hier ist laengst angekommen."
//
// Vier Nachrichten. Bricht eine Begegnung mitten drin ab, war die Muehe umsonst
// und sonst nichts: was dabei verloren ging, kommt bei der naechsten wieder.
//
// WANN SICH EINE BEGEGNUNG LOHNT, sagt [Weiterreichen.lohnt]. Der Funk soll
// nicht jeden anrufen, der vorbeikommt, sondern nur, wem es etwas zu sagen
// gibt. Der Ablauf fuer ihn, von beiden Seiten aus:
//
//   if (lohnt(x)) { schicke quittungenFuer(x), schicke angebot(x),
//                   trage Antworten ueber nimm() hin und her,
//                   abgeschlossen(x) }
//
// ══════════════════════════════════════════════ WIE DIE QUITTUNG ZURUECKFINDET
//
// AUF DEMSELBEN WEG, UND NUR DORT. Eine Quittung bekommt, wer das Paket hatte:
//
//   - von selbst, wenn er noch da ist ([Weiterreichen.quittungenFuer]);
//   - als Antwort, wenn er es spaeter noch einmal anbietet.
//
// Wer das Paket nie hatte, dem wird sie auch nicht angeboten.
//
// DEN ERSTEN PUNKT GIBT ES SEIT DEM 24.12.2026, und gefunden hat ihn die
// Rechnung: ohne ihn wartete jedes Handy einer stehenden Kette, bis sein
// Nachbar von sich aus wieder etwas anbot, und nach einer halben Stunde war die
// Bestaetigung noch nicht zurueck.
//
// ═══════════════════════════════════════════ WER HIER ETWAS HERAUSLESEN KOENNTE
//
// DER EMPFAENGER BENIMMT SICH WIE EIN TRAEGER. Er nimmt das Paket an wie jedes
// andere, sagt nichts dazu, bietet es weiter an und quittiert erst nach einer
// gewuerfelten Frist. Wer es ihm gegeben hat, sieht im selben Augenblick
// keinen Unterschied.
//
// DER ABSENDER AUCH. Sein Paket steht im Angebot zwischen den fremden, und am
// Sprungzaehler laesst es sich nicht sicher erkennen, siehe [_startwert].
//
// DESHALB BRAUCHT, WER UEBER FREMDE SENDEN WILL, DEN SCHALTER: ein Telefon,
// das nur die eigene Post hergibt und nie fremde, sagte mit jedem Paket "das
// ist von mir". Empfangen ginge auch ohne; in der App ist der Schalter
// trotzdem einer fuer alles, aus heisst: hier laeuft nichts davon.
//
// WAS SICH DAMIT NICHT VERSTECKEN LAESST, steht in docs/WEITERREICHEN.md.

import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';

import 'leuchtfeuer.dart';
import 'reisepaket.dart';
import 'rucksack.dart';

/// Eine Nachricht, die ueber Fremde hier ankam.
class Reisepost {
  const Reisepost(this.von, this.umschlag, this._id);

  /// Die BitDM-Adresse des Kontakts.
  final String von;

  /// Der Signal-Umschlag, so wie ihn der Absender gebaut hat.
  final Uint8List umschlag;
  final Uint8List _id;
}

/// Was aus einem Versandwunsch wurde.
enum Reisebescheid {
  /// Liegt im Rucksack und wird jedem angeboten. NICHT zugestellt.
  unterwegs,

  /// Der Schalter ist aus, siehe Kopf der Datei.
  ausgeschaltet,

  /// Inzwischen angekommen oder geloescht, siehe [Weiterreichen.nochNoetig].
  nichtNoetig,
  keinKontakt,

  /// Passt nicht in ein Paket ([Reisepaket.umschlagMax]).
  zuGross,

  /// Zu viele eigene unterwegs.
  voll,
}

/// Was wir ueber einen Nachbarn wissen, solange er da ist. Nur im Speicher.
class _Nachbar {
  _Nachbar(this.gruppe, this.stunde);

  final int gruppe;
  DateTime stunde;
  int genommen = 0;
  int gegeben = 0;

  /// Das Salz unseres letzten Angebots an ihn. Ein Wunsch ohne passendes
  /// Angebot wird nicht beantwortet.
  Uint8List? unserSalz;

  /// Wann wir ihm zuletzt etwas angeboten haben.
  DateTime? unserAngebot;

  /// Was wir uns aus seinem letzten Angebot gewuenscht haben.
  Uint8List? seinSalz;
  Set<String> gewuenscht = {};
  DateTime? letztesAngebot;

  /// Welche Pakete er hat oder hatte, soweit wir es wissen, und welche wir ihm
  /// wann angeboten haben. Kurzformen der Kennung ([Weiterreichen._merkzahl]).
  final hat = <int>{};
  final angeboten = <int, DateTime>{};

  /// Zu welchen er die Quittung schon kennt.
  final quittiert = <int>{};

  /// Was in der laufenden Begegnung hinausging. Gilt erst, wenn sie zu Ende
  /// gebracht ist.
  final imAngebot = <int>[];
  final imVersand = <int>[];

  /// Was er sich daraus geholt hat, und ob er dabei an seine Grenze kam.
  final geholt = <int>[];
  bool holtSpaeterMehr = false;
}

class Weiterreichen {
  Weiterreichen({
    required RucksackAblage ablage,
    DateTime Function()? uhr,
    Random? wuerfel,
    this.grenzen = const Reisegrenzen(),
    this.nochNoetig,
    bool fuerAndere = false,
  })  : _rucksack = Rucksack(ablage, grenzen: grenzen),
        _jetzt = uhr ?? DateTime.now,
        _wuerfel = wuerfel ?? Random.secure(),
        // Wie in nahbereich.dart: `this._fuerAndere` gibt es als benannten
        // Parameter nicht.
        // ignore: prefer_initializing_formals
        _fuerAndere = fuerAndere;

  final Rucksack _rucksack;
  final Reisegrenzen grenzen;

  /// Ob eine eigene Nachricht noch auf die Reise gehoert. Gefragt wird beim
  /// Einpacken und vor jedem Angebot. Nein heisst es, wenn sie inzwischen auf dem gewohnten Weg
  /// ankam, geloescht wurde oder ihr Empfaenger blockiert ist.
  final bool Function(String kennung)? nochNoetig;
  final DateTime Function() _jetzt;
  final Random _wuerfel;

  /// Das erste Byte jeder Nachricht hier.
  static const int kennung = 0xA7;

  static const int artAngebot = 1;
  static const int artWunsch = 2;
  static const int artPaket = 3;
  static const int artQuittung = 4;

  static const int _kopf = 2;
  static const int _salzLaenge = 8;
  static const int _kurzLaenge = 8;

  /// Mehr Nachbarn auf einmal merken wir uns nicht. Wer mit immer neuen
  /// Adressen kommt, soll damit keinen Speicher belegen; gegen seine Pakete
  /// hilft die Grenze ueber alle zusammen.
  static const int _nachbarnMax = 64;

  final _nachbarn = <String, _Nachbar>{};
  DateTime? _stunde;
  int _genommen = 0;
  int _gegeben = 0;

  List<NahKontakt> _kontakte = const [];
  Uint8List _ich = Uint8List(0);

  final _eingang = StreamController<Reisepost>.broadcast();
  final _zugestellt = StreamController<String>.broadcast();

  /// Post fuer uns. Jede muss mit [verarbeitet] abgeschlossen werden, sonst
  /// kommt sie nach dem naechsten [starte] noch einmal.
  Stream<Reisepost> get eingang => _eingang.stream;

  /// Die Kennung einer eigenen Nachricht, deren Empfang bewiesen ist.
  Stream<String> get zugestellt => _zugestellt.stream;

  /// Nur zum Nachsehen.
  Rucksack get rucksack => _rucksack;

  bool _fuerAndere;

  /// "Fuer andere weiterreichen". VOREINGESTELLT AUS, bis Henrik entscheidet.
  ///
  /// Aus heisst: nichts Fremdes tragen, nichts anbieten, nichts ueber Fremde
  /// senden. Angenommen wird trotzdem, denn nur am ganzen Paket laesst sich
  /// erkennen, ob es fuer uns ist; was es nicht ist, wird weggeworfen.
  bool get fuerAndere => _fuerAndere;

  set fuerAndere(bool an) {
    _fuerAndere = an;
    if (!an) _rucksack.leereFremde();
  }

  bool _vergessen = false;

  /// Vergisst SOFORT, ohne auf etwas zu warten, was im Arbeitsspeicher steht:
  /// die Geheimnisse der Kontakte, welches eigene Paket welche Nachricht an wen
  /// ist, und was die Nachbarn haben. Danach nimmt dieser Kern nichts mehr an,
  /// gibt nichts mehr heraus und schreibt nichts mehr; auch was gerade ver-
  /// oder entschluesselt wird, faellt weg. Zum Weitermachen braucht es einen
  /// neuen.
  ///
  /// DIE ABLAGE BLEIBT, WIE SIE IST. Beim Sperren sollen die Pakete dort
  /// liegen bleiben: die Datenbank ist dann zu, ihr Schluessel weg, und
  /// loeschte sie jedes Sperren, kaeme fremde Post kaum je an. Beim Loeschen
  /// geht die Datenbank mit, beim Abmelden raeumt der Kern sie leer.
  void vergiss() {
    _vergessen = true;
    _kontakte = const [];
    _ich = Uint8List(0);
    _nachbarn.clear();
    _rucksack.vergiss();
  }

  /// Setzt die Kontakte. Danach kommt noch einmal, was vor einem Neustart
  /// ankam und nicht verarbeitet wurde — [eingang] also vorher abonnieren.
  Future<void> starte({
    required List<NahKontakt> kontakte,
    required Uint8List eigenerOeffentlicher,
  }) =>
      _nacheinander(() async {
        if (_vergessen) return;
        _kontakte = List.of(kontakte);
        _ich = eigenerOeffentlicher;
        _rucksack.raeumeAuf(_jetzt());
        for (final p in _rucksack.pakete.toList()) {
          if (p.art != Packart.fuerMich) continue;
          final paket = _rucksack.paket(p.id);
          final von = paket == null ? null : _absender(paket);
          if (paket == null || von == null) continue;
          final umschlag = await paket.oeffne(von, _ich);
          if (_vergessen) return;
          if (umschlag != null) {
            _eingang.add(Reisepost(von.adresse, umschlag, p.id));
          }
        }
      });

  /// Gibt [umschlag] an [an] auf die Reise.
  ///
  /// [kennung] kommt ueber [zugestellt] zurueck. Zweimal dieselbe ergibt nur
  /// ein Paket: der Nachversand fragt oefter.
  Future<Reisebescheid> sende(String an, Uint8List umschlag, String kennung) =>
      _nacheinander(() async {
        if (!_fuerAndere || _vergessen) return Reisebescheid.ausgeschaltet;
        final k = _kontakte.where((k) => k.adresse == an).firstOrNull;
        if (k == null) return Reisebescheid.keinKontakt;
        final jetzt = _jetzt();
        _rucksack.raeumeAuf(jetzt);
        if (unterwegs(kennung)) return Reisebescheid.unterwegs;
        // HIER NOCH EINMAL: der Nachversand arbeitet eine Liste ab, und was
        // darauf steht, kann inzwischen geloescht oder angekommen sein.
        if (!(nochNoetig?.call(kennung) ?? true)) {
          return Reisebescheid.nichtNoetig;
        }
        final Reisepaket paket;
        try {
          paket = await Reisepaket.packe(
            umschlag: umschlag,
            an: k,
            eigenerOeffentlicher: _ich,
            spruenge: _startwert(),
          );
        } on ReisepaketZuGross {
          return Reisebescheid.zuGross;
        }
        if (_vergessen) return Reisebescheid.ausgeschaltet;
        final drin = _rucksack.lege(paket,
            art: Packart.eigen, gruppe: 0, jetzt: jetzt, kennung: kennung);
        return drin ? Reisebescheid.unterwegs : Reisebescheid.voll;
      });

  /// Ob die Nachricht [kennung] schon auf Reisen ist. Dann lohnt es nicht, sie
  /// noch einmal zu verschluesseln.
  bool unterwegs(String kennung) => _rucksack.pakete
      .any((p) => p.art == Packart.eigen && p.kennung == kennung);

  /// Der Kern hat [post] sicher abgelegt. Erst jetzt entsteht die Quittung.
  ///
  /// AUCH AUFRUFEN, WENN SIGNAL SIE ALS DOPPELT ABLEHNT: dann war sie schon
  /// da, und genau das soll der Absender erfahren.
  void verarbeitet(Reisepost post) {
    final k = _kontakte.where((k) => k.adresse == post.von).firstOrNull;
    final paket = _rucksack.paket(post._id);
    if (k == null || paket == null) return;
    // NICHT SOFORT. Kaeme die Quittung im selben Atemzug zurueck, wuesste der
    // Fremde, der das Paket eben uebergeben hat: hier ist es am Ziel. Die
    // Frist ist kurz genug, dass er meistens noch da ist, wenn er es das
    // naechste Mal anbietet.
    final frueh = grenzen.quittungFruehestens.inMilliseconds;
    final spanne = grenzen.quittungSpaetestens.inMilliseconds - frueh;
    final warte =
        Duration(milliseconds: frueh + _wuerfel.nextInt(max(1, spanne + 1)));
    _rucksack.verarbeitet(post._id, paket.quittungFuer(k, _ich),
        ab: _jetzt().add(warte), weitertragen: _fuerAndere);
  }

  /// Ob es [nachbar] etwas zu sagen gibt: ein Paket, das er unseres Wissens
  /// nicht hat, oder eine Quittung zu einem, das er hat.
  ///
  /// Billig genug, um bei jeder Sichtung zu fragen.
  bool lohnt(String nachbar) {
    final n = _nachbarn[nachbar];
    if (n == null) return _anbietbar.isNotEmpty;
    final jetzt = _jetzt();
    // NICHT GLEICH WIEDER. Er uebergeht ein Angebot, das zu bald nach dem
    // letzten kommt ([Reisegrenzen.angebotAbstand]), und sein Schweigen hiesse
    // hier "kennt er alles schon". Etwas laenger als sein Abstand, weil seine
    // Uhr erst mit der Ankunft losging.
    final zuletzt = n.unserAngebot;
    if (zuletzt != null &&
        !zuletzt.isAfter(jetzt) &&
        jetzt.difference(zuletzt) < grenzen.angebotAbstand * 1.4) {
      return false;
    }
    return _anbietbar.any((p) => _neuFuer(n, p, jetzt)) ||
        _offeneQuittungen(n, jetzt).isNotEmpty;
  }

  /// Quittungen zu Paketen, die [nachbar] hat und die inzwischen angekommen
  /// sind, oder null.
  ///
  /// UNGEFRAGT, UND TROTZDEM NICHTS NEUES FUER IHN UEBER UNS: er bekommt nur,
  /// was er auf sein naechstes Angebot hin ohnehin bekaeme. Ob wir der
  /// Empfaenger sind oder die Quittung selbst nur bekommen haben, sieht er ihr
  /// nicht an.
  Uint8List? quittungenFuer(String nachbar) {
    if (_vergessen) return null;
    final jetzt = _jetzt();
    final n = _nachbar(nachbar, jetzt);
    final offen = _offeneQuittungen(n, jetzt).take(grenzen.angebotMax).toList();
    if (offen.isEmpty) return null;
    n.imVersand
      ..clear()
      ..addAll([for (final g in offen) _merkzahl(g.id)]);
    return _baue(artQuittung, [for (final g in offen) g.quittung!]);
  }

  /// Die Begegnung mit [nachbar] ist zu Ende gebracht, alles kam hinueber.
  ///
  /// NUR DANN AUFRUFEN. Nach einem Abriss gilt nichts davon als gesagt, und
  /// [lohnt] bleibt wahr.
  void abgeschlossen(String nachbar) {
    if (_vergessen) return;
    final jetzt = _jetzt();
    final n = _nachbar(nachbar, jetzt);
    if (n.imAngebot.isNotEmpty) n.unserAngebot = jetzt;
    // WAS ER NICHT GEHOLT HAT, KENNT ER SCHON, ausser er hat so viel geholt,
    // wie auf einmal geht ([Reisegrenzen.jeBegegnung]). Dann ist der Rest noch
    // offen, und es lohnt sich gleich noch einmal.
    for (final k in n.holtSpaeterMehr ? n.geholt : n.imAngebot) {
      n.angeboten[k] = jetzt;
    }
    n.geholt.clear();
    n.holtSpaeterMehr = false;
    n.quittiert.addAll(n.imVersand);
    n.imAngebot.clear();
    n.imVersand.clear();
  }

  /// [post] kam an, liess sich aber nicht lesen. Kein Beleg fuer den Absender,
  /// und nach einem Neustart kommt sie nicht wieder.
  void nichtLesbar(Reisepost post) =>
      _rucksack.nichtLesbar(post._id, weitertragen: _fuerAndere);

  /// Was wir [nachbar] anzubieten haben, oder null.
  Uint8List? angebot(String nachbar) {
    final jetzt = _jetzt();
    _rucksack.raeumeAuf(jetzt);
    if (nochNoetig case final f?) _rucksack.zieheZurueck(f);
    final ids = [for (final p in _anbietbar) p.id];
    if (ids.isEmpty) return null;
    // GEMISCHT, damit die Reihenfolge nicht verraet, was zuletzt dazukam, und
    // damit bei mehr als [Reisegrenzen.angebotMax] jedes einmal drankommt.
    ids.shuffle(_wuerfel);
    final salz = _salz();
    final dabei = ids.take(grenzen.angebotMax).toList();
    final n = _nachbar(nachbar, jetzt)
      ..unserSalz = salz
      ..unserAngebot = jetzt;
    n.imAngebot
      ..clear()
      ..addAll([for (final id in dabei) _merkzahl(id)]);
    return _baue(artAngebot, [
      salz,
      for (final id in dabei) _kurz(salz, id),
    ]);
  }

  /// Verarbeitet, was [nachbar] geschickt hat. Zurueck kommt, was ihm zu
  /// antworten ist.
  ///
  /// [nachbar] ist, was der Funk von ihm weiss, etwa eine Bluetooth-Adresse.
  /// Sie wird nicht gespeichert.
  ///
  /// Wirft bei Unsinn nicht: hier schreiben Fremde.
  Future<List<Uint8List>> nimm(String nachbar, Uint8List roh) =>
      _nacheinander(() async {
        if (_vergessen) return const [];
        if (roh.length <= _kopf || roh[0] != kennung) return const [];
        final rest = Uint8List.sublistView(roh, _kopf);
        final jetzt = _jetzt();
        _rucksack.raeumeAuf(jetzt);
        final n = _nachbar(nachbar, jetzt);
        switch (roh[1]) {
          case artAngebot:
            return _nimmAngebot(n, rest, jetzt);
          case artWunsch:
            return _nimmWunsch(n, rest);
          case artPaket:
            await _nimmPaket(n, rest, jetzt);
          case artQuittung:
            _nimmQuittungen(n, rest, jetzt);
        }
        // KEINE ANTWORT AUF EIN PAKET, auch keine leere: sonst verriete ihre
        // Verspaetung, ob es zu oeffnen war.
        return const [];
      });

  Future<void> dispose() async {
    await _eingang.close();
    await _zugestellt.close();
  }

  // ══════════════════════════════════════════════════════ die vier Nachrichten

  List<Uint8List> _nimmAngebot(_Nachbar n, Uint8List rest, DateTime jetzt) {
    final zuletzt = n.letztesAngebot;
    if (zuletzt != null &&
        !zuletzt.isAfter(jetzt) &&
        jetzt.difference(zuletzt) < grenzen.angebotAbstand) {
      return const [];
    }
    final (:salz, :kurze) = _liesListe(rest);
    if (salz == null || kurze.isEmpty) return const [];
    n.letztesAngebot = jetzt;

    final quittungen = <Uint8List>[];
    final unbekannt = {for (final k in kurze) _hex(k): k};
    for (final g in _rucksack.gemerkt) {
      if (unbekannt.remove(_hex(_kurz(salz, g.id))) == null) continue;
      n.hat.add(_merkzahl(g.id));
      if (!g.quittiert(jetzt)) continue;
      quittungen.add(g.quittung!);
      // Geht die Begegnung gut zu Ende, weiss er es. Sonst riefe man ihn nur
      // dafuer noch einmal an (gefunden am 25.12.2026 im Emulator).
      n.imVersand.add(_merkzahl(g.id));
    }

    final frei = [
      grenzen.jeBegegnung,
      grenzen.jeNachbarUndStunde - n.genommen,
      grenzen.insgesamtUndStunde - _genommen,
    ].reduce(min);
    final wunsch = unbekannt.entries.take(max(0, frei)).toList();
    n
      ..seinSalz = salz
      ..gewuenscht = {for (final w in wunsch) w.key};
    return [
      if (quittungen.isNotEmpty) _baue(artQuittung, quittungen),
      if (wunsch.isNotEmpty)
        _baue(artWunsch, [salz, for (final w in wunsch) w.value]),
    ];
  }

  List<Uint8List> _nimmWunsch(_Nachbar n, Uint8List rest) {
    final (:salz, :kurze) = _liesListe(rest);
    final unseres = n.unserSalz;
    if (salz == null || unseres == null || _hex(salz) != _hex(unseres)) {
      return const [];
    }
    // EIN WUNSCH JE ANGEBOT. Sonst liesse sich mit einem Salz beliebig oft
    // nachfragen, was sonst noch im Rucksack liegt.
    n.unserSalz = null;
    n.holtSpaeterMehr = kurze.length >= grenzen.jeBegegnung;
    n.geholt.clear();
    final offen = {for (final k in kurze) _hex(k)};
    final aus = <Uint8List>[];
    for (final p in _anbietbar.toList()) {
      if (offen.isEmpty ||
          n.gegeben >= grenzen.jeNachbarUndStunde ||
          _gegeben >= grenzen.insgesamtUndStunde) {
        break;
      }
      if (!offen.remove(_hex(_kurz(salz, p.id)))) continue;
      final paket = _rucksack.paket(p.id);
      if (paket == null) continue;
      n.gegeben++;
      _gegeben++;
      // HIER NICHT ALS "ER HAT ES" VERMERKEN, das macht [abgeschlossen]. Das
      // Paket geht jetzt erst hinaus. Stand es hier, und die Verbindung riss
      // dabei ab, wurde es ihm nie wieder angeboten (gefunden am 24.12.2026 in
      // der Rechnung "huette": besserer Funk, weniger Zustellungen).
      n.geholt.add(_merkzahl(p.id));
      aus.add(_baue(artPaket, [paket.bytes]));
    }
    return aus;
  }

  Future<void> _nimmPaket(_Nachbar n, Uint8List rest, DateTime jetzt) async {
    final p = Reisepaket.lies(rest);
    final salz = n.seinSalz;
    if (p == null || p.spruenge < 1 || salz == null) return;
    // UNGEBETENES FAELLT WEG, bevor irgendetwas gerechnet oder gemerkt wird.
    // Damit bestimmt der Empfaenger, wie viel hereinkommt, nicht der Sender.
    if (!n.gewuenscht.remove(_hex(_kurz(salz, p.id)))) return;
    n.genommen++;
    _genommen++;
    n.hat.add(_merkzahl(p.id));
    if (_rucksack.kennt(p.id)) return;

    final weiter = p.mitSpruengen(_naechsterStand(p.spruenge));
    final von = _absender(p);
    final umschlag = von == null ? null : await p.oeffne(von, _ich);
    if (_vergessen) return;
    if (umschlag != null) {
      if (_rucksack.lege(weiter,
          art: Packart.fuerMich, gruppe: n.gruppe, jetzt: jetzt)) {
        _eingang.add(Reisepost(von!.adresse, umschlag, p.id));
      }
      return;
    }
    // WAS SICH NICHT OEFFNEN LIESS, obwohl der Pruefwert passte, ist unterwegs
    // verdorben worden. Es wird behandelt wie fremde Post: wer es untergeschoben
    // hat, soll nicht sehen, dass es hier jemanden angeht.
    if (_fuerAndere && weiter.spruenge > 0) {
      _rucksack.lege(weiter, art: Packart.fremd, gruppe: n.gruppe, jetzt: jetzt);
    } else {
      _rucksack.merkeNur(p, jetzt);
    }
  }

  void _nimmQuittungen(_Nachbar n, Uint8List rest, DateTime jetzt) {
    const l = Reisepaket.quittungLaenge;
    if (rest.length % l != 0 || rest.length ~/ l > grenzen.angebotMax) return;
    for (var i = 0; i < rest.length; i += l) {
      final q = Uint8List.fromList(rest.sublist(i, i + l));
      final (:betrifft, :zugestellt) = _rucksack.nimmQuittung(q, jetzt);
      n.quittiert.addAll(betrifft.map(_merkzahl));
      for (final p in zugestellt) {
        final k = p.kennung;
        if (k != null) _zugestellt.add(k);
      }
    }
  }

  // ═══════════════════════════════════════════════════════════ Kleinkram

  Iterable<Rucksackpaket> get _anbietbar => !_fuerAndere
      ? const []
      : _rucksack.pakete.where((p) => p.spruenge > 0);

  /// Ob es sich lohnt, [n] dieses Paket anzubieten.
  bool _neuFuer(_Nachbar n, Rucksackpaket p, DateTime jetzt) {
    final k = _merkzahl(p.id);
    final wann = n.angeboten[k];
    if (wann == null) return !n.hat.contains(k);
    return wann.isAfter(jetzt) ||
        jetzt.difference(wann) >= grenzen.nochmalNach;
  }

  Iterable<Gemerkt> _offeneQuittungen(_Nachbar n, DateTime jetzt) =>
      _rucksack.gemerkt.where((g) {
        if (!g.quittiert(jetzt)) return false;
        final k = _merkzahl(g.id);
        return !n.quittiert.contains(k) &&
            (n.hat.contains(k) || n.angeboten.containsKey(k));
      });

  /// Die ersten sechs Byte der Kennung als Zahl. Nur fuer die Listen je
  /// Nachbar: dort stehen womoeglich Tausende, und eine Verwechslung kostete
  /// hoechstens ein Angebot.
  static int _merkzahl(Uint8List id) {
    var n = 0;
    for (var i = 0; i < 6; i++) {
      n = n * 256 + id[i];
    }
    return n;
  }

  /// Von welchem Kontakt [p] an uns ist, oder null.
  NahKontakt? _absender(Reisepaket p) =>
      _kontakte.where((k) => p.istVon(k, _ich)).firstOrNull;

  /// Mit wie vielen Uebergaben ein eigenes Paket startet: 18, 19 oder 20.
  ///
  /// NICHT IMMER GLEICH, sonst waere jedes Paket mit vollem Zaehler eines vom
  /// Absender. Das allein genuegt aber nicht: den hoechsten Stand haette dann
  /// immer noch nur er. Deshalb laesst [_naechsterStand] ihn manchmal stehen.
  int _startwert() => Reisepaket.spruengeMax - _wuerfel.nextInt(3);

  /// Der Zaehlerstand nach einer Uebergabe.
  ///
  /// EINS WENIGER, AUSSER GANZ OBEN: dort bleibt er in der Haelfte der Faelle
  /// stehen. So kommt auch von Traegern ein Paket mit vollem Zaehler, und der
  /// beweist nichts mehr. (Den Kniff kennt man von Freenet.)
  ///
  /// DER PREIS: "hoechstens zwanzig Uebergaben" stimmt nicht genau. Eines von
  /// sechs Paketen darf mindestens eine mehr machen, eines von zwoelf
  /// mindestens zwei, und so weiter. Dass keines im Kreis laeuft, sichert
  /// ohnehin die Merkliste.
  int _naechsterStand(int stand) =>
      stand == Reisepaket.spruengeMax && _wuerfel.nextBool() ? stand : stand - 1;

  /// Das Konto dieses Nachbarn. Rechnet nebenbei die Stunden ab.
  _Nachbar _nachbar(String name, DateTime jetzt) {
    if (_vorbei(_stunde, jetzt)) {
      _stunde = jetzt;
      _genommen = 0;
      _gegeben = 0;
    }
    var n = _nachbarn.remove(name);
    if (n == null) {
      while (_nachbarn.length >= _nachbarnMax) {
        // Der am laengsten stille zuerst: die Karte ist nach letztem Kontakt
        // geordnet, weil jeder Zugriff ihn neu ans Ende stellt.
        _nachbarn.remove(_nachbarn.keys.first);
      }
      n = _Nachbar(1 + _wuerfel.nextInt(0x7FFFFFFF), jetzt);
    } else if (_vorbei(n.stunde, jetzt)) {
      n
        ..stunde = jetzt
        ..genommen = 0
        ..gegeben = 0;
    }
    return _nachbarn[name] = n;
  }

  /// Ob die Stunde um ist. Auch, wenn die Uhr zurueckgesprungen ist.
  static bool _vorbei(DateTime? seit, DateTime jetzt) =>
      seit == null ||
      seit.isAfter(jetzt) ||
      jetzt.difference(seit) >= const Duration(hours: 1);

  /// Nacheinander, in der Reihenfolge der Aufrufe. Das Oeffnen eines Pakets
  /// wartet; dazwischen darf niemand dasselbe Paket ein zweites Mal hineinlegen.
  Future<void> _kette = Future<void>.value();
  Future<T> _nacheinander<T>(Future<T> Function() aufgabe) {
    final lauf = _kette.then((_) => aufgabe());
    _kette = lauf.then<void>((_) {}, onError: (Object _) {});
    return lauf;
  }

  Uint8List _salz() => Uint8List.fromList(
      [for (var i = 0; i < _salzLaenge; i++) _wuerfel.nextInt(256)]);

  /// Die Kurzkennung eines Pakets in EINEM Angebot.
  ///
  /// GESALZEN, DAMIT DER RUCKSACK KEIN AUSWEIS WIRD. Mit festen Kennungen waere
  /// die Liste der Pakete ein Fingerabdruck: wer sie zweimal hoert, erkennt
  /// das Telefon wieder, auch mit neuer Bluetooth-Adresse. So sieht jedes
  /// Angebot anders aus, und nur wer ein Paket selbst schon hatte, findet es
  /// darin.
  static Uint8List _kurz(Uint8List salz, Uint8List id) => Uint8List.fromList(
      const DartSha256().hashSync([...salz, ...id]).bytes.sublist(0, _kurzLaenge));

  static Uint8List _baue(int art, List<Uint8List> teile) => (BytesBuilder()
        ..addByte(kennung)
        ..addByte(art)
        ..add([for (final t in teile) ...t]))
      .toBytes();

  ({Uint8List? salz, List<Uint8List> kurze}) _liesListe(Uint8List rest) {
    final n = (rest.length - _salzLaenge) ~/ _kurzLaenge;
    if (rest.length < _salzLaenge ||
        (rest.length - _salzLaenge) % _kurzLaenge != 0 ||
        n > grenzen.angebotMax) {
      return (salz: null, kurze: const []);
    }
    Uint8List ab(int von, int l) => Uint8List.fromList(rest.sublist(von, von + l));
    return (
      salz: ab(0, _salzLaenge),
      kurze: [
        for (var i = 0; i < n; i++) ab(_salzLaenge + i * _kurzLaenge, _kurzLaenge),
      ],
    );
  }

  static String _hex(Uint8List b) =>
      b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
}
