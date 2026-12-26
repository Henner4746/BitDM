// update_ablauf.dart — was der Updater wann tut. Der Zustand und alle Regeln.
//
//   Relay nennt eine neuere Fassung
//     → am Rechner: nach ein paar Minuten still laden, pruefen, "ist bereit"
//     → sonst (Handy, Mac, ueber Tor, Schalter aus): "ist verfuegbar", geladen wird auf Tipp
//     → Mensch tippt "Neu starten" → noch einmal pruefen → einrichten
//
// KEINE ANFRAGE, SOLANGE ES NICHTS NEUES GIBT. Die Auskunft kommt mit der Anmeldung beim Relay,
// wie der Hinweis bisher auch. EINGERICHTET WIRD NIE UNGEFRAGT.
//
// NIE AM START. Nichts hiervon laeuft, bevor BitDM beim Relay angemeldet ist, und auf der Platte
// liegt nur das Paket: weder die Liste noch ein Zustand. Es gibt also nichts Gespeichertes, an
// dem ein Start haengen koennte, auch nicht mit einer kaputten Liste. Und kein Fehler von hier
// kommt je oben an.
//
// DER NOTAUSGANG: nennt der Relay eine andere Fassung oder keine mehr, ist auch "bereit" weg.

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../fassung.dart' show istNeuereFassung;
import '../anhang/abbruch.dart';
import 'update_art.dart';
import 'update_einrichter.dart';
import 'update_laden.dart';
import 'update_liste.dart';

enum UpdateLage {
  /// Es gibt nichts Neues, oder noch hat niemand etwas gesagt.
  nichts,

  /// Es gibt etwas, holen muss es der Mensch selbst: "Zur Webseite", wie bisher.
  hinweis,

  /// Es gibt etwas, und BitDM kann es holen.
  angeboten,

  laedt,

  /// Geladen und geprueft.
  bereit,

  richtetEin,

  /// Das Einrichten ging nicht. Die alte Fassung laeuft weiter.
  misslungen,

  /// Unterschrift oder Datei stimmten nicht. Geloescht, und bis zum naechsten Start Ruhe.
  verworfen,
}

/// Warum "Laden" nicht ging. Steht dann beim Angebot.
enum UpdateMangel { netz, platz }

class UpdateAblauf extends ChangeNotifier {
  UpdateAblauf({
    required this.einrichter,
    required this.lader,
    required this.schluessel,
    required this.eigene,
    this.probe = false,
    DateTime Function()? jetzt,
    Duration Function()? pause,
  })  : _jetzt = jetzt ?? DateTime.now,
        _pause = pause ?? _einPaarMinuten {
    einrichter.beiFehlschlag = () {
      if (_lage != UpdateLage.bereit && _lage != UpdateLage.richtetEin) return;
      _weggelegt = false;
      _setze(UpdateLage.misslungen);
    };
  }

  final UpdateEinrichter einrichter;
  final UpdateLader lader;
  final List<UpdateSchluessel> schluessel;

  /// Die Fassung, die gerade laeuft.
  final String eigene;

  /// Ein Testbau (update_schluessel.dart): dann gelten die Schalter in update_art.dart nicht.
  final bool probe;
  final DateTime Function() _jetzt;

  /// Wie lange nach der Anmeldung still geladen wird. NICHT GLEICH: beim Start holt BitDM gerade
  /// Nachrichten, und nicht jeder soll im selben Augenblick beim Server stehen.
  final Duration Function() _pause;

  static Duration _einPaarMinuten() => Duration(seconds: 60 + Random.secure().nextInt(241));

  /// Frueher als so wird nach einem Netzfehler nicht von selbst noch einmal geladen: bei
  /// wackligem Netz meldet sich BitDM oft an.
  static const Duration nochmalNach = Duration(minutes: 10);

  // ─────────────────────────────────── Was AppState dazu sagt

  /// Ob ueberhaupt etwas hinausgehen darf: entsperrt, nicht "Nur in der Naehe", nicht mitten im
  /// Loeschen.
  bool Function() darfInsNetz = () => false;

  /// Ob ohne Tipp geladen werden darf: der Schalter ist an, und es geht nicht ueber Tor.
  bool Function() darfVonSelbst = () => false;

  /// Welchen Weg eine Anfrage jetzt naehme: direkt oder durch Tor. Nur zum Vergleichen.
  Object? Function() weg = () => null;

  // ─────────────────────────────────── Der Stand

