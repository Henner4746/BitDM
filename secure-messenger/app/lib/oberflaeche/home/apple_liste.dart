// apple_liste.dart — das Thema "Liquid Glass": die Chatliste in der Seitenleiste.
//
// Teil von home.dart (part). WAS in der Liste steht, entscheidet weiter
// chatliste.dart ([_Chatliste._listenInhalt]); hier steht nur, wie es aussieht.
part of '../home.dart';

extension _AppleListe on _HomeState {
  Widget _appleListe() =>
      _appleMitSeite ? _mitPalette(_apple!.palInLeiste, _appleListenSpalte) : _appleListenSpalte();

  Widget _appleListenSpalte() {
    final mitSeite = _appleMitSeite;
    final titel = Row(children: [
      h2(t('chats'), size: 22),
      const SizedBox(width: 10),
      Flexible(child: _verbindungsKnopf()),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Die Titelzone. In der Leiste links die drei Knoepfe des Fensters, rechts "Neu";
      // im schmalen Fenster steht beides im Kopf darueber.
      SizedBox(
        height: mitSeite ? _appleKnopf : _appleKopfHoehe,
        // OHNE KNOEPFE DARIN (Thema "Glas") rueckt die Ueberschrift in ihre Zeile.
        child: eigenesGlas
            ? _glasListenKopf(titel)
            : mitSeite
            ? Align(
                alignment: Alignment.centerRight,
                child: Padding(padding: const EdgeInsets.only(right: 8), child: _appleNeu()),
              )
            : null,
      ),
      if (!eigenesGlas)
        Padding(padding: EdgeInsets.fromLTRB(18, mitSeite ? 8 : 0, 12, 0), child: titel),
      const SizedBox(height: 8),
      _appleSuchfeld(),
      if (!_sucht && !_zeigeArchiv) ...[const SizedBox(height: 8), _appleFilter()],
      const SizedBox(height: 6),
      Expanded(
        // LAEUFT OBEN UND UNTEN WEICH AUS, statt an einer Kante abzureissen.
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => ui.Gradient.linear(
              r.topCenter, r.bottomCenter,
              const [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
              [0, 6 / math.max(1, r.height), 1 - 18 / math.max(1, r.height), 1]),
          child: FocusTraversalGroup(child: _sucht
              ? suchErgebnis()
              : _wirksamerFilter == 'stern'
                  ? sternListe()
                  : ListView(
                      padding: EdgeInsets.only(top: 6, bottom: _zweiSpalten ? 14 : 84),
                      children: _listenInhalt())),
        ),
      ),
    ]);
  }

  /// NSSearchField: eine Kapsel mit der Lupe darin.
  Widget _appleSuchfeld() {
    final f = _apple!;
    return Container(
      height: mass(30, 44),
      margin: EdgeInsets.symmetric(horizontal: mass(12, 16)),
      padding: EdgeInsets.only(left: mass(9, 14), right: mass(4, 0)),
      decoration: ShapeDecoration(color: f.fuellZart, shape: const StadiumBorder()),
      child: Row(children: [
        ExcludeSemantics(
            child: Zeichen('magnifyingglass', groesse: 12, gewicht: Gewicht.mittel, farbe: f.seiteText2)),
        SizedBox(width: mass(6, 8)),
        Expanded(
          child: _inLeiste(1.45, Feldname(
            t('search'),
            TextField(
              autofillHints: ausfuellen,
              key: const ValueKey('suchfeld'),
              focusNode: _suchFokus,
              controller: suchCtl,
              enableIMEPersonalizedLearning: false,
              onChanged: st.suche,
              style: systemschrift(13, farbe: f.glasText),
              cursorColor: f.akzent,
              cursorWidth: 1.5,
              decoration: InputDecoration.collapsed(
                  hintText: t('search'),
                  hintMaxLines: 1,
                  hintStyle: systemschrift(13, farbe: f.platzhalter)),
            ),
          )),
        ),
        if (st.suchText.isNotEmpty)
          _appleZeichenKnopf('xmark.circle.fill', t('n_liste.sucheLeeren'), _sucheLeeren,
              key: const ValueKey('suche-leeren'), flaeche: 24, groesse: 13, farbe: f.seiteText2),
      ]),
    );
  }

