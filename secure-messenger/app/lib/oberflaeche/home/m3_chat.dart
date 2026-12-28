// m3_chat.dart — das Thema "Material": die Unterhaltung. Was in einer Blase steht, baut weiter
// nachricht.dart.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _M3Chat on _HomeState {
  /// Wie [_Unterhaltung.chatScreen], mit derselben Verteilung, wenn es eng wird ([ChatSeite]).
  /// Verlauf und Schreibzeile liegen auf der grossen Flaeche, der Kopf auf dem Grund.
  Widget _m3ChatScreen() {
    final f = _m3!;
    final cid = chat ?? c1;
    final niedrig = _wenigHoehe;
    final leisten = _mitPalette(f.palAufBlatt, () => _chatLeisten(cid));
    final raenge = [for (final l in leisten) _leistenRang(l)];
    final unten = _zweiSpalten ? 0.0 : _m3Unten;
    final zeile = (niedrig ? 8.0 : 16.0) + unten + math.max(48.0, 24 + _zeilenhoehe(1.8));
    const oben = Radius.circular(M3Ecke.sehrGross);
    final ecke = _zweiSpalten ? oben : Radius.zero;
    return CustomMultiChildLayout(delegate: ChatSeite(), children: [
      LayoutId(
          id: ChatTeil.kopf,
          child: GanzOderGar(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            _m3ChatKopf(cid, niedrig: niedrig),
            if (st.fernloeschung.faellig != null && !_zweiSpalten) fernBanner(),
          ]))),
      LayoutId(id: ChatTeil.angeheftet, child: GanzOderGar(child: _m3Angeheftet(cid))),
      LayoutId(
        id: ChatTeil.verlauf,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: oben),
          child: ColoredBox(
            color: f.blatt,
            child: _mitPalette(
                f.palAufBlatt,
                () => verlaufsFlaeche(cid, st.verlaufVon(cid), _chatHinweise(cid),
                    rand: const EdgeInsets.fromLTRB(16, 20, 16, 12), knopf: _m3NachUnten)),
          ),
        ),
      ),
      LayoutId(
        id: ChatTeil.fuss,
        child: DecoratedBox(
          decoration: BoxDecoration(
              color: f.blatt, borderRadius: BorderRadius.vertical(bottom: ecke)),
          child: LeistenSaeule(zeile: zeile, rang: raenge, children: [
            for (final (i, leiste) in leisten.indexed)
              KeyedSubtree(
                  key: ValueKey(('leiste', leiste.key ?? i)),
                  child: niedrig && leiste.key == const ValueKey('geplant')
                      ? const SizedBox.shrink()
                      : raenge[i] <= 0 && leiste is! SizedBox
                          ? SingleChildScrollView(primary: false, child: leiste)
                          : GanzOderGar(child: leiste)),
            if (Gruppe.istGruppenId(cid) && !(st.gruppeZu(cid)?.aktiv ?? false))
              Padding(padding: EdgeInsets.only(bottom: unten), child: nichtMehrDabei(cid))
            else if (st.istBlockiert(cid))
              Padding(padding: EdgeInsets.only(bottom: unten), child: blockiertZeile(cid))
            else
              _m3Schreibzeile(cid, niedrig: niedrig, unten: unten),
          ]),
        ),
      ),
    ]);
  }

  // ---- Kopf ----

  Widget _m3ChatKopf(String cid, {required bool niedrig}) {
    final s = _m3!.s;
    final g = st.gruppeZu(cid);
    final notizen = st.istNotizen(cid);
    final tippt = st.tipptGerade(cid);
    final bild = niedrig ? 32.0 : 40.0;
    final unter = tippt
        ? [gross(t('typing'))]
        : [
            if (g != null) ...[
              _mitgliederZahl(g.mitglieder.length),
              t('encDetails').split(' · ').last,
            ] else ...[
              if (!notizen && st.spitznameVon(cid) != null) kurzId(cid),
              t(notizen ? 'n_zeit.notizKopf' : 'encDetails').split(' · ').first,
            ],
          ];
    final frist = st.fristFuer(cid);
    return Padding(
      padding: EdgeInsets.only(top: MediaQuery.viewPaddingOf(context).top),
      child: SizedBox(
        height: niedrig ? 48 : _M3Rahmen._m3KopfHoehe,
        child: Row(children: [
          const SizedBox(width: 4),
          if (!_zweiSpalten) _m3Zurueck(() => go('chats')),
          Expanded(
            child: Semantics(
              container: true,
              button: !notizen,
              child: M3Flaeche(
                onTap: notizen ? null : () => _zeigeInfos(cid),
                rund: BorderRadius.circular(M3Ecke.gross),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(children: [
                    g != null ? _m3Zeichenbild(_m3GruppenZeichen(g), g.id.hashCode, bild) : _m3Bild(cid, bild),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _m3ImKopf(Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Flexible(
                              child: Text(g?.name ?? (notizen ? t('notes') : kontaktTitel(cid)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: M3Schrift.titelMittel(s.onSurface).copyWith(fontSize: 18, height: 24 / 18)),
                            ),
                            if (g == null && !notizen && st.istGeprueft(cid)) ...[
                              const SizedBox(width: 4),
                              Semantics(
                                key: const ValueKey('kopf-geprueft'),
                                label: t('schluessel_pruefung.abzeichen'),
                                child: M3Zeichen('checkmark.seal.fill', kasten: 18, farbe: s.primary),
                              ),
                            ],
                          ]),
                          if (!niedrig)
                            _m3Unterzeile(unter, M3Schrift.textKlein(tippt ? s.primary : s.onSurfaceVariant)),
                        ],
                      )),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          if (_fristWaehlbar(cid)) _m3FristKnopf(cid, frist),
          if (!notizen)
            M3Symbolknopf(
                'info.circle',
                t(Gruppe.istGruppenId(cid)
                    ? 'barrierefreiheit_semantik.gruppenInfo'
                    : 'barrierefreiheit_semantik.chatInfo'),
                () => _zeigeInfos(cid),
                key: const ValueKey('info-knopf')),
          const SizedBox(width: 4),
        ]),
      ),
    );
  }

  /// GANZ ODER GAR NICHT: "BITD…2L-X · Verschlüs…" sagt weniger als die ID allein. Was nicht mehr
  /// danebenpasst, rutscht in eine zweite Reihe, und die ist nicht zu sehen.
  Widget _m3Unterzeile(List<String> teile, TextStyle stil) => Builder(
        builder: (ctx) => ClipRect(
          child: SizedBox(
            height: MediaQuery.textScalerOf(ctx).scale(stil.fontSize!) * stil.height!,
            child: Wrap(runSpacing: 4, children: [
              for (final (i, text) in teile.indexed)
                Text(i == 0 ? text : ' · $text', maxLines: 1, overflow: TextOverflow.ellipsis, style: stil),
            ]),
          ),
        ),
      );

  static String _m3GruppenZeichen(Gruppe g) =>
      g.mitglieder.length > 2 ? 'person.3.fill' : 'person.2.fill';

  /// Die Uhr. GILT EINE FRIST, steht sie daneben, auf getoentem Grund.
  Widget _m3FristKnopf(String cid, Duration? frist) {
    final s = _m3!.s;
    final name = '${t('selfDestruct')}: ${fristText(frist)}';
    if (frist == null) {
      return M3Symbolknopf('timer', name, () => _waehleFrist(cid), key: const ValueKey('frist-knopf'));
    }
    return Semantics(
      container: true,
      button: true,
      label: name,
      child: SizedBox(
        height: 48,
        child: Center(
          child: M3Flaeche(
            key: const ValueKey('frist-knopf'),
            onTap: () => _waehleFrist(cid),
            farbe: s.secondaryContainer,
            auf: s.onSecondaryContainer,
            rund: BorderRadius.circular(16),
            rundGedrueckt: BorderRadius.circular(M3Ecke.klein),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
              child: ExcludeSemantics(
                child: _m3ImKopf(Row(mainAxisSize: MainAxisSize.min, children: [
                  M3Zeichen('timer', kasten: 18, farbe: s.onSecondaryContainer),
                  const SizedBox(width: 4),
                  Text(fristText(frist), style: M3Schrift.wortMittel(s.onSecondaryContainer)),
                ])),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _m3Angeheftet(String cid) {
    final liste = st.angeheftete(cid);
    if (liste.isEmpty) return const SizedBox.shrink();
    final s = _m3!.s;
    final i = _angeheftetStelle % liste.length;
    void weiter() {
      setState(() => _angeheftetStelle++);
      unawaited(st.oeffneChatBeiNachricht(cid, liste[i].id));
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Semantics(
        button: true,
        container: true,
        label: t('pinnedTitle'),
        child: M3Flaeche(
          key: const ValueKey('angeheftet-leiste'),
          onTap: weiter,
          farbe: s.surfaceContainerHighest,
          rund: BorderRadius.circular(M3Ecke.gross),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(children: [
                M3Zeichen('pin.fill', kasten: 18, farbe: s.primary),
                const SizedBox(width: 12),
                Expanded(
                    child: EmojiText(auszug(liste[i]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: M3Schrift.textMittel(s.onSurface))),
                if (liste.length > 1) ...[
                  const SizedBox(width: 8),
                  Text('${i + 1}/${liste.length}', style: M3Schrift.wortMittel(s.onSurfaceVariant)),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // ---- Schreibzeile ----

  Widget _m3Schreibzeile(String cid, {required bool niedrig, required double unten}) {
    final f = _m3!, s = f.s;
    return Padding(
      key: const ValueKey('eingabezeile'),
      padding: EdgeInsets.fromLTRB(8, niedrig ? 4 : 8, 8, (niedrig ? 4 : 8) + unten),
      child: TextFieldTapRegion(
        child: _mitPalette(
          f.palAufBlatt,
          () => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (nimmtAuf(cid)) ..._m3Aufnahme(cid) else ...[
              Builder(
                builder: (ctx) => M3Symbolknopf('plus', t('barrierefreiheit_semantik.mehrAnhaengen'), () {
                  final knopf = ctx.findRenderObject()! as RenderBox;
                  plusMenue(cid, ueber: knopf.localToGlobal(Offset.zero));
                },
                    key: const ValueKey('plus-knopf'),
                    groesse: 48,
                    farbe: s.onSurfaceVariant,
                    grund: f.dunkel ? s.surfaceContainerHighest : s.surfaceContainerHigh),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: AlignmentDirectional.centerStart,
                  decoration: BoxDecoration(
                      color: f.dunkel ? s.surfaceContainerHighest : s.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(24)),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  // Die Schreibzeile waechst begrenzt mit: sonst sieht man nur drei Woerter.
                  child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.8, child: _schreibFeld(cid)),
                ),
              ),
              const SizedBox(width: 6),
              _m3SendePlatz(cid),
            ],
          ]),
        ),
      ),
    );
  }

  /// Aufnahme oder Senden, ein Platz fuer beides, mit denselben Regeln wie [sendePlatz].
  Widget _m3SendePlatz(String cid) => ValueListenableBuilder<TextEditingValue>(
        valueListenable: draftCtl,
        builder: (context, wert, _) {
          final f = _m3!, s = f.s;
          final leer = wert.text.trim().isEmpty;
          final bilder = _bearbeitungsZiel == null && _teilen.vorbereitetFuer(cid).isNotEmpty;
          if (leer && !bilder && st.spracheMoeglich && _bearbeitungsZiel == null) {
            return _m3ErstBeimLoslassen('mic', t('voice'), () {
              // VOR DER AUFNAHME: danach hoerte man den Stoss darin.
              AppleHaptik.stoss();
              unawaited(_starteAufnahme(cid));
            }, key: const ValueKey('mikro-bereit'), flaeche: M3KnopfFlaeche.getoent);
          }
          final bereit = !leer || bilder;
          return Tooltip(
            message: t(_imFenster ? 'chat_bedienung.planen_pc' : 'chat_bedienung.planen_halten'),
            triggerMode: TooltipTriggerMode.manual,
            waitDuration: const Duration(milliseconds: 600),
            child: OhneBrowserMenue(
              child: Builder(
                builder: (innen) => M3Symbolknopf(
                  _bearbeitungsZiel == null ? 'arrow.up' : 'checkmark',
                  t('send'),
                  () {
                    if (bereit) AppleHaptik.stoss();
                    _sendenGedrueckt(innen);
                  },
                  key: const ValueKey('senden-knopf'),
                  onLongPress: () {
                    AppleHaptik.gehalten();
                    unawaited(_planeSenden());
                  },
                  onSecondaryTapUp: (_) => unawaited(_planeSenden()),
                  groesse: 48,
                  // OHNE TEXT BLASS: man sieht der Zeile an, ob es etwas zu senden gibt.
                  grund: bereit ? s.primary : (f.dunkel ? s.surfaceContainerHighest : s.surfaceContainerHigh),
                  farbe: bereit ? s.onPrimary : s.onSurfaceVariant,
                ),
              ),
            ),
          );
        },
      );

  Widget _m3ErstBeimLoslassen(String zeichen, String name, VoidCallback tun,
          {required Key key, required M3KnopfFlaeche flaeche}) =>
      Semantics(
        container: true,
        button: true,
        label: name,
        onTap: tun,
        excludeSemantics: true,
        child: _NichtSofort(
          key: key,
          onTap: tun,
          child: IgnorePointer(child: M3Symbolknopf(zeichen, name, tun, groesse: 48, flaeche: flaeche)),
        ),
      );

  /// Die Schreibzeile, solange aufgenommen wird.
  List<Widget> _m3Aufnahme(String cid) {
    final f = _m3!, s = f.s;
    return [
      M3Symbolknopf('trash', t('voiceDiscard'), _verwirfAufnahme,
          key: const ValueKey('aufnahme-verwerfen'), groesse: 48),
      const SizedBox(width: 6),
      Expanded(
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsetsDirectional.only(start: 18, end: 4),
          decoration: BoxDecoration(color: s.errorContainer, borderRadius: BorderRadius.circular(24)),
          child: Row(children: [
            AtmenderPunkt(farbe: s.onErrorContainer, aktiv: true, groesse: 10),
            const SizedBox(width: 12),
            Expanded(
              child: Text(_aufnahmeDauer(),
                  semanticsLabel: '${t('n_anhang.nimmtAuf')} ${_aufnahmeDauer()}',
                  style: M3Schrift.textGross(s.onErrorContainer)
                      .copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
            ),
            Semantics(
              container: true,
              button: true,
              toggled: _spracheEinmal,
              enabled: true,
              label: t('onceToggle'),
              child: M3Flaeche(
                key: const ValueKey('sprache-einmal'),
                onTap: () => setState(() => _spracheEinmal = !_spracheEinmal),
                farbe: _spracheEinmal ? s.onErrorContainer : null,
                auf: _spracheEinmal ? s.errorContainer : s.onErrorContainer,
                rand: _spracheEinmal ? null : BorderSide(color: s.onErrorContainer),
                rund: BorderRadius.circular(20),
                child: SizedBox(
                  width: 48,
                  height: 40,
                  child: Center(
                      child: ExcludeSemantics(
                          child: Text('1×',
                              style: M3Schrift.wortGross(
                                  _spracheEinmal ? s.errorContainer : s.onErrorContainer)))),
                ),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(width: 6),
      _m3ErstBeimLoslassen('arrow.up', t('voiceSend'), () => _schickeAufnahme(cid),
          key: const ValueKey('mikro-laeuft'), flaeche: M3KnopfFlaeche.gefuellt),
    ];
  }

  // ---- Blasen ----

  double get _m3Blasenbreite {
    final breit = _zweiSpalten
        ? _m3Seitenbreite - _M3Rahmen._m3Listenbreite - 24
        : _m3Seitenbreite;
    return ((breit - 32) * .82).clamp(200.0, 520.0);
  }

  Widget _m3Blase(String cid, Message m, int i, String zeit) {
    final f = _m3!, s = f.s;
    final me = m.isMine;
    final alle = st.verlaufVon(cid);
    final davor = i > 0 && i <= alle.length ? alle[i - 1] : null;
    final danach = i + 1 < alle.length ? alle[i + 1] : null;
    final letzte = !_einZug(m, danach), erste = !_einZug(davor, m);
    final nichtDa = _nichtDa(cid, m);
    final gruppe = Gruppe.istGruppenId(cid);
    final reaktionen = st.reaktionenZu(cid, m.id);
    final bezug = st.bezugVon(m);
    final a = m.kind == MessageKind.anhang && !m.widerrufen ? st.anhangZu(cid, m.id) : null;
    // EIN FOTO STEHT FUER SICH, ohne Blase darum.
    final foto = a != null &&
        !a.einmal &&
        m.antwortAuf == null &&
        a.zustand == AnhangZustand.da &&
        a.pfad != null &&
        istBildName(a.name) &&
        a.groesse <= AppState.vorschauGrenze &&
        m.status != MessageStatus.sending;
    // EIN ZUG RUECKT ZUSAMMEN: auf der eigenen Seite kleine Ecken, wo die naechste Blase anliegt.
    const rund = Radius.circular(M3Ecke.groesser), eng = Radius.circular(M3Ecke.sehrKlein);
    final oben = erste ? rund : eng, unten = letzte ? rund : eng;
    final rechts = me == (Directionality.of(context) == TextDirection.ltr);
    final ecken = BorderRadius.only(
        topLeft: rechts ? rund : oben,
        bottomLeft: rechts ? rund : unten,
        topRight: rechts ? oben : rund,
        bottomRight: rechts ? unten : rund);
    final fest = const {MessageKind.umfrage, MessageKind.zahlung, MessageKind.zahlungsbeleg}
            .contains(m.kind) &&
        !m.widerrufen;
    final Widget inhalt = foto
        ? _m3Foto(cid, m, a, ecken)
        : _mitPalette(me ? f.palInBlase : f.palInFremd, () {
            final spalte = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: m.antwortAuf != null ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
              children: [
                ..._blasenInhalt(cid, m, bezug),
                if (nichtDa) ..._blasenNichtDa(cid, m),
              ],
            );
            return DecoratedBox(
              decoration: BoxDecoration(color: me ? f.blase : f.fremd, borderRadius: ecken),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: fest
                    ? SizedBox(width: math.min(300, _m3Blasenbreite - 32), child: spalte)
                    : m.antwortAuf != null && !m.widerrufen
                        ? IntrinsicWidth(child: spalte)
                        : spalte,
              ),
            );
          });
    // DIE ZEIT STEHT UNTER DEM ZUG. Was eine einzelne betrifft (bearbeitet, Stern, Restzeit, noch
    // nicht hinaus), steht immer da.
    final eigenes = m.sternAm != null || m.bearbeitet || m.verfaelltAm != null || m.ueberNaehe ||
        nichtDa || AppState.nochGeplant(m) || (me && m.status == MessageStatus.sending);
    final fuss = (letzte || eigenes) && !_istGescheitert(m);
    final blase = WischZumAntworten(
      onAntworten: !m.widerrufen && _kannSchreiben(cid) ? () => _antworteAuf(m) : null,
      pfeilFarbe: s.primary,
      beiSchwelle: AppleHaptik.stoss,
      child: NachrichtFokus(
        an: _imFenster,
        farbe: s.secondary,
        rundung: M3Ecke.groesser,
        onMenue: (stelle) => nachrichtMenue(cid, m, stelle: stelle),
        child: OhneBrowserMenue(
          child: GestureDetector(
            excludeFromSemantics: true,
            onLongPressStart: (d) {
              AppleHaptik.gehalten();
              nachrichtMenue(cid, m, stelle: d.globalPosition);
            },
            onSecondaryTapUp: (d) => nachrichtMenue(cid, m, stelle: d.globalPosition),
            child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: _m3Blasenbreite), child: inhalt),
          ),
        ),
      ),
    );
    final mitBild = gruppe && !me;
    return Padding(
      // Mit einer Reaktion ist alles darunter um acht Punkt hochgerueckt.
      padding: EdgeInsets.only(bottom: (letzte ? 12 : fuss ? 6 : 2) - (reaktionen.isEmpty ? 0 : 2)),
      child: Column(crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        if (mitBild && erste)
          Padding(
              padding: const EdgeInsetsDirectional.only(start: 56, bottom: 4),
              // Der Name steht ueber der Blase und gehoert trotzdem zu ihr.
              child: GestureDetector(
                  excludeFromSemantics: true,
                  onLongPressStart: (d) {
                    AppleHaptik.gehalten();
                    nachrichtMenue(cid, m, stelle: d.globalPosition);
                  },
                  child: _mitgliedName(m))),
        ZeileMitMenueknopf(
          rechts: me,
          knopf: _menueknopf(cid, m),
          blase: _alsNachricht(cid, m, Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (mitBild)
                SizedBox(
                    width: 40,
                    child: letzte
                        ? Align(
                            alignment: AlignmentDirectional.bottomStart,
                            heightFactor: 1,
                            child: _m3Bild(m.senderId, 32))
                        : null),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    blase,
                    // UEBER DEN RAND DER BLASE GESCHOBEN, wie in Googles Nachrichten.
                    if (reaktionen.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Transform.translate(
                            offset: const Offset(0, -8), child: reaktionsLeiste(cid, m, reaktionen)),
                      ),
                    if (fuss)
                      Transform.translate(
                        offset: Offset(0, reaktionen.isEmpty ? 0 : -6),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(6, reaktionen.isEmpty ? 4 : 0, 6, 0),
                          child: _mitPalette(
                              f.palAufBlatt, () => _blasenFuss(cid, m, zeit, nichtDa: nichtDa)),
                        ),
                      )
                    else
                      // Vorgelesen wird die Zeit an jeder.
                      Semantics(
                          label: [zeit, if (me) _hakenAnsage(m, nichtDa: nichtDa)].join(', '),
                          child: const SizedBox.shrink()),
                  ],
                ),
              ),
            ],
          )),
        ),
        if (_istGescheitert(m)) _gescheitertZeile(cid, m),
      ]),
    );
  }

  Widget _m3Foto(String cid, Message m, AnhangEintrag a, BorderRadius ecken) {
    final f = _m3!;
    final breit = math.min(300.0, _m3Blasenbreite), hoch = breit * .72;
    return FutureBuilder<Uint8List?>(
      future: st.anhangVorschau(cid, a),
      builder: (_, sn) {
        Widget geht() => Padding(
            padding: const EdgeInsets.all(16),
            child: Text(t('imageUnreadable'),
                textAlign: TextAlign.center, style: M3Schrift.textMittel(f.s.onSurfaceVariant)));
        final fertig = sn.connectionState == flutter.ConnectionState.done;
        final b = sn.data;
        return _knopfAnsage(t('barrierefreiheit_semantik.bildOeffnen'), true, GestureDetector(
          key: ValueKey('bild-${m.id}'),
          onTap: () => zeigeBild(cid, a),
          child: ClipRRect(
            borderRadius: ecken,
            child: Container(
              width: breit,
              height: hoch,
              color: f.fremd,
              alignment: Alignment.center,
              child: !fertig
                  ? null
                  : b == null
                      ? geht()
                      : Image(
                          image: ResizeImage(GeprueftesSpeicherbild(b), width: 900),
                          width: breit, height: hoch, fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => geht()),
            ),
          ),
        ));
      },
    );
  }

  /// "Nach unten", mit der Zahl der neuen Nachrichten.
  Widget _m3NachUnten(int neue, VoidCallback tun) {
    final s = _m3!.s;
    final auf = neue == 0 ? s.primary : s.onPrimary;
    return Semantics(
      container: true,
      button: true,
      liveRegion: neue > 0,
      label: neue == 0
          ? t('n_verlauf.nachUnten')
          : t(neue == 1 ? 'n_verlauf.nachUntenEine' : 'n_verlauf.nachUntenNeue').replaceFirst('{n}', '$neue'),
      child: M3Treffer(
        key: const ValueKey('nach-unten'),
        child: M3Flaeche(
          onTap: tun,
          farbe: neue == 0 ? s.surfaceContainerHigh : s.primary,
          auf: auf,
          hoehe: 3,
          rund: BorderRadius.circular(20),
          rundGedrueckt: BorderRadius.circular(M3Ecke.klein),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: neue == 0 ? 8 : 14),
              child: ExcludeSemantics(
                child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (neue > 0) ...[
                    Text(neue > 99 ? '99+' : '$neue',
                        key: const ValueKey('nach-unten-zahl'), style: M3Schrift.wortGross(auf)),
                    const SizedBox(width: 6),
                  ],
                  M3Zeichen('chevron.down', kasten: neue == 0 ? 24 : 20, farbe: auf),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
