// thema.dart — Palette, Schriften, Themenwechsel und das Wandern der Themen.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

extension _Thema on _HomeState {
  /// Das Thema, dessen Schriften und Kennungsfarben gerade gelten: bis zur
  /// Mitte eines Wechsels das alte, danach das neue.
  Thema get _schriftThema =>
      (_vonThema != null && _wechsel.value < 0.5) ? _vonThema! : _thema;

  /// Wechselt zu [neu], als kurze Ueberblendung der Farben. Mitten in einem
  /// Wechsel geht es vom Zwischenstand aus weiter, nicht mit einem Sprung
  /// zurueck. Mit [sofort] ohne jede Bewegung.
  ///
  /// SEIT 24.10.2026 KURZ UND OHNE SCHLEIER. Vorher dauerte eine Wahl 2,8 s,
  /// und ein Chiffreschleier zog dabei ueber den ganzen Bildschirm. Weil die
  /// App beim Start in das gespeicherte Thema glitt, kam beides bei jedem
  /// Neustart. Henrik: "zu viel des Guten".
  void wechsleThema(Thema neu,
      {Duration dauer = const Duration(milliseconds: 350), bool sofort = false}) {
    if (neu.id == _thema.id && _vonThema == null) return;
    final ohneBewegung = Bewegung.aus(context);
    // Schrift, Zeichen und Brechung holt es sich erst jetzt (glas_schrift.dart).
    if (neu.apple != null && eigenesGlas) {
      unawaited(GlasSchriften.lade());
      unawaited(EigeneGlasEbene.lade());
    }
    // ZU UND VON "LIQUID GLASS" UND "MATERIAL" OHNE UEBERBLENDEN: dort ist nicht die
    // Farbe anders, sondern das ganze Fenster.
    if (neu.retro != null) unawaited(RetroSchrift.vorDemBild());
    if (sofort || ohneBewegung || neu.eigenesFenster || _schriftThema.eigenesFenster) {
      _wechsel.stop();
      setState(() {
        _vonThema = null;
        _thema = neu;
      });
      anzeigeThema.value = neu;
      return;
    }
    final von = _vonThema == null
        ? _thema
        : Thema(
            id: '_zwischen',
            name: const {'en': ''},
            pal: p,
            avatar: avp,
            dunkel: _schriftThema.dunkel,
            anzeigeSchrift: _schriftThema.anzeigeSchrift,
            monoSchrift: _schriftThema.monoSchrift,
            textSchrift: _schriftThema.textSchrift,
          );
    setState(() {
      _vonThema = von;
      _thema = neu;
    });
    _wechsel.duration = dauer;
    _wechsel.forward(from: 0);
  }

  /// Das Wandern: alle paar Minuten gleitet das Thema von allein zum
  /// naechsten dunklen weiter — langsamer als ein gewaehlter Wechsel.
  void _planeWandern(int minuten) {
    _wanderTakt?.cancel();
    _wanderTakt = null;
    if (minuten <= 0) return;
    _wanderTakt = Timer.periodic(Duration(minutes: minuten), (_) {
      if (!mounted) return;
      // "Liquid Glass" bleibt, wo es ist: von dort zoege das Wandern in eine
      // andere Oberflaeche, nicht in eine andere Farbe.
      if (_gewaehltesThema.eigenesFenster) return;
      final kreis = wanderKreis(_themen);
      final i = kreis.indexWhere((t) => t.id == _thema.id);
      wechsleThema(kreis[(i + 1) % kreis.length], dauer: const Duration(seconds: 7));
    });
  }

  /// Das Thema aus den Einstellungen — nicht das, zu dem das Wandern die
  /// Anzeige gerade gebracht hat ([_thema]).
  Thema get _gewaehltesThema => _themen.firstWhere(
      (t) => t.id == st.anzeigeThemaId,
      orElse: () => _themen.first);

