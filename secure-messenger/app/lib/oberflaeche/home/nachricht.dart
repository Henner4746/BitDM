// nachricht.dart — Nachrichtenblase, Reaktionen, Nachrichtenmenue, Widerruf.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

/// Die sechs Reaktionen, die Signal zuerst anbietet.
const schnellReaktionen = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

/// Was hinter dem "+" im Nachrichtenmenue steht.
///
/// EINE KLEINE FESTE AUSWAHL statt einer ganzen Emoji-Tastatur: die braeuchte
/// eine neue Abhaengigkeit oder Tausende Zeichen in dieser Datei. Diese hier
/// sind die, nach denen Umsteiger zuerst suchen. Alle sind einzelne Zeichen
/// ohne Hautton-Zusatz — weit unter der Grenze, die der Kern fuer eine
/// Reaktion setzt (Payload.reaktionMaxBytes).
const weitereReaktionen = [
  '👎', '🔥', '🎉', '👏', '😍', '🤔',
  '😅', '😡', '🥳', '😎', '🙈', '💯',
  '✅', '👀', '🤝', '💪', '😴', '🤯',
];

extension _Nachricht on _HomeState {
  /// Das Menue an einer Nachricht: Reaktionen oben, Aktionen darunter.
  void nachrichtMenue(String cid, Message m, {Offset? stelle}) {
    final meine = st.reaktionenZu(cid, m.id)[st.meineAdresse];
    // Ist die eigene Reaktion eine der weiteren, steht die Auswahl gleich
    // offen — sonst saehe man nicht, was gewaehlt ist.
    var mehr = meine != null && weitereReaktionen.contains(meine);
    // WER RAUS IST, LIEST NUR NOCH. Reagieren, Antworten, Anheften, Aendern
    // kaeme bei niemandem mehr an (T08, Fund 8); der Kern weist es auch ab.
    final mitmachen = _kannSchreiben(cid);
    final reagieren = !m.widerrufen && mitmachen;
    final kreis = _m3 != null ? 44.0 : _apple == null ? 44.0 : mass(40, 42);

    // Die Reaktionen, und hinter dem "+" die weiteren.
    List<Widget> reaktionen(BuildContext ctx, StateSetter neu) {
      Widget reaktion(String z) => Semantics(
          button: true,
          selected: meine == z,
          value: _gewaehltAmMac(meine == z),
          label: z,
          child: _druckbar(
            key: ValueKey('reaktion-$z'),
            tun: () {
              Navigator.pop(ctx);
              // Dieselbe noch einmal nimmt sie zurueck — wie bei Signal.
              st.reagiere(cid, m.id, meine == z ? null : z);
            },
            bau: (fokus) => Container(
              width: kreis, height: kreis, alignment: Alignment.center,
              decoration: _retro != null
                  ? _retroReaktionstaste(an: meine == z, fokus: fokus)
                  : _deko(
                  color: meine == z ? p.tint : null,
                  shape: BoxShape.circle,
                  border: fokus
                      ? Border.all(color: p.accent, width: 2)
                      : meine == z ? Border.all(color: p.tintLine) : null),
              child: _imKreis(EmojiText(z, style: const TextStyle(fontSize: 22))),
            ),
          ),
        );
      return [
          Padding(
            padding: _m3 != null
                ? EdgeInsets.zero
                : _apple == null
                ? const EdgeInsets.symmetric(horizontal: 14, vertical: 6)
                : appleHand
                    ? EdgeInsets.zero
                    : const EdgeInsets.fromLTRB(6, 4, 6, 6),
            // EIN UMBRUCH STATT EINER ZEILE: mit dem "+" sind es sieben
            // Kreise, und auf einem schmalen Telefon (320 dp) passten sie
            // nicht mehr nebeneinander.
            child: Wrap(alignment: WrapAlignment.spaceEvenly, runSpacing: 4, children: [
              for (final z in schnellReaktionen) reaktion(z),
              Semantics(
                container: true,
                button: true,
                label: t('chat_bedienung.mehr_reaktionen'),
                child: _druckbar(
                  key: const ValueKey('reaktion-mehr'),
                  tun: () => neu(() => mehr = !mehr),
                  bau: (fokus) => ExcludeSemantics(child: Container(
                    width: kreis, height: kreis, alignment: Alignment.center,
                    decoration: _retro != null
                        ? _retroReaktionstaste(an: mehr, fokus: fokus)
                        : _deko(
                        color: _m3 != null
                            ? _m3!.s.onSurface.withValues(alpha: mehr ? .16 : .08)
                            : mehr ? p.surf2 : null,
                        shape: BoxShape.circle,
                        border: fokus
                            ? Border.all(color: p.accent, width: 2)
                            : Border.all(color: p.line)),
                    child: _imKreis(_symbol(mehr ? '−' : '+', mehr ? 'minus' : 'plus',
                        TextStyle(color: p.muted, fontSize: 22, fontWeight: FontWeight.w300, height: 1))),
                  )),
                ),
              ),
            ]),
          ),
        AnimatedSize(
          duration: Bewegung.aus(context) ? Duration.zero : Bewegung.klein,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !mehr ? const SizedBox(width: double.infinity) : Padding(
            key: const ValueKey('reaktionen-weitere'),
            padding: _apple != null && appleHand || _m3 != null
                ? const EdgeInsets.only(top: 4)
                : const EdgeInsets.fromLTRB(14, 0, 14, 6),
            child: Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: [
              for (final z in weitereReaktionen) reaktion(z),
            ]),
          ),
        ),
      ];
    }

