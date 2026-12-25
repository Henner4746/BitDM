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
    _zeigeMenue(
      stelle: stelle,
      // Breit genug fuer die sieben Reaktionskreise in einer Reihe.
      breite: 344,
      (ctx) {
        Widget eintrag(String text, VoidCallback tun, {bool warnend = false}) =>
            InkWell(
              onTap: () {
                Navigator.pop(ctx);
                tun();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Text(text,
                    style: mono(size: 13.5, color: warnend ? p.tintInk : p.ink)),
              ),
            );
        Widget reaktion(String z) => Semantics(
              button: true,
              selected: meine == z,
              label: z,
              child: GestureDetector(
                key: ValueKey('reaktion-$z'),
                onTap: () {
                  Navigator.pop(ctx);
                  // Dieselbe noch einmal nimmt sie zurueck — wie bei Signal.
                  st.reagiere(cid, m.id, meine == z ? null : z);
                },
                child: Container(
                  width: 44, height: 44, alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: meine == z ? p.tint : null,
                      shape: BoxShape.circle,
                      border: meine == z ? Border.all(color: p.tintLine) : null),
                  child: EmojiText(z, style: const TextStyle(fontSize: 22)),
                ),
              ),
            );
        return StatefulBuilder(builder: (_, neu) => SafeArea(
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 10),
            if (!m.widerrufen && mitmachen)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                // EIN UMBRUCH STATT EINER ZEILE: mit dem "+" sind es sieben
                // Kreise, und auf einem schmalen Telefon (320 dp) passten sie
                // nicht mehr nebeneinander.
                child: Wrap(alignment: WrapAlignment.spaceEvenly, runSpacing: 4, children: [
                  for (final z in schnellReaktionen) reaktion(z),
                  Semantics(
                    button: true,
                    label: t('chat_bedienung.mehr_reaktionen'),
                    onTap: () => neu(() => mehr = !mehr),
                    excludeSemantics: true,
                    child: GestureDetector(
                      key: const ValueKey('reaktion-mehr'),
                      onTap: () => neu(() => mehr = !mehr),
                      child: Container(
                        width: 44, height: 44, alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: mehr ? p.surf2 : null,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.line)),
                        child: Text(mehr ? '−' : '+',
                            style: TextStyle(color: p.muted, fontSize: 22, fontWeight: FontWeight.w300, height: 1)),
                      ),
                    ),
                  ),
                ]),
              ),
            if (!m.widerrufen && mitmachen && mehr)
              Padding(
                key: const ValueKey('reaktionen-weitere'),
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                child: Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: [
                  for (final z in weitereReaktionen) reaktion(z),
                ]),
              ),
            Container(height: 1, color: p.lineSoft),
            if (_istGescheitert(m) && _kannSchreiben(cid))
              eintrag(t('n_verlauf.nochmal'), () => unawaited(st.erneutSenden(cid, m.id))),
            if (!m.widerrufen && mitmachen)
              eintrag(t('reply'), () => _antworteAuf(m)),
            if (!m.widerrufen && mitmachen)
              eintrag(m.angeheftetAm == null ? t('pinMsg') : t('unpinMsg'),
                  () => st.hefteAn(cid, m.id, m.angeheftetAm == null)),
            if (!m.widerrufen)
              eintrag(m.sternAm == null ? t('star') : t('unstar'),
                  () => st.setzeStern(cid, m.id, m.sternAm == null)),
            if (m.isMine && st.gruppeZu(cid) != null)
              eintrag(t('msgInfo'), () => _zeigeZustellung(cid, m)),
            // Wer das ist, auch ohne Kontakt (gruppen_mitglied.dart).
            if (!m.isMine && Gruppe.istGruppenId(cid))
              eintrag(mitgliedOeffnenText(m.senderId), () => mitgliedBlatt(m.senderId)),
            if (!m.widerrufen && m.kind == MessageKind.text)
              eintrag(t('copyMsg'), () => unawaited(_kopiereText(m.text))),
            // Fuer die Tastatur und das Vorlesen: mitten im Text laesst sich
            // eine Adresse nur mit Finger oder Maus treffen.
            for (final link in _linksIn(m))
              eintrag(t('n_verlauf.linkMenue').replaceFirst('{seite}', link.anzeige),
                  () => _linkAngetippt(link.text)),
            if (speicherbarerAnhang(cid, m) case final a?)
              eintrag(t('n_anhang.speichern'), () => unawaited(anhangWeitergeben(a))),
            if (_weiterleitenAnbieten(cid, m))
              eintrag(t('weiterleiten.aktion'),
                  () => unawaited(_weiterleiten(cid, m))),
            if (AppState.bearbeitbar(m) && mitmachen)
              eintrag(t('edit'), () => _bearbeite(m)),
            if (_umfrageLaeuft(m) && mitmachen)
              eintrag(t('n_zeit.umfrageEnde'), () => unawaited(_beendeUmfrage(cid, m))),
            if (AppState.widerrufbar(m) && mitmachen)
              eintrag(t('deleteAll'), () => _bestaetigeWiderruf(cid, m), warnend: true),
            eintrag(AppState.nochGeplant(m) ? t('n_verlauf.geplantWeg') : t('deleteMe'),
                () => unawaited(_bestaetigeFuerMich(cid, m)), warnend: true),
            const SizedBox(height: 6),
          ])),
        ));
      },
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
              decoration: BoxDecoration(
                  color: p.surf2,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.line)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < 3; i++)
                  Container(
                      width: 3.5, height: 3.5,
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(color: p.muted, shape: BoxShape.circle)),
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
      builder: (ctx) => AlertDialog(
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
    await st.loescheFuerMich(cid, m.id);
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
      builder: (ctx) => AlertDialog(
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
    final ziel = await showModalBottomSheet<String>(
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
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text(
            t('weiterleiten.frage').replaceFirst('{name}', _weiterleitName(ziel)),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EmojiText(auszug(m),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: mono(size: 12.5, color: p.ink, height: 1.4)),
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
    } else if (st.letzterFehler == null) {
      // Mit gesetztem Fehler sagt es schon die Zeile ueber der Eingabe.
      _hinweis(t('weiterleiten.fehlgeschlagen'));
    }
  }

  /// [zeit] steht unter dem Text: nur die Uhrzeit, wenn der Tag schon in der
  /// Zeile darueber steht (verlauf_teile.dart).
  Widget msgBubble(String cid, Message m, int i, {String? zeit}) {
    final me = m.isMine;
    final time = zeit ?? zeitVon(m.timestamp);
    // In einer Gruppe steht es je Mitglied hinter den Haken (_zeigeZustellung).
    final nichtDa =
        !Gruppe.istGruppenId(cid) && m.nichtAngekommen(st.relayStand);
    // Sprachnachrichten gibt es in Fassung 1 noch nicht — der Entwurf zeigte
    // sie, der Kern kennt nur Text. Lieber nichts anzeigen, als etwas
    // vorzutaeuschen — die Darstellung dafuer steht in der Versionsgeschichte
    // und kommt zurueck, sobald es Sprachnachrichten wirklich gibt.
    final bub = BoxDecoration(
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
          child: OhneBrowserMenue(child: GestureDetector(
          // Den langen Druck meldet [_alsNachricht]. Von hier kaeme fuer den
          // Rechtsklick auch ein Antippen dazu, das nichts tut.
          excludeFromSemantics: true,
          // Langdruck am Telefon, Rechtsklick am Rechner — dasselbe Menue.
          onLongPress: () => nachrichtMenue(cid, m),
          onSecondaryTapUp: (d) => nachrichtMenue(cid, m, stelle: d.globalPosition),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 252),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: bub,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
              // DAS ZITAT KOMMT AUS DEM EIGENEN VERLAUF, nicht aus der
              // Nachricht. Steht die Bezugsnachricht hier nicht (mehr), sagt
              // die Blase das — statt etwas zu zeigen, das der Absender
              // behauptet.
              // IN EINER GRUPPE: wer es geschrieben hat. Ohne das waeren alle
              // fremden Blasen gleich, und niemand wuesste, wer was sagt.
              if (!me && Gruppe.istGruppenId(cid))
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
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
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                      decoration: BoxDecoration(
                          color: p.surf2,
                          borderRadius: BorderRadius.circular(4),
                          border: Border(left: BorderSide(color: p.accent, width: 2))),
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(me ? t('deletedMine') : t('deletedMsg'),
                      style: TextStyle(fontSize: 13, color: p.dim, fontStyle: FontStyle.italic, height: 1.4)),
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: entschluesselt(
                      m,
                      TextStyle(fontSize: 13.5, color: p.ink, height: 1.4),
                      _mitLinkHalten(m, FormatierterText(m.text,
                          stil: TextStyle(fontSize: 13.5, color: p.ink, height: 1.4),
                          festStil: mono(size: 12.5, color: p.ink, height: 1.4),
                          verdeckt: p.muted,
                          linkFarbe: p.accLight,
                          onLink: _linkAngetippt))),
                ),
              const SizedBox(height: 3),
              // BRICHT UM statt ueberzulaufen: mit Naehe-Marke, "bearbeitet"
              // und Restzeit wird die Zeile bei grosser Schrift zu lang.
              Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, children: [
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
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: p.tintLine)),
                        child: ExcludeSemantics(child: Text(t('viaNearby').toUpperCase(),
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
                  Text('★', key: ValueKey('stern-${m.id}'),
                      semanticsLabel: t('n_vorlesen.stern'),
                      style: TextStyle(fontSize: 10, color: p.accLight, height: 1)),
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
              ]),
              // NIE ABGEHOLT, und der Server hat sie nach zwei Wochen
              // weggeworfen: das steht hier, statt fuer immer "gesendet".
              if (nichtDa) ...[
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
              ],
            ]),
          ),
          )),
        )),
      ),
      if (_istGescheitert(m)) _gescheitertZeile(cid, m),
      if (reaktionen.isNotEmpty) reaktionsLeiste(cid, m, reaktionen),
      ]),
    );
  }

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
                decoration: BoxDecoration(
                    color: e.key == meine ? p.tint : p.surf,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: e.key == meine ? p.tintLine : p.line)),
                child: EmojiText(e.value > 1 ? '${e.key} ${e.value}' : e.key,
                    style: const TextStyle(fontSize: 12)),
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
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return fertig;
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
    );
  }
}
