// app_state_empfang.dart — Empfang und Meldungen, waehrend niemand hinsieht.
//
// Teil von app_state.dart (part); die Felder stehen dort im Abschnitt "Empfang
// im Hintergrund".
//
// WAS HIER ZUSAMMENKOMMT
//   * der BLICK: verbinden, abholen, trennen — gerufen vom Wecker (Android),
//     vom Anstoss (UnifiedPush) und vom Zeitgeber in Dart;
//   * der PLAN fuer Android, damit es auch ohne laufendes Dart das Richtige
//     tut (core/empfangswecker.dart);
//   * was gesagt wird, wenn der Empfang NICHT geht. Bis 22.12.2026 stand in
//     der Meldung "Empfangsbereit", waehrend dahinter nichts mehr lief: nach
//     "Zurueck", nach dem Wegwischen, ab der siebten Stunde des Tages.
//     Nachrichten kamen erst beim naechsten Oeffnen, und niemand sagte es.

part of 'app_state.dart';

/// Texte fuer Meldungen, die auch ohne Oberflaeche kommen. Gesetzt von
/// oberflaeche/meldetexte.dart; hier nur der Ersatz, falls es niemand tat.
class Meldetexte {
  const Meldetexte({
    this.sprache = 'de',
    this.imTakt = _imTaktErsatz,
    this.bisSperre = 'Empfängt, bis BitDM sperrt',
    this.vielleicht = 'Vielleicht wartet eine Nachricht. Zum Abholen entsperren.',
    this.gesperrtSeitNeustart =
        'BitDM einmal öffnen, damit Nachrichten ankommen',
    this.geplantWartet = 'BitDM öffnen: Nachricht wartet aufs Senden',
    this.schwaecher =
        'Android hat den ständigen Empfang beendet. BitDM sieht jetzt alle 15 Minuten nach.',
    this.anstossWeg =
        'Der Anstoß über die Push-App geht nicht mehr. BitDM sieht jetzt alle 15 Minuten nach.',
    this.anfrage = 'Neue Kontaktanfrage',
    this.zusage = 'Deine Kontaktanfrage wurde angenommen',
    this.neueGruppe = 'Du bist in einer neuen Gruppe',
    this.gruppeUebernommen = 'Du bist jetzt Admin einer Gruppe',
    this.webPush = 'Vielleicht wartet eine neue Nachricht.',
  });

  static String _imTaktErsatz(int minuten) => 'Sieht alle $minuten Minuten nach';

  final String sprache;

  /// Was in der dauerhaften Meldung steht, wenn nur ab und zu nachgesehen
  /// wird. "Empfangsbereit" waere dann zu viel versprochen.
  final String Function(int minuten) imTakt;
  final String bisSperre;
  final String vielleicht;
  final String gesperrtSeitNeustart;

  /// Eine geplante Nachricht ist faellig, und BitDM ist gesperrt.
  final String geplantWartet;
  final String schwaecher;
  final String anstossWeg;
  final String anfrage;
  final String zusage;
  final String neueGruppe;
  final String gruppeUebernommen;

  /// Bei geschlossener Web-App (core/web_push.dart).
  final String webPush;
}

extension HintergrundEmpfang on AppState {
  /// Ob die Verbindung auf dem Handy stehen bleibt, wenn die App verdeckt ist.
  ///
  /// Bei "Staendig" — und in der Zeit bis zur Sperre, wenn sie nach einer
  /// Frist zugeht. DAS ZWEITE IST NEU (22.12.2026): bei 15 Minuten Takt und
  /// fuenf Minuten Frist waere der erste Blick zehn Minuten nach der Sperre
  /// gekommen. Die Einstellungen versprachen Empfang "bis zur Sperre", und es
  /// kam nie etwas an.
  bool get _leitungBleibt =>
      empfangsDienst != null &&
      empfangMoeglich &&
      !empfangsTakt.angestossen &&
      ((empfangsTakt.dauerhaft && empfangsHindernis == null) ||
          empfangEndetMitFrist);