    List<Widget> befehle(BuildContext ctx) {
      Widget eintrag(String text, VoidCallback tun, String zeichen, {bool warnend = false}) =>
        _menueZeile(ctx, text, tun, zeichen: zeichen, warnend: warnend);
      return [
        if (_istGescheitert(m) && _kannSchreiben(cid))
          eintrag(t('n_verlauf.nochmal'), () => unawaited(st.erneutSenden(cid, m.id)), 'arrow.clockwise'),
        if (!m.widerrufen && mitmachen)
          eintrag(t('reply'), () => _antworteAuf(m), 'arrowshape.turn.up.left'),
        if (!m.widerrufen && mitmachen)
          eintrag(m.angeheftetAm == null ? t('pinMsg') : t('unpinMsg'),
              () => st.hefteAn(cid, m.id, m.angeheftetAm == null),
              m.angeheftetAm == null ? 'pin' : 'pin.slash'),
        if (!m.widerrufen)
          eintrag(m.sternAm == null ? t('star') : t('unstar'),
              () => st.setzeStern(cid, m.id, m.sternAm == null),
              m.sternAm == null ? 'star' : 'star.slash'),
        if (m.isMine && st.gruppeZu(cid) != null)
          eintrag(t('msgInfo'), () => _zeigeZustellung(cid, m), 'info.circle'),
        // Wer das ist, auch ohne Kontakt (gruppen_mitglied.dart).
        if (!m.isMine && Gruppe.istGruppenId(cid))
          eintrag(mitgliedOeffnenText(m.senderId), () => mitgliedBlatt(m.senderId), 'person.crop.circle'),
        if (!m.widerrufen && m.kind == MessageKind.text)
          eintrag(t('copyMsg'), () => unawaited(_kopiereText(m.text)), 'doc.on.doc'),
        // Fuer die Tastatur und das Vorlesen: mitten im Text laesst sich
        // eine Adresse nur mit Finger oder Maus treffen.
        for (final link in _linksIn(m))
          eintrag(t('n_verlauf.linkMenue').replaceFirst('{seite}', link.anzeige),
              () => _linkAngetippt(link.text), 'safari'),
        if (speicherbarerAnhang(cid, m) case final a?)
          eintrag(t('n_anhang.speichern'), () => unawaited(anhangWeitergeben(a)), 'square.and.arrow.down'),
        if (_weiterleitenAnbieten(cid, m))
          eintrag(t('weiterleiten.aktion'),
              () => unawaited(_weiterleiten(cid, m)), 'arrowshape.turn.up.right'),
        if (AppState.bearbeitbar(m) && mitmachen)
          eintrag(t('edit'), () => _bearbeite(m), 'pencil'),
        if (_umfrageLaeuft(m) && mitmachen)
          eintrag(t('n_zeit.umfrageEnde'), () => unawaited(_beendeUmfrage(cid, m)), 'checkmark.circle'),
        if (AppState.widerrufbar(m) && mitmachen)
          eintrag(t('deleteAll'), () => _bestaetigeWiderruf(cid, m), 'arrow.uturn.backward', warnend: true),
        eintrag(AppState.nochGeplant(m) ? t('n_verlauf.geplantWeg') : t('deleteMe'),
            () => unawaited(_bestaetigeFuerMich(cid, m)), 'trash', warnend: true),
      ];
    }

