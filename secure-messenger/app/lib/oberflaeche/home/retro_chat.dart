// retro_chat.dart: das Thema "Retro": die Unterhaltung. Was in einer Blase steht, baut weiter
// nachricht.dart.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _RetroChat on _HomeState {
  /// Das Fenster um die Unterhaltung. IMMER DASSELBE STUECK BAUM ([_unterhaltungsFlaeche]): dreht
  /// jemand das Geraet, bleiben Verlauf, Text und Tastatur.
  Widget _retroChatFenster() => RetroFenster(child: _unterhaltungsFlaeche());

  /// Wie [_Unterhaltung.chatScreen], mit derselben Verteilung, wenn es eng wird ([ChatSeite]).
  Widget _retroChatScreen() {
    final f = _retro!;
    final cid = chat ?? c1;
    final niedrig = _wenigHoehe;
    final leisten = _chatLeisten(cid);
    final raenge = [for (final l in leisten) _leistenRang(l)];
    final zeile = (niedrig ? 8.0 : 14.0) +
        MediaQuery.paddingOf(context).bottom +
        math.max(Masse.eingabeHoehe, _zeilenhoehe(double.infinity));
    return CustomMultiChildLayout(delegate: ChatSeite(), children: [
      LayoutId(
          id: ChatTeil.kopf,
          child: GanzOderGar(child: FocusTraversalGroup(child: _retroChatKopf(cid, niedrig: niedrig)))),
      LayoutId(id: ChatTeil.angeheftet, child: GanzOderGar(child: angeheftetLeiste(cid))),
      LayoutId(
        id: ChatTeil.verlauf,
        child: Padding(
          padding: EdgeInsets.fromLTRB(4, niedrig ? 1 : 4, 4, 0),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: RetroKasten(f, RetroArt.versenkt, color: f.feld),
            child: ClipRect(
                child: verlaufsFlaeche(cid, st.verlaufVon(cid), _chatHinweise(cid),
                    rand: EdgeInsets.fromLTRB(11, 12, 11 + RetroRollen.rand, 8))),
          ),
        ),
      ),
      LayoutId(
        id: ChatTeil.fuss,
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
            nichtMehrDabei(cid)
          else if (st.istBlockiert(cid))
            blockiertZeile(cid)
          else
            _retroSchreibzeile(cid, niedrig: niedrig),
        ]),
      ),
    ]);
  }

  // ---- Kopf ----

  /// Die Titelleiste IST der Kopf: Bild, Name und Stand in Weiss darauf, die Uhr und das i als
  /// kleine Knoepfe.
  Widget _retroChatKopf(String cid, {required bool niedrig}) {
    final f = _retro!;
    final g = st.gruppeZu(cid);
    final notizen = st.istNotizen(cid);
    final tippt = st.tipptGerade(cid);
    final bild = niedrig ? 24.0 : 34.0;
    // MIT NAMEN STEHT DIE KURZ-ID DARUNTER, damit die Adresse sichtbar bleibt. Was nicht mehr
    // danebenpasst, faellt ganz weg ([_M3Chat._m3Unterzeile]).
    final unter = [
      if (tippt)
        gross(t('typing'))
      else ...[
        if (g != null) _mitgliederZahl(g.mitglieder.length),
        if (g == null && !notizen && st.spitznameVon(cid) != null) kurzId(cid),
        ...t(notizen ? 'n_zeit.notizKopf' : 'encDetails').split(' · ').skip(g == null ? 0 : 1).map(gross),
      ],
    ];
    final frist = st.fristFuer(cid);
    final klein = _amRechner ? 28.0 : 32.0;
    return RetroTitelleiste(
      titel: '',
      hoehe: niedrig ? 40 : math.max(_retroLeistenhoehe, 52),
      links: _zweiSpalten ? const SizedBox(width: 8) : _retroZurueck(() => go('chats')),
      mitte: Semantics(
        container: true,
        button: !notizen,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: notizen ? null : () => _zeigeInfos(cid),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: niedrig ? 40 : 48),
            child: Row(children: [
              if (notizen)
                _retroBild('note.text', bild)
              else if (g != null)
                _retroBild('person.2.fill', bild)
              else
                Identicon(cid, bild, avp, 0),
              const SizedBox(width: 9),
              Expanded(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.35,
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(g?.name ?? (notizen ? t('notes') : kontaktTitel(cid)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RetroSchrift.genau(15.5, fett: true, farbe: f.aufTitel, hoehe: 1.2)),
                        if (!niedrig)
                          _m3Unterzeile(unter, RetroSchrift.genau(12.5, farbe: f.aufTitel, hoehe: 1.25)),
                      ]),
                ),
              ),
            ]),
          ),
        ),
      ),
      rechts: [
        if (g == null && !notizen && st.istGeprueft(cid))
          Semantics(
            key: const ValueKey('kopf-geprueft'),
            label: t('schluessel_pruefung.abzeichen'),
            child: Padding(
              padding: const EdgeInsets.only(left: 4, right: 2),
              child: ExcludeSemantics(
                child: Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    color: f.zettel,
                    child: RetroZeichen('checkmark', farbe: f.zettelTinte)),
              ),
            ),
          ),
        if (_fristWaehlbar(cid))
          RetroBildknopf('timer', '${t('selfDestruct')}: ${fristText(frist)}', () => _waehleFrist(cid),
              key: const ValueKey('frist-knopf'),
              groesse: klein,
              kasten: niedrig ? 40 : 48,
              wort: frist == null ? null : fristText(frist)),
        if (!notizen)
          RetroBildknopf(
              'info.circle',
              t(Gruppe.istGruppenId(cid)
                  ? 'barrierefreiheit_semantik.gruppenInfo'
                  : 'barrierefreiheit_semantik.chatInfo'),
              () => _zeigeInfos(cid),
              key: const ValueKey('info-knopf'),
              groesse: klein,
              kasten: niedrig ? 40 : 48)
        else
          const SizedBox(width: 6),
      ],
    );
  }

  // ---- Schreibzeile ----

  Widget _retroSchreibzeile(String cid, {required bool niedrig}) {
    final f = _retro!;
    return Padding(
      key: const ValueKey('eingabezeile'),
      padding: EdgeInsets.fromLTRB(4, niedrig ? 4 : 6, 4, niedrig ? 4 : 5),
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: TextFieldTapRegion(
          child: LayoutBuilder(
            builder: (_, platz) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (nimmtAuf(cid)) ...aufnahmeZeile(cid) else ...[
                RetroBildknopf('plus', t('barrierefreiheit_semantik.mehrAnhaengen'), () => plusMenue(cid),
                    key: const ValueKey('plus-knopf'), groesse: 48),
                const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: Masse.eingabeHoehe),
                    alignment: AlignmentDirectional.centerStart,
                    decoration: RetroKasten(f, RetroArt.versenkt, color: f.feld),
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    child: _schreibFeld(cid),
                  ),
                ),
                const SizedBox(width: 4),
                sendePlatz(cid, mitWort: _sendeWortPasst(platz.maxWidth)),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  /// [_EingabeSenden._sendeFlaeche]. GIBT ES ETWAS ZU SENDEN, bekommt der Knopf den dunklen Umriss
  /// und Farbe.
  Widget _retroSendeFlaeche({required bool bereit, required bool mitWort, required bool fokus}) {
    final f = _retro!;
    return RetroFokus(
      an: fokus,
      innen: 5,
      child: Container(
        width: mitWort ? null : Masse.eingabeHoehe,
        height: Masse.eingabeHoehe,
        alignment: Alignment.center,
        padding: mitWort ? const EdgeInsets.symmetric(horizontal: 18) : null,
        decoration: RetroKasten(f, bereit ? RetroArt.haupt : RetroArt.erhaben, color: f.flaeche),
        child: ExcludeSemantics(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            RetroZeichen('arrow.up',
                key: const ValueKey('sende-pfeil'), groesse: 24, farbe: bereit ? f.akzent : f.blass),
            if (mitWort) ...[
              const SizedBox(width: 8),
              Text(gross(t('send')),
                  style: RetroSchrift.genau(15, fett: bereit, farbe: f.tinte, hoehe: 1.2)),
            ],
          ]),
        ),
      ),
    );
  }

  /// Das Mikrofon an derselben Stelle. Mit derselben Frist gegen den zweiten Tipp ([_NichtSofort]).
  Widget _retroMikro(String cid) {
    final f = _retro!;
    void tun() => unawaited(_starteAufnahme(cid));
    return FocusableActionDetector(
      actions: _aktivierung(tun),
      mouseCursor: SystemMouseCursors.click,
      child: Builder(
        builder: (ctx) => RetroFokus(
          an: Focus.of(ctx).hasPrimaryFocus &&
              FocusManager.instance.highlightMode == FocusHighlightMode.traditional,
          innen: 5,
          child: _NichtSofort(
            onTap: tun,
            child: Container(
              key: const ValueKey('mikro-bereit'),
              width: Masse.eingabeHoehe,
              height: Masse.eingabeHoehe,
              alignment: Alignment.center,
              decoration: RetroKasten(f, RetroArt.erhaben, color: f.flaeche),
              child: const RetroZeichen('mic', groesse: 32),
            ),
          ),
        ),
      ),
    );
  }

  // ---- Blasen ----

  /// Eine Karte mit einem Punkt Umriss und heller Kante oben. Die eigenen sind farbig.
  BoxDecoration _retroBlase(bool eigen) {
    final f = _retro!;
    return RetroKasten(f, RetroArt.zettel, color: eigen ? f.eigen : f.fremd);
  }

  double get _retroBlasenbreite {
    final mq = MediaQuery.sizeOf(context);
    final breit = _zweiSpalten ? mq.width - _RetroRahmen._retroListenbreite - 60 : mq.width - 36;
    return (breit * .84).clamp(200.0, 480.0);
  }

  /// Ein Knopf mit einer Reaktion darauf.
  BoxDecoration _retroReaktionstaste({required bool an, required bool fokus}) => RetroKasten(
      _retroFest, an ? RetroArt.versenkt : fokus ? RetroArt.haupt : RetroArt.erhaben,
      color: an ? _retroFest.flaecheHell : _retroFest.flaeche);

  BoxDecoration _retroReaktion(bool meine) =>
      RetroKasten(_retro!, RetroArt.zettel, color: meine ? _retro!.eigen : _retro!.flaecheHell);
}
