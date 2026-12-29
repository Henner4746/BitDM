// m3_liste.dart — das Thema "Material": die Chatliste. WAS darin steht, entscheidet weiter
// chatliste.dart ([_Chatliste._listenInhalt]); hier steht nur, wie es aussieht.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _M3Liste on _HomeState {
  /// Titel mit dem Stand der Verbindung darunter, und das Suchfeld. Beides bleibt stehen, waehrend
  /// die Liste rollt.
  Widget _m3ListenKopf() {
    final titel = _zeigeArchiv ? t('archived') : t('chats');
    return Padding(
      padding: EdgeInsets.only(top: MediaQuery.viewPaddingOf(context).top),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _M3Rahmen._m3KopfHoehe),
          child: Row(children: [
            if (_zeigeArchiv) ...[
              const SizedBox(width: 4),
              _m3Zurueck(() => setState(() => _zeigeArchiv = false)),
              const SizedBox(width: 4),
            ] else
              const SizedBox(width: 20),
            Expanded(
              child: _m3ImKopf(Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    container: true,
                    header: true,
                    child: Text(gross(titel),
                        semanticsLabel: titel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _m3KopfTitel),
                  ),
                  if (!_zeigeArchiv) _m3Verbindung(),
                ],
              )),
            ),
            const SizedBox(width: 16),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: _m3Suchfeld()),
      ]),
    );
  }

  /// Der Verbindungsstand unter dem Titel, antippbar wie in jedem Thema.
  Widget _m3Verbindung() => Semantics(
        container: true,
        button: true,
        enabled: true,
        child: M3Flaeche(
          key: const ValueKey('verbindungsstand'),
          onTap: _verbindungsBlatt,
          rund: BorderRadius.circular(M3Ecke.klein),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 10, top: 1, bottom: 5),
            child: verbindungsPunkt(),
          ),
        ),
      );

  Widget _m3Suchfeld() {
    final f = _m3!, s = f.s;
    return M3Suchkapsel(
      farbe: f.dunkel ? s.surfaceContainerHigh : s.surfaceBright,
      kind: Feldname(
          t('search'),
          TextField(
            autofillHints: ausfuellen,
            key: const ValueKey('suchfeld'),
            focusNode: _suchFokus,
            controller: suchCtl,
            enableIMEPersonalizedLearning: false,
            textInputAction: TextInputAction.search,
            onChanged: st.suche,
            style: M3Schrift.textGross(s.onSurface),
            decoration: InputDecoration.collapsed(
                hintText: t('search'), hintMaxLines: 1, hintStyle: M3Schrift.textGross(s.onSurfaceVariant)),
          )),
      hinten: st.suchText.isEmpty
          ? null
          : M3Symbolknopf('xmark', t('n_liste.sucheLeeren'), _sucheLeeren,
              key: const ValueKey('suche-leeren')),
    );
  }

  /// Alle, Ungelesen, Gruppen und der Stern.
  Widget _m3Filter() {
    void waehle(String s) {
      setState(() => _filter = s);
      if (s == 'stern') unawaited(st.ladeSterne());
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
      // UMBRECHEN STATT SCHIEBEN, wie in jedem Thema: hinter dem Rand sucht niemand.
      child: Wrap(spacing: 8, runSpacing: _grosseSchrift ? 6 : 0, crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (final (id, name) in [
          ('alle', t('filterAll')),
          ('ungelesen', t('filterUnread')),
          ('gruppen', t('filterGroups')),
        ])
          M3Chip(gross(name), ansage: name, key: ValueKey('filter-$id'), an: _filter == id, onTap: () => waehle(id)),
        M3Chip('',
            key: const ValueKey('filter-stern'),
            zeichen: _filter == 'stern' ? 'star.fill' : 'star',
            ansage: t('filterStarred'),
            an: _filter == 'stern',
            onTap: () => waehle('stern')),
      ]),
    );
  }

  /// Die Liste auf ihrer Flaeche. Filter rollen mit, der grosse Knopf schwebt darueber.
  Widget _m3Chatliste() {
    final f = _m3!;
    // NEBEN DER KARTE "ERSTE SCHRITTE" NICHT: sie hat denselben Knopf, und dieser lag darauf.
    final knopf = !_m3MitSchiene &&
        !_zeigeArchiv &&
        !_sucht &&
        _m3Tastatur == 0 &&
        st.meineAdresse.isNotEmpty &&
        (!_nochNiemand || _wirksamerFilter == 'stern');
    final kinder = _mitPalette(
        f.palAufBlatt,
        () => _sucht
            ? _suchKinder()
            : _wirksamerFilter == 'stern'
                ? _sternKinder()
                : _listenInhalt());
    final ecke = const Radius.circular(M3Ecke.sehrGross);
    return DecoratedBox(
      decoration: BoxDecoration(
          color: f.blatt,
          borderRadius: _zweiSpalten ? BorderRadius.all(ecke) : BorderRadius.vertical(top: ecke)),
      child: Stack(children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: _zweiSpalten ? BorderRadius.all(ecke) : BorderRadius.vertical(top: ecke),
            child: ListView(
              key: const PageStorageKey('m3-chatliste'),
              controller: _handLauf,
              padding: EdgeInsets.only(top: 8, bottom: knopf ? 96 : 16),
              children: [
                if (!_sucht && !_zeigeArchiv) ...[_m3Filter(), const SizedBox(height: 4)],
                ...kinder,
              ],
            ),
          ),
        ),
        if (knopf)
          PositionedDirectional(
            end: 16,
            bottom: 16,
            child: ValueListenableBuilder<double>(
              valueListenable: _m3Lauf('chats'),
              builder: (_, weit, _) => M3Schwebeknopf('plus', gross(t('addContact')), _zumHinzufuegen,
                  ansage: t('addContact'),
                  // Beim Lesen der Liste nur noch das Zeichen; mit grosser Schrift gleich. UND WENN
                  // JEMAND ANFRAGT: sonst laege er auf einem kleinen Schirm auf "Annehmen".
                  schmal: weit > 48 ||
                      st.offeneAnfragen.isNotEmpty || MediaQuery.textScalerOf(context).scale(14) > 19),
            ),
          ),
      ]),
    );
  }

  /// Eine Zeile (ListTokens): 72 hoch, das Bild 48, Name und Vorschau, rechts Zeit und Marken. Neu
  /// ist kraeftig, mit der Zahl in der Akzentfarbe.
  Widget _m3ChatZeile({
    required String id,
    required String ansage,
    required Widget bild,
    required String titel,
    required bool titelIstId,
    required String vorschau,
    required String zeit,
    required int zahl,
    required bool angeheftet,
    required bool stumm,
    required bool blass,
    Widget? rechts,
    required VoidCallback onTap,
    void Function(Offset? stelle)? menue,
    Key? key,
  }) {
    final s = _m3!.s;
    final da = _offenDaneben(id), neu = zahl > 0;
    final auf = da ? s.onSecondaryContainer : blass ? s.onSurfaceVariant : s.onSurface;
    final leise = da ? s.onSecondaryContainer : s.onSurfaceVariant;
    return Semantics(
      container: true,
      button: true,
      selected: da ? true : null,
      label: ansage,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: OhneBrowserMenue(
          child: M3Flaeche(
            key: key,
            onTap: onTap,
            onHalten: menue,
            onSecondaryTapUp: menue == null ? null : (d) => menue(d.globalPosition),
            farbe: da ? s.secondaryContainer : null,
            auf: auf,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 72),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: ExcludeSemantics(
                  child: Row(children: [
                    SizedBox.square(dimension: 48, child: FittedBox(child: bild)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(titel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: M3Schrift.textGross(auf).copyWith(
                                    letterSpacing: titelIstId ? .6 : .15,
                                    fontWeight: neu ? FontWeight.w700 : FontWeight.w500)),
                            EmojiText(vorschau,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: M3Schrift.textMittel(neu && !da ? s.onSurface : leise)
                                    .copyWith(fontWeight: neu ? FontWeight.w500 : FontWeight.w400)),
                          ]),
                    ),
                    const SizedBox(width: 12),
                    Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 150),
                            child: Text(zeit,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: M3Schrift.textKlein(neu && !da ? s.primary : leise)
                                    .copyWith(fontWeight: neu ? FontWeight.w700 : FontWeight.w400)),
                          ),
                          const SizedBox(height: 4),
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            for (final (an, z) in [(angeheftet, 'pin.fill'), (stumm, 'bell.slash.fill')])
                              if (an)
                                Padding(
                                    padding: const EdgeInsetsDirectional.only(start: 6),
                                    child: M3Zeichen(z, kasten: 16, farbe: leise)),
                            if (neu)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(start: 6),
                                child: _m3Zahl(zahl),
                              ),
                            ?rechts,
                            // Haelt die Hoehe: sonst ruckte die Zeile mit jeder neuen Nachricht.
                            const SizedBox(height: 20),
                          ]),
                        ]),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _m3Zahl(int zahl) => M3Marke(zahl,
      key: const ValueKey('ungelesen-zahl'), hoch: 20, farbe: _m3!.s.primary, auf: _m3!.s.onPrimary);

  /// Eine Zeile ohne Gegenueber: "Neue Gruppe", "Notizen", "Archiv".
  Widget _m3ListenZeile(String zeichen, String text, VoidCallback onTap, {Key? key, int zahl = 0}) {
    final s = _m3!.s;
    return Semantics(
      container: true,
      button: true,
      label: zahl > 0 ? '$text, ${_ungelesenAnsage(zahl)}' : text,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: M3Flaeche(
          key: key,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: ExcludeSemantics(
                child: Row(children: [
                  SizedBox(
                      width: 48, child: Center(child: _m3Zeichenbild(zeichen, 0, 40, leise: true))),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Text(text,
                          style: M3Schrift.textGross(s.onSurface).copyWith(letterSpacing: .15))),
                  if (zahl > 0) _m3Zahl(zahl),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Jemand moechte schreiben. DIE GANZE ADRESSE BLEIBT DABEI, aus demselben Grund wie in
  /// [_Chatliste.pendingCard]: hier entscheidet sich, wen man annimmt.
  Widget _m3Anfrage(Contact k) {
    final f = _m3!, s = f.s;
    final name = st.spitznameVon(k.id);
    final will = Text(t('wantsChat'), style: M3Schrift.textMittel(s.onSecondaryContainer));
    List<List<Widget>> menue(BuildContext ctx) => _M3Bausteine._m3Gruppen([
          KeyedSubtree(
            key: ValueKey('anfrage-name-${k.id}'),
            child: _menueZeile(ctx, t(name == null ? 'spitznamen.geben' : 'spitznamen.aendern'),
                () => unawaited(_spitznamenDialog(k.id)),
                zeichen: 'pencil'),
          ),
          KeyedSubtree(
            key: ValueKey('anfrage-melden-${k.id}'),
            child: _menueZeile(ctx, t('melden.knopf'), () => meldeBlatt(k.id),
                zeichen: 'exclamationmark.bubble'),
          ),
          KeyedSubtree(
            key: ValueKey('anfrage-blockieren-${k.id}'),
            child: _menueZeile(ctx, t('blockieren.ablehnenUndBlockieren'),
                () => _blockiereMitRueckfrage(k.id, anfrage: true),
                zeichen: 'hand.raised', warnend: true),
          ),
        ]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
            color: s.secondaryContainer, borderRadius: BorderRadius.circular(M3Ecke.groesser)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 4), child: _m3Bild(k.id, 48)),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(kontaktTitel(k.id),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: M3Schrift.titelMittel(s.onSecondaryContainer)),
                    if (!_grosseSchrift) will,
                  ]),
                ),
              ),
              Builder(
                builder: (ctx) => M3Symbolknopf('ellipsis', t('n_apple.mehr'), () {
                  final knopf = ctx.findRenderObject()! as RenderBox;
                  _zeigeM3Menue(menue, stelle: knopf.localToGlobal(Offset(0, knopf.size.height)));
                }, key: ValueKey('anfrage-mehr-${k.id}'), farbe: s.onSecondaryContainer),
              ),
            ]),
            // MIT GROSSER SCHRIFT UEBER DIE GANZE BREITE: neben dem Bild brach "verschlüsselten" mitten
            // im Wort um.
            if (_grosseSchrift) will,
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              // Ein eigener Halt, sonst ist die ganze Karte ein Textfeld.
              child: Semantics(
                  container: true,
                  child: markierbar(adresseFormatiert(k.id),
                      key: ValueKey('anfrage-adresse-${k.id}'),
                      style: M3Schrift.textKlein(s.onSecondaryContainer))),
            ),
            const SizedBox(height: 4),
            Wrap(spacing: 8, children: [
              M3Knopf(gross(t('accept')), () => acceptReq(k.id), ansage: t('accept')),
              M3Knopf(gross(t('decline')), () => unawaited(_lehneAb(k.id)), ansage: t('decline'),
                  art: M3Art.text, auf: s.onSecondaryContainer),
            ]),
          ]),
        ),
      ),
    );
  }
}