  /// Wie oft nachgesehen wird. Auch bei "Staendig" alle 15 Minuten: das ist
  /// der Gurt, falls die Verbindung abriss, ohne dass es jemand merkte.
  Duration get _blickAbstand =>
      empfangsTakt.imTakt ? empfangsTakt.abstand : const Duration(minutes: 15);

  /// Was in der dauerhaften Meldung steht — das, was gerade stimmt.
  String get empfangsText {
    if (empfangEndetMitFrist) return meldetexte.bisSperre;
    if (empfangsTakt.dauerhaft && empfangsHindernis == null) return empfangLaeuftText;
    return meldetexte.imTakt(_blickAbstand.inMinutes);
  }

  // ═══════════════════════════════════════════════════════════════ Der Blick

  /// Sieht nach, ob etwas da ist. Laeuft schon ein Blick, wartet der Aufruf
  /// auf dessen Ende — zwei gleichzeitig risse einander die Verbindung weg.
  ///
  /// DEN ANSTOSS PRUEFT JEDER RUF, auch mitten in einem Blick und bei offener
  /// App: Android ruft, weil gerade eine App entfernt wurde (Empfangswecker.kt).
  Future<void> blick() {
    final laeuft = _blickLauf;
    if (laeuft != null) return Future.wait([laeuft, _pruefeAnstoss()]);
    return _blickLauf = _blick().whenComplete(() => _blickLauf = null);
  }

  Future<void> _blick() async {
    if (!bereit) await boot();
    if (_entsorgt) return;
    if (_imVordergrund) return _pruefeAnstoss();
    // ZUERST EINE UEBERFAELLIGE SPERRE. Ihr Wecker ist ein Dart-Zeitgeber und
    // steht still, solange das Handy schlaeft; dieser Aufruf kommt aus dem
    // Schlaf. Ohne das hier bliebe BitDM bis zum naechsten Aufwachen offen.
    _planeHintergrundSperre();
    await _pruefeAnstoss();
    if (_imVordergrund || _entsorgt) return;
    if (_fernNachfrist || einstellungen.nurNahbereich) return;
    // AUCH OHNE EMPFANG, WENN ETWAS GEPLANTES HINAUS SOLL. "Aus" heisst, dass
    // BitDM nicht von selbst nachsieht — nicht, dass es liegen laesst, was der
    // Mensch fuer jetzt bestellt hat.
    if (!empfangMoeglich && !_geplanteFaellig) return;
    _letzterBlick = DateTime.now();

    // EINE STEHENDE LEITUNG KANN TOT SEIN, ohne dass es hier jemand merkt:
    // nach einem Wechsel des Netzes im Schlaf kommt kein Abbruch, es kommt
    // nur nichts mehr. Deshalb wird sie bei jedem Blick erneuert. Im Takt ist
    // sie ohnehin zu.
    // Geht gerade ein Anhang hinaus, lebt sie, und er braucht sie.
    if (_leitungBleibt && versandFrei && verbindung == ConnectionState.online) {
      await core.disconnect();
      await Future<void>.delayed(Duration.zero);
    }
    for (var versuch = 1; versuch <= AppState.blickVersuche; versuch++) {
      if (verbindung == ConnectionState.online) break;
      try {
        await core.connect();
      } on MessengerException {
        // Inzwischen gesperrt: dann gibt es nichts mehr zu holen.
        return;
      }
      // VERBINDET DER START SCHON ([_nachIdentitaet]), kehrte connect() eben
      // sofort zurueck. Dann auf dessen Ausgang warten: sonst waere nach drei
      // kurzen Pausen Schluss, und das Trennen unten risse genau die
      // Verbindung ab, die im schwachen Netz oder ueber Tor gleich stuende.
      if (core.connectionState == ConnectionState.connecting) {
        await core.connectionStateChanges
            .firstWhere((s) => s != ConnectionState.connecting)
            .timeout(blickGeduld, onTimeout: () => ConnectionState.error)
            .catchError((_) => ConnectionState.error);
      }
      // Der Stand kommt ueber einen Strom an, also einen Schritt spaeter.
      await Future<void>.delayed(Duration.zero);
      if (verbindung == ConnectionState.online) break;
      // Immer noch nicht fertig: dann reicht die Zeit fuer nichts mehr.
      if (verbindung == ConnectionState.connecting) break;
      if (_imVordergrund || abgewiesen) return;
      if (!empfangMoeglich && !_geplanteFaellig) return;
      // Gleich nach dem Aufwachen ist das Netz oft noch nicht da.
      if (versuch < AppState.blickVersuche) await Future<void>.delayed(blickPause);
    }
    if (verbindung == ConnectionState.online) {
      // Der Relay leert seine Warteschlange gleich nach der Anmeldung. Kurz
      // offen lassen, damit das durchlaeuft.
      await Future<void>.delayed(blickOffen);
    }
    if (gesperrt || _entsorgt || _leitungBleibt) return;
    await _trenneImTakt();
  }