  UpdateLage get lage => _lage;
  UpdateLage _lage = UpdateLage.nichts;

  /// Die Fassung, um die es geht. Null, wenn es keine neuere gibt.
  String? get neu => _neu;
  String? _neu;

  /// Wie BitDM hier an eine neue Fassung kommt. Gefragt wird erst, wenn es eine gibt oder jemand
  /// die Einstellungen ansieht ([frageArt]).
  UpdateArt get art => _art ?? UpdateArt.hinweis;
  bool get artBekannt => _art != null;
  UpdateArt? _art;
  Future<UpdateArt>? _artLauf;

  /// Antwortet das System darauf nicht, bleibt es beim Hinweis.
  static const Duration artFrist = Duration(seconds: 5);

  Future<UpdateArt> frageArt() async {
    if (_art case final a?) return a;
    UpdateArt a;
    try {
      a = freigegebeneArt(await (_artLauf ??= einrichter.art().timeout(artFrist)), probe: probe);
    } on Object {
      a = UpdateArt.hinweis;
    }
    if (_art == null && !_zu) {
      _art = a;
      notifyListeners();
    }
    return a;
  }

  /// Waehrend [UpdateLage.laedt], in Prozent.
  int get prozent => _prozent;
  int _prozent = 0;

  UpdateMangel? get mangel => _mangel;
  UpdateMangel? _mangel;

  /// Ob gerade etwas ohne Zutun des Nutzers geschieht. Dann steht darueber keine Karte da.
  bool get still => _still;
  bool _still = false;

  /// "Spaeter": bis zum naechsten Start steht keine Karte mehr da. Unter "Ueber BitDM" schon.
  bool get weggelegt => _weggelegt;
  bool _weggelegt = false;

  /// Der letzte Start brach ein Update ab (Startargument `--update-misslungen`). Dieselbe Fassung
  /// laedt dann nicht gleich wieder von selbst.
  bool ebenMisslungen = false;

  ({File datei, UpdateDatei soll, UpdateListe liste})? _paket;
  Abbruch? _abbruch;

  /// Auf welchem [weg] das laufende Laden begann.
  Object? _begonnenAuf;
  Timer? _takt;
  DateTime? _nichtVor;
  bool _restGeraeumt = false;
  bool _zu = false;

  /// Zaehlt, um welche Ansage es geht: was zu einer frueheren gehoert, meldet sich nicht mehr.
  int _nr = 0;

  void _setze(UpdateLage l, {UpdateMangel? mangel, bool still = false}) {
    if (_zu) return;
    _lage = l;
    _mangel = mangel;
    _still = still;
    notifyListeners();
  }

  // ─────────────────────────────────── Ansage und Regeln

  /// Der Relay hat bei der Anmeldung [fassung] genannt, oder keine (null).
  Future<void> angesagt(String? fassung) async {
    if (_zu) return;
    if (fassung == null || !istNeuer(fassung)) {
      _vergissAnsage();
      unawaited(_raeumeAuf(null));
      return;
    }
    if (fassung == _neu) {
      _plane();
      return;
    }
    _vergissAnsage();
    _neu = fassung;
    final nr = _nr;
    final gefragt = await frageArt();
    if (nr != _nr || _zu) return;
    // NICHT, WENN HIER DIE ALTE FASSUNG VON NEBENAN LAEUFT: der letzte Ausweg in windows/bitdm.iss.
    // Mit dem Setup, das hier liegt, bringt Windows das beim naechsten Anmelden in Ordnung.
    if (gefragt.laedt || !ebenMisslungen) {
      unawaited(_raeumeAuf(gefragt.laedt && updateFassungTaugt(fassung) ? fassung : null));
    }
    if (!gefragt.laedt || !updateFassungTaugt(fassung)) {
      _setze(gefragt == UpdateArt.keine ? UpdateLage.nichts : UpdateLage.hinweis);
    } else if (ebenMisslungen) {
      ebenMisslungen = false;
      _setze(UpdateLage.misslungen);
    } else {
      _setze(UpdateLage.angeboten, still: _gehtVonSelbst);
      _plane();
    }
  }

  /// Ob [fassung] neuer ist als die eigene, auch als Vorabfassung.
  bool istNeuer(String fassung) => istNeuereFassung(fassung, eigen: eigene);

  void _vergissAnsage() {
    _nr++;
    _takt?.cancel();
    _abbruch?.loeseAus();
    _abbruch = null;
    _paket = null;
    _neu = null;
    _nichtVor = null;
    _weggelegt = false;
    if (_lage != UpdateLage.nichts) _setze(UpdateLage.nichts);
  }