  /// Uebernimmt, was in den Einstellungen steht — beim Start, nach dem
  /// Entsperren und nach jeder Aenderung.
  ///
  /// Uebergeblendet wird nur, wenn das Thema gerade in den Einstellungen
  /// gewaehlt wurde. Beim Start und nach dem Entsperren steht das gespeicherte
  /// Thema sofort da: das ist kein Wechsel, den jemand sehen wollte.
  void _uebernimmEinstellungen() {
    final e = st.einstellungen;
    // Gesperrt gilt, was zuletzt galt: die Einstellungen sind dann zu.
    if (_glasEigen && st.bereit && !st.gesperrt) GlasGuete.nimm(e.glasStufe);
    // Gesperrt nach einem Kaltstart sind die Einstellungen noch zu; dann gilt
    // der Zettel mit Sprache und Thema (app_state_anzeige.dart).
    if (st.anzeigeThemaId != _gemeldetesThema) {
      _gemeldetesThema = st.anzeigeThemaId;
      final gewaehlt = _themaGewaehlt;
      _themaGewaehlt = false;
      final ziel = _gewaehltesThema;
      if (ziel.id != _thema.id) wechsleThema(ziel, sofort: !gewaehlt);
    }
    if (e.themaWandern != _gemeldetesWandern) {
      // AUSGESCHALTET HEISST: zurueck zum gewaehlten Thema. Vorher blieb das
      // stehen, bei dem das Wandern gerade war, und in der Auswahl war ein
      // anderes markiert als das, das man sah.
      final aus = (_gemeldetesWandern ?? 0) > 0 && e.themaWandern <= 0;
      _gemeldetesWandern = e.themaWandern;
      _planeWandern(e.themaWandern);
      if (aus) wechsleThema(_gewaehltesThema);
    }
    // "HOHER KONTRAST" steckt in "Liquid Glass" in den Farben selbst: Kopf, Liste und
    // Schreibzeile stehen auf Glas und fragen die Palette [p] nicht.
    if ((_apple?.hoch ?? _m3?.hoch ?? _retro?.hoch) case final hoch? when hoch != st.anzeigeKontrast) {
      _baueThemenNeu();
      if (_vonThema == null) anzeigeThema.value = _thema;
    }
    final sprache = st.anzeigeSprache;
    if (sprache != null && sprache != lang) {
      lang = sprache;
      _setzeMeldetexte();
    }
  }

  /// Die Palette, mit der die Oberflaeche zeichnet: die des Themas, aber mit
  /// gedaempfter Schrift, die auch klein noch lesbar ist (4,5 : 1), und bei
  /// "Hoher Kontrast" mit kraeftigeren Farben und Linien. Siehe lesbar.dart.
  Pal get p {
    if (_palDarin case final darin?) return darin;
    final roh = _vonThema == null
        ? _thema.pal
        : Pal.lerp(_vonThema!.pal, _thema.pal, Curves.easeInOut.transform(_wechsel.value));
    final hoch = st.anzeigeKontrast;
    // Ausserhalb eines Wechsels ist [roh] immer dieselbe const-Instanz; im
    // Wechsel entsteht pro Zugriff eine neue und wird eben neu gerechnet.
    if (identical(roh, _lesbarVon) && hoch == _lesbarHoch) return _lesbarErgebnis!;
    _lesbarVon = roh;
    _lesbarHoch = hoch;
    return _lesbarErgebnis = lesbarePalette(roh, hoch: hoch);
  }

  List<Color> get avp => _schriftThema.avatar;

  // ---- Liquid Glass (Mac und iPhone, apple_stil.dart) ----

  /// Die Farben des Systems, wenn gerade das Thema "Liquid Glass" gilt, sonst null.
  ///
  /// DIE EINE WEICHE. Wo sie null ist, baut sich die Oberflaeche wie immer; was
  /// sie sonst anders macht, steht in home/apple_*.dart.
  AppleFarben? get _apple => _schriftThema.apple;

  /// Googles Farbrollen, wenn gerade eines der drei Material-Themen gilt, sonst null.
  ///
  /// DIE ZWEITE WEICHE, gebaut wie [_apple] und nie zugleich mit ihr. Was sie anders macht, steht
  /// in home/m3_*.dart.
  M3Farben? get _m3 => _schriftThema.m3;

