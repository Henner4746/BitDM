// einstieg.dart — der Einstieg in drei Schritten: der gemeinsame Aufbau und Schritt 1.
//
//   1  'onboard'      Deine Identitaet      (hier)
//   2  'phrase'       Deine zwoelf Woerter  (identitaet.dart)
//   3  'erstkontakt'  Dein erster Kontakt   (erster_kontakt.dart)
//
// BIS 27.12.2026 WAREN ES ACHT: Erklaerung, Woerter, Abfrage, Vertrauenspersonen, App-Passwort,
// Warnung, "Meine ID", und erst dann ein Chat. Was davon warten kann, kommt jetzt, wenn man es
// braucht (woerter_sichern.dart). JE SCHRITT EIN SATZ;
// Alles Weitere steht in der Hilfe.
//
// SCHRITT 1 IST AUCH DAS BILD NACH DEM PANIK-WORT. Er darf nichts zeigen, was von der vorigen
// Identitaet abhaengt; test/oberflaeche/panik_spurlos_test.dart vergleicht ihn Punkt fuer Punkt
// mit einer frischen Installation.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState.
part of '../home.dart';

extension _Einstieg on _HomeState {
  /// Ein breites Fenster: der Fuss steht beim Inhalt und nicht am unteren Rand. Ein Browser am
  /// Handy ist keins.
  bool get _einstiegBreit => _imFenster && MediaQuery.sizeOf(context).width >= 600;

  /// Ein kleines Telefon: Titel und Knoepfe eine Stufe kleiner, damit sie in eine Zeile passen.
  bool get _einstiegSchmal => MediaQuery.sizeOf(context).width < 350;