  /// Wann die naechste geplante Nachricht hinaus soll, oder null.
  DateTime? get _geplantOffen {
    final quelle = geplantQuelle;
    if (quelle != null) return quelle();
    return _echt?.geplantOffen;
  }

  /// Ob eine geplante Nachricht gerade hinaus kann und soll.
  bool get _geplanteFaellig {
    if (!hatIdentitaet || gesperrt) return false;
    final um = _geplantOffen;
    return um != null && !um.isAfter(DateTime.now());
  }

  /// Ein Anstoss ist angekommen: verbinden, abholen, wieder trennen.
  ///
  /// Was NICHT im Anstoss steht: Absender, Inhalt, Anzahl. Er sagt nur, dass
  /// etwas anliegt.
  Future<void> beiAnstoss() async {
    if (!bereit) await boot();
    if (!empfangsTakt.angestossen || !hatIdentitaet) return;
    if (gesperrt) {
      // Steht gerade jemand vor dem Sperrbildschirm, sieht er es gleich selbst.
      if (!_imVordergrund) await _meldeVielleicht();
      return;
    }
    if (_imVordergrund) {
      if (verbindung != ConnectionState.online) await _versucheVerbindung();
      return;
    }
    // Laeuft gerade ein Blick, kann er schon beim Trennen sein. Dann danach
    // noch einmal, sonst ginge genau dieser Anstoss verloren.
    final lauf = _blickLauf;
    if (lauf != null) await lauf;
    await blick();
  }

  /// GESPERRT, UND ES WURDE ANGEKLOPFT. Abholen geht nicht: ohne Schluessel
  /// gibt der Relay nichts heraus. Bis 22.12.2026 verfiel der Anstoss hier
  /// still — mit der Sperre ab Werk ("sofort") also jeder. Jetzt kommt eine
  /// Meldung, die nicht mehr sagt, als BitDM weiss.
  Future<void> _meldeVielleicht() async {
    if (await _jetztRuhezeit()) return;
    await Benachrichtigungen.instanz.zeigeVielleicht(text: meldetexte.vielleicht);
  }

  /// Ob gerade Ruhezeit ist. Bei gesperrter App steht sie nicht in der
  /// (verschlossenen) Datenbank, sondern auf dem Merkzettel von Android.
  Future<bool> _jetztRuhezeit() async {
    if (_einstellungenBekannt) return einstellungen.inRuhezeit(DateTime.now());
    final m = _merkzettel ??= await empfangswecker?.merkzettel();
    if (m == null || m.ruheVon < 0 || m.ruheBis < 0) return false;
    return AppPreferences(ruheAn: true, ruheVon: m.ruheVon, ruheBis: m.ruheBis)
        .inRuhezeit(DateTime.now());
  }

  // ═══════════════════════════════════════════════════ Start ohne Oberflaeche

