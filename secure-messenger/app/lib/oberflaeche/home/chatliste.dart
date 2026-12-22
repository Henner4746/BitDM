// chatliste.dart — Chatliste: Filter, Suche, Anfragen, Update-Karte.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

extension _Chatliste on _HomeState {
  /// Adressen der Unterhaltungen, die in der Liste erscheinen.
  List<String> get contacts => st.aktiveKontakte.map((c) => c.id).toList();

  /// Das Menue an einer Unterhaltung in der Liste. [stelle] ist der Mauszeiger
  /// beim Rechtsklick ([_zeigeMenue]).
  void unterhaltungMenue(String id, {Offset? stelle}) {
    final kontakt = st.kontakte.where((c) => c.id == id).firstOrNull;
    final gruppe = st.gruppeZu(id);
    if (kontakt == null && gruppe == null) return;
    final k = (
      angeheftet: kontakt?.angeheftet ?? gruppe!.angeheftet,
      archiviert: kontakt?.archiviert ?? gruppe!.archiviert,
      stumm: kontakt?.stumm ?? gruppe!.stumm,
    );
    _zeigeMenue(
      stelle: stelle,
      (ctx) {
        Widget eintrag(String text, VoidCallback tun) => InkWell(
              onTap: () {
                Navigator.pop(ctx);
                tun();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Text(text, style: mono(size: 13.5, color: p.ink)),
              ),
            );
        return SafeArea(
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 8),
            eintrag(k.angeheftet ? t('unpin') : t('pin'),
                () => st.setzeOrdnung(id, angeheftet: !k.angeheftet)),
            eintrag(k.archiviert ? t('unarchive') : t('archive'),
                () => unawaited(_archiviere(id, !k.archiviert))),
            eintrag(k.stumm ? t('unmute') : t('mute'),
                () => st.setzeOrdnung(id, stumm: !k.stumm)),
            // NICHT AM OFFENEN CHAT: den sieht man gerade an.
            if (st.ungelesenIn(id) > 0)
              eintrag(t('n_liste.alsGelesen'), () => unawaited(st.markiereGelesen(id)))
            else if (st.offeneUnterhaltung != id && st.vorschauen[id]?.nachricht != null && !st.istNotizen(id))
              eintrag(t('n_liste.alsUngelesen'), () => unawaited(_alsUngelesen(id))),
            eintrag(t('export.menu'), () => unawaited(chatExportieren(id))),
            if (st.vorschauen[id]?.nachricht != null)
              eintrag(t('n_zeit.leeren'), () => unawaited(_leereChat(id))),
            // Nur an einem Gegenueber: die Notizen hat man mit sich selbst,
            // und eine Gruppe hat keine einzelne ID.
            if (kontakt != null && gruppe == null && !st.istNotizen(id))
              eintrag(t('melden.knopf'), () => unawaited(meldeBlatt(id))),
            // Nur an einem Kontakt: eine Gruppe blockiert man nicht, man
            // verlaesst sie, und die Notizen sind man selbst.
            if (kontakt != null && !st.istNotizen(id))
              eintrag(t('blockieren.knopf'), () => _blockiereMitRueckfrage(id)),
            // Erst wenn man nicht mehr dabei ist: vorher verlaesst man sie.
            if (gruppe != null && !gruppe.aktiv)
              eintrag(t('n_gruppen.loeschen'),
                  () => unawaited(_loescheGruppeNachRueckfrage(id))),
            const SizedBox(height: 6),
          ])),
        );
      },
    );
  }

  Future<void> _alsUngelesen(String id) async {
    if (!await st.markiereUngelesen(id)) _hinweis(t('n_liste.nichtsZuLesen'));
  }

  /// Ins Archiv oder zurueck. Mit dem letzten Chat schliesst sich das Archiv:
  /// die leere Liste danach sah aus, als waeren alle Chats weg.
  Future<void> _archiviere(String id, bool archiviert) async {
    await st.setzeOrdnung(id, archiviert: archiviert);
    if (!mounted || !_zeigeArchiv || _imArchiv > 0) return;
    setState(() => _zeigeArchiv = false);
  }

  /// Wie viele Unterhaltungen im Archiv liegen.
  int get _imArchiv =>
      st.aktiveKontakte.where((c) => c.archiviert).length +
      st.gruppen.where((g) => g.archiviert).length;

  /// "Chat exportieren": erst der deutliche Hinweis, dann Text oder Webseite.
  ///
  /// DER HINWEIS KOMMT VOR DEM EXPORT und nennt das Wichtige zuerst: die Datei
  /// ist nicht verschluesselt. Abbrechen laesst alles, wie es war.
  Future<void> chatExportieren(String id) async {
    final art = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('export-dialog'),
        backgroundColor: p.surf,
        title: Text(t('export.title'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Text(t('export.warn'),
            style: mono(size: 12.5, color: p.muted, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('export-html'),
              onPressed: () => Navigator.pop(ctx, 'html'),
              child: Text(t('export.asHtml'))),
          TextButton(
              key: const ValueKey('export-text'),
              onPressed: () => Navigator.pop(ctx, 'text'),
              child: Text(t('export.asText'))),
        ],
      ),
    );
    if (art == null) return;
    final texte = ChatExportTexte(
      kopf: t('export.fileTitle').replaceFirst('{name}', st.exportTitel(id)),
      exportiertAm: t('export.fileDate'),
      hinweis: t('export.fileWarn'),
      ohneEinmal: t('export.fileNoOnce'),
      ich: t('export.me'),
      anhang: t('export.attachment'),
      umfrage: t('export.poll'),
      zahlung: t('export.payment'),
      geloescht: t('export.deleted'),
      leer: t('export.empty'),
    );
    final String? wo;
    try {
      wo = await st.exportiereChat(id,
          texte: texte, sprache: lang, html: art == 'html');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(t('export.failed'))));
      }
      return;
    }
    if (wo != null && mounted) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text('${t('export.saved')} $wo')));
    }
  }

  /// Der Filter, der gerade WIRKT: im Archiv keiner. Die Leiste ist dort
  /// ausgeblendet — ein unsichtbarer Filter liess archivierte Chats einfach
  /// verschwinden, und unter "Archiv" stand dann die Sternliste.
  String get _wirksamerFilter => _zeigeArchiv ? 'alle' : _filter;

  bool _passt(String id, bool gruppe) => switch (_wirksamerFilter) {
        'gruppen' => gruppe,
        'ungelesen' => st.ungelesenIn(id) > 0,
        _ => true,
      };

  /// Der ruhige Hinweis auf eine neue Fassung ueber der Chatliste.
  ///
  /// KEIN ALARM UND KEINE SPERRE: die App bleibt voll benutzbar, und "Spaeter"
  /// nimmt die Karte fuer genau diese Fassung weg (AppState.updateSpaeter).
  /// Im Browser gibt es nichts zu installieren — dort laedt "Neu laden" die
  /// Seite, und der Server liefert die neue Fassung aus.
  Widget updateKarte(String neu) {
    return Container(
      key: const ValueKey('update-hinweis'),
      margin: const EdgeInsets.fromLTRB(17, 8, 17, 0),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
          color: p.surf2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('updateAvail').replaceFirst('{neu}', neu),
            style: mono(size: 12, color: p.ink, height: 1.4)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: outlineBtn(
              kIsWeb ? t('updateReload') : t('updateSite'),
              kIsWeb ? browserNeuLaden : () => _oeffneLink('https://bitdm.net'),
              padding: const EdgeInsets.all(8))),
          const SizedBox(width: 8),
          Expanded(child: outlineBtn(t('updateLater'), () => unawaited(st.updateSpaeter()),
              accent: false, padding: const EdgeInsets.all(8))),
        ]),
      ]),
    );
  }

  /// Der Server laesst dieses Geraet gerade nicht herein und hat gesagt,
  /// warum: was los ist, ob sich die App selbst kuemmert, und was der Nutzer
  /// tun kann. Bis 22.12.2026 stand in all diesen Lagen nur "keine
  /// Verbindung" da.
  Widget absageKarte(RelayAbsage a) {
    final naechster = st.naechsterVersuch;
    final spaeter = naechster != null &&
        naechster.difference(DateTime.now()) > const Duration(minutes: 1);
    return Container(
      key: const ValueKey('relay-absage'),
      margin: const EdgeInsets.fromLTRB(17, 2, 17, 10),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
          color: p.surf2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
            [
              t(switch (a) {
                RelayAbsage.gebremst => 'relay.gebremst',
                RelayAbsage.neueKonten => 'relay.neueKonten',
                RelayAbsage.gesperrt => 'relay.gesperrt',
                RelayAbsage.geraeteVoll => 'relay.geraeteVoll',
                RelayAbsage.relayVoll => 'relay.relayVoll',
                RelayAbsage.ueberlastet => 'relay.ueberlastet',
              }),
              if (spaeter)
                t('relay.naechster')
                    .replaceFirst('{zeit}', ChatExport.uhrzeit(naechster)),
            ].join(' '),
            style: mono(size: 12, color: p.ink, height: 1.4)),
        // Bei der Bremse ohne Knopf: sie gibt in Sekunden nach, und jeder
        // Druck darauf hielte sie laenger zu.
        if (a != RelayAbsage.gebremst) ...[
          const SizedBox(height: 8),
          outlineBtn(t('relay.jetzt'), () => unawaited(st.verbindeJetzt()),
              accent: false, padding: const EdgeInsets.all(8)),
        ],
      ]),
    );
  }

  Widget filterLeiste() {
    const filter = ['alle', 'ungelesen', 'gruppen', 'stern'];
    final namen = {
      'alle': t('filterAll'),
      'ungelesen': t('filterUnread'),
      'gruppen': t('filterGroups'),
      'stern': '★',
    };
    void waehle(String f) {
      setState(() => _filter = f);
      if (f == 'stern') unawaited(st.ladeSterne());
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 4, 17, 2),
      // Umbrechen statt schieben: bei grosser Schrift stand der Stern hinter dem
      // Rand, und mit der Maus kam man nicht an ihn heran.
      child: Wrap(runSpacing: 6, children: [
          for (final f in filter)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Semantics(
                button: true,
                selected: _filter == f,
                label: f == 'stern' ? t('filterStarred') : namen[f],
                excludeSemantics: true,
                // `excludeSemantics` nimmt auch das Antippen des
                // GestureDetector darunter mit — ohne `onTap` hier hatte der
                // Knoten fuer die Vorlesefunktion keine Aktion zum Antippen.
                onTap: () => waehle(f),
                child: GestureDetector(
                  key: ValueKey('filter-$f'),
                  onTap: () => waehle(f),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: _filter == f ? p.tint : Colors.transparent,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: _filter == f ? p.tintLine : p.line),
                    ),
                    child: Text(namen[f]!.toUpperCase(),
                        style: mono(size: 9.5, weight: FontWeight.w600, spacing: 0.9,
                            color: _filter == f ? p.tintInk : p.muted)),
                  ),
                ),
              ),
            ),
      ]),
    );
  }

  /// Alle Unterhaltungen, die [zeigen] will, in der Reihenfolge der Liste:
  /// Kontakte, Gruppen und Notizen gemischt, die mit der neuesten Nachricht
  /// oben ([ordneChats]).
  ///
  /// Bis Dezember 2026 standen erst alle Gruppen, dann alle Kontakte, jeweils
  /// nach dem Tag des Hinzufuegens. Bei zwanzig Chats musste man suchen, wo
  /// etwas Neues war.
  List<String> _chatFolge(bool Function(String id, bool gruppe, bool archiviert) zeigen) =>
      ordneChats([
        for (final k in st.aktiveKontakte)
          if (zeigen(k.id, false, k.archiviert))
            (id: k.id, angeheftet: k.angeheftet, seit: k.addedAt),
        for (final g in st.gruppen)
          if (zeigen(g.id, true, g.archiviert))
            // Wann sie angelegt wurde, steht nur in der Vorschau.
            (id: g.id, angeheftet: g.angeheftet, seit: DateTime.utc(1970)),
      ], st.vorschauen);

  /// Die Zeile einer Unterhaltung.
  ///
  /// ERST GEBAUT, WENN SIE ZU SEHEN IST (der [Builder]): bei dreihundert Chats
  /// entstuenden sonst bei jedem Tastendruck in der Suche und bei jeder neuen
  /// Nachricht dreihundert Zeilen samt gezeichneter Bilder. Der Schluessel
  /// haelt eine Zeile bei ihrer Unterhaltung, wenn sie nach oben rueckt.
  Widget _chatZeile(String id) => Builder(
      key: ValueKey('chat-$id'),
      builder: (_) {
        final g = st.gruppeZu(id);
        return g == null ? contactRow(id) : gruppenZeile(g);
      });

  /// Die Zeit rechts in der Zeile, leer ohne Nachricht.
  String _zeilenZeit(String id) {
    final zeit = st.vorschauen[id]?.zeit;
    return zeit == null ? '' : listenZeit(zeit, jetzt: DateTime.now(), t: t);
  }

  /// Alle Unterhaltungen von oben nach unten, so wie [chatsScreen] sie zeigt —
  /// fuer den Wechsel mit Alt + Pfeil.
  List<String> get _chatReihe => _chatFolge(
      (id, gruppe, archiviert) => archiviert == _zeigeArchiv && _passt(id, gruppe));
  Future<void> acceptReq(String id) async {
    await st.anfrageAnnehmen(id);
    if (!mounted) return;
    await st.unterhaltungOeffnen(id);
    if (!mounted) return;
    setState(() { screen = 'chat'; chat = id; });
    await _frageHinweise('Annahme');
  }

  Future<void> oeffneChat(String id) async {
    // Wer aus der Suche heraus oeffnet, will danach wieder seine Liste sehen.
    _sucheVerlassen();
    setState(() { screen = 'chat'; chat = id; sheet = false; });
    await st.unterhaltungOeffnen(id);
  }

  // ---- CHATS ----
  /// Zeigt, ob die App mit dem Relay verbunden ist.
  ///
  /// DAS FEHLTE BISHER GANZ. Wer eine Nachricht schickte und nichts
  /// zurueckbekam, konnte nicht unterscheiden zwischen "kein Netz" und "der
  /// andere antwortet nicht" — zwei Lagen, die voellig verschiedenes Handeln
  /// verlangen.
  ///
  /// Der Punkt atmet, solange verbunden wird, und steht still, sobald es
  /// steht. Ein Punkt, der dauernd blinkt, macht nervoes; einer, der sich nie
  /// ruehrt, sagt nichts.
  Widget verbindungsPunkt() {
    final (farbe, text, aktiv) = switch (st.verbindung) {
      // Selbst eingeschaltet ist nicht "offline" ([nurNaheZeile]).
      _ when st.einstellungen.nurNahbereich => (p.muted, t('nearOnly'), false),
      ConnectionState.online => (p.accLight, t('connOnline'), false),
      ConnectionState.connecting => (p.muted, t('connConnecting'), true),
      // ABGEWIESEN IST NICHT "KEIN NETZ". Der Relay hat etwa gesagt, dass
      // diese Adresse schon genug Geraete hat (§6) — daran aendert Warten
      // nichts, und die App versucht es auch nicht mehr. Wer hier "keine
      // Verbindung" liest, sucht den Fehler bei seinem WLAN. Was zu tun ist,
      // steht auf der Karte darunter ([absageKarte]).
      ConnectionState.error => (
          p.dim,
          st.geraeteStand == ListenStand.beitrittNoetig ||
                  st.geraeteStand == ListenStand.wartetAufBestaetigung
              ? t('connBeitritt')
              // Der Server war da und hat etwas gesagt: dann steht das hier
              // und nicht "keine Verbindung" (seit 22.12.2026).
              : switch (st.relayAbsage) {
                  RelayAbsage.gebremst => t('relay.kurzGebremst'),
                  RelayAbsage.neueKonten => t('relay.kurzNeueKonten'),
                  RelayAbsage.gesperrt => t('relay.kurzGesperrt'),
                  RelayAbsage.geraeteVoll => t('connGeraeteVoll'),
                  RelayAbsage.relayVoll => t('relay.kurzRelayVoll'),
                  RelayAbsage.ueberlastet => t('relay.kurzUeberlastet'),
                  null => t('connError'),
                },
          false
        ),
      ConnectionState.disconnected => (p.dim, t('connOffline'), false),
    };
    return Row(mainAxisSize: MainAxisSize.min, children: [
      AtmenderPunkt(farbe: farbe, aktiv: aktiv, groesse: 7),
      const SizedBox(width: 6),
      // Kuerzen statt ueberlaufen, wenn die Kopfzeile eng wird (siehe dort):
      // ein abgeschnittenes "KEINE VERBIND…" sagt noch etwas, ein gelb
      // gestreifter Balken nichts.
      Flexible(
        child: AnimatedDefaultTextStyle(
          duration: Bewegung.klein,
          style: mono(size: 10, weight: FontWeight.w500, color: farbe, spacing: 1.1),
          child: Text(text.toUpperCase(),
              maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    ]);
  }

  /// Was das '+' in der Kopfzeile tut. Als Methode, weil [_Bedienbar] die
  /// Handlung zweimal braucht — fuer den Zeiger und fuer den Tipp.
  void _zumHinzufuegen() =>
      setState(() { screen = 'add'; addCtl.clear(); nameCtl.clear(); reqErgebnis = null; });

  /// Die Karte in der leeren Chatliste: drei Schritte und drei Knoepfe.
  /// "Freund einladen" laedt gleich ein ([freundEinladen]). Bis 22.12.2026
  /// fuehrte es nur auf "Meine ID", und dort musste man denselben Knopf noch
  /// einmal suchen.
  Widget _ersteSchritte() => Padding(
        key: const ValueKey('erste-schritte'),
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.surf,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            label6(t('leere_chatliste.titel')),
            _schritt(1, t('leere_chatliste.schritt1_titel'), t('leere_chatliste.schritt1_text')),
            // Gescannt wird nur auf Android; am PC und im Browser gibt es dafuer
            // keinen Knopf ([addScreen]).
            _schritt(2, t('leere_chatliste.schritt2_titel'),
                t(_nurAufAndroid ? 'leere_chatliste.schritt2_text' : 'n_einstieg.schritt2OhneKamera')),
            _schritt(3, t('leere_chatliste.schritt3_titel'), t('leere_chatliste.schritt3_text')),
            outlineBtn(t('leere_chatliste.einladen'), freundEinladen),
            const SizedBox(height: 8),
            outlineBtn(t('leere_chatliste.hinzufuegen'), _zumHinzufuegen, accent: false),
            const SizedBox(height: 8),
            outlineBtn(t('leere_chatliste.wie'), _zeigeSoFunktioniertEs, accent: false),
            const SizedBox(height: 14),
            Text(t('leere_chatliste.geraete'),
                style: mono(size: 11, color: p.dim, height: 1.6)),
          ]),
        ),
      );

  /// Das Blatt "So funktioniert es": ID tauschen, Anfrage, annehmen, schreiben.
  void _zeigeSoFunktioniertEs() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
              key: const ValueKey('so-funktioniert-es'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                label6(t('leere_chatliste.wie_titel')),
                for (final k in const ['wie_1', 'wie_2', 'wie_3', 'wie_4'])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(t('leere_chatliste.$k'),
                        style: mono(size: 12, color: p.ink, height: 1.6)),
                  ),
                const SizedBox(height: 4),
                outlineBtn(t('leere_chatliste.schliessen'), () => Navigator.pop(ctx)),
              ]),
        ),
      ),
    );
  }

  Widget chatsScreen() {
    final chats = _chatFolge(
        (id, gruppe, archiviert) => archiviert == _zeigeArchiv && _passt(id, gruppe));
    bool oben(String id) =>
        st.gruppeZu(id)?.angeheftet ??
        st.kontakte.any((k) => k.id == id && k.angeheftet);
    final angeheftet = chats.takeWhile(oben).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 11, 22, 8),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          // FLEXIBEL, WEIL DIE LINKE SPALTE ENG IST. Im Schreibtisch-Geruest
          // steht diese Kopfzeile in 300 px minus 44 px Rand = 256 px, und
          // darin liegen 'CHATS', der Punkt, sein Text und das '+'. Der neue
          // Fenster-Test hat den Ueberlauf am 30.07.2026 gemeldet: 31 px zu
          // viel (mit der Testschrift, die breiter baut als Doto — auf dem
          // Geraet passt es, aber mit einem langen Text wie "keine
          // Verbindung" nur knapp). Flexible aendert nichts, solange es
          // passt, und laesst den Text kuerzen statt ueberzulaufen.
          Flexible(
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              // Schon gross genug: ganz mitgewachsen, blieb bei doppelter
              // Schrift fuer den Verbindungsstand daneben nichts uebrig.
              MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.6, child: h2(t('chats'))),
              const SizedBox(width: 10),
              Flexible(child: _verbindungsKnopf()),
            ]),
          ),
          // EIGENE BESCHRIFTUNG FUER DIE VORLESEFUNKTION.
          //
          // Ohne sie liest ein Screenreader die ganze Kopfzeile als einen
          // Block vor: "CHATS OFFLINE +". Das Pluszeichen ist der einzige
          // Weg, jemanden hinzuzufuegen, und es hatte keinen Namen.
          // Seit 20.12.2026 aussen um den Knopf (eigener Knoten mit Antippen
          // und Fokus) und ohne das "+" dahinter, das sonst als "plus" mit
          // vorgelesen wurde.
          _knopfAnsage(t('addContact'), true, _Bedienbar(
            imFenster: _imFenster,
            onTap: _zumHinzufuegen,
            bau: (ueber, fokus) => GestureDetector(
              onTap: _zumHinzufuegen,
              child: Container(
                width: 32, height: 32, alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: fokus ? p.wash : null,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: ueber || fokus ? p.accHover : p.accent)),
                child: ExcludeSemantics(
                  child: Text('+', style: TextStyle(color: p.accLight, fontSize: 18, height: 1)),
                ),
              ),
            ),
          )),
        ]),
      ),
      Container(height: 1, color: p.lineSoft),
      if (st.updateHinweis != null) updateKarte(st.updateHinweis!),
      // NICHT IN DER GERAETELISTE: Code eingeben oder alle anderen abmelden
      // (geraete_seite.dart). Ohne das stuende hier nur "keine Verbindung".
      if (st.geraeteStand == ListenStand.beitrittNoetig ||
          st.geraeteStand == ListenStand.wartetAufBestaetigung)
        BeitrittsKarte(st: st, stil: _geraeteStil),
      // VERTIPPT? Zu den eben eingegebenen Woertern kennt der Relay kein
      // Geraet (SEC-H2, RealMessengerCore.wiederhergestelltUnbekannt).
      if (st.wiederhergestelltUnbekannt) unbekannteWoerterKarte(),
      // NACH DEN ZWOELF WOERTERN gleich die Sicherung anbieten — aber nicht,
      // solange sie vertippt sein koennen: dann ginge sie ohnehin nicht auf.
      // Und erst, wenn dieses Geraet dazugehoert: beide Karten zusammen passen
      // auf ein kleines Telefon nicht, und das Angebot uebersteht Neustarts.
      if (st.sicherungAnbieten &&
          !st.wiederhergestelltUnbekannt &&
          st.geraeteStand != ListenStand.beitrittNoetig &&
          st.geraeteStand != ListenStand.wartetAufBestaetigung)
        sicherungAngebotKarte(),
      // EINMAL NACH EINER WOCHE OHNE SICHERUNG (abschaltbar).
      if (st.sicherungErinnerungFaellig) sicherungErinnerungKarte(),
      // SOLANGE ES KEIN APP-PASSWORT GIBT, steht das hier, und zwar ohne
      // Knopf zum Wegklicken: die Identitaet ist in dem Zustand beim
      // naechsten Neuladen weg, und das ist keine Meldung, die man einmal
      // liest und dann vergessen darf.
      if (imBrowser && st.faktoren.isEmpty)
        Padding(
          key: const ValueKey('ohne-passwort'),
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 0),
          child: webHinweis(t('webVolatile'),
              knopf: t('n_browser.passwortJetzt'), beiKnopf: () => methodAct('pw')),
        ),
      suchFeld(),
      if (!_sucht && !_zeigeArchiv) filterLeiste(),
      Expanded(
        child: _sucht
            ? suchErgebnis()
            : _wirksamerFilter == 'stern'
            ? sternListe()
            : ListView(padding: const EdgeInsets.symmetric(vertical: 6), children: [
          // IN DER LISTE und nicht darueber: der Text ist lang, und bei grosser
          // Schrift auf einem kleinen Bildschirm liesse er der Liste keinen
          // Platz. So rollt er mit.
          if (st.einstellungen.nurNahbereich && !_zeigeArchiv) nurNaheZeile(),
          if (st.relayAbsage case final a?
              when st.verbindung == ConnectionState.error ||
                  st.verbindung == ConnectionState.connecting)
            absageKarte(a),
          if (_torPruefen) _torKarte(),
          if (_zeigeArchiv)
            InkWell(
              onTap: () => setState(() => _zeigeArchiv = false),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 8),
                // Vorgelesen ohne das '‹' davor.
                child: Text('‹ ${t('backToChats')}',
                    semanticsLabel: t('backToChats'),
                    style: mono(size: 12, color: p.accLight)),
              ),
            ),
          if (!_zeigeArchiv) ...[
          // EIN FREMDES GERAET MIT MEINEN WOERTERN geht vor allem anderen
          // (geraete_seite.dart).
          if (st.neuesGeraetDa) NeuesGeraetKarte(st: st, stil: _geraeteStil),
          // IN DER LISTE und nicht darueber wie die anderen Karten: bei
          // grosser Schrift bliebe sonst von der Liste nichts uebrig.
          if (_hinweisKarteZeigen)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 10),
              child: _hinweiseAus(wegklickbar: true),
            ),
          for (final k in st.offeneAnfragen) pendingCard(k),
          // Ausgehende Anfragen erscheinen ebenfalls. Vorher waren sie
          // unsichtbar: wer jemanden hinzugefuegt hatte, sah danach eine leere
          // Liste und musste annehmen, es habe nicht funktioniert.
          for (final k in st.eigeneAnfragen) wartendeAnfrage(k),
          ],
          // ANGEHEFTET HEISST GANZ OBEN — ueber beide Arten hinweg, und auch
          // ueber den Verteilerlisten. Die haben keine letzte Nachricht (sie
          // geht in die einzelnen Chats) und stehen deshalb fest dazwischen.
          for (final id in angeheftet) _chatZeile(id),
          if (!_zeigeArchiv && _wirksamerFilter == 'alle')
            for (final v in st.verteiler) verteilerZeile(v),
          for (final id in chats.skip(angeheftet.length)) _chatZeile(id),
          if (!_zeigeArchiv && !st.kontakte.any((k) => st.istNotizen(k.id)) && st.meineAdresse.isNotEmpty)
            InkWell(
              onTap: () async {
                final id = await st.notizenOeffnen();
                if (mounted) oeffneChat(id);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
                child: Text('+ ${t('notes')}', style: mono(size: 12, color: p.accLight)),
              ),
            ),
          // Das Archiv ist ein Eintrag am Ende der Liste, wie bei Signal —
          // und nur, wenn es etwas enthaelt.
          if (!_zeigeArchiv && st.meineAdresse.isNotEmpty)
            InkWell(
              onTap: _legeGruppeAnDialog,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
                child: Text('+ ${t('groupCreate')}', style: mono(size: 12, color: p.accLight)),
              ),
            ),
          if (!_zeigeArchiv && st.meineAdresse.isNotEmpty)
            InkWell(
              key: const ValueKey('verteiler-neu'),
              onTap: _legeVerteilerAnDialog,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 4, 22, 8),
                child: Text('+ ${t('listCreate')}', style: mono(size: 12, color: p.accLight)),
              ),
            ),
          if (!_zeigeArchiv && _imArchiv > 0)
            InkWell(
              onTap: () => setState(() => _zeigeArchiv = true),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
                child: Row(children: [
                  Flexible(
                    child: Text(
                        '${t('archived').toUpperCase()} ($_imArchiv)',
                        style: mono(size: 11, color: p.muted, spacing: 1.2)),
                  ),
                  // SONST MERKT ES NIEMAND: Eine Nachricht in einem
                  // archivierten Chat war von der Liste aus nicht zu sehen.
                  if (_ungelesenImArchiv > 0) ...[
                    const SizedBox(width: 10),
                    Semantics(
                      label: _ungelesenAnsage(_ungelesenImArchiv),
                      child: ExcludeSemantics(child: ungelesenMarke(_ungelesenImArchiv)),
                    ),
                  ],
                ]),
              ),
            ),
          if (contacts.isEmpty && st.offeneAnfragen.isEmpty && st.eigeneAnfragen.isEmpty)
            _ersteSchritte(),
          // Hier stand bis Dezember 2026 "Namen gibt es nicht, auch nicht
          // lokal". Jetzt gibt es sie — nur fuer einen selbst (spitznamen.dart).
          Padding(padding: const EdgeInsets.fromLTRB(22, 16, 22, 16), child: Text(t('spitznamen.liste'), style: mono(size: 11, color: p.dim, height: 1.5))),
        ]),
      ),
    ]);
  }

  Widget unbekannteWoerterKarte() => Padding(
        key: const ValueKey('woerter-unbekannt'),
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _hinweisKasten(t('restoreUnknownId')),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 6, children: [
            outlineBtn(t('restoreUnknownAgain'), _woerterNochmalEingeben,
                padding: const EdgeInsets.all(9)),
            outlineBtn(t('restoreUnknownOk'), st.wiederhergestelltStimmt,
                accent: false, padding: const EdgeInsets.all(9)),
          ]),
        ]),
      );

  Widget pendingCard(Contact k) => Container(
        margin: const EdgeInsets.fromLTRB(17, 8, 17, 11),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(color: p.tint, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.tintLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // DIE GANZE ADRESSE UND DAS BILD DAZU, nicht nur 4…4 Zeichen. Hier
          // entscheidet der Nutzer, wen er annimmt — und acht Zeichen (rund
          // 40 Bit) laden zu einer nachgemachten Adresse ein, die vorne und
          // hinten gleich aussieht (Sicherheitsbewertung vom 23.11.2026,
          // SEC-M7). Das Identicon haengt an der ganzen Adresse; es ist
          // dasselbe, das spaeter am Chat steht.
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Identicon(k.id, 36, avp, 7),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(kontaktTitel(k.id), maxLines: 2, overflow: TextOverflow.ellipsis, style: doto(size: 13, weight: FontWeight.w600, color: p.tintInk, spacing: 0.8)),
                const SizedBox(height: 3),
                SelectableText(adresseFormatiert(k.id),
                    key: ValueKey('anfrage-adresse-${k.id}'),
                    style: mono(size: 10.5, color: p.tintInk, height: 1.45)),
              ]),
            ),
          ]),
          const SizedBox(height: 6),
          Text(t('wantsChat'), style: mono(size: 11.5, color: p.muted)),
          const SizedBox(height: 8),
          // Annehmen und Ablehnen stehen IN der Chatliste und sind echte
          // Knoepfe — also auch durch [_Bedienbar]. Nicht auf `smallBtn`
          // umgestellt: dessen Masse sind andere, und das waere eine
          // Layout-Aenderung am Telefon fuer nichts. Die Knopf-Ansage
          // (`_knopfAnsage`) gilt trotzdem: hier entscheidet sich, wen man
          // annimmt.
          //
          // EIN UMBRUCH STATT EINER REIHE, seit "Melden" dazukam: drei Knoepfe
          // passen am schmalen Telefon mit grosser Schrift nicht mehr in eine
          // Zeile. Bei normaler Schrift sieht es aus wie vorher.
          Wrap(spacing: 8, runSpacing: 8, children: [
            _knopfAnsage(t('accept'), true, _Bedienbar(
              imFenster: _imFenster,
              onTap: () => acceptReq(k.id),
              bau: (ueber, fokus) => GestureDetector(
                onTap: () => acceptReq(k.id),
                child: ExcludeSemantics(child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(color: fokus ? p.wash : null, borderRadius: BorderRadius.circular(4), border: Border.all(color: ueber || fokus ? p.accHover : p.accent)),
                  child: Text(t('accept').toUpperCase(), style: mono(size: 11, weight: FontWeight.w600, color: p.ink, spacing: 1.2)),
                )),
              ),
            )),
            _knopfAnsage(t('decline'), true, _Bedienbar(
              imFenster: _imFenster,
              onTap: () => unawaited(_lehneAb(k.id)),
              bau: (ueber, fokus) => GestureDetector(
                onTap: () => unawaited(_lehneAb(k.id)),
                child: ExcludeSemantics(child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(color: fokus ? p.wash : null, borderRadius: BorderRadius.circular(4), border: Border.all(color: ueber || fokus ? p.accHover : p.line)),
                  child: Text(t('decline').toUpperCase(), style: mono(size: 11, color: p.muted, spacing: 1.2)),
                )),
              ),
            )),
            // MELDEN (Paket "melden", winget 2.12): fuer Werbung, Betrug und
            // Belaestigung, die als Anfrage kommen. Aendert an der Anfrage
            // nichts — annehmen oder ablehnen bleibt eine eigene Wahl.
            _knopfAnsage(t('melden.knopf'), true, _Bedienbar(
              imFenster: _imFenster,
              onTap: () => meldeBlatt(k.id),
              bau: (ueber, fokus) => GestureDetector(
                key: ValueKey('anfrage-melden-${k.id}'),
                onTap: () => meldeBlatt(k.id),
                child: ExcludeSemantics(child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(color: fokus ? p.wash : null, borderRadius: BorderRadius.circular(4), border: Border.all(color: ueber || fokus ? p.accHover : p.line)),
                  child: Text(t('melden.knopf').toUpperCase(), style: mono(size: 11, color: p.muted, spacing: 1.2)),
                )),
              ),
            )),
            anfrageNameKnopf(k.id),
          ]),
          anfrageBlockierenKnopf(k),
        ]),
      );

  /// Ablehnen nimmt den ganzen Verlauf mit. Fragt jemand neu an, mit dem es
  /// schon ein Gespraech gibt (neues Handy, Kontakt drueben geloescht), waere
  /// das mit einem Tipp weg — deshalb dann erst fragen.
  Future<void> _lehneAb(String id) async {
    if (await st.schonGeschriebenMit(id)) {
      if (!mounted) return;
      final ja = await _frageLoeschen(
        schluessel: 'ablehnen-frage',
        titel: t('n_kontaktweg.ablehnenTitel'),
        text: t('n_kontaktweg.ablehnenText'),
        nein: t('cancel'),
        ja: t('n_kontaktweg.ablehnenJa'),
      );
      if (!ja || !mounted) return;
    }
    await st.anfrageAblehnen(id);
  }

  /// "Entwurf: …" statt der letzten Nachricht, wie bei WhatsApp und Signal —
  /// sonst weiss niemand, in welchem Chat der halbe Satz liegt. Nicht fuer den
  /// offenen Chat: dessen Feld sieht man.
  String? _entwurfZeile(String id) {
    final e = screen == 'chat' && chat == id ? null : st.entwuerfe[id];
    if (e == null || e.text.trim().isEmpty) return null;
    return t('n_zeit.entwurf').replaceFirst('{text}', Formatierung.schlicht(e.text.trim()));
  }

  Widget contactRow(String id) {
    final letzte = st.vorschauen[id]?.nachricht;
    // Leere Notizen sind kein "neuer Kontakt" — das stand dort bis 25.09.2026.
    final last = _entwurfZeile(id) ?? (letzte == null
        ? (st.istNotizen(id) ? t('notesEmpty') : t('newContact'))
        : auszug(letzte));
    final k = st.kontakte.where((c) => c.id == id).firstOrNull;
    final marken = [
      if (k?.angeheftet ?? false) t('pinnedTag'),
      if (k?.stumm ?? false) t('mutedTag'),
    ];
    final time = _zeilenZeit(id);
    // Ungelesen: die letzte Nachricht kam von der Gegenstelle und diese
    // Unterhaltung ist gerade nicht offen.
    // DIE ECHTE ZAHL statt "die letzte Nachricht ist fremd": die alte Regel
    // liess den Punkt stehen, bis man selbst antwortete, und blendete ihn fuer
    // die zuletzt geoeffnete Unterhaltung aus, auch nachdem man sie verlassen
    // hatte.
    final zahl = (screen == 'chat' && chat == id) ? 0 : st.ungelesenIn(id);
    // Die Zeilen der Chatliste sind die am haeufigsten angetippten der App und
    // waren im Fenster die letzten ohne Zeiger, Ueberfahren und Tab. Die
    // Fuellung ist die Rueckmeldung: die Zeile hat keinen Rahmen, den man
    // faerben koennte, und ein neuer haette sie um 1 px verschoben.
    return Semantics(
      container: true,
      button: true,
      selected: _offenDaneben(id) ? true : null,
      label: _zeilenAnsage(
          _ansageName(id), zahl, last, time, marken),
      child: _Bedienbar(
      imFenster: _imFenster,
      onTap: () => oeffneChat(id),
      bau: (ueber, fokus) => OhneBrowserMenue(child: GestureDetector(
      onTap: () => oeffneChat(id),
      // Langdruck am Telefon, Rechtsklick am Rechner — dasselbe Menue.
      onLongPress: () => unterhaltungMenue(id),
      onSecondaryTapUp: (d) => unterhaltungMenue(id, stelle: d.globalPosition),
      // Die Ansage steht oben in einem Satz; die Texte der Zeile wuerden
      // sie nur ein zweites Mal und in anderer Reihenfolge vorlesen.
      child: ExcludeSemantics(child: Container(
        color: ueber || fokus
            ? p.wash
            : (_offenDaneben(id) ? p.surf2 : Colors.transparent),
        foregroundDecoration: _offenStreifen(id),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
        child: Row(children: [
          Identicon(id, 40, avp, 8),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // DER SPITZNAME OBEN, DIE KURZ-ID DARUNTER (spitznamen.dart).
              Text(st.istNotizen(id) ? t('notes') : kontaktTitel(id), maxLines: 1, overflow: TextOverflow.ellipsis, style: doto(size: 15, weight: FontWeight.w600, color: p.ink, spacing: 0.8, height: 1.1)),
              if (!st.istNotizen(id)) ...kurzIdUnterName(id),
              const SizedBox(height: 3),
              Text(last, maxLines: 1, overflow: TextOverflow.ellipsis, style: mono(size: 12, color: p.dim)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(time, style: mono(size: 10.5, color: p.dim)),
            const SizedBox(height: 6),
            if (marken.isNotEmpty) ...[
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (final mk in marken) Padding(padding: const EdgeInsets.only(left: 4), child: marke(mk)),
              ]),
              const SizedBox(height: 4),
            ],
            ungelesenMarke(zahl),
          ]),
        ]),
      )),
      )),
      ),
    );
  }

  /// Wie die Vorlesefunktion eine Unterhaltung nennt.
  ///
  /// MIT SCREENREADER KLANGEN ALLE KONTAKTE GLEICH: jede Zeile begann mit
  /// einer Kurz-ID wie "UBLF…5DR5" (Erstnutzer-Bewertung vom 20.12.2026).
  /// Hat der Nutzer einem Kontakt einen eigenen Namen gegeben, kommt der
  /// zuerst. Er liegt nur auf den eigenen Geraeten ([Contact.displayName]); die
  /// Ansage aendert daran nichts. Sonst bleibt es die Kurz-ID, wie sie auch
  /// zu sehen ist.
  ///
  /// DERSELBE NAME WIE IN DER ZEILE: [kontaktTitel] (spitznamen.dart) ist die
  /// eine Stelle, die Spitzname oder Kurz-ID waehlt. Eine eigene Regel hier
  /// koennte die sichtbare Zeile und die Ansage auseinanderlaufen lassen.
  String _ansageName(String id) =>
      st.istNotizen(id) ? t('notes') : kontaktTitel(id);

  /// Alles Ungelesene in archivierten Chats zusammen.
  int get _ungelesenImArchiv => [
        for (final k in st.aktiveKontakte)
          if (k.archiviert) st.ungelesenIn(k.id),
        for (final g in st.gruppen)
          if (g.archiviert) st.ungelesenIn(g.id),
      ].fold(0, (summe, n) => summe + n);

  /// "3 ungelesene Nachrichten" — die echte Zahl, auch wo die Pille "99+"
  /// zeigt. Leer, wenn nichts ungelesen ist.
  String _ungelesenAnsage(int zahl) => zahl <= 0
      ? ''
      : zahl == 1
          ? t('barrierefreiheit_semantik.ungelesenEins')
          : t('barrierefreiheit_semantik.ungelesenViele')
              .replaceFirst('{n}', '$zahl');

  /// Eine Zeile der Chatliste als ein Satz: Name, Ungelesenes, letzte
  /// Nachricht, Zeit, Marken. In dieser Reihenfolge, weil man beim Durchgehen
  /// der Liste zuerst wissen will, WER, und dann, ob etwas Neues da ist.
  String _zeilenAnsage(String name, int ungelesen, String letzte, String zeit,
          List<String> marken) =>
      [
        name,
        if (ungelesen > 0) _ungelesenAnsage(ungelesen),
        if (letzte.trim().isNotEmpty) letzte,
        if (zeit.isNotEmpty) zeit,
        ...marken,
      ].join(', ');
}
