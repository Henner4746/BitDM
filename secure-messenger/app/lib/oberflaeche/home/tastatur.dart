// tastatur.dart — Tastenfang, Fokus, Strg+Eingabe, Hauptknopf.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

extension _Tastatur on _HomeState {
  /// Legt Eingabetaste und Escape auf die Abfolgen — nur im Fenster.
  ///
  /// WARUM UEBER DEN VORHANDENEN WEGEN UND NICHT DANEBEN: Escape ruft
  /// [_gehZurueck], also genau die Logik, die schon hinter der Zurueck-Geste
  /// und den ‹-Knoepfen steht. Eine zweite Ordnung der Zurueck-Ziele waere die
  /// naechste Stelle, an der beide auseinanderlaufen. Auf 'phrase' und
  /// 'creating' gibt [_zurueckZiel] absichtlich null zurueck — dort tut Escape
  /// dann auch nichts, und das ist richtig: die zwoelf Woerter stehen nur
  /// einmal da.
  ///
  /// Die Eingabetaste liegt auf dem Hauptknopf — aber nur, solange sie kein
  /// naeherer Knoten vorher abfaengt. Zwei tun das, und beide gehoeren zu
  /// Flutter, nicht hierher:
  ///
  ///   * JEDES BEDIENELEMENT bringt fuer [ActivateIntent] seine eigene Handlung
  ///     mit ([_Bedienbar] setzt sie ueber [_aktivierung]). Die Handlung wird
  ///     von unten nach oben gesucht, also findet sie zuerst die des Knopfes.
  ///   * EIN FOKUSSIERTES TEXTFELD faengt die blanke Eingabe- UND Leertaste ab,
  ///     bevor daraus ueberhaupt eine Absicht wird: `DefaultTextEditingShortcuts`
  ///     haengt UNTER dem `Shortcuts` von WidgetsApp, sieht die Taste also
  ///     zuerst, und bildet beide auf `DoNothingAndStopPropagationTextIntent`
  ///     ab. Das gilt fuer ALLE VIER Plattformen hinter [_imFenster], und zwar
  ///     ueber DREI verschiedene Wege — einzeln nachgesehen am 30.07.2026 in
  ///     flutter/lib/src/widgets/default_text_editing_shortcuts.dart
  ///     (flutter-Baum C:\flutter, Stand 058e0af2):
  ///
  ///     - WINDOWS und LINUX nehmen das Paar aus `_clipboardShortcuts` (294;
  ///       Leertaste 328, Eingabetaste 329, mit dem Kommentar "these keys should
  ///       go to the IME when a field is focused"). Eingestreut wird es in
  ///       `_windowsShortcuts` (779, Streuung 781) und `_linuxShortcuts` (546,
  ///       Streuung 548). `_androidShortcuts` (345, Streuung 347) fuehrt es
  ///       ebenfalls — dort greift [_imFenster] aber gar nicht, die Zeile stand
  ///       hier vorher zu Unrecht als Beleg.
  ///     - MACOS nimmt `_clipboardShortcuts` NICHT. `_macShortcuts` (590)
  ///       traegt dasselbe Paar als eigene Eintraege (Leertaste 753,
  ///       Eingabetaste 754), mit demselben Intent und demselben Kommentar.
  ///       Ausgewaehlt wird das Buendel in `_shortcuts` (961-970). Oben drauf
  ///       haengt auf macOS ausserdem `_macDisablingTextShortcuts` (897) noch
  ///       naeher am Feld; darin liegt das Paar ueber
  ///       `_commonDisablingTextShortcuts` (863; Leertaste 893, Eingabetaste
  ///       894) ein drittes Mal.
  ///     - IM WEB kommt `_webDisablingTextShortcuts` (828) als zweites,
  ///       naeheres `Shortcuts` dazu (`_getDisablingShortcut` 972-988, gebaut in
  ///       1005-1020). Es streut ebenfalls `_commonDisablingTextShortcuts` und
  ///       riegelt Leer- und Eingabetaste damit unabhaengig davon, welche
  ///       Plattform der Browser meldet.
  ///
  ///     `EditableText` antwortet auf diesen Intent mit
  ///     `DoNothingAction(consumesKey: false)` (editable_text.dart:5597): die
  ///     Taste gilt als NICHT verbraucht und erreicht die Textschicht als
  ///     Umbruch bzw. Leerzeichen. Deshalb steht in [_mitStrgEingabe] auch keine
  ///     Gegenmassnahme — sie waere eine zweite Ordnung ohne Wirkung.
  ///
  ///     WAS DAVON GEMESSEN IST: windows und macOS laufen beide im Fenster-Fall
  ///     "IM PHRASENFELD UND IM ADRESSFELD BLEIBEN EINGABE UND LEERTASTE BEIM
  ///     TEXT" (fenster_abfolge_test.dart, Schleife ueber die Plattformen).
  ///     linux teilt sich `_clipboardShortcuts` mit windows, wird also von
  ///     derselben Fundstelle getragen. NICHT GEMESSEN ist das WEB: `kIsWeb` ist
  ///     eine Konstante des Uebersetzers, im Widget-Test laesst sie sich nicht
  ///     setzen — dafuer steht hier nur die Fundstelle, kein Messwert.
  ///
  /// Der Tastenfang selbst bringt keine Handlung mit. Hat er den Fokus, laeuft
  /// die Suche an ihm vorbei und findet die Karte hier.
  ///
  /// DAS WAR DER GEFAEHRLICHSTE FEHLER DES 30.07.2026 und er ist es wert,
  /// aufgeschrieben zu werden: die Bindung hing zuerst als blanke Eingabetaste
  /// in `CallbackShortcuts`. Tastenereignisse laufen vom fokussierten Knoten
  /// nach OBEN, und dieses CallbackShortcuts lag naeher am Knopf als das
  /// `Shortcuts` von WidgetsApp — es sah die Taste also zuerst und meldete sie
  /// als behandelt (shortcuts.dart, `_applyKeyEventBinding`: `accepts` wahr →
  /// handled, ganz egal, was der Rueckruf tut — ein Wachposten im Rueckruf
  /// haette die Taste also trotzdem verbraucht, und der naheliegende Vorschlag
  /// `if (primaryFocus != _tastenFokus) return;` haette den Fehler nur
  /// versteckt). FOLGE: auf 'onboard' legte Tab auf "Ich habe schon 12 Woerter"
  /// plus Eingabe eine NEUE IDENTITAET an. Die Leertaste ging richtig, weil sie
  /// nicht gebunden war — die beiden Tasten liefen auseinander.
  ///
  /// Deshalb liegt die Eingabetaste jetzt als [_aktivierung] AM Fang und nicht
  /// als Taste darueber: WidgetsApp macht aus der Taste ein `ActivateIntent`,
  /// und dessen Handlung wird von unten nach oben gesucht. Hat ein Knopf den
  /// Fokus, findet die Suche zuerst SEINE Handlung; hat der Fang den Fokus,
  /// findet sie diese hier. Festgenagelt in
  /// test/oberflaeche/fenster_abfolge_test.dart.
  ///
  /// Escape bleibt in `CallbackShortcuts`, und zwar bewusst: es soll auch dann
  /// zurueckfuehren, wenn ein Textfeld oder ein Knopf den Fokus hat. Es haengt
  /// aber UNTER dem FocusScope der Route — liegt der Fokus dort, kommt Escape
  /// nicht an. Dagegen stehen [_sorgeFuerFokus] und [_fokusNachfassen].
  ///
  /// NUR DER ERSTE DRUCK ZAEHLT (`includeRepeats: false`): wer die Taste eine
  /// halbe Sekunde haelt, schloesse sonst mit dem Blatt gleich den Chat mit.
  /// Die Wiederholungen verschluckt [_kuerzelTaste].
  Widget _mitTasten(Widget kind) {
    if (!_imFenster) return kind;
    _sorgeFuerFokus();
    final haupt = _hauptKnopf();
    // Der Fang MUSS unter den Tasten und unter den Handlungen haengen: geprueft
    // und gesucht wird nur, was UEBER dem fokussierten Knoten liegt.
    //
    // DIE BAUMFORM BLEIBT UEBER ALLE ZUSTAENDE GLEICH. Vorher hing der
    // Actions-Knoten nur ein, wenn es einen Hauptknopf gab — an derselben
    // Stelle stand damit einmal Actions und einmal Focus. `Widget.canUpdate`
    // vergleicht runtimeType, ist dann falsch, und Flutter aktualisiert den
    // Teilbaum nicht, sondern wirft ihn weg und baut ihn neu
    // (framework.dart, `updateChild`: deactivateChild + inflateWidget). Jedes
    // State-Objekt der ganzen App waere neu, samt der Ueberfahr- und
    // Fokusmarken in [_BedienbarState] — allein weil eine Ueberlagerung
    // aufgeht. Ohne Hauptknopf steht deshalb eine LEERE Karte drin: dann sucht
    // [ActivateIntent] einfach weiter nach oben, genau wie ohne den Knoten.
    //
    // Sonst aendert hier nichts seine Form: der Zweig oben haengt an
    // [_imFenster], und das ist die Plattform, keine Regung des Zustands.
    //
    // NICHT IM VORLESEBAUM: der Knoten liegt um die ganze Seite und nahm fuer
    // Bildschirmleser alles auf, was keinen eigenen hat. Ueberschriften und
    // Texte waren dann ein einziger Halt in Fenstergroesse. Fuer den aeusseren
    // Fokus darunter gilt dasselbe.
    Widget baum = Focus(focusNode: _tastenFokus, includeSemantics: false, child: kind);
    baum = Actions(
      actions: haupt == null
          ? const <Type, Action<Intent>>{}
          : _aktivierung(haupt),
      child: baum,
    );
    // F1 UND ? ZEIGEN DIE KUERZEL. Als `Focus.onKeyEvent` und nicht als
    // `CallbackShortcuts`: dort gaelte jede gebundene Taste als verbraucht (siehe
    // oben, "DAS WAR DER GEFAEHRLICHSTE FEHLER"), und das ? haette sich in
    // keinem Textfeld mehr tippen lassen. Hier entscheidet [_kuerzelTaste] von
    // Fall zu Fall und gibt "nicht behandelt" zurueck, wenn die Taste dem Feld
    // gehoert. Der Knoten nimmt selbst keinen Fokus und steht nicht im Tab-Weg.
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _kuerzelTaste,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false):
              _escapeTaste,
        },
        child: baum,
      ),
    );
  }

  /// STEHT DIE SCHREIBMARKE IN EINEM FELD, bekommt das Feld Escape zuerst: hat
  /// es sein eigenes Menue offen (Rechtsklick: Ausschneiden, Einfuegen),
  /// schliesst es nur das. Sonst reicht es die Taste weiter, siehe
  /// [_escapeAusFeld]. Bis Dezember 2026 blieb das Menue stehen, und der Chat
  /// dahinter ging zu.
  void _escapeTaste() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null ||
        ctx.findAncestorStateOfType<EditableTextState>() == null) {
      return _escape();
    }
    Actions.invoke(ctx, const DismissIntent());
  }

  /// Um den Rumpf jeder ganzen Seite mit Textfeldern: nimmt an, was ein Feld bei
  /// Escape weiterreicht.
  ///
  /// UNTER DEM SCAFFOLD, nicht darum herum. Das Feld fragt nur die NAECHSTE
  /// Handlung ueber sich, und die ist sonst die des Scaffold: sie schliesst
  /// seine Schublade und tut ohne Schublade nichts. Die Taste gilt danach als
  /// verbraucht, auch [_spaeteTaste] sieht sie nicht mehr — in der Wallet blieb
  /// Escape deshalb wirkungslos, sobald die Schreibmarke in einem Feld stand.
  Widget _escapeAusFeld(Widget rumpf) => !_imFenster
      ? rumpf
      : Actions(
          actions: {
            DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) {
              _escape();
              return null;
            }),
          },
          child: rumpf,
        );

  /// Was Escape schliesst: IMMER DAS OBERSTE, und davon nur eins.
  ///
  /// Dialog, Blatt, Menue, Bild und Wallet sind eigene Routen UEBER dieser
  /// Seite. Bis 2.2.0 ging Escape trotzdem an [_gehZurueck], sobald der Fokus
  /// noch hier unten lag: hinter dem offenen Blatt schloss sich der Chat, das
  /// Blatt blieb stehen. Erst wenn nichts mehr darueber liegt, gilt die
  /// Ordnung der Zurueck-Ziele.
  void _escape() {
    final nav = Navigator.maybeOf(context);
    if (nav == null || _homeObenauf) {
      if (!_verlasseSuche()) _gehZurueck();
      return;
    }
    // popUntil mit "ja" beim ersten Blick schliesst nichts; es ist nur der
    // einzige oeffentliche Weg, die oberste Route zu erfahren.
    Route<dynamic>? oben;
    nav.popUntil((r) {
      oben = r;
      return true;
    });
    final r = oben;
    // Ein Dialog, der sich nicht durch Danebentippen schliessen laesst (die
    // zwoelf Woerter der Wallet), will eine Antwort. Die Taste nimmt sie ihm
    // nicht ab. Ganze Seiten sind davon nicht betroffen: sie haben ein
    // Zurueck, und Escape ist dasselbe.
    if (r is ModalRoute && r is! PageRoute && !r.barrierDismissible) return;
    // maybePop, damit eine Seite mit eigenem PopScope gefragt wird.
    unawaited(nav.maybePop());
  }

  /// Escape im Suchfeld meint die Suche und nicht den Chat, der daneben offen
  /// ist: Suchtext weg, und die Schreibmarke geht dorthin zurueck, wo man
  /// weiterschreibt. Falsch heisst: in der Suche steht sie nicht, oder ein
  /// Blatt liegt darueber und geht vor.
  bool _verlasseSuche() {
    if (!_suchFokus.hasFocus) return false;
    if (enroll != null || _teilenSichtbar || sheet || panic) return false;
    suchCtl.clear();
    if (st.suchText.isNotEmpty) unawaited(st.suche(''));
    // MIT OFFENEM CHAT IN DIE SCHREIBZEILE. Bis 22.12.2026 stand sie danach
    // nirgends, und was man fuer den Chat tippte, war verloren.
    final insFeld = screen == 'chat' && _amRechner && _schreibzeileDa;
    (insFeld ? _entwurfFokus : _tastenFokus).requestFocus();
    return true;
  }

  /// Liegt nichts ueber dieser Seite?
  bool get _homeObenauf => ModalRoute.of(context)?.isCurrent ?? true;

  /// Einstellungen oder Hilfe, gewaehlt in der Menueleiste des Macs. Dieselben Regeln wie
  /// bei den Kuerzeln: nicht gesperrt, nicht in der Einrichtung, und nicht, solange etwas
  /// darueber liegt, das eine Antwort will.
  void _ausDemMenue(String seite) {
    if (!mounted || !st.bereit || st.gesperrt || !_homeObenauf || !_hierGiltEinKuerzel) return;
    if (screen != seite) go(seite);
  }

  /// Erst wenn es eine Identitaet und eine Chatliste gibt.
  bool get _hierGiltEinKuerzel =>
      (_schreibtischSchirme.contains(schirmArt(screen)) ||
          const {'add', 'test', 'hilfe'}.contains(screen)) &&
      enroll == null &&
      !_teilenSichtbar &&
      !sheet &&
      !panic;

  /// F1 oder ? oeffnet die Uebersicht der Tastenkuerzel (siehe [_zeigeKuerzel]).
  ///
  ///   * F1 gilt immer, solange die App offen ist.
  ///   * Das ? gilt nur, wenn der Fokus NICHT in einem Textfeld steckt — dort
  ///     ist es ein Zeichen, das getippt werden soll (Nachricht, Adresse).
  ///   * Nicht auf dem Sperrbildschirm und nicht, solange die App noch startet.
  ///   * Nicht, wenn schon ein Fenster offen ist: dann ist die Home-Route nicht
  ///     die oberste, und ein zweites Fenster ueber dem ersten waere Unsinn.
  KeyEventResult _kuerzelTaste(FocusNode knoten, KeyEvent e) {
    // Gehaltenes Escape hoert hier auf. Weiter oben machte WidgetsApp daraus
    // noch einmal dasselbe, und das Feld reichte es an [_escapeAusFeld] weiter.
    if (e is KeyRepeatEvent && e.logicalKey == LogicalKeyboardKey.escape) {
      return KeyEventResult.handled;
    }
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (!st.bereit || st.gesperrt) return KeyEventResult.ignored;
    if (!_homeObenauf) return KeyEventResult.ignored;
    final tun = _fensterKuerzel(e.logicalKey);
    if (tun != null) {
      tun();
      return KeyEventResult.handled;
    }
    final f1 = e.logicalKey == LogicalKeyboardKey.f1;
    final frage = e.character == '?' || e.logicalKey == LogicalKeyboardKey.question;
    if (!f1 && !frage) return KeyEventResult.ignored;
    if (!f1 && _tipptInFeld()) return KeyEventResult.ignored;
    unawaited(_zeigeKuerzel());
    return KeyEventResult.handled;
  }

  /// Suche, neuer Kontakt und Chatwechsel — oder null, wenn die Taste hier
  /// nichts bedeutet.
  ///
  ///   * Strg + F   in die Suche. Der Browser gibt die Taste her, und seine
  ///                eigene Suche faende in der gezeichneten Seite ohnehin nichts.
  ///   * Strg + N   neuer Kontakt. IM BROWSER GEHT DAS NICHT, er oeffnet damit
  ///                ein Fenster; deshalb gilt ueberall auch Alt + N.
  ///   * Alt + Pfeil hoch/runter  der vorige oder naechste Chat der Liste.
  ///
  /// HIER UND NICHT IN `CallbackShortcuts`: dieser Knoten liegt naeher am
  /// Textfeld als Flutters Tasten fuer Textfelder. Im Browser verschlucken die
  /// Alt + Pfeil, sobald man in ein Feld schreibt.
  ///
  /// STRG UND ALT ZUGLEICH IST AltGr und gehoert dem, der gerade tippt.
  VoidCallback? _fensterKuerzel(LogicalKeyboardKey taste) {
    final tasten = HardwareKeyboard.instance;
    final strg = tasten.isControlPressed ||
        (defaultTargetPlatform == TargetPlatform.macOS && tasten.isMetaPressed);
    final alt = tasten.isAltPressed;
    if (strg == alt || tasten.isShiftPressed) return null;
    if (!_hierGiltEinKuerzel) return null;
    if (strg && taste == LogicalKeyboardKey.keyF) return _zurSuche;
    // Am Mac setzt Alt + N beim Schreiben die Tilde (ñ).
    final tilde = alt && defaultTargetPlatform == TargetPlatform.macOS && _tipptInFeld();
    if (taste == LogicalKeyboardKey.keyN && !tilde) {
      // Schon dort: das halb ausgefuellte Feld bleibt stehen.
      return screen == 'add' ? _addFokus.requestFocus : _zumHinzufuegen;
    }
    if (alt && taste == LogicalKeyboardKey.arrowUp) return () => _wechsleChat(-1);
    if (alt && taste == LogicalKeyboardKey.arrowDown) return () => _wechsleChat(1);
    return null;
  }

  /// Schreibmarke ins Suchfeld, mit dem alten Suchtext markiert: gleich
  /// weitertippen ersetzt ihn.
  void _zurSuche() {
    // Bei zwei Spalten steht die Suche schon links; sonst erst zur Liste.
    if (!_amSchreibtisch && screen != 'chats') {
      go('chats');
      // Sonst holte sich der Tastenfang den Fokus, der dem Feld gehoert
      // ([_sorgeFuerFokus]).
      _zuletztFokussiert = 'chats';
    }
    void hinein() {
      _suchFokus.requestFocus();
      suchCtl.selection =
          TextSelection(baseOffset: 0, extentOffset: suchCtl.text.length);
    }

    // STEHT DAS FELD SCHON DA, SOFORT. Ein Bild kommt nur, wenn sich etwas
    // regt: ohne blinkende Schreibmarke (Einstellungen, "Chat auswaehlen")
    // kam bis 22.12.2026 keins, Strg + F tat nichts, und was man tippte, war
    // weg. Im Chat fehlten die ersten Buchstaben.
    if (_suchFokus.context?.mounted ?? false) return hinein();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) hinein();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Oeffnet den Nachbarn des offenen Chats, wie er in der Liste steht. Ist
  /// keiner offen, den ersten bzw. den letzten. Am Ende bleibt es stehen.
  void _wechsleChat(int schritt) {
    final reihe = _chatReihe;
    if (reihe.isEmpty) return;
    final jetzt = screen == 'chat' ? reihe.indexOf(chat ?? '') : -1;
    final ziel = jetzt < 0
        ? (schritt > 0 ? 0 : reihe.length - 1)
        : (jetzt + schritt).clamp(0, reihe.length - 1);
    if (ziel != jetzt) unawaited(oeffneChat(reihe[ziel]));
  }

  /// Nach dem Oeffnen eines Chats am Rechner: die Schreibmarke gehoert in seine
  /// Schreibzeile, auch wenn die Suche oder die Zeile in der Liste den Fokus
  /// hat. [_sorgeFuerFokus] nimmt ihn denen nicht weg, und der Text landete im
  /// Suchfeld, waehrend man auf den Chat sah.
  void _schreibmarkeInDenChat() {
    if (_amRechner && _homeObenauf) _fokusInsFeld();
  }

  /// Steckt der Tastaturfokus in einem Textfeld?
  bool _tipptInFeld() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    return ctx != null &&
        (ctx.widget is EditableText ||
            ctx.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  /// Legt den Tastaturfokus dorthin, wo er hingehoert — einmal je Bild.
  ///
  /// EINE STELLE STATT `autofocus` AN DEN FELDERN. Zwei Knoten mit `autofocus`
  /// in derselben Fokusgruppe sind ein Wettlauf: Flutter wendet nur den ersten
  /// an, sobald die Gruppe ein fokussiertes Kind hat, wird der zweite
  /// verworfen. Der Tastenfang haette damit den Feldern den Fokus weggenommen.
  ///
  /// Genommen wird der Fokus nur, wenn ihn NICHTS hat: `primaryFocus` ist dann
  /// der FocusScope der Route. Wer selbst geklickt oder getabbt hat, behaelt
  /// ihn — auch ein offener Dialog, dessen Feld selbst `autofocus` traegt.
  void _sorgeFuerFokus() {
    // EINMAL JE BILDSCHIRM, nicht je Aufbau. [_mitTasten] laeuft im build, und
    // gebaut wird bei jeder Regung des AppState und bei jedem Fokuswechsel —
    // jeder Aufruf haengte bisher einen weiteren addPostFrameCallback an.
    //
    // Die Marke haengt am Bildschirm und nicht an [go]: 'creating', 'phrase'
    // und der ‹-Knopf auf 'restore' setzen `screen` direkt per setState, die
    // gingen bei einem Aufruf in go() leer aus.
    //
    // DER SPERRBILDSCHIRM IST KEIN `screen` — er liegt ueber jedem. Deshalb
    // zaehlt er hier als eigenes Bild, sonst bekaeme sein Feld nie den Fokus.
    // Beim Chat gehoert der Chat dazu: in zwei Spalten wechselt man von einem
    // zum naechsten, ohne den Bildschirm zu verlassen.
    final bild = st.gesperrt
        ? (_sperrHilfe ? '#woerter' : '#sperre')
        : (screen == 'chat' ? 'chat $chat' : screen);
    if (_zuletztFokussiert == bild) return;
    _zuletztFokussiert = bild;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // NICHT, WENN EIN BLATT ODER DIALOG DARUEBER LIEGT. Dessen FocusScope
      // sah hier wie "niemand hat den Fokus" aus, und der Tastenfang nahm ihn
      // dem Blatt gleich nach dem Aufgehen weg: ein Rechtsklick nimmt dem
      // Eingabefeld den Fokus und oeffnet im selben Bild das Menue. Die Marke
      // geloest lassen, dann kommt der Fokus nach dem Schliessen wieder.
      if (!_homeObenauf) {
        _zuletztFokussiert = null;
        return;
      }
      // "Frei" heisst: es hat niemand ECHTES den Fokus. Der Tastenfang selbst
      // zaehlt dazu — sonst haette er den Feldern beim Bildschirmwechsel den
      // Fokus weggenommen und behalten (am 30.07.2026 genau so gemessen: auf
      // 'restore' stand der Fokus auf dem Fang, nicht im Phrasenfeld).
      // In "Material" bleibt die verdeckte Seite im Baum. Sie gibt den Fokus ab, aber erst nach
      // diesem Bild: sonst saehe es hier aus, als haette ihn noch jemand.
      if (_m3 != null) FocusManager.instance.applyFocusChangesIfNeeded();
      final jetzt = FocusManager.instance.primaryFocus;
      final frei =
          jetzt == null || jetzt is FocusScopeNode || jetzt == _tastenFokus ||
          // Beim Verdecken gibt Flutter den Fokus an den Knopf davor zurueck, etwa den Reiter. Wer
          // die Seite mit einer Taste geoeffnet hat, will aber in ihr weitermachen.
          _m3 != null && _perTaste;
      if (!frei) return;
      // Wo genau ein Bildschirm nur ein Feld hat, gehoert der Fokus dorthin —
      // sonst muesste man erst mit der Maus hineinklicken, um zu tippen.
      switch (st.gesperrt ? bild : screen) {
        case 'restore' || '#woerter':
          _phraseFokus.requestFocus();
        case '#sperre' when _sperreNurPasswort:
          _pwFokus.requestFocus();
        case 'add':
          _addFokus.requestFocus();
        // Nur am Rechner: im Browser eines Handys spraenge sonst die Tastatur
        // auf und deckte zu, worum es geht.
        case 'secure' when _amRechner && st.faktoren.isEmpty:
          _pwFokus.requestFocus();
        // Ohne Feld (Gruppe, in der man nicht mehr ist) bleibt es beim Fang.
        case 'chat' when _amRechner && _schreibzeileDa:
          _entwurfFokus.requestFocus();
        default:
          (_haltNachTaste() ?? _tastenFokus).requestFocus();
      }
    });
  }

  /// EINSTELLUNGEN OHNE MAUS: eine Gruppe mit der Eingabetaste geoeffnet, und Tab geht in ihr
  /// weiter; zurueck steht man wieder auf ihrer Zeile. Sonst finge Tab jedes Mal vorn in der
  /// Chatliste an. Nach einem Klick bleibt alles, wie es war.
  FocusNode? _haltNachTaste() {
    if (!_perTaste || st.gesperrt) return null;
    final Key teil;
    if (screen.startsWith('set-')) {
      teil = ValueKey('einst-seite-${screen.substring(4)}');
    } else if (screen == 'set' && _davor.startsWith('set-')) {
      teil = ValueKey('einst-${_davor.substring(4)}');
    } else {
      return null;
    }
    FocusNode? erster;
    for (final n in _tastenFokus.descendants) {
      if (n is FocusScopeNode || !n.canRequestFocus || n.skipTraversal) continue;
      var darin = false;
      n.context?.visitAncestorElements((e) => !(darin = e.widget.key == teil));
      if (darin && (erster == null || n.rect.top < erster.rect.top)) erster = n;
    }
    return erster;
  }

  /// Legt Strg+Eingabe auf [tun], solange [kind] den Fokus hat — nur im Fenster.
  ///
  /// Fuer mehrzeilige Felder: dort ist die Eingabetaste der Zeilenumbruch und
  /// darf es bleiben. Auf dem Telefon gibt es keine Strg-Taste, dort faellt die
  /// Huelle weg statt wirkungslos dazwischenzuliegen.
  ///
  /// UND HIER STEHT NICHTS, DAS DIE BLANKE EINGABETASTE ABWEHRT — geprueft und
  /// nicht angenommen. Die Handlungskarte aus [_mitTasten] liegt ueber dem
  /// ganzen Baum, ein Textfeld braeuchte also eigentlich einen Riegel. Es hat
  /// schon einen, und der gehoert zu Flutter: `DefaultTextEditingShortcuts`
  /// haengt naeher am Feld als das `Shortcuts` von WidgetsApp und bildet die
  /// blanke Eingabe- und Leertaste auf
  /// `DoNothingAndStopPropagationTextIntent` ab, bevor daraus [ActivateIntent]
  /// wird — Begruendung, Fundstellen und Zahlen stehen bei [_mitTasten].
  ///
  /// GEMESSEN am 30.07.2026 im Fenster-Zweig: mit einem
  /// `Actions(ActivateIntent: DoNothingAction(consumesKey: false))` um das Feld
  /// UND ohne es laufen dieselben Faelle gruen (fenster_abfolge_test.dart, "IM
  /// PHRASENFELD BLEIBEN EINGABE UND LEERTASTE BEIM TEXT"). Ein Riegel, der
  /// nichts verriegelt, ist nicht drin: er saehe wie eine Notwendigkeit aus und
  /// naehme dem naechsten Leser die Begruendung, die oben steht.
  Widget _mitStrgEingabe(VoidCallback tun, Widget kind) => !_imFenster
      ? kind
      : CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.enter, control: true): tun,
            const SingleActivator(LogicalKeyboardKey.numpadEnter, control: true):
                tun,
            // Am Mac ist es die Befehlstaste, und so steht es in der Uebersicht.
            if (defaultTargetPlatform == TargetPlatform.macOS) ...{
              const SingleActivator(LogicalKeyboardKey.enter, meta: true): tun,
              const SingleActivator(LogicalKeyboardKey.numpadEnter, meta: true): tun,
            },
          },
          child: kind,
        );

  /// Der eine offensichtliche Weiter-Knopf des aktuellen Bildschirms.
  ///
  /// Ein switch an derselben Stelle wie die Bildschirmwahl und keine neue
  /// Abstraktion: wer hier einen Bildschirm vergisst, sieht das an der Liste.
  /// Null heisst "kein eindeutiger Hauptknopf" — dann tut die Eingabetaste
  /// nichts, und das ist besser als eine Taste, die auf einem Bildschirm etwas
  /// anderes tut als auf dem daneben.
  VoidCallback? _hauptKnopf() {
    // DER START HAELT AN (Schluesselbund zu, zweites Fenster): "Erneut
    // versuchen" ist dort der einzige Knopf (sperre.dart, _startHaeltAn).
    // Nicht auf dem Ausweg ueber die zwoelf Woerter.
    if (!st.bereit &&
        (st.schonOffen || st.schluesselspeicherZu) &&
        !const {'restore', 'creating'}.contains(screen)) {
      return st.startetGerade ? null : _nochmalStarten;
    }
    if (!st.bereit || st.gesperrt) return null;
    // Solange eine Ueberlagerung offen ist, gehoert die Taste ihr.
    if (enroll != null || panic || sheet) return null;
    return switch (screen) {
      // Nach einem Verlust im Browser ist "Mit 12 Woertern" der Hauptknopf.
      'onboard' => imBrowser && st.alteDaten && !st.abgemeldetHinweis
          ? _zurWiederherstellung
          : doCreate,
      // AUF DEN ZWOELF WOERTERN MIT ABSICHT KEINER: ein zweites Eingabe auf
      // "Los geht’s" behauptete sonst, sie seien aufgeschrieben, und niemand
      // erinnerte mehr daran. Mit Tab ist jeder Knopf zu erreichen.
      'phrase' => null,
      'erstkontakt' => _eingeladenVon == null
          ? null
          : reqErgebnis == null
              ? sendReq
              : () => go('chats'),
      'secure' => st.faktoren.isEmpty ? _browserPasswortFestlegen : _weiterNachSchutz,
      'restore' => _stelleWieder,
      'add' => sendReq,
      'test' => st.testLaeuft ? null : () => st.verbindungPruefen(),
      _ => null,
    };
  }
}