  /// Der gemeinsame Aufbau der drei Schritte.
  ///
  /// DER FUSS MIT DEN KNOEPFEN BLEIBT STEHEN, nur der Inhalt darueber rollt. Ist dafuer kein
  /// Platz (grosse Schrift, Querformat), rollt alles zusammen: ein fester Fuss liesse sonst
  /// nichts mehr zu lesen uebrig. [fussHoehe] ist seine Hoehe bei Schrift 1.
  ///
  /// [mittig]: Zeichen und Titel stehen in der Mitte des Platzes ueber dem Fuss (Schritt 1).
  Widget _einstiegSeite({
    required int nr,
    required String titel,
    required String satz,
    required double fussHoehe,
    bool mittig = false,
    List<Widget> kinder = const [],
    required List<Widget> fuss,
  }) {
    final lauf = ValueKey('schritt-$nr-lauf');
    fuss = [
      Column(
          key: _fussSchluessel,
          crossAxisAlignment: _apple == null && _einstiegBreit
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.stretch,
          children: fuss),
    ];
    if (_m3 != null) {
      return _m3EinstiegSeite(
          nr: nr, titel: titel, satz: satz, fussHoehe: fussHoehe, mittig: mittig, lauf: lauf, kinder: kinder, fuss: fuss);
    }
    if (_apple != null && appleHand) {
      if (!mittig) {
        return _handSchritt(
            laufKey: lauf,
            davor: [_schrittBalken(nr), const SizedBox(height: 18)],
            titel: titel,
            kinder: [_handAbsatz(satz), const SizedBox(height: 16), ...kinder],
            fuss: fuss);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: _schrittBalken(nr)),
        Expanded(
          child: _handSchirm(key: lauf, kinder: [
            const ExcludeSemantics(child: Zeichen.derApp(groesse: 88)),
            const SizedBox(height: 22),
            _einstiegTitel(titel, gross: true),
            const SizedBox(height: 10),
            _einstiegSatz(satz),
            ...kinder,
          ], fuss: fuss),
        ),
      ]);
    }
    if (_apple != null) {
      return SingleChildScrollView(
        key: lauf,
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
        child: Column(children: [
          SizedBox(width: 132, child: _schrittBalken(nr)),
          const SizedBox(height: 22),
          if (mittig) ...[
            const ExcludeSemantics(child: Zeichen.derApp(groesse: 72)),
            const SizedBox(height: 16),
          ],
          _einstiegTitel(titel, gross: mittig),
          const SizedBox(height: 8),
          ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380), child: _einstiegSatz(satz)),
          const SizedBox(height: 18),
          ...kinder,
          const SizedBox(height: 18),
          ...fuss,
        ]),
      );
    }

    final kopf = [
      _einstiegTitel(titel, gross: mittig),
      const SizedBox(height: 10),
      _einstiegSatz(satz),
    ];
    if (_einstiegBreit) {
      return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: _ScrollMitLeiste(
                key: lauf,
                farbe: p.dim,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 40, 22, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _schrittBalken(nr),
                    const SizedBox(height: 34),
                    if (mittig) ...[_einstiegZeichen(), const SizedBox(height: 24)],
                    ...kopf,
                    const SizedBox(height: 18),
                    ...kinder,
                  ]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: fuss),
            ),
          ]);
    }
    return LayoutBuilder(builder: (ctx, con) {
      final skala = MediaQuery.textScalerOf(ctx).scale(13) / 13;
      // Titel, Satz und das Erste darunter muessen ueber dem Fuss zu sehen sein.
      final fest = con.maxHeight - fussHoehe * skala >= 120 + 160 * skala;
      const rand = EdgeInsets.fromLTRB(22, 18, 22, 16);
      final unten = Padding(
        padding: EdgeInsets.fromLTRB(22, fest ? 12 : 0, 22, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: fuss),
      );
      final inhalt = Padding(
        padding: rand,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _schrittBalken(nr),
          SizedBox(height: mittig ? 28 : 22),
          if (mittig) ...[
            const Spacer(),
            // In "Retro" sind Schrift und Knopf groesser: rollt die Seite, ist der Knopf wichtiger als
            // das Zeichen.
            if (fest || _retro == null) ...[
              _einstiegZeichen(),
              const SizedBox(height: 26),
            ],
          ],
          ...kopf,
          SizedBox(height: kinder.isEmpty ? 0 : 18),
          ...kinder,
          if (mittig) const Spacer(),
        ]),
      );
      if (!fest) {
        return _ScrollMitLeiste(
          key: lauf,
          farbe: p.dim,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            mittig ? IntrinsicHeight(child: inhalt) : inhalt,
            unten,
          ]),
        );
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: LayoutBuilder(
            builder: (_, platz) => _ScrollMitLeiste(
              key: lauf,
              farbe: p.dim,
              child: !mittig
                  ? inhalt
                  : ConstrainedBox(
                      constraints: BoxConstraints(minHeight: platz.maxHeight),
                      child: IntrinsicHeight(child: inhalt)),
            ),
          ),
        ),
        KeyedSubtree(key: ValueKey('schritt-$nr-fuss'), child: unten),
      ]);
    });
  }

  /// Wo man gerade ist: drei Stuecke, die gegangenen gefuellt. Vorgelesen als Satz.
  Widget _schrittBalken(int nr) => Semantics(
        key: ValueKey('schritt-$nr'),
        container: true,
        label: t('n_einstieg.schritt').replaceFirst('{n}', '$nr'),
        child: _retro != null ? RetroBalken(nr / 3) : Row(children: [
          for (var i = 1; i <= 3; i++) ...[
            if (i > 1) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                    color: i <= nr ? p.accent : p.line, borderRadius: BorderRadius.circular(2)),
              ),
            ),
          ],
        ]),
      );

  Widget _einstiegZeichen() => ExcludeSemantics(
        child: _retro != null ? const RetroZeichen('bitdm', groesse: 80) : Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: _deko(
              color: p.tint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.tintLine)),
          child: Text('B',
              textScaler: TextScaler.noScaling,
              style: doto(size: 36, weight: FontWeight.w900, color: p.accLight)),
        ),
      );

  Widget _einstiegTitel(String s, {bool gross = false}) => _apple == null
      ? h2(s, size: _einstiegSchmal ? (gross ? 28 : 21) : (gross ? 34 : 26))
      : Semantics(
          container: true,
          header: true,
          child: Text(s,
              textAlign: TextAlign.center,
              style: systemschrift(gross ? mass(28, 34) : mass(24, 28),
                  genau: true, gewicht: FontWeight.w700, farbe: p.ink, hoehe: 1.15)),
        );

  Widget _einstiegSatz(String s) => Text(s,
      textAlign: _apple == null ? TextAlign.start : TextAlign.center,
      style: _apple == null
          ? mono(size: 14, weight: FontWeight.w300, color: p.muted, height: 1.55)
          : systemschrift(mass(13, 17), genau: true, farbe: p.muted, hoehe: 1.35));

  /// Ein grosser Knopf des Einstiegs. Nur einer je Schritt ist gefuellt ([haupt]).
  /// [zeichen]: nur in "Material".
  Widget _einstiegKnopf(String text, VoidCallback? tun, {required Key key, bool haupt = true, String? zeichen}) {
    final Widget knopf;
    if (_m3 != null) {
      knopf = _m3EinstiegKnopf(text, tun, haupt: haupt, zeichen: zeichen);
    } else if (_apple != null) {
      knopf = _appleBuehnenKnopf(text, tun, haupt: haupt);
    } else {
      final k = outlineBtn(text, tun,
          accent: haupt,
          fuellung: haupt ? p.tint : null,
          textColor: haupt ? p.tintInk : p.ink,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          fontSize: _einstiegSchmal ? 11.5 : 13.5);
      // BREITER ALS SONST IM FENSTER ([_knopfBreiteMax]): "Ich habe sie aufgeschrieben" soll in
      // eine Zeile passen.
      knopf = _einstiegBreit
          ? Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 400), child: k))
          : k;
    }
    return KeyedSubtree(key: key, child: knopf);
  }

  /// Der leise Weg darunter ("Später", "Überspringen").
  Widget _einstiegLeise(String text, VoidCallback tun, {required Key key}) => _m3 != null
      ? _m3EinstiegLeise(text, tun, key: key)
      : _apple != null
      ? Center(child: _appleTextKnopf(text, tun, key: key))
      : _einstiegBreit
          ? Align(
              alignment: Alignment.centerLeft,
              child: IntrinsicWidth(child: _textVerweis(text, tun, key: key)))
          : _textVerweis(text, tun, key: key, mittig: true);

  /// Klein und grau, unter einem Knopf.
  Widget _einstiegKlein(String s, {Key? key}) => Text(s,
      key: key,
      textAlign: _apple != null || !_einstiegBreit ? TextAlign.center : TextAlign.start,
      style: _apple == null
          ? mono(size: 11.5, color: p.dim, height: 1.5)
          : systemschrift(mass(11, 13), genau: true, farbe: p.muted, hoehe: 1.35));

  // ---- Schritt 1: Deine Identitaet ----

  Widget onboardScreen() {
    // NACH EINEM VERLUST IM BROWSER ist der Weg zurueck der erste, sonst legte man ahnungslos
    // eine zweite Identitaet an. "Neu anfangen" fragt nach, bevor etwas geloescht wird
    // ([doCreate], [_AlteDaten._frageAlteDaten]).
    final verlust = imBrowser && st.alteDaten && !st.abgemeldetHinweis;
    const luft = SizedBox(height: 14);
    return _einstiegSeite(
      nr: 1,
      titel: t('n_einstieg.s1Titel'),
      satz: t('n_einstieg.s1Satz'),
      fussHoehe: imBrowser ? 130 : 180,
      mittig: true,
      // NUR, WAS GERADE FUER DIESEN MENSCHEN GILT. Beim ersten Start steht hier nichts.
      kinder: [
        // Gerade abgemeldet (geraete_seite.dart): warum die App aussieht wie frisch
        // installiert, und wie es zurueckgeht.
        if (st.abgemeldetHinweis) ...[
          luft,
          _hinweisKasten(abgemeldetText(st, t)),
        ] else if (st.alteDaten) ...[
          luft,
          KeyedSubtree(
            key: const ValueKey('alte-daten-hinweis'),
            child: _hinweisKasten(t(verlust ? 'n_browser.verlust' : 'n_sicher.alteDaten'),
                warnend: !verlust),
          ),
        ],
        if (wiped) ...[luft, _hinweisKasten(t('wiped'), warnend: _apple == null)],
        // Der Knopf steht fest unten, die Meldung im Text darueber: ungerollt saehe es aus, als
        // haette er nichts getan.
        if (_anlegenGescheitert) ...[
          luft,
          _RolltInsBild(child: _hinweisKasten(t('createFailed'))),
        ],
        ..._einladungWartet('einladungslink_app.wartetEinrichtung'),
        // VOR DEM EINRICHTEN, und nicht, wenn hier noch alte Daten liegen: die kommen nur HIER
        // zurueck.
        if (imBrowser && !verlust) _homeHinweis(),
      ],
      fuss: [
        if (verlust) ...[
          _einstiegKnopf(t('n_sicher.mitWoertern'), _zurWiederherstellung,
              key: const ValueKey('einstieg-woerter')),
          _einstiegLeise(t('n_browser.neuAnfangen'), doCreate,
              key: const ValueKey('browser-neu-anfangen')),
        ] else ...[
          _einstiegKnopf(t('create'), doCreate, key: const ValueKey('einstieg-los')),
          const SizedBox(height: 4),
          _einstiegLeise(t('restoreLink'), _zurWiederherstellung,
              key: const ValueKey('einstieg-woerter')),
        ],
        // Im Browser fehlt beides: der kann weder SOCKS noch .onion, und einen anderen Server
        // waehlt man dort ueber die Adresse.
        if (!imBrowser) ..._netzBeimStart(),
      ],
    );
  }

  /// Tor und ein eigener Server VOR der ersten Verbindung (AppState.torBeimStart und
  /// AppState.serverBeimStart).
  ///
  /// EINE LEISE ZEILE GANZ UNTEN und kein eigener Schritt: die wenigsten brauchen sie, und wer
  /// sie braucht, sucht sie. Die Erklaerung kommt erst mit dem Haken dazu.
  /// KEIN "MEHR DAZU": hier gibt es noch keine Identitaet, und nach dem Panik-Wort steht hier
  /// dasselbe wie bei einer frischen Installation.
  List<Widget> _netzBeimStart() {
    void um() => st.waehleTorBeimStart(!st.torBeimStart);
    // So breit wie sein Wort: fuer sich nimmt er die ganze Zeile.
    final server = IntrinsicWidth(child: ServerKnopf(st: st, stil: _geraeteStil));
    final erklaerung = [
      if (st.torBeimStart) ...[
        const SizedBox(height: 4),
        _einstiegKlein(t('n_sicher.torBeimStart'), key: const ValueKey('tor-beim-start-text')),
      ],
    ];
    // EIN SCHALTER WIE UEBERALL, kein leeres Kaestchen wie auf einer Webseite.
    if (_apple != null) {
      return [
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: mass(_buehneKnopf, 420)),
          child: Column(
              children: _gruppiert([
            _appleSchalterZeile(t('torTitle'), st.torBeimStart, um,
                key: const ValueKey('tor-beim-start')),
          ])),
        ),
        ...erklaerung,
        Center(child: server),
      ];
    }
    return [
      const SizedBox(height: 4),
      // NEBENEINANDER, und wo das nicht passt, untereinander.
      Wrap(
        alignment: _einstiegBreit ? WrapAlignment.start : WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 24,
        children: [
          MergeSemantics(
            child: InkWell(
              key: const ValueKey('tor-beim-start'),
              // Den Fokus nimmt der Haken selbst, sonst hielte Tab hier zweimal.
              canRequestFocus: false,
              onTap: um,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: Checkbox(
                      value: st.torBeimStart,
                      onChanged: (_) => um(),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: Text(t('torTitle'), style: mono(size: 11.5, color: p.muted))),
                ]),
              ),
            ),
          ),
          server,
        ],
      ),
      ...erklaerung,
    ];
  }

  /// "Erst auf den Home-Bildschirm" — mit der wartenden Einladung zum Mitnehmen, denn dort
  /// drueben ist sie nicht. Nur Safari, einmal, schliessbar ([IosHinweis]).
  Widget _homeHinweis() {
    final id = _einladungen.wartend;
    return IosHinweis(
      text: t(browserSafariAmMac() ? 'n_webtabs.macHinweis' : 'web_einstieg.homeHinweis'),
      schliessenText: t('web_einstieg.homeHinweisZu'),
      noetig: st.homeHinweisNoetig,
      merken: st.homeHinweisMerken,
      fuellung: p.tint,
      rand: p.tintLine,
      schrift: p.tintInk,
      knopf: id == null ? null : t('n_browser.linkKopieren'),
      knopfDanach: t('n_browser.linkKopiert'),
      beiKnopf: id == null
          ? null
          : () => Clipboard.setData(ClipboardData(text: einladungsLink(id))),
    );
  }
}
