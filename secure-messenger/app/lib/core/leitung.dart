// leitung.dart — lebt die Verbindung zum Relay noch, und kennt er die ID, an
// die eine Anfrage geht? (Teil des Kerns)
//
// EIN TEIL VON real_messenger_core.dart, weil alles hier am Zustand des Kerns
// haengt (wie nachreichen.dart).

part of 'real_messenger_core.dart';

/// Der Zustand dazu. Nur im Speicher.
class _Leitungsstand {
  /// Wie viele Leitungen hintereinander still gestorben sind, ohne dass der
  /// Relay auf ihnen je etwas bestaetigt hat.
  var stillTot = 0;

  /// Ob gerade jemand hinsieht (siehe [Leitung.leitungBeobachten]).
  var gewollt = false;
  Timer? takt;

  Duration nachsehenAlle = const Duration(seconds: 15);
  Duration hoechstensStill = const Duration(seconds: 30);
  Duration frist = const Duration(seconds: 15);

  /// IDs, zu denen der Relay kein Buendel hat (404).
  final unbekannt = <String>{};

  /// Wann nach einer davon zuletzt gefragt wurde (serverwechsel.dart).
  final gefragt = <String, DateTime>{};
  Timer? fragtWieder;
  Duration unbekannteAlle = const Duration(minutes: 10);

  final wechsel = StreamController<void>.broadcast();

  void vergiss() {
    fragtWieder?.cancel();
    fragtWieder = null;
    unbekannt.clear();
    gefragt.clear();
  }

  Future<void> schliesse() async {
    takt?.cancel();
    takt = null;
    vergiss();
    await wechsel.close();
  }
}

extension Leitung on RealMessengerCore {
  /// Eine ID wurde als unbekannt vermerkt oder ist es nicht mehr.
  Stream<void> get leitungGeaendert => _leitung.wechsel.stream;

  /// Siehe [_Leitungsstand.stillTot]. Danach richtet sich, wie lange die App
  /// bis zum naechsten Versuch wartet (app_state `_planeWiederverbindung`):
  /// ein Relay, der jeden hereinlaesst und dann schweigt, soll nicht alle
  /// zwanzig Sekunden neuen Besuch bekommen.
  int get stillGestorben => _leitung.stillTot;

  // ═══════════════════════════════════════════════ Lebt die Leitung noch?

  /// Ob jemand vor der App sitzt (oder die Leitung am PC und im Browser
  /// ohnehin immer steht). Dann wird nach einer halben Minute Stille
  /// nachgefragt, und eine tote Leitung faellt in hoechstens einer Minute auf.
  ///
  /// IM HINTERGRUND AM HANDY NICHT: dort genuegt das Lebenszeichen alle 90
  /// Sekunden (netz_zugang_native.dart). Oefter zu wecken kostet Akku fuer
  /// jemanden, der gar nicht hinsieht. Im BROWSER gibt es dieses
  /// Lebenszeichen nicht — dort ist das hier das einzige.
  set leitungBeobachten(bool an) {
    _leitung.gewollt = an;
    _stelleLeitungswache();
    if (_leitung.unbekannt.isNotEmpty) _planeUnbekannte();
  }

  /// Wann zuletzt etwas vom Relay kam, solange die Leitung steht.
  DateTime? get zuletztGehoert =>
      _conn == ConnectionState.online ? _relay?.zuletztGehoert : null;

  void _stelleLeitungswache() {
    final l = _leitung;
    if (!l.gewollt || _conn != ConnectionState.online) {
      l.takt?.cancel();
      l.takt = null;
      return;
    }
    l.takt ??= Timer.periodic(
        l.nachsehenAlle,
        (_) => unawaited(leitungPruefen(
            hoechstensStill: l.hoechstensStill, frist: l.frist)));
  }

