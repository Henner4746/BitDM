// tab_waechter.dart — im Browser arbeitet BitDM immer nur in EINEM Tab.
//
// WARUM (Nachttest vom 22.12.2026, zweimal nachgestellt): zwei Tabs sind zwei
// Kerne auf derselben Identitaet und derselben Datenbank in IndexedDB. Jeder
// haelt davon eine eigene Kopie im Arbeitsspeicher (IndexedDbFileSystem), beide
// werfen sich gegenseitig vom Relay, und beide drehen dieselben Sitzungen
// weiter. Von vier Nachrichten kam jeweils eine nie an, trotz Haken, und nach
// dem Neuladen fehlte, was der andere Tab geschrieben hatte. Es passiert
// leicht: ein Einladungslink oeffnet einen neuen Tab.
//
// WIE. Ein Platz, den immer nur ein Tab haben kann ([TabPlatz]: Web Locks,
// sonst ein Herzschlag in localStorage), und ein Draht zwischen den Tabs
// ([TabFunk]: BroadcastChannel, sonst storage-Ereignisse). Wer den Platz nicht
// bekommt, laedt KEINEN Kern und zeigt nur den Hinweis
// (oberflaeche/tab_hinweis.dart). "Hier benutzen" bittet den anderen Tab
// abzugeben: der macht Datenbank und Verbindung zu, schreibt fest, gibt den
// Platz her und laedt sich neu. Danach ist er selbst einer, der wartet.
//
// NEU LADEN STATT ABBAUEN. Ein Tab, der abgegeben hat, faengt von vorn an —
// so bleibt weder ein halber Kern noch eine alte Kopie der Datenbank im
// Speicher, die spaeter die neue ueberschreibt.
//
// Ohne Web-Bibliothek, damit sich der Ablauf auf jedem Rechner pruefen laesst
// (test/web/tab_waechter_test.dart). Die Browser-Seite: tab_draht_web.dart.

import 'dart:async';

import 'package:flutter/foundation.dart';

/// Der eine Platz, den immer nur ein Tab haben kann.
abstract interface class TabPlatz {
  /// Nimmt den Platz, wenn er frei ist. true: dieser Tab hat ihn jetzt.
  /// Mit [mitGewalt] auch, wenn ihn ein anderer hat — der erfaehrt es ueber
  /// [beiVerlust].
  Future<bool> nimm({bool mitGewalt = false});

  /// Gibt den Platz her.
  void gibFrei();

  /// Wird gerufen, wenn ein anderer Tab den Platz mit Gewalt genommen hat.
  void Function()? beiVerlust;
}

/// Der Draht zwischen den Tabs. Der Absender hoert sich selbst nicht.
abstract interface class TabFunk {
  void sende(Map<String, String> nachricht);
  void horche(void Function(Map<String, String> nachricht) beiNachricht);
}

/// Regelt, welcher Tab arbeitet. Der eine arbeitet, alle anderen warten.
class TabWaechter extends ChangeNotifier {
  TabWaechter({
    required this.platz,
    required this.funk,
    required this.neuLaden,
    this.sichtbar = _immer,
    this.liesNurDort = _nie,
    this.ebenAbgegeben = _nie,
    this.uebergabeFrist = const Duration(seconds: 4),
    this.raeumFrist = const Duration(seconds: 15),
    this.takt = const Duration(milliseconds: 200),
    this.nachsehen = const Duration(seconds: 2),
  });

  static bool _immer() => true;
  static bool _nie() => false;

  final TabPlatz platz;
  final TabFunk funk;

  /// Laedt diesen Tab neu — nach dem Abgeben.
  final void Function() neuLaden;

  /// Ob dieser Tab gerade zu sehen ist.
  final bool Function() sichtbar;

  /// Ob es die Identitaet NUR im Arbeitsspeicher des arbeitenden Tabs gibt
  /// (kein App-Passwort). Dann kostet das Uebernehmen die Identitaet.
  final bool Function() liesNurDort;

  /// Ob diese Seite nur neu geladen wurde, weil sie gerade abgegeben hat.
  final bool Function() ebenAbgegeben;

  /// So lange darf der andere Tab schweigen, bevor der Platz mit Gewalt
  /// genommen wird. Schweigen heisst: er ist eingefroren (iPhone, Akku sparen)
  /// oder abgestuerzt.
  final Duration uebergabeFrist;

  /// So lange darf er brauchen, wenn er geantwortet hat und noch aufraeumt.
  final Duration raeumFrist;

  final Duration takt;
  final Duration nachsehen;

  /// Raeumt auf, bevor dieser Tab abgibt: Verbindung zu, Datenbank zu und
  /// festgeschrieben.
  Future<void> Function()? beiAbgabe;

  /// Der Platz wurde mit Gewalt genommen. Nur noch loslassen, NICHTS mehr
  /// schreiben: die Datenbank gehoert ab jetzt dem anderen Tab.
  void Function()? beiVerdraengt;

