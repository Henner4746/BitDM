// apple_liste.dart — das Thema "Liquid Glass": die Chatliste in der Seitenleiste.
//
// Teil von home.dart (part). WAS in der Liste steht, entscheidet weiter
// chatliste.dart ([_Chatliste._listenInhalt]); hier steht nur, wie es aussieht.
part of '../home.dart';

extension _AppleListe on _HomeState {
  Widget _appleListe() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Die Titelzone: links die drei Knoepfe des Fensters, rechts "Neu".
      SizedBox(
        // In der Leiste auf einer Hoehe mit der Ampel.
        height: _appleMitSeite ? _appleKnopf : _appleOben,
        child: Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: 9),
            child: _imTitel(_appleZeichenKnopf(
                'square.and.pencil', t('addContact'), _zumHinzufuegen,
                key: const ValueKey('neu'), flaeche: 34, groesse: 15)),
          ),
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(18, _appleMitSeite ? 8 : 0, 12, 0),
        child: Row(children: [
          h2(t('chats'), size: 22),
          const SizedBox(width: 10),
          Flexible(child: _verbindungsKnopf()),
        ]),
      ),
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
          child: _sucht
              ? suchErgebnis()
              : _wirksamerFilter == 'stern'
                  ? sternListe()
                  : ListView(
                      padding: EdgeInsets.only(top: 6, bottom: _zweiSpalten ? 14 : 84),
                      children: _listenInhalt()),
        ),
      ),
    ]);
  }

  /// NSSearchField: eine Kapsel mit der Lupe darin.
  Widget _appleSuchfeld() {
    final f = _apple!;
    return Container(
      height: 30,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.only(left: 9, right: 4),
      decoration: ShapeDecoration(color: f.fuellZart, shape: const StadiumBorder()),
      child: Row(children: [
        ExcludeSemantics(
            child: Zeichen('magnifyingglass', groesse: 12, gewicht: Gewicht.mittel, farbe: f.glasText2)),
        const SizedBox(width: 6),
        Expanded(
          child: Semantics(
            container: true,
            child: TextField(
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
                  hintStyle: systemschrift(13, farbe: f.glasText2)),
            ),
          ),
        ),
        if (st.suchText.isNotEmpty)
          _appleZeichenKnopf('xmark.circle.fill', t('n_liste.sucheLeeren'), _sucheLeeren,
              key: const ValueKey('suche-leeren'), flaeche: 24, groesse: 13, farbe: f.glasText2),
      ]),
    );
  }

  /// Alle, Ungelesen, Gruppen und der Stern als Segmente.
  Widget _appleFilter() {
    final f = _apple!;
    void waehle(String s) {
      setState(() => _filter = s);
      if (s == 'stern') unawaited(st.ladeSterne());
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: _appleSegmente(
        const ['alle', 'ungelesen', 'gruppen', 'stern'],
        [t('filterAll'), t('filterUnread'), t('filterGroups'), t('filterStarred')],
        _filter,
        waehle,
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
  /// zwei Zeilen Vorschau. Die gewaehlte traegt die Auswahlfarbe des Systems — grau,
  /// wenn das Fenster hinten liegt.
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
    final f = _apple!;
    final da = _offenDaneben(id);
    final farbig = da && f.stand.aktiv;
    // AUF DER AUSWAHL IST ALLES WEISS, auch die Vorschau: gedaempft waere sie auf
    // Blau nicht mehr zu lesen.
    final text = farbig ? Colors.white : blass ? f.glasText2 : f.glasText;
    final leise = farbig ? Colors.white : f.glasText2;
    return Semantics(
      container: true,
      button: true,
      selected: da ? true : null,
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
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
                        child: Text(vorschau,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: systemschrift(12, farbe: leise, hoehe: 1.28)),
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
      constraints: const BoxConstraints(minWidth: 18),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 5.5),
      alignment: Alignment.center,
      decoration: ShapeDecoration(color: auf ? Colors.white : f.blase, shape: const StadiumBorder()),
      child: Text(zahl > 99 ? '99+' : '$zahl',
          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
          style: systemschrift(11, gewicht: FontWeight.w600, farbe: auf ? f.auswahl : f.aufAkzent, hoehe: 1)),
    );
  }

  /// Eine Zeile ohne Gegenueber: "Neue Gruppe", "Archiv", "Notizen".
  Widget _appleListenZeile(String zeichen, String text, VoidCallback onTap, {Key? key, int zahl = 0}) {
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
            margin: const EdgeInsets.symmetric(horizontal: 8),
            padding: const EdgeInsets.fromLTRB(8, 7, 10, 7),
            decoration: ShapeDecoration(
              color: druck ? f.fuell : ueber || fokus ? f.fuellHauch : null,
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Row(children: [
              SizedBox(
                  width: 40,
                  child: Center(
                      child: Zeichen(zeichen, groesse: 14, gewicht: Gewicht.mittel, farbe: f.akzentText))),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: systemschrift(13, farbe: f.glasText))),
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
    final (oben, unten) = AppleFarben.kennungsfarbe(farbzahl);
    return Container(
      width: groesse,
      height: groesse,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [oben, unten])),
      child: Zeichen(zeichen, groesse: groesse * 0.34, farbe: Colors.white),
    );
  }

  /// Jemand moechte schreiben: wer, und was man tun kann. Die ganze Adresse steht
  /// dabei, aus demselben Grund wie in [_Chatliste.pendingCard].
  Widget _appleAnfrage(Contact k) {
    final f = _apple!;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
          color: f.fuellZart,
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(14))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          _appleBild(k.id, 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(kontaktTitel(k.id),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _alsKennung(systemschrift(13, gewicht: FontWeight.w600, farbe: f.glasText),
                      wenn: st.spitznameVon(k.id) == null)),
              const SizedBox(height: 1),
              Text(t('wantsChat'), style: systemschrift(11, farbe: f.glasText2, hoehe: 1.3)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        // Ein eigener Halt, sonst ist die ganze Karte ein Textfeld.
        Semantics(
            container: true,
            child: markierbar(adresseFormatiert(k.id),
                key: ValueKey('anfrage-adresse-${k.id}'),
                style: systemschrift(10, farbe: f.glasText2, hoehe: 1.4, fest: true))),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: _appleKapsel(t('accept'), () => acceptReq(k.id), haupt: true, klein: true, breit: true)),
          const SizedBox(width: 8),
          Expanded(
              child: _appleKapsel(t('decline'), () => unawaited(_lehneAb(k.id)), klein: true, breit: true)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _appleKapsel(t(st.spitznameVon(k.id) == null ? 'spitznamen.geben' : 'spitznamen.aendern'),
              () => unawaited(_spitznamenDialog(k.id)),
              key: ValueKey('anfrage-name-${k.id}'), klein: true),
          _appleKapsel(t('melden.knopf'), () => meldeBlatt(k.id),
              key: ValueKey('anfrage-melden-${k.id}'), klein: true),
          KeyedSubtree(
            key: ValueKey('anfrage-blockieren-${k.id}'),
            child: _appleKapsel(t('blockieren.ablehnenUndBlockieren'),
                () => _blockiereMitRueckfrage(k.id, anfrage: true), klein: true, warnend: true),
          ),
        ]),
      ]),
    );
  }
}