  bool get _gehtVonSelbst => art.vonSelbst && darfInsNetz() && darfVonSelbst();

  /// Etwas an den Bedingungen hat sich geaendert: Tor, "Nur in der Naehe", der Schalter, die
  /// Sperre.
  ///
  /// WECHSELT DER WEG, IST AUCH MIT DEM LADEN AUF TIPP SCHLUSS: wer Tor einschaltet, dem darf
  /// nicht noch eine Viertelstunde lang eine direkte Leitung offen stehen. Was da ist, bleibt
  /// liegen, und der naechste Tipp macht auf dem neuen Weg weiter.
  void geaendert() {
    if (_zu || _neu == null) return;
    if (_lage == UpdateLage.laedt &&
        (!darfInsNetz() || _still && !_gehtVonSelbst || weg() != _begonnenAuf)) {
      _abbruch?.loeseAus();
    }
    // Der Schalter geht aus, solange noch gar nichts geladen wird: dann ist es ein Angebot.
    if (_lage == UpdateLage.angeboten && _still && !_gehtVonSelbst && darfInsNetz()) {
      _takt?.cancel();
      _setze(UpdateLage.angeboten);
    }
    _plane();
  }

  void _plane() {
    if (_zu || _neu == null || !_gehtVonSelbst || (_takt?.isActive ?? false)) return;
    // Nach einem Netzfehler steht "hinweis" da, und es geht trotzdem weiter.
    if (_lage != UpdateLage.angeboten && _lage != UpdateLage.hinweis) return;
    if (!art.laedt || !updateFassungTaugt(_neu!)) return;
    var warten = _pause();
    final frueh = _nichtVor?.difference(_jetzt());
    if (frueh != null && frueh > warten) warten = frueh;
    _takt = Timer(warten, () {
      if (_gehtVonSelbst && _lage != UpdateLage.laedt) unawaited(_lade(still: true));
    });
  }

  // ─────────────────────────────────── Laden

  /// "Laden". [frage] bekommt die Datei aus der geprueften Liste und sagt, ob es losgeht: unter
  /// Android stimmt der Nutzer erst zu, wenn Groesse und Herkunft dastehen (Regeln von F-Droid).
  Future<void> laden({Future<bool> Function(UpdateDatei datei)? frage}) async {
    if (_zu || _neu == null || !darfInsNetz()) return;
    if (!const {UpdateLage.angeboten, UpdateLage.misslungen}.contains(_lage)) return;
    _takt?.cancel();
    await _lade(still: false, frage: frage);
  }

  /// "Abbrechen", solange geladen wird. Was schon da ist, bleibt fuer das naechste Mal liegen,
  /// und heute faengt BitDM nicht von selbst wieder an.
  void brichAb() {
    _nichtVor = _jetzt().add(const Duration(days: 1));
    _abbruch?.loeseAus();
  }

  Future<void> _lade({required bool still, Future<bool> Function(UpdateDatei)? frage}) =>
      _lauf = _ladeJetzt(still: still, frage: frage);
  Future<void>? _lauf;

  Future<void> _ladeJetzt(
      {required bool still, Future<bool> Function(UpdateDatei)? frage}) async {
    final nr = _nr, fassung = _neu!;
    final abbruch = _abbruch = Abbruch();
    bool vorbei() => nr != _nr || _zu;
    _begonnenAuf = weg();
    _prozent = 0;
    _setze(UpdateLage.laedt, still: still);
    try {
      final liste =
          UpdateListe.lies(await lader.liste(fassung, abbruch: abbruch), schluessel: schluessel);
      final soll = _sollAus(liste, fassung);
      if (frage != null) {
        if (!await frage(soll)) throw const AnhangAbgebrochen();
        abbruch.pruefe();
      }
      final datei = await lader.paket(soll,
          fassung: fassung,
          ordner: await einrichter.bereiteOrdner(),
          abbruch: abbruch, fortschritt: (anteil) {
        final p = (anteil * 100).floor();
        if (p == _prozent || vorbei()) return;
        _prozent = p;
        notifyListeners();
      });
      if (vorbei()) return;
      _paket = (datei: datei, soll: soll, liste: liste);
      _setze(UpdateLage.bereit);
    } on AnhangAbgebrochen {
      if (vorbei()) return;
      _setze(UpdateLage.angeboten, still: _gehtVonSelbst);
      _plane();
    } on ListeGiltNicht catch (e) {
      if (vorbei()) return;
      if (e.grund.verdaechtig) return await _verwirf();
      _setze(UpdateLage.hinweis);
      _nichtVor = _jetzt().add(const Duration(days: 1));
    } on UpdateFalscheDatei {
      if (!vorbei()) await _verwirf();
    } on UpdateKeinPlatz {
      if (vorbei()) return;
      _nichtVor = _jetzt().add(const Duration(days: 1));
      _setze(UpdateLage.angeboten, mangel: UpdateMangel.platz);
    } on Object catch (e) {
      // Kein Netz, oder etwas, woran niemand gedacht hat. In beiden Faellen laeuft BitDM weiter.
      if (vorbei()) return;
      _nichtVor = _jetzt().add(nochmalNach);
      final nichtsDa = e is UpdateNetzfehler && e.fehlt;
      still || nichtsDa
          ? _setze(UpdateLage.hinweis)
          : _setze(UpdateLage.angeboten, mangel: UpdateMangel.netz);
    } finally {
      if (identical(_abbruch, abbruch)) _abbruch = null;
    }
  }