  /// Fragt nach, ob die Leitung noch lebt ([RelayClient.lebt]). Ist sie tot,
  /// geht der Zustand auf "getrennt", und die App verbindet neu. Wirft nie.
  ///
  /// OHNE ANGABEN fuer den Augenblick, in dem jemand die App oeffnet: da
  /// zaehlt jede Sekunde.
  Future<void> leitungPruefen(
      {Duration hoechstensStill = const Duration(seconds: 5),
      Duration frist = const Duration(seconds: 10)}) async {
    final r = _relay;
    if (r == null || _conn != ConnectionState.online) return;
    try {
      await r.lebt(hoechstensStill: hoechstensStill, frist: frist);
    } catch (_) {
      // Mitten in der Frage geschlossen: der Abbruch meldet sich selbst.
    }
  }

  /// "Neu verbinden", obwohl die Leitung zu stehen scheint: sie ist SOFORT
  /// vergessen, geschlossen wird sie nebenher.
  ///
  /// NICHT [disconnect]: das wartet, bis sie zu ist, und eine tote braucht dafuer
  /// Sekunden, in denen weiter "Verbunden" da stand.
  void leitungAufgeben() {
    final r = _relay;
    if (r == null || _conn != ConnectionState.online) return;
    _geraeuschTakt?.cancel();
    _abgleich.halte();
    unawaited(_relayAbo?.cancel());
    _relayAbo = null;
    _relay = null;
    _setzeVerbindung(ConnectionState.disconnected);
    unawaited(_gibAuf(r));
  }

  // ═════════════════════════════════════════ Kennt der Relay diese ID?
  //
  // Bis 22.12.2026 stand nach einer Anfrage an eine ID, die es nicht gibt,
  // "Anfrage gesendet" da und dann fuer immer "wartet". Der Relay hatte die
  // ganze Zeit "kenne ich nicht" gesagt, und die App behielt es fuer sich.
  //
  // KEIN ENDGUELTIGES URTEIL: wer BitDM eben erst eingerichtet hat und noch
  // nie verbunden war, sieht genauso aus. Deshalb wird weiter gefragt.

  bool relayKenntNicht(String id) => _leitung.unbekannt.contains(id);

  /// Das Buendel fuer die erste Sitzung mit [an].
  Future<RelayBundleResponse> _holeErstesBuendel(
      RelayClient relay, String an) async {
    try {
      final b = await relay.fetchBundle(an);
      _merkeUnbekannt(an, false);
      return b;
    } on RelayException catch (e) {
      if (e.statusCode == 404) _merkeUnbekannt(an, true);
      rethrow;
    }
  }

  void _planeUnbekannte() {
    final l = _leitung;
    if (!l.gewollt) return;
    l.fragtWieder ??= Timer(l.unbekannteAlle, _frageUnbekannteWieder);
  }

  void _merkeUnbekannt(String an, bool unbekannt) {
    final l = _leitung;
    if (unbekannt) {
      _planeUnbekannte();
      l.gefragt[an] = DateTime.now();
    }
    final neu = unbekannt ? l.unbekannt.add(an) : l.unbekannt.remove(an);
    if (neu && !l.wechsel.isClosed) l.wechsel.add(null);
  }

  /// SONST NUR BEIM VERBINDEN ([_wiederholeKontaktanfragen]) — und am PC steht
  /// eine Verbindung tagelang.
  void _frageUnbekannteWieder() {
    _leitung.fragtWieder = null;
    final chats = _chats;
    if (chats == null || _conn != ConnectionState.online) return;
    unawaited(_frageFehlendeNach());
    if (_leitung.unbekannt.isNotEmpty) _planeUnbekannte();
    final ruhen = chats.ruhendeAnfragen();
    for (final k in chats.alleKontakte()) {
      if (k.state == ContactState.outgoingPending &&
          _leitung.unbekannt.contains(k.id) &&
          !ruhen.contains(k.id)) {
        _frageAn(k.id);
      }
    }
  }

  /// NUR FUER TESTS: kuerzere Fristen.
  @visibleForTesting
  void leitungsfristenFuerTest(
      {Duration? nachsehenAlle,
      Duration? hoechstensStill,
      Duration? frist,
      Duration? unbekannteAlle}) {
    final l = _leitung;
    l.nachsehenAlle = nachsehenAlle ?? l.nachsehenAlle;
    l.hoechstensStill = hoechstensStill ?? l.hoechstensStill;
    l.frist = frist ?? l.frist;
    l.unbekannteAlle = unbekannteAlle ?? l.unbekannteAlle;
  }
}