  /// Android hat BitDM gestartet, ohne dass jemand es geoeffnet hat: der
  /// Wecker klingelt, ein Anstoss kam, das Handy ist neu gestartet.
  Future<void> starteImHintergrund() async {
    _imVordergrund = false;
    await boot();
    if (_imVordergrund || _entsorgt || !bereit || !hatIdentitaet) return;
    if (gesperrt) {
      // EINMAL sagen; der Plan von eben ([_meldePlan]) stellt den Wecker ab,
      // damit es nicht alle 15 Minuten wiederkommt. Meist sagt Android es
      // schon selbst, ohne Dart zu starten (Oeffnungshinweis.kt). Hier kommt
      // vorbei, wer von 2.2.0 aktualisiert: davor gab es keinen Plan.
      //
      // DIREKT AN DEN DIENST und nicht ueber [_beendeHintergrundempfang]:
      // gestartet hat ihn Android selbst, Dart weiss davon nichts.
      await empfangsDienst?.stoppe();
      if (empfangsTakt.an && !empfangsTakt.angestossen && !await _jetztRuhezeit()) {
        await Benachrichtigungen.instanz
            .zeigeVielleicht(text: meldetexte.gesperrtSeitNeustart);
      }
      return;
    }
    await _starteHintergrundempfang();
    await blick();
  }

  /// Der staendige Empfang ist zu Ende, obwohl ihn niemand beendet hat.
  ///
  /// Bei einem Takt aendert das nichts: der Wecker klingelt weiter. Bei
  /// "Staendig" faellt BitDM auf 15 Minuten zurueck — und SAGT es, einmal.
  void empfangBeendet(String was) {
    if (_imVordergrund) return;
    if (!empfangsTakt.dauerhaft || empfangsHindernis != null) return;
    empfangsHindernis = was;
    notifyListeners();
    if (gesperrt) return;
    unawaited(_jetztRuhezeit().then((ruhe) async {
      if (ruhe || _imVordergrund) return;
      await Benachrichtigungen.instanz.zeigeEmpfang(text: meldetexte.schwaecher);
    }));
    if (!_leitungBleibt && _blickLauf == null) unawaited(_trenneImTakt());
  }

  // ═══════════════════════════════════════════════════════════════ Anstoss

  /// Meldet BitDM beim Verteiler neu an — bei JEDEM Start.
  ///
  /// So verlangt es UnifiedPush: nur dann nennt der Verteiler seinen
  /// Endpunkt noch einmal, und nur dann faellt auf, dass er weg ist. Bis
  /// 22.12.2026 fragte main() danach, bevor der Takt ueberhaupt gelesen war;
  /// nach einem Neustart war der Anstoss also tot, und niemand merkte es.
  Future<void> _erneuerePush() async {
    final p = push;
    if (p == null || !empfangsTakt.angestossen || !hatIdentitaet) return;
    try {
      await p.melde();
      _wartAufPushApp();
    } on PushException {
      pushFehlgeschlagen();
    } on Object {
      // Der Kanal fehlt (Test). Dann gibt es auch keinen Verteiler zu melden.
    }
  }

  /// ANTWORTET DER VERTEILER GAR NICHT, sagt es sonst niemand: Android stellt
  /// einer App, die nach dem Installieren nie geoeffnet wurde, nichts zu.
  void _wartAufPushApp() {
    _pushFrist?.cancel();
    if (_entsorgt || pushEndpunkt != null || pushGestoert) return;
    _pushFrist = Timer(pushGeduld, pushFehlgeschlagen);
  }

  /// Der Verteiler nimmt BitDM nicht an, oder er schweigt.
  void pushFehlgeschlagen() {
    _pushFrist?.cancel();
    if (!(empfangsTakt.angestossen || _pushMeldetAn) || pushGestoert) return;
    pushGestoert = true;
    notifyListeners();
  }

