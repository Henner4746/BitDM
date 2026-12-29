// retro_liste.dart: das Thema "Retro": die Chatliste. WAS darin steht, entscheidet weiter
// chatliste.dart ([_Chatliste._listenInhalt]); hier steht nur, wie es aussieht.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _RetroListe on _HomeState {
  /// Suchfeld und "+", darunter die Filter als Karteikarten auf dem Kasten mit der Liste, ganz
  /// unten die Statuszeile.
  Widget _retroChatsScreen() {
    final f = _retro!;
    final mq = MediaQuery.of(context);
    final tippt = mq.viewInsets.bottom > 0;
    // QUER MIT OFFENER TASTATUR bleibt nur die Suche, wie in jedem Thema (AP-044).
    final eng = tippt && mq.size.height - mq.viewInsets.bottom - mq.viewPadding.top < 220;
    final filter = !_sucht && !_zeigeArchiv && !eng;
    // QUER FEHLT DIE HOEHE: Karten und Suche in einer Reihe, der Stand der Verbindung steht unten
    // in der Leiste.
    final quer = _retroNiedrig;
    final inReihe = quer && filter && mq.size.width >= 560;
    // DASSELBE FELD, wo immer es steht: sonst verloere es beim Drehen Text und Tastatur.
    final suche = _m3Fest('retro-suche', Row(children: [
      Expanded(child: _retroSuchfeld()),
      if (!eng) ...[
        const SizedBox(width: 5),
        RetroBildknopf('plus', t('addContact'), _zumHinzufuegen, groesse: 46),
      ],
    ]));
    return Padding(
      padding: const EdgeInsets.fromLTRB(5, 6, 5, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!inReihe) ...[suche, SizedBox(height: filter ? 3 : 6)],
        if (filter)
          RetroReiterreihe(
            reiter: [
              for (final (id, name) in [
                ('alle', t('filterAll')),
                ('ungelesen', t('filterUnread')),
                ('gruppen', t('filterGroups')),
              ])
                RetroReiter(gross(name),
                    key: ValueKey('filter-$id'),
                    ansage: name,
                    an: _filter == id,
                    wert: _gewaehltAmMac(_filter == id),
                    onTap: () => _retroFiltere(id)),
              RetroReiter('★',
                  key: const ValueKey('filter-stern'),
                  zeichen: 'star',
                  ansage: t('filterStarred'),
                  an: _filter == 'stern',
                  wert: _gewaehltAmMac(_filter == 'stern'),
                  onTap: () => _retroFiltere('stern')),
            ],
            hinten: inReihe ? Padding(padding: const EdgeInsetsDirectional.only(start: 14), child: suche) : null,
          ),
        Expanded(
          child: _retroUnterKarten(
            filter,
            Container(
              padding: const EdgeInsets.all(2),
              decoration: RetroKasten(f, RetroArt.versenkt, color: f.feld),
              child: ClipRect(
                child: FocusTraversalGroup(
                  child: ListView(
                    key: const PageStorageKey('retro-chatliste'),
                    // Neben den Rollbalken, nicht darunter.
                    padding: EdgeInsets.only(right: RetroRollen.rand),
                    children: _sucht
                        ? _suchKinder()
                        : _wirksamerFilter == 'stern'
                            ? _sternKinder()
                            : _listenInhalt(),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (quer || tippt) const SizedBox(height: 4) else _retroStatuszeile(),
      ]),
    );
  }

  /// DIESELBE HUELLE MIT UND OHNE KARTEN, sonst finge die Liste beim Suchen von vorn an.
  Widget _retroUnterKarten(bool karten, Widget kind) => CustomPaint(
        painter: karten ? _RetroTafelMaler(_retro!) : null,
        child: Padding(padding: karten ? const EdgeInsets.fromLTRB(6, 6, 6, 6) : EdgeInsets.zero, child: kind),
      );

  void _retroFiltere(String s) {
    setState(() => _filter = s);
    if (s == 'stern') unawaited(st.ladeSterne());
  }

  Widget _retroSuchfeld() {
    final f = _retro!;
    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsetsDirectional.only(start: 10),
      decoration: RetroKasten(f, RetroArt.versenkt, color: f.feld),
      child: Row(children: [
        const RetroZeichen('magnifyingglass'),
        const SizedBox(width: 9),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Feldname(
                t('search'),
                TextField(
                  autofillHints: ausfuellen,
                  key: const ValueKey('suchfeld'),
                  focusNode: _suchFokus,
                  controller: suchCtl,
                  enableIMEPersonalizedLearning: false,
                  textInputAction: TextInputAction.search,
                  onChanged: st.suche,
                  style: RetroSchrift.genau(15, farbe: f.tinte, hoehe: 1.3),
                  cursorColor: f.tinte,
                  decoration: InputDecoration.collapsed(
                      hintText: t('search'),
                      hintMaxLines: 1,
                      hintStyle: RetroSchrift.genau(15, farbe: p.dim, hoehe: 1.3)),
                )),
          ),
        ),
        if (st.suchText.isNotEmpty)
          RetroBildknopf('xmark', t('n_liste.sucheLeeren'), _sucheLeeren,
              key: const ValueKey('suche-leeren'), groesse: 30, kasten: 46),
      ]),
    );
  }

  /// Ganz unten im Fenster: der Stand der Verbindung, antippbar wie in jedem Thema, und was neu ist.
  Widget _retroStatuszeile() {
    final neu = _neuesInChats;
    return Row(children: [
      Expanded(flex: 3, child: _retroVerbindung()),
      if (neu > 0) ...[
        const SizedBox(width: 3),
        // Vorgelesen steht es schon am Reiter "Chats".
        Expanded(
          flex: 2,
          child: ExcludeSemantics(
            child: _retroFach(MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('$neu ${t('filterUnread').toLowerCase()}',
                        maxLines: 1, style: RetroSchrift.genau(13, farbe: p.muted, hoehe: 1.2))))),
          ),
        ),
      ],
    ]);
  }

  Widget _retroFach(Widget kind) => Container(
      constraints: const BoxConstraints(minHeight: 30),
      padding: const EdgeInsets.symmetric(horizontal: 9),
      alignment: AlignmentDirectional.centerStart,
      decoration: RetroKasten(_retroFest, RetroArt.fach),
      child: kind);

  Widget _retroVerbindung() => Semantics(
        container: true,
        button: true,
        enabled: true,
        child: RetroTaste(
          key: const ValueKey('verbindungsstand'),
          onTap: _verbindungsBlatt,
          bau: (_, fokus) => RetroFokus(an: fokus, innen: 2, child: _retroFach(verbindungsPunkt())),
        ),
      );

  /// Eine Unterhaltung: Bild, Name und Vorschau, rechts Zeit und was sonst gilt. DIE OFFENE STEHT
  /// UMGEKEHRT DA, und so blitzt auch jede auf, die man antippt.
  Widget _retroChatZeile({
    required String id,
    required String ansage,
    required Widget bild,
    required String titel,
    bool titelIstId = false,
    String? unter,
    required String vorschau,
    required String zeit,
    required int zahl,
    required bool angeheftet,
    required bool stumm,
    bool blass = false,
    required VoidCallback onTap,
    void Function(Offset? stelle)? menue,
    Key? key,
  }) {
    final f = _retro!;
    final da = _offenDaneben(id);
    return Semantics(
      container: true,
      button: true,
      selected: da ? true : null,
      value: _gewaehltAmMac(da),
      label: ansage,
      child: OhneBrowserMenue(
        child: RetroTaste(
          key: key,
          onTap: onTap,
          onLongPress: menue == null ? null : () => menue(null),
          onSecondaryTapUp: menue == null ? null : (d) => menue(d.globalPosition),
          bau: (druck, fokus) {
            final an = da || druck;
            final auf = an ? f.aufWahl : blass ? f.blass : f.tinte, leise = an ? f.aufWahl : f.leise;
            return ExcludeSemantics(
              child: RetroFokus(
                an: fokus,
                innen: 2,
                farbe: auf,
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 64),
                  color: an ? f.wahl : null,
                  padding: const EdgeInsets.fromLTRB(9, 8, 10, 8),
                  child: Row(children: [
                    bild,
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(titel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _alsKennung(RetroSchrift.genau(15.5, fett: true, farbe: auf, hoehe: 1.25),
                                wenn: titelIstId)),
                        if (unter != null)
                          Text(unter,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _alsKennung(RetroSchrift.genau(12, farbe: leise, hoehe: 1.3))),
                        const SizedBox(height: 2),
                        EmojiText(vorschau,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RetroSchrift.genau(14, fett: zahl > 0, farbe: leise, hoehe: 1.3)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                      if (zeit.isNotEmpty) Text(zeit, style: RetroSchrift.genau(12.5, farbe: leise, hoehe: 1.3)),
                      if (angeheftet || stumm || zahl > 0) ...[
                        const SizedBox(height: 4),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          if (angeheftet) const RetroZeichen('pin'),
                          if (stumm) ...[const SizedBox(width: 4), const RetroZeichen('bell.slash')],
                          if (zahl > 0) ...[const SizedBox(width: 6), _retroZahl(zahl, aufWahl: an)],
                        ]),
                      ],
                    ]),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Jemand moechte schreiben: ein Zettel mit allem, was man tun kann. DIE GANZE ADRESSE STEHT DA,
  /// aus demselben Grund wie in [_Chatliste.pendingCard].
  Widget _retroAnfrage(Contact k) {
    final f = _retro!;
    final name = st.spitznameVon(k.id);
    return Container(
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.fromLTRB(11, 11, 11, 5),
      decoration: RetroKasten(f, RetroArt.zettel, color: f.zettel),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Identicon(k.id, 40, avp, 0),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(kontaktTitel(k.id),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _alsKennung(RetroSchrift.genau(15.5, fett: true, farbe: f.zettelTinte, hoehe: 1.25),
                      wenn: name == null)),
              const SizedBox(height: 3),
              // Ein eigener Halt, sonst ist die ganze Karte ein Textfeld.
              Semantics(
                  container: true,
                  child: markierbar(adresseFormatiert(k.id),
                      key: ValueKey('anfrage-adresse-${k.id}'),
                      style: _alsKennung(RetroSchrift.genau(12, farbe: f.zettelTinte, hoehe: 1.4)))),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Text(t('wantsChat'), style: RetroSchrift.genau(14, farbe: f.zettelTinte)),
        const SizedBox(height: 3),
        Wrap(spacing: 6, children: [
          RetroKnopf(gross(t('accept')), () => acceptReq(k.id), ansage: t('accept'), haupt: true, klein: true),
          RetroKnopf(gross(t('decline')), () => unawaited(_lehneAb(k.id)), ansage: t('decline'), klein: true),
          RetroKnopf(gross(t('melden.knopf')), () => meldeBlatt(k.id),
              key: ValueKey('anfrage-melden-${k.id}'), ansage: t('melden.knopf'), klein: true),
          RetroKnopf(gross(t(name == null ? 'spitznamen.geben' : 'spitznamen.aendern')),
              () => unawaited(_spitznamenDialog(k.id)),
              key: ValueKey('anfrage-name-${k.id}'),
              ansage: t(name == null ? 'spitznamen.geben' : 'spitznamen.aendern'),
              klein: true),
          RetroKnopf(gross(t('blockieren.ablehnenUndBlockieren')),
              () => _blockiereMitRueckfrage(k.id, anfrage: true),
              key: ValueKey('anfrage-blockieren-${k.id}'),
              ansage: t('blockieren.ablehnenUndBlockieren'),
              klein: true),
        ]),
      ]),
    );
  }

  /// Eine Zeile ohne Gegenueber: "Neue Gruppe", "Archiv", "Notizen".
  Widget _retroListenZeile(String zeichen, String text, VoidCallback onTap, {Key? key, int zahl = 0}) {
    final f = _retro!;
    return Semantics(
      container: true,
      button: true,
      label: zahl > 0 ? '$text, ${_ungelesenAnsage(zahl)}' : text,
      child: RetroTaste(
        key: key,
        onTap: onTap,
        bau: (druck, fokus) => ExcludeSemantics(
          child: RetroFokus(
            an: fokus,
            innen: 2,
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 48),
              color: druck ? f.wahl : null,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              child: Row(children: [
                SizedBox(width: 40, child: Center(child: RetroZeichen(zeichen, groesse: 24))),
                const SizedBox(width: 11),
                Expanded(
                    child: Text(text,
                        style: RetroSchrift.genau(15, farbe: druck ? f.aufWahl : f.akzent, hoehe: 1.3))),
                if (zahl > 0) _retroZahl(zahl, aufWahl: druck),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// Ein Bild auf einem kleinen Schild: Gruppe, Liste, Notizen.
  Widget _retroBild(String zeichen, double groesse) => Container(
        width: groesse,
        height: groesse,
        alignment: Alignment.center,
        decoration: RetroKasten(_retro!, RetroArt.fach, color: _retro!.flaeche),
        child: RetroZeichen(zeichen, groesse: groesse >= 40 ? 32 : groesse * .75),
      );
}

/// [RetroTafel] als Maler, damit die Huelle mit und ohne Karten dieselbe bleibt.
class _RetroTafelMaler extends CustomPainter {
  const _RetroTafelMaler(this.f);
  final RetroFarben f;

  @override
  void paint(Canvas canvas, Size size) => maleRetroTafel(canvas, size, f);

  @override
  bool shouldRepaint(_RetroTafelMaler alt) => alt.f != f;
}