  /// Ein Einladungslink, der in einem wartenden Tab aufging.
  void Function(String link)? beiEinladung;

  bool _arbeitet = false;
  bool _gibtAb = false;
  bool _uebernimmt = false;
  bool _raeumt = false;
  bool _einladungAngekommen = false;
  bool _nurDort = false;
  Timer? _takt;
  Future<bool>? _versuch;
  final _dran = Completer<void>();

  /// Ob dieser Tab der arbeitende ist.
  bool get arbeitet => _arbeitet;

  /// Ob "Hier benutzen" gerade laeuft.
  bool get uebernimmt => _uebernimmt;

  /// Ob der arbeitende Tab den Einladungslink bestaetigt hat.
  bool get einladungAngekommen => _einladungAngekommen;

  /// Siehe [liesNurDort]; nachgefuehrt, solange dieser Tab wartet.
  bool get nurDort => _nurDort;

  /// Sieht JETZT nach statt beim naechsten Takt. Vor "Hier benutzen" noetig:
  /// ein verdeckter Tab fuehrt [nurDort] nicht nach, und wer nebenan gerade
  /// eine Identitaet ohne App-Passwort angelegt hat und hierher wechselt, ist
  /// schneller als der Takt. Ohne Warnung kostete ihn der Druck die Identitaet.
  bool frageNurDort() {
    final jetzt = liesNurDort();
    if (jetzt != _nurDort) {
      _nurDort = jetzt;
      notifyListeners();
    }
    return jetzt;
  }

  /// Wird fertig, sobald dieser Tab arbeiten darf.
  Future<void> get dran => _dran.future;

  /// Versucht, den Platz zu bekommen. false: ein anderer Tab arbeitet, dieser
  /// wartet auf [dran].
  Future<bool> starte() async {
    funk.horche(_nimmNachricht);
    platz.beiVerlust = _verdraengt;
    // WER GERADE ABGEGEBEN HAT, GREIFT NICHT GLEICH WIEDER ZU. Sonst war die neu
    // geladene Seite in jedem dritten Fall schneller als der Tab, der den Platz
    // haben wollte: der stand dann [raeumFrist] lang vor "Einen Moment …" und
    // nahm ihn mit Gewalt (gemessen am 22.12.2026: 1 oder 16 Sekunden). Kommt
    // der andere doch nicht, faengt der Takt unten den Platz auf.
    if (!ebenAbgegeben() && await _versuche()) return true;
    _nurDort = liesNurDort();
    // NACHSEHEN STATT ANSTELLEN. Eine Warteschlange (locks.request ohne
    // ifAvailable) gaebe den Platz auch einem VERDECKTEN Tab: wer den
    // arbeitenden neu laedt, faende sich dort vor "schon in einem anderen Tab
    // offen", weil der verdeckte schneller war. So springt nur ein, wen
    // gerade jemand ansieht.
    _takt = Timer.periodic(nachsehen, (_) {
      if (!sichtbar()) return;
      frageNurDort();
      if (!_uebernimmt) unawaited(_versuche());
    });
    return false;
  }

  /// Reicht einen Einladungslink an den arbeitenden Tab weiter. Hier bleibt
  /// er trotzdem liegen, falls jemand diesen Tab uebernimmt.
  void schickeEinladung(String link) {
    if (_arbeitet) return;
    funk.sende({'art': 'einladung', 'link': link});
  }

  /// "Hier benutzen": bittet den anderen Tab abzugeben und faengt hier an.
  Future<void> hierBenutzen() async {
    if (_arbeitet || _uebernimmt) return;
    _uebernimmt = true;
    _raeumt = false;
    notifyListeners();
    funk.sende(const {'art': 'gibAb'});
    var gewartet = Duration.zero;
    while (!await _versuche()) {
      if (gewartet >= (_raeumt ? raeumFrist : uebergabeFrist)) {
        await _versuche(mitGewalt: true);
        break;
      }
      await Future<void>.delayed(takt);
      gewartet += takt;
    }
    _uebernimmt = false;
    notifyListeners();
  }

  Future<bool> _versuche({bool mitGewalt = false}) async {
    if (_arbeitet) return true;
    // Laeuft schon einer (der Takt), dessen Antwort abwarten: zwei Anfragen
    // desselben Tabs machten sich sonst den Platz streitig.
    final laeuft = _versuch;
    if (laeuft != null) {
      if (await laeuft || _arbeitet) return true;
      if (!mitGewalt) return false;
    }
    final neu = _versuch = platz.nimm(mitGewalt: mitGewalt);
    final bool da;
    try {
      da = await neu;
    } finally {
      _versuch = null;
    }
    if (!da) return false;
    _arbeitet = true;
    _takt?.cancel();
    _takt = null;
    if (!_dran.isCompleted) _dran.complete();
    return true;
  }