  /// GILT DER ANSTOSS NOCH? Gefragt beim Zurueckkommen, nach dem Entsperren und
  /// bei jedem Blick.
  ///
  /// Die Abmeldung der Push-App kommt nicht immer hier an. Bis 25.12.2026 sagte
  /// BitDM dann "sieht jetzt alle 15 Minuten nach", gespeichert war es auch, aber
  /// die Einstellung stand weiter auf "Anstoss" und der Wecker auf vier Stunden,
  /// bis BitDM neu startete.
  Future<void> _pruefeAnstoss() async {
    bool hinfaellig() =>
        _entsorgt || !bereit || gesperrt || !hatIdentitaet || !empfangsTakt.angestossen;
    if (hinfaellig()) return;
    final gespeichert = await tresor?.empfangsTaktNeuGelesen();
    if (hinfaellig()) return;
    if (gespeichert != null && gespeichert != EmpfangsTakt.push.minuten) {
      empfangsTakt = EmpfangsTakt.vonMinuten(gespeichert);
      notifyListeners();
      await _beendePush();
      if (!_imVordergrund) unawaited(_starteHintergrundempfang());
      return;
    }
    final p = push;
    if (p == null) return;
    if (await p.appFehlt(warAngemeldet: pushEndpunkt != null)) {
      // Der Endpunkt gilt nicht mehr. Kommt sie wieder, nennt sie einen neuen.
      pushEndpunkt = null;
      pushFehlgeschlagen();
    } else if (pushGestoert && !pushFremd && _imVordergrund) {
      // "Oeffne ntfy einmal" steht im Hinweis. Wer das tat und zurueckkommt,
      // soll nicht erst BitDM neu starten muessen.
      await _erneuerePush();
    }
  }

  /// Der Verteiler hat BitDM abgemeldet, meist weil die ntfy-App weg ist.
  ///
  /// AUF 15 MINUTEN UND NICHT AUF "AUS". Bis 22.12.2026 schaltete das den
  /// Empfang ab, ohne ein Wort: wer die ntfy-App aufraeumte, bekam von da an
  /// nichts mehr und erfuhr es nicht.
  Future<void> pushAbgemeldet() async {
    if (!bereit) await boot();
    // Auch die eigene Abmeldung ([setzeEmpfangsTakt]) kommt hier vorbei; dann
    // gilt laengst, was der Nutzer eben gewaehlt hat.
    if (!empfangsTakt.angestossen) return;
    // Gesperrt laesst sich die Einstellung nicht aendern (ihre Pruefsumme
    // haengt am Schluessel). Dann gilt der Anstoss als gestoert, bis wieder
    // jemand entsperrt.
    if (gesperrt) return pushFehlgeschlagen();
    await setzeEmpfangsTakt(EmpfangsTakt.viertelstunde);
    if (!_imVordergrund) await _starteHintergrundempfang();
    // ERST DER WECKER, DANN DER SATZ, der ihn verspricht. Noch einmal, auch wenn
    // der Plan schon gemeldet ist: stimmte er bei Android nicht, kaeme bis zu
    // vier Stunden lang nichts an.
    _gemeldeterPlan = null;
    _meldePlan();
    await _planLauf;
    await Benachrichtigungen.instanz.zeigeEmpfang(text: meldetexte.anstossWeg);
  }

  // ═══════════════════════════════════════════════════════ Der Plan fuer Android

  /// Sagt Android, was gelten soll — nur, wenn sich etwas geaendert hat.
  void _meldePlan() {
    final w = empfangswecker;
    // Vor dem ersten boot() steht noch nichts fest. Ein Plan aus lauter
    // Werkseinstellungen stellte den Wecker ab, der gerade geklingelt hat.
    if (w == null || !bereit) return;
    final plan = _plan();
    if (plan == _gemeldeterPlan) return;
    _gemeldeterPlan = plan;
    _planLauf = w.plane(plan);
  }