  UpdateDatei _sollAus(UpdateListe liste, String fassung) => liste.fuer(
      angesagt: fassung,
      eigene: eigene,
      system: art.system!,
      name: art.dateiname(fassung),
      jetzt: _jetzt());

  Future<void> _verwirf() async {
    _paket = null;
    _setze(UpdateLage.verworfen);
    await _raeumeAuf(null);
  }

  // ─────────────────────────────────── Einrichten

  /// "Neu starten". Gibt es kein Zurueck mehr, laeuft zuerst [schliesse] und dann [beende]; bis
  /// dahin kann alles scheitern, ohne dass etwas verloren geht.
  Future<void> einrichten({
    required Future<void> Function() schliesse,
    required Future<void> Function() beende,
  }) async {
    final p = _paket;
    if (_zu || _lage != UpdateLage.bereit || p == null) return;
    final nr = _nr, fassung = _neu!;
    _setze(UpdateLage.richtetEin);
    try {
      // NOCH EINMAL, denn zwischen "bereit" und dem Tipp koennen Wochen liegen.
      _sollAus(p.liste, fassung);
      await einrichter.richteEin(UpdateAuftrag(
          paket: p.datei, soll: p.soll, fassung: fassung, schliesse: schliesse, beende: beende));
      // Unter Android laeuft BitDM weiter, bis jemand dort "Installieren" tippt.
      if (nr == _nr) _setze(UpdateLage.bereit);
    } on EinrichtenAbgelehnt {
      if (nr == _nr) _setze(UpdateLage.bereit);
    } on ListeGiltNicht {
      if (nr == _nr) _setze(UpdateLage.hinweis);
    } on Object catch (e) {
      if (nr != _nr) return;
      if (e is EinrichtenGescheitert && e.falscheDatei) return await _verwirf();
      _weggelegt = false;
      _setze(UpdateLage.misslungen);
    }
  }

  /// "Spaeter".
  void spaeter() {
    if (_zu) return;
    _weggelegt = true;
    notifyListeners();
  }

  // ─────────────────────────────────── Aufraeumen

  /// Wirft weg, was von anderen Fassungen als [fassung] herumliegt. Null: alles.
  Future<void> _raeumeAuf(String? fassung) async {
    try {
      if (!_restGeraeumt) {
        _restGeraeumt = true;
        await einrichter.raeume();
      }
      final o = await einrichter.ordner();
      if (!await o.exists()) return;
      if (fassung == null) {
        await o.delete(recursive: true);
        return;
      }
      final bleibt = art.dateiname(fassung);
      await for (final e in o.list(followLinks: false)) {
        final name = e.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
        if (name == bleibt || name == '$bleibt.teil') continue;
        await e.delete(recursive: true);
      }
    } on Object {
      // Ein Rest kostet Platz, sonst nichts.
    }
  }

  /// "Alles loeschen", Panik-Wort, Fernloeschung: danach verraet auch dieser Ordner nichts mehr.
  Future<void> vergiss() async {
    _vergissAnsage();
    // Bis der Abbruch die Datei losgelassen hat: unter Windows liesse sie sich sonst nicht
    // loeschen.
    await _lauf;
    await _raeumeAuf(null);
  }

  @override
  void dispose() {
    _zu = true;
    _takt?.cancel();
    _abbruch?.loeseAus();
    super.dispose();
  }
}