    if (_apple != null && appleHand) {
      _tastaturBleibtZu();
      final offen = zeigeGehalten(
        context,
        was: RenderAbzug.zu('nachricht-${m.id}'),
        ansage: m.kind == MessageKind.text ? m.text : t('chat_bedienung.nachricht_menue'),
        rechts: m.isMine,
        breite: 256,
        oben: !reagieren
            ? null
            : (ctx, neu) => Padding(
                  padding: const EdgeInsets.all(5),
                  child: SizedBox(
                    // Sieben Kreise nebeneinander, auch auf dem kleinen iPhone.
                    width: 7 * kreis + 6,
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: reaktionen(ctx, neu)),
                  ),
                ),
        menue: (ctx, _) => SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: befehle(ctx))),
      );
      if (offen) return;
    }
    if (_m3 != null) {
      final menue = GlobalKey();
      return _zeigeM3Menue(
        (ctx) => _M3Bausteine._m3Gruppen(befehle(ctx)),
        // Ueber die Tastatur oder den Menueknopf ohne Stelle: dann neben die Mitte.
        stelle: stelle ?? MediaQuery.sizeOf(context).center(const Offset(-128, -160)),
        oben: !reagieren
            ? null
            : (ctx, neu) => ConstrainedBox(
                  key: menue,
                  // Sieben Kreise nebeneinander, wo sie hinpassen.
                  constraints: BoxConstraints(
                      maxWidth: math.min(7 * kreis, MediaQuery.sizeOf(ctx).width - 40)),
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: reaktionen(ctx, neu)),
                ),
      );
    }
    _zeigeMenue(
      stelle: stelle,
      // Breit genug fuer die sieben Reaktionskreise in einer Reihe.
      breite: 344,
      (ctx) => StatefulBuilder(builder: (_, neu) => SafeArea(
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: _apple == null ? 10 : 0),
            if (reagieren) ...reaktionen(ctx, neu),
            if (_apple == null)
              Container(height: 1, color: p.lineSoft)
            else if (reagieren)
              Container(height: 1, margin: const EdgeInsets.fromLTRB(9, 2, 9, 5), color: p.lineSoft),
            ...befehle(ctx),
            const SizedBox(height: 6),
          ])),
        )),
    );
  }

  /// Antwortet auf [m] — aus dem Menue und beim Wischen nach rechts.
  void _antworteAuf(Message m) {
    setState(() {
      _bearbeitungsZiel = null;
      _antwortZiel = m;
    });
    // Wer antwortet, will schreiben: am Handy geht die Tastatur auf.
    _fokusInsFeld();
  }

  /// Ob man in [cid] gerade schreiben kann. Aus einer Gruppe, in der man
  /// nicht mehr ist, gibt es keine Schreibzeile — und damit nichts, woran
  /// eine Antwort haengen koennte.
  /// Ebenso wenig bei jemandem, den man auf einem anderen Geraet blockiert hat
  /// (blockieren.dart, blockiertZeile).
  bool _kannSchreiben(String cid) =>
      !st.istBlockiert(cid) &&
      !(Gruppe.istGruppenId(cid) && !(st.gruppeZu(cid)?.aktiv ?? false));

  /// Der kleine Knopf neben der Blase, solange die Maus ueber der Zeile steht
  /// (siehe [ZeileMitMenueknopf]). Drei Punkte, gezeichnet statt gesetzt —
  /// wie Aufnahme- und Stoppzeichen in der Schreibzeile.
  Widget _menueknopf(String cid, Message m) => Semantics(
        button: true,
        label: t('chat_bedienung.nachricht_menue'),
        onTap: () => nachrichtMenue(cid, m),
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: ValueKey('menueknopf-${m.id}'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => nachrichtMenue(cid, m, stelle: d.globalPosition),
            child: Container(
              width: 28, height: 28,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: _deko(
                  color: p.surf2,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.line)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < 3; i++)
                  Container(
                      width: 3.5, height: 3.5,
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: _deko(color: p.muted, shape: BoxShape.circle)),
              ]),
            ),
          ),
        ),
      );

  Future<void> _kopiereText(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      _hinweis(t('n_verlauf.kopierFehler'));
      return;
    }
    if (!await Fenster.zeigtKopiertes()) _hinweis(t('copied'));
  }

  /// "Fuer mich loeschen" fragt nach: der Punkt steht im Menue ganz unten, da
  /// tippt man leicht daneben, und zurueck geht es nur ein paar Sekunden.
  Future<void> _bestaetigeFuerMich(String cid, Message m) async {
    final geplant = AppState.nochGeplant(m);
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        warnend: true,
        key: const ValueKey('fuer-mich-frage'),
        backgroundColor: p.surf,
        scrollable: true,
        title: Text(t('n_verlauf.wegFrage'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Text(
            geplant ? t('n_verlauf.wegGeplant') : t('n_verlauf.wegNurHier'),
            style: mono(size: 12.5, color: p.muted, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('fuer-mich-ja'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('delete'))),
        ],
      ),
    );
    if (ja != true) return;
    if (geplant) {
      // WAEHREND DIE FRAGE OFFEN STAND, KANN SIE HINAUSGEGANGEN SEIN. Bis 25.12.2026
      // war sie dann nur hier weg, und man glaubte, der andere habe sie nie bekommen.
      var weg = false;
      try {
        weg = await st.loescheGeplante(cid, m.id);
      } on MessengerException {
        // Inzwischen gesperrt oder der Chat ist weg.
      }
      if (!weg) return _sageZuSpaet(cid, m.id);
    } else {
      await st.loescheFuerMich(cid, m.id);
    }
    // NOCH EIN PAAR SEKUNDEN ZURUECK. Aus der Ablage ist sie da schon heraus
    // (MessengerCore.holeGeloeschteZurueck).
    _hinweis(t('n_zeit.geloescht'),
        dauer: rueckholFrist - const Duration(seconds: 1),
        aktion: SnackBarAction(
            label: t('n_zeit.rueckgaengig'),
            onPressed: () async {
              var da = false;
              try {
                da = await st.holeGeloeschteZurueck(cid, m.id);
              } on MessengerException {
                // Inzwischen gesperrt oder der Chat ist weg.
              }
              if (!da) _hinweis(t('n_verlauf.nachrichtWeg'));
            }));
  }

  Future<void> _bestaetigeWiderruf(String cid, Message m) async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        warnend: true,
        backgroundColor: p.surf,
        title: Text(t('deleteAllAsk'), style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Text(t('deleteAllBody'), style: mono(size: 12.5, color: p.muted, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('deleteAll'))),
        ],
      ),
    );
    if (ja == true) await st.widerrufe(cid, m.id);
  }

  // ═══════════════════════════════════════════════════════════ Weiterleiten
  //
  // Wohin, einmal nachfragen, dann als NEUE Nachricht los (AppState.
  // leiteWeiter). Einmal-Ansichten und Nachrichten, die sich selbst loeschen,
  // bekommen den Menuepunkt gar nicht (core/weiterleitung.dart).

  /// Ob das Menue "Weiterleiten" zeigt. Auch bei einem Anhang, der noch nicht
  /// geholt ist — dann sagt der Punkt, was zu tun ist, statt zu fehlen.
  bool _weiterleitenAnbieten(String cid, Message m) {
    final s = st.weiterleitsperreFuer(cid, m);
    return s == null || s == Weiterleitsperre.nichtGeholt;
  }

  /// Wie ein Ziel in der Auswahl heisst — derselbe Name wie im Kopf der
  /// Unterhaltung.
  /// Eine Zeile: der Spitzname mit der Kurz-ID dahinter (spitznamen.dart),
  /// damit in Liste und Rueckfrage klar ist, an wen es wirklich geht.
  String _weiterleitName(String id) =>
      st.gruppeZu(id)?.name ??
      (st.istNotizen(id) ? t('notes') : kontaktEinzeilig(id));

  Future<void> _weiterleiten(String cid, Message m) async {
    final sperre = st.weiterleitsperreFuer(cid, m);
    if (sperre == Weiterleitsperre.nichtGeholt) {
      _hinweis(t('weiterleiten.erstHolen'));
      return;
    }
    if (sperre != null) return;
    final ziele = st.weiterleitZiele(cid);
    _tastaturBleibtZu();
    final ziel = await zeigeBlatt<String>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.75),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Text(t('weiterleiten.titel'),
                      style: doto(
                          size: 16, weight: FontWeight.w600, color: p.ink)),
                ),
                if (ziele.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    child: Text(t('weiterleiten.keineZiele'),
                        style: mono(size: 12.5, color: p.muted, height: 1.5)),
                  )
                else
                  Flexible(
                    child: ListView(shrinkWrap: true, children: [
                      for (final z in ziele)
                        InkWell(
                          key: ValueKey('weiterleiten-ziel-$z'),
                          onTap: () => Navigator.pop(ctx, z),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 14),
                            child: Row(children: [
                              Expanded(
                                child: Text(_weiterleitName(z),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: mono(size: 13.5, color: p.ink)),
                              ),
                              if (st.gruppeZu(z) != null)
                                marke(t('weiterleiten.gruppe')),
                            ]),
                          ),
                        ),
                    ]),
                  ),
                const SizedBox(height: 6),
              ]),
        ),
      ),
    );
    if (ziel == null || !mounted) return;
    // EINMAL NACHFRAGEN. Ein Fehlgriff in der Liste schickte die Nachricht
    // sonst an die falsche Person — und zuruecknehmen laesst sie sich nur
    // als eigene, innerhalb der Frist.
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        backgroundColor: p.surf,
        title: Text(
            t('weiterleiten.frage').replaceFirst('{name}', _weiterleitName(ziel)),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Wie sie jetzt dasteht: geloescht wird sie auch, waehrend das hier offen ist.
              ListenableBuilder(
                  listenable: st,
                  builder: (_, _) => EmojiText(auszug(st.jetzt(m)),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: mono(size: 12.5, color: p.ink, height: 1.4))),
              const SizedBox(height: 10),
              Text(t('weiterleiten.erklaerung'),
                  style: mono(size: 12, color: p.muted, height: 1.5)),
              if (m.kind == MessageKind.anhang) ...[
                const SizedBox(height: 6),
                Text(t('weiterleiten.erklaerungDatei'),
                    style: mono(size: 12, color: p.muted, height: 1.5)),
              ],
            ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('weiterleiten-ja'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('weiterleiten.aktion'))),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    // Eine Datei braucht ihre Zeit — sonst saehe es aus, als passierte nichts.
    if (m.kind == MessageKind.anhang) _hinweis(t('weiterleiten.laeuft'));
    bool ging;
    try {
      ging = await st.leiteWeiter(cid, m, ziel);
    } catch (_) {
      // Nicht verschlucken: die Meldung unten sagt, dass es nicht ging.
      ging = false;
    }
    if (!mounted) return;
    if (ging) {
      _hinweis(t('weiterleiten.erledigt'));
    } else if (st.weitergeleitetesWartet(ziel)) {
      _hinweis(
          t('weiterleiten.wartet').replaceFirst('{name}', _weiterleitName(ziel)),
          dauer: const Duration(seconds: 6));
    } else if (chatFehlerText() == null) {
      // Steht der Grund schon ueber der Eingabe, genuegt das. Der Fehler einer
      // ANDEREN Unterhaltung steht dort nicht (B-002).
      _hinweis(t('weiterleiten.fehlgeschlagen'));
    }
  }

  /// [zeit] steht unter dem Text: nur die Uhrzeit, wenn der Tag schon in der
  /// Zeile darueber steht (verlauf_teile.dart).
  Widget msgBubble(String cid, Message m, int i, {String? zeit}) {
    final me = m.isMine;
    final time = zeit ?? zeitVon(m.timestamp);
    if (_apple != null) return _appleBlase(cid, m, i, time);
    if (_m3 != null) return _m3Blase(cid, m, i, time);
    // In einer Gruppe steht es je Mitglied hinter den Haken (_zeigeZustellung).
    final nichtDa = _nichtDa(cid, m);
    // Sprachnachrichten gibt es in Fassung 1 noch nicht — der Entwurf zeigte
    // sie, der Kern kennt nur Text. Lieber nichts anzeigen, als etwas
    // vorzutaeuschen — die Darstellung dafuer steht in der Versionsgeschichte
    // und kommt zurueck, sobald es Sprachnachrichten wirklich gibt.
    final bub = _retro != null ? _retroBlase(me) : _deko(
      color: me ? p.tint : p.surf,
      borderRadius: me
          ? const BorderRadius.only(topLeft: Radius.circular(8), topRight: Radius.circular(8), bottomLeft: Radius.circular(8), bottomRight: Radius.circular(2))
          : const BorderRadius.only(topLeft: Radius.circular(8), topRight: Radius.circular(8), bottomLeft: Radius.circular(2), bottomRight: Radius.circular(8)),
      border: me ? Border.all(color: p.tintLine) : null,
    );
    final reaktionen = st.reaktionenZu(cid, m.id);
    final bezug = st.bezugVon(m);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
      // AM RECHNER beim Ueberfahren ein Menueknopf, AM TELEFON nach rechts
      // wischen zum Antworten (chat_gesten.dart). Langdruck und Rechtsklick
      // bleiben, wie sie waren.
      ZeileMitMenueknopf(
        rechts: me,
        knopf: _menueknopf(cid, m),
        blase: _alsNachricht(cid, m, WischZumAntworten(
          onAntworten: !m.widerrufen && _kannSchreiben(cid) ? () => _antworteAuf(m) : null,
          pfeilFarbe: p.accLight,
          child: NachrichtFokus(
          an: _imFenster,
          farbe: p.accent,
          rundung: _retro != null ? 0 : 8,
          onMenue: (stelle) => nachrichtMenue(cid, m, stelle: stelle),
          child: OhneBrowserMenue(child: GestureDetector(
          // Den langen Druck meldet [_alsNachricht]. Von hier kaeme fuer den
          // Rechtsklick auch ein Antippen dazu, das nichts tut.
          excludeFromSemantics: true,
          // Langdruck am Telefon, Rechtsklick am Rechner — dasselbe Menue.
          onLongPress: () => nachrichtMenue(cid, m),
          onSecondaryTapUp: (d) => nachrichtMenue(cid, m, stelle: d.globalPosition),
          child: Container(
            constraints: BoxConstraints(maxWidth: _retro != null ? _retroBlasenbreite : 252),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: bub,
            // In "Retro" so breit wie der Text; dann steht auch die Zeit links darunter.
            child: Column(crossAxisAlignment: _retro != null ? CrossAxisAlignment.start : CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
              ..._blasenInhalt(cid, m, bezug),
              const SizedBox(height: 3),
              _blasenFuss(cid, m, time, nichtDa: nichtDa),
              if (nichtDa) ..._blasenNichtDa(cid, m),
            ]),
          ),
          ))),
        )),
      ),
      if (_istGescheitert(m)) _gescheitertZeile(cid, m),
      if (reaktionen.isNotEmpty) reaktionsLeiste(cid, m, reaktionen),
      ]),
    );
  }

  bool _nichtDa(String cid, Message m) =>
      !Gruppe.istGruppenId(cid) && m.nichtAngekommen(st.relayStand);

  /// Links angeschlagen. Eine Blase von BitDM ist immer gleich breit; eine von
  /// Apple nur so breit wie ihr Text.
  Widget _linksBuendig(Widget kind) =>
      _eigeneForm || _retro != null ? kind : Align(alignment: Alignment.centerLeft, child: kind);

  /// Was in einer Blase steht: Absender, Vermerke, Zitat und der Inhalt selbst.
  List<Widget> _blasenInhalt(String cid, Message m, Message? bezug) {
    final me = m.isMine;
    return [
      // DAS ZITAT KOMMT AUS DEM EIGENEN VERLAUF, nicht aus der
      // Nachricht. Steht die Bezugsnachricht hier nicht (mehr), sagt
      // die Blase das — statt etwas zu zeigen, das der Absender
      // behauptet.
      // IN EINER GRUPPE: wer es geschrieben hat. Ohne das waeren alle
      // fremden Blasen gleich, und niemand wuesste, wer was sagt.
      // (In "Liquid Glass" steht es darueber, einmal je Zug.)
      if (!me && Gruppe.istGruppenId(cid) && !_eigeneForm)
        _linksBuendig(
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            // Mit Spitznamen: der Name, die Kurz-ID dahinter.
            // Antippen zeigt, wer das ist.
            child: ExcludeSemantics(child: GestureDetector(
              key: ValueKey('absender-${m.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => mitgliedBlatt(m.senderId),
              child: absenderZeile(m.senderId),
            )),
          ),
        ),
      // WEITERGELEITET: nur der Vermerk. Wer sie urspruenglich schrieb,
      // weiss diese App gar nicht — es reist nicht mit
      // (Payload.weitergeleitet). Ein Wort statt eines Pfeils, aus
      // demselben Grund wie bei der Naehe unten.
      if (m.weitergeleitet && !m.widerrufen)
        _linksBuendig(
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(t('weiterleiten.vermerk'),
                key: ValueKey('weitergeleitet-${m.id}'),
                style: mono(size: 9.5, color: p.dim)
                    .copyWith(fontStyle: FontStyle.italic)),
          ),
        ),
      // ANTIPPEN SPRINGT DORTHIN, auch wenn sie laengst nicht mehr
      // geladen ist.
      if (m.antwortAuf != null && !m.widerrufen)
        Semantics(
          container: true,
          button: bezug != null,
          label: t('replyTo'),
          child: GestureDetector(
            key: ValueKey('zitat-${m.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: bezug == null
                ? null
                : () => unawaited(st.oeffneChatBeiNachricht(cid, bezug.id)),
            child: Container(
              width: _eigeneForm ? null : double.infinity,
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
              decoration: _deko(
                  color: p.surf2,
                  borderRadius: BorderRadius.circular(_apple == null ? 4 : 9),
                  border: _eigeneForm ? null : Border(left: BorderSide(color: p.accent, width: 2))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // In einer Gruppe auch, WER das gesagt hat.
                if (zitatVon(cid, bezug) case final wer?)
                  Text(wer,
                      key: ValueKey('zitat-von-${m.id}'),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: mono(size: 9.5, weight: FontWeight.w600, color: p.accLight, height: 1.4)),
                EmojiText(bezug == null ? t('replyGone') : auszug(bezug),
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: mono(size: 11, color: p.muted, height: 1.4)),
              ]),
            ),
          ),
        ),
      if (m.widerrufen)
        _linksBuendig(
          Text(me ? t('deletedMine') : t('deletedMsg'),
              style: TextStyle(fontSize: _pt(13), color: p.dim, fontStyle: FontStyle.italic, height: 1.4)),
        )
      else if (m.kind == MessageKind.anhang)
        anhangInhalt(cid, m)
      else if (m.kind == MessageKind.umfrage)
        umfrageInhalt(cid, m)
      else if (m.kind == MessageKind.zahlung)
        zahlungInhalt(cid, m)
      else if (m.kind == MessageKind.zahlungsbeleg)
        belegInhalt(cid, m)
      else
        _linksBuendig(
          entschluesselt(
              m,
              TextStyle(fontSize: _pt(13.5), color: p.ink, height: 1.4),
              _mitLinkHalten(m, FormatierterText(m.text,
                  stil: TextStyle(fontSize: _pt(13.5), color: p.ink, height: 1.4),
                  festStil: mono(size: 12.5, color: p.ink, height: 1.4),
                  verdeckt: p.muted,
                  linkFarbe: p.accLight,
                  onLink: _linkAngetippt))),
        ),
    ];
  }

  /// Die Zeile darunter: Vermerke, Restzeit, Uhrzeit und Haken.
  Widget _blasenFuss(String cid, Message m, String time, {required bool nichtDa}) {
    final me = m.isMine;
    // BRICHT UM statt ueberzulaufen: mit Naehe-Marke, "bearbeitet"
    // und Restzeit wird die Zeile bei grosser Schrift zu lang.
    return Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, children: [
          // DAS EINZIGE, WAS DIE NAEHE SICHTBAR MACHT.
          //
          // Hier steht, wie diese Nachricht gegangen IST — nicht, wo
          // jemand gerade IST. Der Unterschied ist der Grund, warum es
          // an keiner Stelle dieser App eine Anwesenheitsanzeige gibt:
          // ein Punkt am Kontakt waere bequem und verriete jedes Mal,
          // wer neben wem sitzt.
          //
          // Ein Wort statt eines Zeichens. Ein Funkwellen-Glyph waere
          // kuerzer und muesste doch erklaert werden — und ob ihn eine
          // Schrift ueberhaupt hat, weiss man erst auf dem Geraet.
          if (m.ueberNaehe) ...[
            Semantics(
              container: true,
              button: true,
              label: t('viaNearbyTitle'),
              child: GestureDetector(
                onTap: _erklaereNaehe,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 5, vertical: 4),
                  decoration: _deko(
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: p.tintLine)),
                  child: ExcludeSemantics(child: Text(gross(t('viaNearby')),
                      style: mono(
                          size: 8,
                          weight: FontWeight.w600,
                          color: p.accLight,
                          spacing: 0.9))),
                ),
              ),
            ),
          ],
          if (m.sternAm != null && !m.widerrufen) ...[
            if (_eigeneForm)
              Semantics(
                  key: ValueKey('stern-${m.id}'),
                  label: t('n_vorlesen.stern'),
                  child: Zeichen('star.fill', groesse: 9, farbe: p.accLight))
            else
            Text('★', key: ValueKey('stern-${m.id}'),
                semanticsLabel: t('n_vorlesen.stern'),
                style: TextStyle(fontSize: _pt(10), color: p.accLight, height: 1)),
            const SizedBox(width: 5),
          ],
          if (m.bearbeitet && !m.widerrufen) ...[
            Text(t('edited'), style: mono(size: 9.5, color: p.dim)),
            const SizedBox(width: 5),
          ],
          if (m.verfaelltAm != null && !m.widerrufen) ...[
            Restzeituhr(m,
                key: ValueKey('restzeit-${m.id}'),
                text: t,
                stil: mono(size: 9.5, color: p.dim)),
            const SizedBox(width: 5),
          ],
          // GEPLANT: statt der Uhrzeit und der Uhr der Zeitpunkt, zu
          // dem sie hinausgeht — sonst sahe sie aus wie eine, die
          // haengt. IST DIE ZEIT DA, HAENGT SIE WIRKLICH (kein Netz) und
          // bekommt die Uhr wie jede andere.
          if (AppState.nochGeplant(m))
            Text('${t('scheduledFor')} ${zeitVon(m.geplantFuer!)}',
                style: mono(size: 9.5, color: p.accLight))
          else
          Text(time, style: mono(size: 9.5, color: p.dim)),
          // ZURUECKGENOMMEN, BEVOR SIE HINAUSGING: keine Uhr. Sie wird
          // nicht mehr geschickt, die Uhr bliebe fuer immer stehen.
          if (me &&
              !(m.widerrufen && m.status == MessageStatus.sending) &&
              !AppState.nochGeplant(m)) ...[
            const SizedBox(width: 5),
            // Ein Haken je erreichter Stufe: abgeschickt, zugestellt,
            // gelesen. Solange sie noch beim Absender liegt, eine Uhr.
            // In einer Gruppe antippbar (gruppen.dart, tippbareHaken).
            tippbareHaken(cid, m, _hakenZeichen(m, nichtDa: nichtDa),
                ansage: _hakenAnsage(m, nichtDa: nichtDa)),
          ],
        ]);
  }

  /// NIE ABGEHOLT, und der Server hat sie nach zwei Wochen weggeworfen: das
  /// steht hier, statt fuer immer "gesendet".
  List<Widget> _blasenNichtDa(String cid, Message m) => [
        const SizedBox(height: 4),
        // Vorgelesen steht es schon am Zeichen daneben.
        ExcludeSemantics(child: Text(t('relay.nichtDa'),
            key: ValueKey('nicht-da-${m.id}'),
            textAlign: TextAlign.end,
            style: mono(size: 10.5, color: p.ink, height: 1.4))),
        if (_kannSchreiben(cid) && !st.istBlockiert(cid)) ...[
          const SizedBox(height: 5),
          outlineBtn(
              t('relay.nochmal'),
              st.schwebendeKennung != null
                  ? null
                  : () => unawaited(st.nochmalSenden(cid, m)),
              accent: false,
              fontSize: 10.5,
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 8)),
        ],
      ];

  bool _istGescheitert(Message m) =>
      m.isMine && !m.widerrufen && m.status == MessageStatus.failed;

  /// Unter einer Nachricht, die nicht hinausging: was los ist, und der Weg
  /// heraus. Bis 2.2.0 stand dort nur ein "!" — ob das "wichtig" heisst oder
  /// "kaputt", und was man tun kann, sagte niemand.
  ///
  /// Wo man nicht (mehr) schreiben kann, etwa nach dem Austritt aus einer
  /// Gruppe, steht nur, dass sie nicht ankam: noch einmal hilft dort nicht.
  Widget _gescheitertZeile(String cid, Message m) {
    final nochmal = _kannSchreiben(cid);
    final text = nochmal
        ? '${t('n_verlauf.gescheitert')} · ${t('n_verlauf.nochmal')}'
        : t('n_verlauf.gescheitert');
    return Semantics(
      container: true,
      button: nochmal,
      label: text.replaceAll(' · ', '. '),
      child: GestureDetector(
        key: ValueKey('gescheitert-${m.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: nochmal ? () => unawaited(st.erneutSenden(cid, m.id)) : null,
        child: Padding(
          // Unten und links Platz zum Treffen, ohne dass es nach Leere aussieht.
          padding: const EdgeInsets.fromLTRB(24, 6, 2, 10),
          child: ExcludeSemantics(child: Text(text,
              textAlign: TextAlign.end,
              style: mono(size: 11.5, weight: FontWeight.w600, color: p.tintInk))),
        ),
      ),
    );
  }

  /// Die Reaktionen unter einer Blase: je Zeichen eines, mit Anzahl.
  /// Die eigene ist hervorgehoben; antippen nimmt sie zurueck.
  Widget reaktionsLeiste(String cid, Message m, Reaktionen r) {
    final zaehler = <String, int>{};
    for (final z in r.values) {
      zaehler[z] = (zaehler[z] ?? 0) + 1;
    }
    final meine = r[st.meineAdresse];
    // IN EINER GRUPPE ZEIGT ANTIPPEN, WER ES WAR — die eigene nimmt man dort
    // im Blatt zurueck. Im Einzelchat gibt es nur zwei, da bleibt es beim
    // direkten Zuruecknehmen.
    final gruppe = Gruppe.istGruppenId(cid);
    VoidCallback? tun(String z) => gruppe
        ? () => reaktionenBlatt(cid, m)
        : z == meine
            ? () => st.reagiere(cid, m.id, null)
            : null;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Wrap(spacing: 4, children: [
        for (final e in zaehler.entries)
          Semantics(
            // Ein eigener Halt NACH der Nachricht: sonst nimmt ihn die ganze
            // Zeile samt "Heute" auf, und man hoert ihn vorher.
            container: true,
            button: tun(e.key) != null,
            label: gruppe
                ? t('n_gruppen.reaktionAnsage')
                    .replaceFirst('{zeichen}', e.key)
                    .replaceFirst('{n}', '${e.value}')
                : '${e.key} ${e.value}',
            // Sonst liest die Vorleseschrift die Reaktion zweimal: einmal
            // aus diesem Etikett, einmal aus dem Text darunter.
            excludeSemantics: true,
            // Das schliesst auch das Antippen darunter aus — die eigene
            // Reaktion zuruecknehmen geht deshalb hier noch einmal.
            onTap: tun(e.key),
            child: GestureDetector(
              onTap: tun(e.key),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: _retro != null
                    ? _retroReaktion(e.key == meine)
                    : _m3 != null
                    // MIT EINEM SAUM in der Farbe dahinter: sie liegt halb auf der Blase.
                    ? BoxDecoration(
                        color: e.key == meine ? _m3!.s.secondaryContainer : _m3!.s.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: _m3!.blatt, width: 2))
                    : _deko(
                    color: e.key == meine ? p.tint : p.surf,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: e.key == meine ? p.tintLine : p.line)),
                child: EmojiText(e.value > 1 ? '${e.key} ${e.value}' : e.key,
                    style: TextStyle(fontSize: _m3 != null ? 14 : _pt(12), color: _m3 != null ? p.ink : null)),
              ),
            ),
          ),
      ]),
    );
  }

  // ═══════════════════════════════════════════════════════════════ Anhaenge
  //
  // Eine Anhang-Blase zeigt IMMER dasselbe oben — Kaestchen, Name, Groesse —
  // und darunter das, was gerade zu tun ist. Die Reihenfolge bleibt also
  // gleich, waehrend sich der Zustand aendert; nur der untere Teil wechselt.
  // Ein Aufbau, der bei jedem Zustand anders aussieht, laesst eine Liste
  // unruhig wirken, obwohl sich nur eine Zeile bewegt hat.

  /// Laesst eine eintreffende Textnachricht sich sichtbar entschluesseln —
  /// einmal, wenn ihre Blase zum ersten Mal erscheint. Danach [fertig].
  Widget entschluesselt(Message m, TextStyle stil, Widget fertig) {
    if (m.isMine || !st.einstellungen.entschluesseln) return fertig;
    var seit = _entschluesseltSeit[m.id];
    if (seit == null) {
      if (!st.frischeNachrichten.remove(m.id)) return fertig;
      seit = _entschluesseltSeit[m.id] = DateTime.now();
    }
    if (Bewegung.aus(context)) return fertig;
    if (DateTime.now().difference(seit) >= EntschluesselnderText.dauerFuer(m.text)) {
      return fertig;
    }
    return EntschluesselnderText(
      key: ValueKey('entschluesseln-${m.id}'),
      // Der Salat entsteht aus dem SCHLICHTEN Text: sonst stuende ein Spoiler
      // waehrend des Effekts fuer einen Augenblick im Klartext da.
      text: Formatierung.schlicht(m.text),
      stil: stil,
      seit: seit,
      chiffre: _thema.chiffre,
      fertig: fertig,
      inGroesse: _eigeneForm,
    );
  }
}
