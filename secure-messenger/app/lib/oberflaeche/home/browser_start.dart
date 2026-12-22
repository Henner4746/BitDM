// browser_start.dart — der Anfang im Browser: Startseite und Passwort-Schritt.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState.
//
// WARUM EIN EIGENER WEG (Nachttest vom 22.12.2026, iPhone ohne App): im
// Browser liegt die Identitaet ohne App-Passwort nur im Arbeitsspeicher. Wer
// den Schritt "Geraet absichern" mit "Spaeter" uebersprang, hatte am naechsten
// Tag nichts mehr — und die Startseite tat, als waere nie etwas gewesen. In der
// Liste des Freundes blieb ein toter Kontakt stehen. In der App ist der Schutz
// eine Zugabe, hier ist er die Bedingung dafuer, dass es ein Morgen gibt.
part of '../home.dart';

extension _BrowserStart on _HomeState {
  /// Startseite im Browser.
  ///
  /// DIE KNOEPFE STEHEN FEST UNTEN, sobald das Fenster schmal ist. Auf einem
  /// iPhone lagen sie anderthalb Bildschirme tief, hinter vier Kaesten. Bei
  /// grosser Schrift oder auf einem niedrigen Bildschirm naehmen sie dem Text
  /// den Platz weg; dann rollen sie mit.
  Widget _browserStart() => LayoutBuilder(builder: (ctx, con) {
        final skala = MediaQuery.textScalerOf(ctx).scale(13) / 13;
        final fest = MediaQuery.sizeOf(ctx).width < 600 &&
            con.maxHeight - 210 * skala >= 280;
        final verlust = st.alteDaten && !st.abgemeldetHinweis;
        // Im festen Fuss so breit wie der Bildschirm, im Text wie bisher.
        Widget breite(Widget k) =>
            fest ? SizedBox(width: double.infinity, child: k) : _knopfBreite(k);
        final knoepfe = verlust ? _verlustKnoepfe(breite) : _startKnoepfe(breite);
        final inhalt = Padding(
          padding: EdgeInsets.fromLTRB(22, fest ? 22 : 40, 22, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${t('h1a')}\n${t('h1b')}',
                style: doto(
                    size: 28,
                    weight: FontWeight.w800,
                    color: p.ink,
                    height: 1.05,
                    spacing: 0.4)),
            // ERST, WAS FUER DIESEN MENSCHEN GILT, dann das Allgemeine.
            if (st.abgemeldetHinweis) ...[
              const SizedBox(height: 12),
              _hinweisKasten(abgemeldetText(st, t)),
            ] else if (verlust) ...[
              const SizedBox(height: 12),
              KeyedSubtree(
                key: const ValueKey('alte-daten-hinweis'),
                child: _hinweisKasten(t('n_browser.verlust'), warnend: false),
              ),
            ],
            if (wiped) ...[
              const SizedBox(height: 12),
              webHinweis(t('wiped')),
            ],
            if (_anlegenGescheitert) ...[
              const SizedBox(height: 12),
              _hinweisKasten(t('createFailed')),
            ],
            ..._einladungWartet('einladungslink_app.wartetEinrichtung'),
            // VOM HOME-BILDSCHIRM: dieses BitDM kennt die Einladung aus Safari
            // nicht, die beiden haben getrennten Speicher.
            if (!verlust && alsHomeApp && _einladungen.wartend == null)
              ..._linkEinfuegen(),
            // Nur Safari (iPhone, iPad, Mac), einmal, schliessbar. Nicht, wenn hier
            // noch alte Daten liegen: die kommen nur HIER zurueck.
            if (!verlust) _homeHinweis(),
            const SizedBox(height: 12),
            Text(t('intro'),
                style: mono(size: 13.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
            const SizedBox(height: 14),
            bullet(t('b1')),
            bullet(t('b2')),
            bullet(t('b3')),
            const SizedBox(height: 4),
            Text(t('webOnboard'), style: mono(size: 11.5, color: p.dim, height: 1.5)),
            if (!fest) ...[const SizedBox(height: 20), ...knoepfe],
          ]),
        );
        if (!fest) return SingleChildScrollView(child: inhalt);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: _ScrollMitLeiste(farbe: p.dim, child: inhalt)),
          Container(
            key: const ValueKey('start-fuss'),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: p.lineSoft))),
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: knoepfe),
          ),
        ]);
      });

  List<Widget> _startKnoepfe(Widget Function(Widget) breite) => [
        breite(outlineBtn(t('create'), doCreate,
            padding: const EdgeInsets.all(15), fontSize: 13)),
        const SizedBox(height: 10),
        breite(outlineBtn(t('restoreLink'), _zurWiederherstellung,
            accent: false,
            textColor: p.ink,
            padding: const EdgeInsets.all(15),
            fontSize: 13)),
        const SizedBox(height: 6),
        // Der Browser ist oft das ZWEITE Geraet: wer hier neu anfaengt, hat
        // zwei Identitaeten.
        Text(
            t('n_geraete.startMitbenutzen').replaceFirst('{knopf}', t('restoreLink')),
            key: const ValueKey('start-mitbenutzen'),
            style: mono(size: 11, color: p.dim, height: 1.5)),
        // In der Home-App steht derselbe Weg gross oben ([_linkEinfuegen]).
        if (!alsHomeApp) ..._einladungAusAblage(),
      ];

  /// Nach einem Verlust ist der Weg zurueck der erste. "Neu anfangen" fragt
  /// nach, bevor etwas geloescht wird ([doCreate], [_AlteDaten._frageAlteDaten]).
  List<Widget> _verlustKnoepfe(Widget Function(Widget) breite) => [
        breite(outlineBtn(t('n_sicher.mitWoertern'), _zurWiederherstellung,
            padding: const EdgeInsets.all(15), fontSize: 13)),
        const SizedBox(height: 6),
        _textVerweis(t('n_browser.neuAnfangen'), doCreate,
            key: const ValueKey('browser-neu-anfangen')),
      ];

  List<Widget> _linkEinfuegen() => [
        const SizedBox(height: 12),
        KeyedSubtree(
          key: const ValueKey('browser-link-einfuegen'),
          child: webHinweis(t('n_browser.linkFrage'),
              knopf: t('n_browser.linkEinfuegen'),
              beiKnopf: _nimmEinladungAusAblage),
        ),
      ];

  /// "Erst auf den Home-Bildschirm" — mit der wartenden Einladung zum
  /// Mitnehmen, denn dort drueben ist sie nicht.
  Widget _homeHinweis() {
    final id = _einladungen.wartend;
    return IosHinweis(
      text: t(browserSafariAmMac()
          ? 'n_webtabs.macHinweis'
          : 'web_einstieg.homeHinweis'),
      schliessenText: t('web_einstieg.homeHinweisZu'),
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

  /// Der Schritt nach den zwoelf Woertern: im Browser ist das App-Passwort der
  /// normale Weg und steht gleich als Feld da. Ohne geht es auch, aber klein
  /// und mit dem, was es heisst.
  Widget _browserSchutz() {
    final da = st.faktoren.isNotEmpty;
    return SingleChildScrollView(
      key: const ValueKey('browser-schutz'),
      padding: const EdgeInsets.fromLTRB(22, 17, 22, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        h2(t('enrollPw')),
        const SizedBox(height: 6),
        Text(t(da ? 'n_browser.passwortDa' : 'n_browser.passwortText'),
            style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
        const SizedBox(height: 14),
        if (da)
          _knopfBreite(outlineBtn(t('secureDone'), _weiterNachSchutz,
              padding: const EdgeInsets.all(14)))
        else ...[
          ..._passwortFelder(_browserPasswortFestlegen),
          const SizedBox(height: 14),
          _knopfBreite(outlineBtn(
              t(_pwLaeuft ? 'n_browser.passwortLaeuft' : 'n_browser.passwortKnopf'),
              _pwLaeuft ? null : _browserPasswortFestlegen,
              padding: const EdgeInsets.all(14))),
          const SizedBox(height: 10),
          Text(t('pwLostNote'), style: mono(size: 11, color: p.dim, height: 1.5)),
          const SizedBox(height: 14),
          _textVerweis(t('n_browser.nurProbieren'), _weiterNachSchutz,
              key: const ValueKey('browser-nur-probieren')),
        ],
      ]),
    );
  }

  Future<void> _browserPasswortFestlegen() async {
    if (_pwLaeuft) return;
    setState(() => _pwLaeuft = true);
    // EIN BILD LANG WARTEN: im Browser rechnet Argon2id auf demselben Faden,
    // der zeichnet. Ohne die Pause staende der alte Knopf ein paar Sekunden
    // unveraendert da, und man drueckt ihn noch einmal.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    await _passwortAnlegen();
    if (!mounted) return;
    setState(() => _pwLaeuft = false);
    if (st.faktoren.isNotEmpty && screen == 'secure') go('id');
  }
}