  void _nimmNachricht(Map<String, String> n) {
    switch (n['art']) {
      case 'gibAb' when _arbeitet:
        unawaited(_gibAb());
      case 'raeume' when !_arbeitet:
        _raeumt = true;
      case 'einladung' when _arbeitet && !_gibtAb:
        final link = n['link'];
        if (link == null) return;
        beiEinladung?.call(link);
        funk.sende(const {'art': 'einladungDa'});
      case 'einladungDa' when !_arbeitet:
        _einladungAngekommen = true;
        notifyListeners();
    }
  }

  Future<void> _gibAb() async {
    if (_gibtAb) return;
    _gibtAb = true;
    funk.sende(const {'art': 'raeume'});
    try {
      await beiAbgabe?.call();
    } catch (_) {
      // Auch wer nicht sauber zumachen konnte, gibt ab: sonst stuende der
      // andere Tab vor einem Platz, den niemand mehr benutzt.
    }
    // Zu langsam: der andere hat ihn inzwischen mit Gewalt ([_verdraengt]).
    if (!_arbeitet) return;
    platz.gibFrei();
    _arbeitet = false;
    neuLaden();
  }

  void _verdraengt() {
    if (!_arbeitet) return;
    _arbeitet = false;
    // Auch MITTEN IM AUFRAEUMEN sofort neu laden: was jetzt noch geschrieben
    // wuerde, landete in der Datenbank, die der andere schon offen hat.
    if (!_gibtAb) {
      _gibtAb = true;
      beiVerdraengt?.call();
    }
    neuLaden();
  }

  @override
  void dispose() {
    _takt?.cancel();
    super.dispose();
  }
}

/// Der Rueckfall ohne Web Locks (Safari vor 15.4, Firefox vor 96): ein Eintrag
/// mit Kennung und Uhrzeit, den der arbeitende Tab alle paar Sekunden erneuert.
///
/// Schwaecher als Web Locks: der Browser raeumt den Eintrag nach einem Absturz
/// nicht selbst weg. Dann gilt der Platz erst nach [veraltet] wieder als frei —
/// oder sofort ueber "Hier benutzen".
class HerzschlagPlatz implements TabPlatz {
  HerzschlagPlatz({
    required this.ich,
    required this.lies,
    required this.schreibe,
    required this.loesche,
    required this.jetzt,
    this.veraltet = const Duration(seconds: 75),
    this.schlag = const Duration(seconds: 2),
    this.setzen = const Duration(milliseconds: 250),
  });

  /// Die Kennung dieses Tabs: eine Zufallszahl, sonst nichts.
  final String ich;
  final String? Function() lies;
  final void Function(String wert) schreibe;
  final void Function() loesche;
  final int Function() jetzt;

  /// Ab wann ein Eintrag tot ist. Verdeckte Tabs laesst Chrome nur noch einmal
  /// je Minute ans Werk; darunter hielte man einen lebenden fuer tot.
  final Duration veraltet;
  final Duration schlag;

  /// Nach dem Eintragen so lange warten und nachsehen, wer drinsteht: oeffnet
  /// der Browser zwei Tabs im selben Augenblick wieder, sahen beide "frei".
  final Duration setzen;

  Timer? _herz;

  @override
  void Function()? beiVerlust;

  (String, int)? _eintrag() {
    final teile = lies()?.split(' ');
    if (teile == null || teile.length != 2) return null;
    final zeit = int.tryParse(teile[1]);
    return zeit == null ? null : (teile[0], zeit);
  }

  void _trageEin() => schreibe('$ich ${jetzt()}');

  @override
  Future<bool> nimm({bool mitGewalt = false}) async {
    try {
      final da = _eintrag();
      if (!mitGewalt &&
          da != null &&
          da.$1 != ich &&
          jetzt() - da.$2 < veraltet.inMilliseconds) {
        return false;
      }
      _trageEin();
    } catch (_) {
      // Der Browser sperrt den Speicher (oder er ist voll): dann arbeiten wie
      // vor der Tab-Sperre, statt BitDM gar nicht erst zu starten.
      return true;
    }
    await Future<void>.delayed(setzen);
    if (_eintrag()?.$1 != ich) return false;
    _herz?.cancel();
    _herz = Timer.periodic(schlag, (_) => pruefe());
    return true;
  }

  /// Ein Herzschlag. Steht ein anderer drin, hat er uebernommen.
  void pruefe() {
    if (_herz == null) return;
    final da = _eintrag();
    if (da != null && da.$1 != ich) {
      _herz?.cancel();
      _herz = null;
      beiVerlust?.call();
      return;
    }
    _trageEin();
  }

  @override
  void gibFrei() {
    _herz?.cancel();
    _herz = null;
    if (_eintrag()?.$1 == ich) loesche();
  }
}
