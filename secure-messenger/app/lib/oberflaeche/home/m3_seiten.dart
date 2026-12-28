// m3_seiten.dart — das Thema "Material": was auf den Unterseiten der Einstellungen, in der Hilfe
// und im Verbindungstest anders ist als in den gemeinsamen Zeilen.
//
// Teil von home.dart (part). DIE LOGIK BLEIBT IN DEN SEITEN SELBST (einstellungen.dart,
// zugriff.dart, nahbereich.dart, hilfe.dart): hier steht nur, wie es aussieht.
part of '../home.dart';

extension _M3Seiten on _HomeState {
  /// Ein Satz unter einer Gruppe, an der Schrift der Zeilen ausgerichtet.
  Widget _m3Fussnote(String text, {Key? key}) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Text(text, key: key, style: M3Schrift.textMittel(p.dim)),
      );

  /// Eine Zeile mit einem Zeichen vorn und etwas hinten.
  Widget _m3BildZeile(
      {required Widget vorn, required String titel, String unter = '', Color? unterFarbe, Widget? hinten, Widget? dazu}) =>
      Row(children: [
        vorn,
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            M3Worte(titel, stil: _zeilenTitel),
            if (unter.isNotEmpty)
              Text(unter, style: unterFarbe == null ? _zeilenText : _zeilenText.copyWith(color: unterFarbe)),
            ?dazu,
          ]),
        ),
        if (hinten != null) ...[const SizedBox(width: 12), hinten],
      ]);

  // ---- Karten ueber den Chats ----

  /// EINE RUHIGE KARTE, die etwas anbietet: Sicherung, neue Fassung, zwoelf Woerter. Leiser als eine
  /// Anfrage darunter, denn die kommt von einem Menschen. Mit [tun] ist sie als Ganzes ein Knopf.
  Widget _m3Zettel(Key key, String zeichen, Widget inhalt,
      {List<Widget> knoepfe = const [], VoidCallback? tun, Widget? hinten}) {
    final f = _m3!, s = f.s;
    final farbe = f.dunkel ? s.surfaceContainerHigh : s.surfaceContainer;
    final Widget worte = Padding(
      padding: EdgeInsets.fromLTRB(16, 14, hinten == null ? 16 : 0, knoepfe.isEmpty ? 14 : 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExcludeSemantics(child: M3Zeichen(zeichen, farbe: s.primary)),
          const SizedBox(width: 16),
          Expanded(child: inhalt),
        ]),
        if (knoepfe.isNotEmpty) ...[
          const SizedBox(height: 8),
          // Von der Kante aus, sonst passt der zweite nicht mehr daneben.
          Wrap(spacing: 8, children: knoepfe),
        ],
      ]),
    );
    return Padding(
      key: key,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: M3Flaeche(
        farbe: farbe,
        rund: BorderRadius.circular(M3Ecke.groesser),
        child: hinten == null && tun == null
            ? worte
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Semantics(
                    container: true,
                    button: true,
                    child: M3Flaeche(
                        onTap: tun, rund: BorderRadius.circular(M3Ecke.groesser), child: worte),
                  ),
                ),
                if (hinten != null)
                  Padding(padding: const EdgeInsetsDirectional.fromSTEB(0, 4, 4, 0), child: hinten),
              ]),
      ),
    );
  }

  // ---- Zugriff ----

  /// Eine Art zu entsperren. EINGERICHTET ist an der Farbe des Kreises und am Haken zu sehen, und
  /// vorgelesen wird es als Wort.
  Widget _m3Methode(String key,
      {required bool an,
      required bool laeuft,
      required bool blockiert,
      required bool ungueltig,
      required String rechts}) {
    final f = _m3!, s = f.s;
    final gilt = an && !ungueltig;
    final zeichen = switch (key) {
      'bio' => 'touchid',
      'devpin' => 'telefon',
      'hw' => 'key.fill',
      _ => 'lock.fill',
    };
    final wort = Text(gross(rechts),
        style: M3Schrift.wortGross(ungueltig ? f.warnText : s.primary));
    return Semantics(
      container: true,
      button: true,
      enabled: !blockiert,
      child: Opacity(
        opacity: blockiert ? .38 : 1,
        child: _m3Zeile(
          _m3BildZeile(
            vorn: M3Kreis(zeichen,
                grund: ungueltig
                    ? s.errorContainer
                    : gilt
                        ? s.primaryContainer
                        : (f.dunkel ? s.surfaceContainerHighest : s.surfaceContainerHigh),
                auf: ungueltig ? s.onErrorContainer : gilt ? s.onPrimaryContainer : s.onSurfaceVariant,
                kind: laeuft ? M3Ladeanzeige(groesse: 24, farbe: s.primary) : null),
            titel: t(key),
            unter: t(ungueltig ? 'n_sperre.bioZeile' : '${key}Sub'),
            unterFarbe: ungueltig ? f.warnText : null,
            dazu: _grosseSchrift ? Padding(padding: const EdgeInsets.only(top: 4), child: wort) : null,
            hinten: _grosseSchrift
                ? null
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    if (gilt && !laeuft) ...[
                      ExcludeSemantics(child: M3Zeichen('checkmark', kasten: 20, farbe: s.primary)),
                      const SizedBox(width: 4),
                    ],
                    wort,
                  ]),
          ),
          blockiert ? null : () => methodAct(key),
          knopf: false,
        ),
      ),
    );
  }

  // ---- Meldungen & Empfang ----

  /// Eine Wahl aus mehreren, eine je Zeile. Der Satz dazu steht nur unter der, die gilt.
  Widget _m3WahlZeile(String text, bool an, VoidCallback tun, {String unter = ''}) => Semantics(
        container: true,
        button: true,
        selected: an,
        inMutuallyExclusiveGroup: true,
        child: _m3Zeile(
          _m3BildZeile(
              vorn: SizedBox(width: 40, child: M3Wahlkreis(an: an)), titel: text, unter: an ? unter : ''),
          () {
            if (!an) AppleHaptik.auswahl();
            tun();
          },
          knopf: false,
        ),
      );

  /// WIE OFT NACHGESEHEN WIRD, als Liste statt als fuenf Knoepfe untereinander. Was daran gerade
  /// nicht stimmt, steht direkt darunter.
  List<Widget> _m3EmpfangTeile() => [
        _ausserhalb(_m3Ueberschrift(t('bgReceive'))),
        for (final (i, (wert, name)) in const [
          ('0', 'bgOff'), ('-2', 'bgPush'), ('-1', 'bgLive'), ('15', 'bg15'), ('60', 'bg60'),
        ].indexed) ...[
          if (i > 0) const SizedBox(height: 3),
          _m3WahlZeile(t(name), '${st.empfangsTakt.minuten}' == wert,
              () => _setzeEmpfangsTakt(int.parse(wert)), unter: _empfangErklaerung()),
        ],
        for (final (_, w) in _empfangSaetze())
          _ausserhalb(Padding(padding: const EdgeInsets.only(top: 8), child: w)),
        const SizedBox(height: 20),
      ];

  Widget _m3AkkuHinweis() => KeyedSubtree(
        key: const ValueKey('akku-hinweis'),
        child: _m3Hinweis(t('empfang_hinweise.akkuTitel'),
            dazu: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 4),
              Text(t('empfang_hinweise.akkuText'), style: M3Schrift.textMittel(p.dim)),
              const SizedBox(height: 8),
              M3Knopf(gross(t('empfang_hinweise.akkuOeffnen')), () => FremdeApp.oeffneAkkuEinstellungen(),
                  ansage: t('empfang_hinweise.akkuOeffnen'), art: M3Art.getoent),
            ]),
            fett: true),
      );

  /// "Von" und "Bis" der Ruhezeiten, als Zeilen derselben Gruppe.
  Widget _m3UhrZeile(String name, int minuten, VoidCallback tun) => _m3Zeile(
      Row(children: [
        Expanded(child: Text(t(name), style: _zeilenTitel)),
        const SizedBox(width: 12),
        Text(_uhr(minuten), style: M3Schrift.titelMittel(_m3!.s.primary)),
      ]),
      tun);

  // ---- Notfall ----

  /// DER BALKEN, SOLANGE EINE FERNLOESCHUNG LAEUFT. [knapp]: die Tastatur ist offen oder das Telefon
  /// liegt quer.
  Widget _m3FernBalken(String text, VoidCallback stoppe, {required bool knapp}) {
    final s = _m3!.s;
    // Neben dem Knopf blieben dem Satz sonst zwei Buchstaben je Zeile.
    final drunter = _grosseSchrift && !knapp;
    final knopf = M3Knopf(gross(t('cancel')), stoppe, ansage: t('cancel'), warnend: true);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: knapp ? 1.2 : 1.6,
      child: Container(
        key: const ValueKey('fern-banner'),
        margin: EdgeInsets.fromLTRB(16, knapp ? 0 : 4, 16, knapp ? 4 : 8),
        padding: EdgeInsetsDirectional.fromSTEB(16, knapp ? 0 : drunter ? 12 : 8, 12, knapp ? 0 : 8),
        decoration: BoxDecoration(
            color: s.errorContainer, borderRadius: BorderRadius.circular(M3Ecke.groesser)),
        child: Row(children: [
          ExcludeSemantics(
              child: M3Zeichen('exclamationmark.triangle.fill', farbe: s.onErrorContainer)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text, style: M3Schrift.titelKlein(s.onErrorContainer)),
                  if (drunter) ...[const SizedBox(height: 4), knopf],
                ]),
          ),
          if (!drunter) ...[const SizedBox(width: 8), knopf],
        ]),
      ),
    );
  }

  /// Fernloeschung und Codewort, jedes in seiner Zeile.
  List<Widget> _m3FernTeile() {
    final an = st.fernloeschung.an, wort = st.fernCodewortGesetzt;
    return [
      settingCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          settingHead(t('n_einst.fernloeschung'), t('wipeSub')),
          const SizedBox(height: 10),
          outlineBtn(
              an && _genugVertraute
                  ? t('wipeOn')
                      .replaceFirst('{k}', '${st.fernloeschung.schwelle}')
                      .replaceFirst('{n}', '${st.fernloeschung.vertraute.length}')
                  : t(an ? 'n_notfall.aendern' : 'wipeSetup'),
              _richteFernloeschungEin,
              padding: const EdgeInsets.all(9)),
          if (an && !_genugVertraute) ...[
            const SizedBox(height: 8),
            _hinweisKasten(t('n_notfall.fernZuWenige')),
          ],
        ]),
      ),
      const SizedBox(height: 3),
      settingCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('wipeCode'), style: _zeilenTitel),
          Text(t(wort ? 'wipeCodeIsSet' : 'wipeCodeNone'),
              key: const ValueKey('codewort-stand'), style: _zeilenText),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            outlineBtn(t(wort ? 'wipeCodeChange' : 'wipeCodeSet'), _richteCodewortEin,
                accent: false, padding: const EdgeInsets.all(9)),
            if (wort)
              M3Knopf(gross(t('wipeCodeRemove')), _entferneCodewort,
                  ansage: t('wipeCodeRemove'), art: M3Art.text),
          ]),
        ]),
      ),
    ];
  }

  /// Wer die Fernloeschung ausloesen darf ([_Notfall._richteFernloeschungEin]).
  Widget _m3FernWahl(
      {required bool an,
      required int schwelle,
      required Set<String> gewaehlt,
      required List<Contact> kandidaten,
      required String? fehler,
      required ValueChanged<bool> beiAn,
      required ValueChanged<int> beiSchwelle,
      required ValueChanged<String> beiWahl,
      required Widget mehr}) {
    final s = _m3!.s;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _hinweisKasten(t('n_notfall.fernGrenze')),
      const SizedBox(height: 16),
      M3Gruppe(zeilen: [
        toggleRow(t('wipeEnable'), '', an, () => beiAn(!an)),
        settingCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('wipeThreshold'), style: _zeilenTitel),
            const SizedBox(height: 10),
            segmented(const ['2', '3', '4'], const ['2', '3', '4'], '$schwelle',
                (v) => beiSchwelle(int.parse(v))),
          ]),
        ),
      ]),
      // DIE MELDUNG ROLLT INS BILD: "Speichern" steht oben, die Kontakte sind womoeglich viele.
      if (fehler != null) ...[
        const SizedBox(height: 8),
        _RolltInsBild(child: _angesagt(_hinweisKasten(fehler))),
      ],
      const SizedBox(height: 20),
      if (kandidaten.isEmpty)
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(t('trustNoContacts'), style: M3Schrift.textMittel(s.onSurfaceVariant)))
      else
        M3Gruppe(zeilen: [
          for (final k in kandidaten)
            Semantics(
              container: true,
              checked: gewaehlt.contains(k.id),
              child: _m3Zeile(
                _m3BildZeile(
                    vorn: ExcludeSemantics(child: _m3Bild(k.id, 40)),
                    titel: kontaktTitel(k.id),
                    unter: st.spitznameVon(k.id) == null ? '' : kurzId(k.id),
                    hinten: M3Haken(an: gewaehlt.contains(k.id))),
                () {
                  AppleHaptik.auswahl();
                  beiWahl(k.id);
                },
                knopf: false,
              ),
            ),
        ]),
      const SizedBox(height: 8),
      mehr,
    ]);
  }

  /// "Alles loeschen?" als Fenster mit seinem Zeichen oben, wie Googles Rueckfragen, nach denen
  /// etwas weg ist.
  Widget _m3PanikFenster(List<Widget> warnungen) {
    final f = _m3!, s = f.s;
    return Container(
      margin: const EdgeInsets.all(24),
      constraints: const BoxConstraints(maxWidth: 440),
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      decoration: BoxDecoration(
          color: s.surfaceContainerHigh, borderRadius: BorderRadius.circular(M3Ecke.sehrGross)),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Der Text rollt, die Knoepfe bleiben stehen.
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ExcludeSemantics(
                  child: Center(child: M3Zeichen('exclamationmark.octagon.fill', kasten: 32, farbe: s.error))),
              const SizedBox(height: 16),
              Semantics(
                container: true,
                header: true,
                child: Text(gross(t('panicTitle')),
                    semanticsLabel: t('panicTitle'),
                    textAlign: TextAlign.center,
                    style: M3Schrift.kopfKlein(s.onSurface)),
              ),
              const SizedBox(height: 16),
              // DIE WARNUNGEN ZUERST: darunter lagen sie bei doppelter Schrift unter dem Rand, und
              // dass die Wallet mitgeht, las niemand.
              for (final w in warnungen) ...[w, const SizedBox(height: 12)],
              Text(t('panicBody'), style: M3Schrift.textMittel(s.onSurfaceVariant)),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        OverflowBar(
          alignment: MainAxisAlignment.end,
          overflowAlignment: OverflowBarAlignment.end,
          spacing: 8,
          children: [
            M3Knopf(gross(t('cancel')), _schliessePanik, ansage: t('cancel'), art: M3Art.text),
            M3Knopf(gross(t('delete')), doWipe, ansage: t('delete'), warnend: true),
          ],
        ),
      ]),
    );
  }

  // ---- Hilfe ----

  /// Eine Frage. Der Pfeil dreht sich, die Antwort faehrt auf: beides nur auf den Tipp hin.
  Widget _m3HilfeFrage(String name, bool offen, VoidCallback umschalten) {
    final s = _m3!.s;
    final dauer = Bewegung.aus(context) ? Duration.zero : M3Feder.raumSchnell.dauer;
    return _m3Zeile(
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child: Text(t('hilfe.$name.frage'),
                  style: offen ? M3Schrift.titelMittel(p.ink) : _zeilenTitel)),
          const SizedBox(width: 12),
          ExcludeSemantics(
            child: AnimatedRotation(
                turns: offen ? .5 : 0,
                duration: dauer,
                curve: M3Feder.wirkung,
                child: M3Zeichen('chevron.down', farbe: s.onSurfaceVariant)),
          ),
        ]),
        AnimatedSize(
          duration: dauer,
          curve: M3Feder.wirkung,
          alignment: Alignment.topCenter,
          child: offen
              ? Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 6),
                  child: Text(_hilfeAntwort(name),
                      key: ValueKey('hilfe-$name-antwort'),
                      style: M3Schrift.textMittel(p.dim).copyWith(height: 1.5)),
                )
              : const SizedBox(width: double.infinity),
        ),
      ]),
      umschalten,
      knopf: false,
    );
  }

  // ---- Verbindungstest ----

  /// EINE ZEILE JE GLIED DER KETTE, wie der Sicherheits-Check im Google-Konto: Haken, Ausrufe-
  /// zeichen oder Strich auf einem Kreis, darunter, was los ist.
  Widget _m3TestSeite(List<Schritt> schritte) {
    final f = _m3!, s = f.s;
    (String, Color, Color) bild(Befund b) => switch (b) {
          Befund.gut => ('checkmark', s.primaryContainer, s.onPrimaryContainer),
          Befund.schlecht => ('exclamationmark.triangle.fill', s.errorContainer, s.onErrorContainer),
          Befund.hinweis => ('info.circle', s.tertiaryContainer, s.onTertiaryContainer),
          Befund.uebersprungen => (
              'minus',
              f.dunkel ? s.surfaceContainerHighest : s.surfaceContainerHigh,
              s.onSurfaceVariant
            ),
        };
    return SingleChildScrollView(
      padding: _seitenRand(EdgeInsets.zero),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: _gruppiert([
        _ausserhalb(Padding(
            padding: const EdgeInsetsDirectional.only(start: 11), child: h2(t('connTest'), size: 20))),
        const SizedBox(height: 14),
        for (final (i, sch) in schritte.indexed) ...[
          if (i > 0) const SizedBox(height: 3),
          settingCard(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              M3Kreis(bild(sch.befund).$1, grund: bild(sch.befund).$2, auf: bild(sch.befund).$3),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 40),
                    child: Row(children: [
                      Expanded(
                        child: M3Worte(t(sch.schluessel),
                            ansage: switch (sch.befund) {
                              Befund.gut => '${t(sch.schluessel)}, OK',
                              Befund.schlecht => '${t(sch.schluessel)}, !',
                              _ => null,
                            },
                            stil: _zeilenTitel),
                      ),
                      // Mit grosser Schrift naehme sie dem Namen den Platz.
                      if (sch.dauer != null && !_grosseSchrift) ...[
                        const SizedBox(width: 12),
                        Text('${sch.dauer!.inMilliseconds} ms', style: M3Schrift.textKlein(p.dim)),
                      ],
                    ]),
                  ),
                  for (final (text, leise) in [
                    if (sch.hinweis != null) (_pruefSatz(sch), true),
                    if (sch.rat != null) (t(sch.rat!), false),
                    if (sch.detail != null) (sch.detail!, true),
                    if (sch.befund == Befund.hinweis && sch.schluessel == 'pruefNahbereich')
                      (t('pruefNahbereichWas'), true),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: SelectableText(text, style: M3Schrift.textMittel(leise ? p.dim : p.ink)),
                    ),
                ]),
              ),
            ]),
          ),
        ],
        if (st.testLaeuft)
          _ausserhalb(Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(children: [
              SizedBox(width: 40, child: Center(child: M3Ladeanzeige(groesse: 32, farbe: s.primary))),
              const SizedBox(width: 16),
              Expanded(child: Text(t('connTestRunning'), style: M3Schrift.textMittel(p.dim))),
            ]),
          )),
        const SizedBox(height: 20),
        _ausserhalb(M3Knopf(
            gross(t(st.testSchritte.isEmpty ? 'connTestStart' : 'connTestAgain')),
            st.testLaeuft ? null : () => st.verbindungPruefen(),
            ansage: t(st.testSchritte.isEmpty ? 'connTestStart' : 'connTestAgain'),
            klein: false,
            breit: true,
            art: st.testSchritte.isEmpty ? M3Art.gefuellt : M3Art.getoent)),
        if (st.testSchritte.isNotEmpty && !st.testLaeuft) ...[
          const SizedBox(height: 8),
          _ausserhalb(Center(child: _KurzAn(
            bau: (an, tun) => M3Knopf(gross(t(an ? 'copied' : 'n_leitung.kopieren')), () async {
              await Clipboard.setData(ClipboardData(text: _pruefErgebnis()));
              tun();
            }, ansage: t(an ? 'copied' : 'n_leitung.kopieren'), art: M3Art.text, zeichen: an ? 'checkmark' : 'doc.on.doc'),
          ))),
        ],
        if (st.letzteTechnischeMeldung case final m?) ...[
          const SizedBox(height: 22),
          label6(t('connLast')),
          settingCard(child: SelectableText(m, style: M3Schrift.textMittel(p.dim))),
        ],
      ])),
    );
  }

  // ---- Hilfe bei Notlagen ----

  /// RUHIG: alle Wege gleich, keiner schreit, nichts bewegt sich.
  Widget _m3Beistand() {
    final s = _m3!.s;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      decoration: BoxDecoration(color: _m3!.karte, borderRadius: BorderRadius.circular(M3Ecke.sehrGross)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        M3Worte(t('notlage.titel'), stil: M3Schrift.titelGross(s.onSurface)),
        const SizedBox(height: 8),
        M3Worte(t('notlage.text'), stil: M3Schrift.textGross(s.onSurfaceVariant)),
        const SizedBox(height: 20),
        for (final (text, ziel) in notlageWege[lang] ?? notlageWege['en']!) ...[
          KeyedSubtree(
            key: ValueKey(ziel),
            child: M3Knopf(gross(t(text)), () => unawaited(_oeffneHilfsweg(ziel)),
                ansage: t(text), art: M3Art.getoent, klein: false, breit: true),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
        Text(t('notlage.gefahr'), style: M3Schrift.textGross(s.onSurface)),
      ]),
    );
  }

  // ---- Blaetter ----

  /// Eine Stufe einer Anleitung ([_Bausteine._schritt]).
  Widget _m3Schritt(int nummer, String titel, String text, List<Widget> knoepfe) {
    final s = _m3!.s;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: s.primaryContainer, shape: BoxShape.circle),
          child: Text('$nummer',
              textScaler: TextScaler.noScaling, style: M3Schrift.wortGross(s.onPrimaryContainer)),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titel, style: M3Schrift.titelMittel(p.ink)),
            Text(text, style: M3Schrift.textMittel(p.dim)),
            if (knoepfe.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: knoepfe),
            ],
          ]),
        ),
      ]),
    );
  }
}