  void _baueThemenNeu() {
    _themen = bauThemen(
        material: _materialStand,
        glas: _glasStand,
        hoherKontrast: st.anzeigeKontrast);
    if (_thema.eigenesFenster) {
      _thema = _themen.firstWhere((t) => t.id == _thema.id, orElse: () => _thema);
    }
  }

  /// ZWISCHEN START UND DIESER SEITE KOENNEN STUNDEN LIEGEN: Android weckt BitDM ohne
  /// Bildschirm, und wer es abends oeffnet, hat inzwischen ein dunkles System. Die Seite nimmt
  /// den neuen Stand, aber Knoepfe und Dialoge holen ihre Farben aus [anzeigeThema], und das
  /// stammt noch vom Start: dunkle Schrift auf dunklem Grund.
  ///
  /// Erst nach dem Bild: die App darueber baut gerade.
  void _ziehThemaNach() {
    if ((_thema.m3 ?? _thema.retro) != null && !identical(_thema, anzeigeThema.value)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _vonThema == null && (_thema.m3 ?? _thema.retro) != null) anzeigeThema.value = _thema;
      });
      return;
    }
    final hier = _thema.apple, dort = anzeigeThema.value.apple;
    if (hier == null || hier.hoch == dort?.hoch && hier.stand == dort?.stand) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _vonThema == null && _thema.apple != null) anzeigeThema.value = _thema;
    });
  }

  /// Das System wurde hell oder dunkel, oder ein anderes Hintergrundbild brachte andere Farben.
  void _nimmMaterialStand() {
    if (!mounted) return;
    final stand = MaterialFarben.instanz.stand.value;
    if (stand == _materialStand) return;
    _materialStand = stand;
    setState(_baueThemenNeu);
    if (_vonThema == null && (_thema.m3 ?? _thema.retro) != null) anzeigeThema.value = _thema;
  }

  /// Nimmt einen neuen Stand vom Mac: hell oder dunkel, eine andere Akzentfarbe,
  /// die Bedienungshilfen, ein Fenster, das nach hinten geht.
  void _nimmGlasStand() {
    if (!mounted) return;
    final stand = Glas.instanz.stand.value;
    final farbenNeu =
        !stand.gleicheFarben(_glasStand) ||
        stand.deckend != _glasStand.deckend ||
        appleHand && stand.ohneTransparenz != _glasStand.ohneTransparenz;
    _glasStand = stand;
    setState(_baueThemenNeu);
    // Dialoge und Blaetter nur, wenn sich FARBEN aendern: kommt bloss ein anderes
    // Fenster nach vorn, muss nicht die ganze App neu gebaut werden.
    if (farbenNeu && _vonThema == null && _thema.apple != null) anzeigeThema.value = _thema;
    // War es gewaehlt, aber noch nicht da (erster Start), dann jetzt.
    if (_gewaehltesThema.id != _thema.id && _gewaehltesThema.apple != null) {
      wechsleThema(_gewaehltesThema, sofort: true);
    }
  }

  /// Was [bau] baut, zeichnet mit [pal] statt mit der Palette des Themas. Gilt nur,
  /// solange [bau] laeuft; was erst spaeter baut, muss es sich selbst holen.
  T _mitPalette<T>(Pal pal, T Function() bau) {
    final vorher = _palDarin;
    _palDarin = pal;
    try {
      return bau();
    } finally {
      _palDarin = vorher;
    }
  }

  /// Grossbuchstaben, wo der Entwurf sie will. Apple schreibt gewoehnlich, mit
  /// grossem Anfang: manche dieser Worte stehen in den Texten klein.
  String gross(String s) => _apple == null &&
          (_m3 == null || M3Stil.versalienImTest) &&
          (_retro == null || RetroStil.versalienImTest)
      ? s.toUpperCase()
      : s.isEmpty
          ? s
          : s.characters.first.toUpperCase() + s.characters.skip(1).string;

  /// Eine Schriftgroesse des Entwurfs, wo sie blank in einem [TextStyle] steht: unter dem
  /// Finger Apples Grad dafuer, sonst sie selbst.
  double _pt(double g) => _retro != null
      ? RetroSchrift.grad(g)
      : _m3 != null
      ? M3Schrift.zu(g, FontWeight.w400, null).fontSize!
      : _apple != null && appleHand
          ? handGrad(appleGrad(g))
          : g;

  /// [stil] fuer etwas, das man Zeichen fuer Zeichen liest: IDs und Pruefnummern.
  /// Nur im Thema "Liquid Glass" ist das eine eigene Schrift.
  TextStyle _alsKennung(TextStyle stil, {bool wenn = true}) =>
      _retro != null && wenn
          ? RetroSchrift.kennung(stil)
          : _apple == null || !wenn
          ? stil
          : eigenesGlas
              ? glasKennung(stil)
              : stil.copyWith(fontFamily: sfMono, letterSpacing: 0, fontVariations: const []);

  // ---- fonts (bundled locally; the app never fetches them at runtime) ----
  //
  // Both families are variable fonts with a `wght` axis, so a single file
  // covers every weight the UI uses (w300 … w900). `fontWeight` alone does not
  // drive that axis reliably, so the axis is set explicitly via fontVariations
  // and `fontWeight` is kept for Flutter's own fallback/metrics handling.
  TextStyle _font(String? family, double size, FontWeight weight, Color? color, double? spacing, double height) {
    // DIE EINE STELLE, an der die Schrift der Abfolgen im Fenster waechst —
    // siehe [_schriftFaktor]. Der Faktor haengt am Bildschirm und nicht nur an
    // der Plattform: die vier fertigen Schreibtisch-Bildschirme sind
    // ausgemessen, wie sie sind, und sollen sich nicht verschieben.
    if (_apple != null) return _appleSchrift(size, weight, color, height);
    if (_m3 != null) return M3Schrift.zu(size, weight, color);
    if (_retro != null) return RetroSchrift.zu(size, weight, color, hoehe: height);
    if (_abfolgeImFenster) size *= _schriftFaktor;
    return TextStyle(
      fontFamily: family,
      fontFamilyFallback: symbolSchriften,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: spacing,
      height: height,
    );
  }

  TextStyle doto({double size = 14, FontWeight weight = FontWeight.w400, Color? color, double? spacing, double height = 1.2}) =>
      _font(_schriftThema.anzeigeSchrift, size, weight, color, spacing, height);

  TextStyle mono({double size = 14, FontWeight weight = FontWeight.w400, Color? color, double? spacing, double height = 1.4}) =>
      _font(_schriftThema.monoSchrift, size, weight, color, spacing, height);

  /// Waehlt ein Thema — auch das, das schon gespeichert ist.
  ///
  /// DAS WANDERN laesst die Anzeige vom gespeicherten Thema wegziehen, ohne
  /// die Einstellung zu aendern. Wer dann das gespeicherte erneut antippt,
  /// aenderte bisher nichts: `setzeEinstellungen` mit demselben Wert, und
  /// [_uebernimmEinstellungen] sah keinen Unterschied. Jetzt gleitet die
  /// Anzeige zurueck.
  Future<void> _waehleThema(String id) async {
    if (id == st.einstellungen.thema) {
      // Das Thema "Glas" noch einmal angetippt: von vorn mit der schoensten Fassung.
      if (st.einstellungen.glasStufe.isNotEmpty) {
        await st.setzeEinstellungen(st.einstellungen.copyWith(glasStufe: ''));
      }
      final ziel = _gewaehltesThema;
      if (ziel.id != _thema.id || _vonThema != null) wechsleThema(ziel);
      return;
    }
    _themaGewaehlt = true;
    try {
      // "GLAS" NEU GEWAEHLT FAENGT MIT DER SCHOENSTEN FASSUNG AN und misst noch einmal.
      await st.setzeEinstellungen(st.einstellungen.copyWith(thema: id, glasStufe: ''));
    } finally {
      // Kam keine Aenderung an (etwa weil das Speichern scheiterte), darf
      // die naechste, nicht gewaehlte nicht ueberblenden.
      _themaGewaehlt = false;
    }
  }

  /// Was eine Kachel zum Knopf macht: Antippen, Vorlesen und am Rechner die Tastatur. Bis
  /// 25.12.2026 ging Tab an den Themen vorbei. [ansage] ersetzt, was sonst vorgelesen wuerde.
  Widget _themaKnopf(Thema th,
          {required bool gewaehlt, required String ansage, required double rund, required Widget kind}) =>
      Semantics(
        container: true,
        child: _Bedienbar(
          imFenster: _imFenster,
          onTap: () => _waehleThema(th.id),
          bau: (_, fokus) => Semantics(
            button: true,
            selected: gewaehlt,
            value: _gewaehltAmMac(gewaehlt),
            label: ansage,
            excludeSemantics: true,
            // `excludeSemantics` nimmt auch das Antippen des GestureDetector
            // mit; ohne `onTap` hier haette die Kachel fuer die
            // Vorlesefunktion keine Aktion.
            onTap: () => _waehleThema(th.id),
            child: GestureDetector(
              key: ValueKey('thema-${th.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _waehleThema(th.id),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(rund),
                    border: fokus ? Border.all(color: p.ink, width: 2) : null),
                child: kind,
              ),
            ),
          ),
        ),
      );

  /// Die Themen als Kacheln: jede zeigt ihre eigenen Farben und Schrift, nicht
  /// die des gerade gueltigen Themas — sonst saehe man nicht, wohin man geht.
  Widget themenWahl() {
    // Die Kachel von "Glas" zeigt schon seine Schrift.
    if (eigenesGlas) unawaited(GlasSchriften.lade());
    final gewaehlt = st.einstellungen.thema;
    return LayoutBuilder(builder: (context, platz) {
      final breite = ((platz.maxWidth - 16) / 3).floorToDouble();
      return Wrap(spacing: 8, runSpacing: 8, children: [
        // ZUERST UND BREIT: es ist als einziges fuer diesen Mac gemacht, und als
        // zehnte kleine Kachel am Ende fand es niemand. Auf Android ist das "Material".
        if (_nurAufAndroid) _m3Kachel(_themen, platz.maxWidth),
        for (final th in _themen)
          if (th.apple case final f?) _appleKachel(th, f, platz.maxWidth, th.id == gewaehlt),
        if (!_nurAufAndroid) _m3Kachel(_themen, platz.maxWidth),
        for (final th in _themen)
          if (th.apple == null && th.m3 == null) _themaKnopf(
            th,
            gewaehlt: th.id == gewaehlt,
            ansage: th.nameIn(lang),
            rund: _apple != null ? 10 : 8,
            kind: th.retro != null && _apple == null
                ? _retroKachel(th, breite, th.id == gewaehlt)
                : _apple != null
                ? _appleThemenbild(th, breite, th.id == gewaehlt)
                : Container(
                width: breite,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: th.pal.bg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: th.id == gewaehlt ? p.accLight : th.pal.line,
                      width: th.id == gewaehlt ? 2 : 1),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Eine Mini-Blase und ein Akzentstrich: genug, um das Thema
                  // zu erkennen, ohne eine ganze Vorschau zu zeichnen.
                  Row(children: [
                    Container(width: 14, height: 14,
                        decoration: _deko(color: th.pal.accent, borderRadius: BorderRadius.circular(3))),
                    const SizedBox(width: 5),
                    Expanded(child: Container(height: 8,
                        decoration: _deko(color: th.pal.surf, borderRadius: BorderRadius.circular(3)))),
                  ]),
                  const SizedBox(height: 5),
                  Container(height: 3, width: breite * 0.45,
                      decoration: _deko(color: th.pal.accLight, borderRadius: BorderRadius.circular(2))),
                  const SizedBox(height: 7),
                  // Kleiner statt gekuerzt: bei grosser Schrift hiess "Material
                  // hell" sonst genauso wie "Material", naemlich "Mat…".
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(th.nameIn(lang),
                        maxLines: 1,
                        style: TextStyle(fontFamily: th.monoSchrift, fontSize: 10.5,
                            fontWeight: FontWeight.w600, color: th.pal.ink)),
                  ),
                ]),
              ),
          ),
      ]);
    });
  }

  /// Ein anderes Thema, aus "Liquid Glass" gesehen: das Bild in seinen Farben, der Name
  /// darunter in der Schrift des Systems, wie bei den Bildern in den Systemeinstellungen.
  Widget _appleThemenbild(Thema th, double breite, bool gewaehlt) {
    final f = _apple!;
    Widget balken(double w, double h, Color farbe) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(color: farbe, borderRadius: BorderRadius.circular(h / 2)));
    return SizedBox(
        width: breite,
        child: Column(children: [
          AppleRing(
            an: gewaehlt,
            farbe: f.akzent,
            rundung: 13,
            child: Container(
              height: 54,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                  color: th.pal.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: f.trenner)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  balken(breite * 0.34, 8, th.pal.surf),
                ]),
                const Spacer(),
                Align(alignment: Alignment.centerRight, child: balken(breite * 0.42, 8, th.pal.accent)),
                const Spacer(),
                Row(children: [balken(breite * 0.24, 8, th.pal.surf)]),
              ]),
            ),
          ),
          const SizedBox(height: 5),
          Text(th.nameIn(lang),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: systemschrift(11,
                  gewicht: gewaehlt ? FontWeight.w600 : FontWeight.w400, farbe: p.ink)),
          const SizedBox(height: 4),
        ]),
    );
  }

  String get _glasSatz => eigenesGlas
      ? 'n_glas.sub'
      : appleHand
          ? 'n_apple.glasSubHand'
          : 'n_apple.glasSub';

  /// Die Kachel von "Liquid Glass": ein kleines Fenster mit Seitenleiste, Blasen und
  /// Schreibzeile vor einem bunten Schreibtisch.
  Widget _appleKachel(Thema th, AppleFarben f, double breite, bool gewaehlt) {
    final glas = (f.dunkel ? const Color(0xFF1E1E1E) : Colors.white).withValues(alpha: 0.62);
    final rand = Border.all(color: Colors.white.withValues(alpha: f.dunkel ? 0.22 : 0.7), width: 0.7);
    Widget tafel(double r, {double? breit, double? hoch, Widget? kind}) => Container(
        width: breit,
        height: hoch,
        decoration: BoxDecoration(color: glas, borderRadius: BorderRadius.circular(r), border: rand),
        child: kind);
    Widget blase(double breit, Color farbe) => Container(
        width: breit,
        height: 9,
        decoration: BoxDecoration(color: farbe, borderRadius: BorderRadius.circular(5)));
    return _themaKnopf(
      th,
      gewaehlt: gewaehlt,
      ansage: '${th.nameIn(lang)}. ${t(_glasSatz)}',
      rund: _apple == null ? 8 : 12,
      kind: Container(
          width: breite,
          decoration: BoxDecoration(
            color: f.grund,
            borderRadius: BorderRadius.circular(_apple == null ? 8 : 12),
            border: Border.all(
                color: gewaehlt ? p.accLight : p.line, width: gewaehlt ? 2 : 1),
          ),
          child: Row(children: [
            ExcludeSemantics(
              child: Container(
                width: mass(128, 84),
                height: mass(74, 104),
                margin: const EdgeInsets.all(5),
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_apple == null ? 5 : 8),
                  gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF5AC8FA), Color(0xFF5E5CE6), Color(0xFFFF6482), Color(0xFFFFB340)]),
                ),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // Am Mac das Fenster mit seiner Seitenleiste, sonst ein iPhone.
                  if (!appleHand) ...[tafel(6, breit: 34), const SizedBox(width: 6)],
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      tafel(6, breit: 38, hoch: 11),
                      const Spacer(),
                      blase(36, f.fremd),
                      const SizedBox(height: 3),
                      Align(alignment: Alignment.centerRight, child: blase(44, f.blase)),
                      const Spacer(),
                      tafel(7, breit: double.infinity, hoch: 13),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 8, 10, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(th.nameIn(lang),
                      style: systemschrift(14, gewicht: FontWeight.w600, farbe: f.text)),
                  const SizedBox(height: 2),
                  Text(t(_glasSatz), style: systemschrift(11.5, farbe: f.text2, hoehe: 1.3)),
                ]),
              ),
            ),
          ]),
        ),
    );
  }
}