  /// Alle, Ungelesen, Gruppen und der Stern, jedes so breit wie sein Wort. UEBERALL DASSELBE
  /// GRAU: aus Glas nur in der breiten Leiste, sah dieselbe Zeile dreimal verschieden aus.
  Widget _appleFilter() {
    final f = _apple!;
    void waehle(String s) {
      setState(() => _filter = s);
      if (s == 'stern') unawaited(st.ladeSterne());
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: mass(12, 16)),
      child: _appleSegmente(
        const ['alle', 'ungelesen', 'gruppen', 'stern'],
        [t('filterAll'), t('filterUnread'), t('filterGroups'), t('filterStarred')],
        _filter,
        waehle,
        nachText: true,
        schluessel: const [
          ValueKey('filter-alle'), ValueKey('filter-ungelesen'), ValueKey('filter-gruppen'),
          ValueKey('filter-stern'),
        ],
        zeichen: [
          null, null, null,
          Semantics(
              label: t('filterStarred'),
              child: Zeichen(_filter == 'stern' ? 'star.fill' : 'star',
                  groesse: 12, gewicht: Gewicht.mittel, farbe: f.glasText)),
        ],
      ),
    );
  }

  /// Eine Zeile wie in Nachrichten: Bild, Name halbfett mit der Zeit rechts, darunter
  /// Platz fuer zwei Zeilen Vorschau. DEN PLATZ BEKOMMT JEDE, auch die mit einem Wort:
  /// sonst waeren sie verschieden hoch. Die gewaehlte traegt die Auswahlfarbe des
  /// Systems, grau, wenn das Fenster hinten liegt.
  Widget _appleChatZeile({
    required String id,
    required String ansage,
    required Widget bild,
    required String titel,
    bool titelIstId = false,
    required String vorschau,
    String zeit = '',
    int zahl = 0,
    bool angeheftet = false,
    bool stumm = false,
    bool blass = false,
    Widget? rechts,
    required VoidCallback onTap,
    void Function(Offset? stelle)? menue,
    Key? key,
  }) {
    if (_m3 != null) {
      return _m3ChatZeile(
          id: id, ansage: ansage, bild: bild, titel: titel, titelIstId: titelIstId,
          vorschau: vorschau, zeit: zeit, zahl: zahl, angeheftet: angeheftet, stumm: stumm,
          blass: blass, rechts: rechts, onTap: onTap, menue: menue, key: key);
    }
    if (appleHand) {
      return _handChatZeile(
          id: id, ansage: ansage, bild: bild, titel: titel, titelIstId: titelIstId,
          vorschau: vorschau, zeit: zeit, zahl: zahl, angeheftet: angeheftet, stumm: stumm,
          blass: blass, rechts: rechts, onTap: onTap, menue: menue, key: key);
    }
    final f = _apple!;
    final da = _offenDaneben(id);
    final farbig = da && f.stand.aktiv;
    // AUF DER AUSWAHL IST ALLES WEISS, auch die Vorschau: gedaempft waere sie auf
    // Blau nicht mehr zu lesen.
    final text = farbig ? Colors.white : blass ? f.seiteText2 : f.glasText;
    final leise = farbig ? Colors.white : f.seiteText2;
    final vorschauStil = systemschrift(12, farbe: leise, hoehe: 1.28);
    return Semantics(
      container: true,
      button: true,
      selected: da ? true : null,
      value: _gewaehltAmMac(da),
      label: ansage,
      child: OhneBrowserMenue(
        child: AppleDruck(
          key: key,
          onTap: onTap,
          onLongPress: menue == null ? null : () => menue(null),
          onSecondaryTapUp: menue == null ? null : (d) => menue(d.globalPosition),
          bau: (ueber, druck, fokus) => ExcludeSemantics(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
              padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
              decoration: ShapeDecoration(
                color: da
                    ? (farbig ? f.auswahl : f.auswahlMatt)
                    : druck
                        ? f.fuell
                        : ueber || fokus
                            ? f.fuellHauch
                            : null,
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(_appleInnen)),
              ),
              child: Row(children: [
                bild,
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                      Expanded(
                        child: Text(titel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _alsKennung(
                                systemschrift(13, gewicht: FontWeight.w600, farbe: text, hoehe: 1.25),
                                wenn: titelIstId)),
                      ),
                      const SizedBox(width: 6),
                      Text(zeit, style: systemschrift(11, farbe: leise, hoehe: 1.25)),
                    ]),
                    const SizedBox(height: 1),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Stack(children: [
                          // Haelt die Hoehe von zwei Zeilen, bei jeder Schriftgroesse.
                          Text('\n', style: vorschauStil),
                          EmojiText(vorschau,
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: vorschauStil),
                        ]),
                      ),
                      for (final (an, z) in [(angeheftet, 'pin.fill'), (stumm, 'bell.slash.fill')])
                        if (an)
                          Padding(
                              padding: const EdgeInsets.only(left: 6, top: 2),
                              child: Zeichen(z, groesse: 10, farbe: leise)),
                      if (zahl > 0)
                        Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: _appleZahl(zahl, auf: farbig)),
                      ?rechts,
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// Die Zahl der ungelesenen Nachrichten.
  Widget _appleZahl(int zahl, {bool auf = false}) {
    final f = _apple!;
    return Container(
      key: const ValueKey('ungelesen-zahl'),
      constraints: BoxConstraints(minWidth: mass(18, 22)),
      height: mass(18, 22),
      padding: EdgeInsets.symmetric(horizontal: mass(5.5, 6.5)),
      alignment: Alignment.center,
      decoration: ShapeDecoration(color: auf ? Colors.white : f.blase, shape: const StadiumBorder()),
      child: Text(zahl > 99 ? '99+' : '$zahl',
          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
          style: systemschrift(11, gewicht: FontWeight.w600, farbe: auf ? f.auswahl : f.aufAkzent, hoehe: 1)),
    );
  }

  /// Eine Zeile ohne Gegenueber: "Neue Gruppe", "Archiv", "Notizen".
  Widget _appleListenZeile(String zeichen, String text, VoidCallback onTap, {Key? key, int zahl = 0}) {
    if (_m3 != null) return _m3ListenZeile(zeichen, text, onTap, key: key, zahl: zahl);
    final f = _apple!;
    return Semantics(
      container: true,
      button: true,
      label: zahl > 0 ? '$text, ${_ungelesenAnsage(zahl)}' : text,
      child: AppleDruck(
        key: key,
        onTap: onTap,
        bau: (ueber, druck, fokus) => ExcludeSemantics(
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: mass(8, 0)),
            constraints: BoxConstraints(minHeight: mass(0, 52)),
            padding: appleHand
                ? const EdgeInsets.fromLTRB(16, 8, 16, 8)
                : const EdgeInsets.fromLTRB(8, 7, 10, 7),
            decoration: ShapeDecoration(
              color: druck ? f.fuell : ueber || fokus ? f.fuellHauch : null,
              shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(appleHand ? 0 : _appleInnen)),
            ),
            child: Row(children: [
              SizedBox(
                  width: mass(40, 56),
                  child: Center(
                      child: Zeichen(zeichen, groesse: 14, gewicht: Gewicht.mittel, farbe: f.akzentText))),
              SizedBox(width: mass(10, 12)),
              Expanded(
                  child: Text(text,
                      style: systemschrift(13, farbe: appleHand ? f.akzentText : f.glasText))),
              if (zahl > 0) _appleZahl(zahl),
            ]),
          ),
        ),
      ),
    );
  }

  /// Das Bild eines Gegenuebers: rund, aus seiner Adresse.
  Widget _appleBild(String id, double groesse) => Identicon(id, groesse, avp, groesse / 2);

  /// Das Zeichen einer Gruppe.
  Widget _appleGruppenbild(Gruppe g, double groesse) => _appleZeichenbild(
      g.mitglieder.length > 2 ? 'person.3.fill' : 'person.2.fill', g.id.hashCode, groesse);

  /// Ein weisses Zeichen auf einem farbigen Kreis, wie bei Kontakten ohne Foto.
  Widget _appleZeichenbild(String zeichen, int farbzahl, double groesse) {
    if (_m3 != null) return _m3Zeichenbild(zeichen, farbzahl, groesse);
    final (oben, unten) = AppleFarben.kennungsfarbe(farbzahl);
    return Container(
      width: groesse,
      height: groesse,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [oben, unten])),
      child: Zeichen(zeichen, groesse: groesse * 0.34, genau: true, farbe: Colors.white),
    );
  }

  /// Jemand moechte schreiben: eine Zeile wie die anderen, mit "Annehmen" und "Ablehnen"
  /// darunter. Was man seltener braucht, steht hinter den drei Punkten und im Menue der
  /// rechten Maustaste.
  ///
  /// DIE GANZE ADRESSE BLEIBT DABEI, aus demselben Grund wie in
  /// [_Chatliste.pendingCard]: hier entscheidet sich, wen man annimmt.
  Widget _appleAnfrage(Contact k) {
    final f = _apple!;
    final name = st.spitznameVon(k.id);
    void menue({Offset? stelle, Offset? unter}) => _zeigeMenue(
          stelle: stelle ?? unter,
          breite: 236,
          (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
          ]),
        );
    return GestureDetector(
      excludeFromSemantics: true,
      onSecondaryTapUp: (d) => menue(stelle: d.globalPosition),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, mass(9, 10), mass(10, 8), mass(9, 12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _appleBild(k.id, mass(40, 56)),
          SizedBox(width: mass(10, 12)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(kontaktTitel(k.id),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _alsKennung(
                            systemschrift(13, gewicht: FontWeight.w600, farbe: f.glasText, hoehe: 1.25),
                            wenn: name == null)),
                    const SizedBox(height: 1),
                    Text(t('n_apple.willSchreiben'),
                        style: systemschrift(12, farbe: f.seiteText2, hoehe: 1.28)),
                  ]),
                ),
                Builder(
                  builder: (ctx) => _appleZeichenKnopf('ellipsis', t('n_apple.mehr'), () {
                    final knopf = ctx.findRenderObject()! as RenderBox;
                    menue(unter: knopf.localToGlobal(Offset(0, knopf.size.height + 4)));
                  }, key: ValueKey('anfrage-mehr-${k.id}'), flaeche: 28, groesse: 13, farbe: f.seiteText2),
                ),
              ]),
              const SizedBox(height: 4),
              // Ein eigener Halt, sonst ist die ganze Karte ein Textfeld.
              Semantics(
                  container: true,
                  child: markierbar(adresseFormatiert(k.id),
                      key: ValueKey('anfrage-adresse-${k.id}'),
                      style: systemschrift(10, farbe: f.seiteText2, hoehe: 1.35, fest: true))),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: [
                _appleKapsel(t('accept'), () => acceptReq(k.id), haupt: true, klein: true),
                _appleKapsel(t('decline'), () => unawaited(_lehneAb(k.id)), klein: true),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