  EmpfangsPlan _plan() {
    final geht = empfangMoeglich;
    // "NIE SPERREN" ZAEHLT HIER ALS SPERRE. Es gilt fuer eine App, die laeuft;
    // ein neuer Prozess ist zu, bis jemand entsperrt. Bis 22.12.2026 fuhr
    // Android dafuer eine Flutter-Maschine hoch, nur um das festzustellen.
    final ohneSperre = faktoren.isEmpty;
    final e = einstellungen;
    final geplant = _geplantOffen;
    // Nach dem Loeschen bleibt nichts stehen, sonst was vorher galt.
    final int? von;
    final int? bis;
    if (!hatIdentitaet || (_einstellungenBekannt && !e.ruheAn)) {
      von = bis = -1;
    } else if (_einstellungenBekannt) {
      von = e.ruheVon;
      bis = e.ruheBis;
    } else {
      von = bis = null;
    }
    return EmpfangsPlan(
      minuten: !geht
          ? 0
          : empfangsTakt.angestossen
              // DER ANSTOSS KANN AUSFALLEN: die Verteiler-App ist weg, ihr
              // Server steht. Alle vier Stunden selbst nachsehen kostet fast
              // nichts und macht aus "nie wieder" ein "heute noch".
              ? (pushGestoert ? EmpfangsTakt.viertelstunde : EmpfangsTakt.vierStunden).minuten
              : _blickAbstand.inMinutes,
      behalten: geht,
      // Ohne Sperre kann ein neuer Prozess abholen. Mit einer sagt Android
      // stattdessen [EmpfangsPlan.hinweis].
      kaltstart: geht && ohneSperre,
      dienst: geht && !empfangsTakt.angestossen,
      titel: empfangTitelText,
      text: geht ? empfangsText : '',
      sprache: !hatIdentitaet
          ? ''
          : _einstellungenBekannt
              ? meldetexte.sprache
              : null,
      ruheVon: von,
      ruheBis: bis,
      // Beim Anstoss nicht: dort kommt "Vielleicht wartet eine Nachricht",
      // sobald wirklich etwas da ist.
      hinweis: hatIdentitaet &&
              !ohneSperre &&
              empfangsTakt.an &&
              (!empfangsTakt.angestossen || pushGestoert)
          ? meldetexte.gesperrtSeitNeustart
          : '',
      geplantUm: !hatIdentitaet
          ? 0
          : gesperrt
              ? null
              : e.nurNahbereich
                  // Ohne Relay gibt es nichts, wofuer sich das Wecken lohnt.
                  ? 0
                  : geplant?.millisecondsSinceEpoch ?? 0,
      offenJetzt: hatIdentitaet && !gesperrt,
      offenNeu: hatIdentitaet && !gesperrt && ohneSperre,
      geplantHinweis: hatIdentitaet ? meldetexte.geplantWartet : '',
    );
  }

  // ═══════════════════════════════════════════════════════ Kontakte und Antippen

  /// Meldet eine neue Anfrage oder eine Zusage — wenn niemand hinsieht.
  ///
  /// Ruhezeit und Stumm gelten wie bei Nachrichten. Wer blockiert ist, steht
  /// nie in der Liste und kommt deshalb hier nicht vor.
  void _meldeKontakte(List<Contact> vorher) {
    if (_siehtHin || !_einstellungenBekannt) return;
    if (einstellungen.inRuhezeit(DateTime.now())) return;
    final neu = neuAnKontakten(vorher, kontakte);
    if (neu.anfragen.any((k) => !k.stumm)) {
      unawaited(Benachrichtigungen.instanz.zeigeAnfrage(
          text: meldetexte.anfrage, marke: meldeZiele.merke(null)));
    }
    final zusagen = neu.zusagen.where((k) => !k.stumm).toList();
    if (zusagen.isNotEmpty) {
      unawaited(Benachrichtigungen.instanz.zeigeZusage(
          text: meldetexte.zusage,
          marke: meldeZiele.merke(zusagen.length == 1 ? zusagen.single.id : null)));
    }
  }

  /// Eine Meldung wurde angetippt.
  void nimmAntippen(String? marke) {
    final ziel = meldeZiele.loese(marke);
    if (ziel == null) return;
    sprungziel = ziel;
    notifyListeners();
  }
}
