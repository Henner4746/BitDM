// identitaet.dart — Identitaet anlegen, zwoelf Woerter, eigene Adresse.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
// SICHERHEITSRELEVANT: wer die Sperre prueft, liest home.dart, sperre.dart
// und zugriff.dart und sucht in den uebrigen Teilen nach frischBestaetigt.
part of '../home.dart';

/// Wie lange ein TEIL der zwoelf Woerter (wiederherstellung.dart) in der
/// Zwischenablage bleibt. Die ganzen Woerter bleiben [GeheimeAblage.frist].
///
/// Die Zwischenablage lesen andere Apps, Tastaturen und auf manchen
/// Telefonen auch die Cloud-Synchronisation; ein Teil der zwoelf Woerter
/// hat dort nichts auf Dauer verloren.
const Duration ablageFrist = Duration(seconds: 30);

extension _Identitaet on _HomeState {
  /// Nimmt das Fenster von [ctx] sofort weg, ohne Ausblenden: beim Zurueckkommen
  /// waeren die Woerter sonst noch einen Augenblick zu sehen.
  void _nimmFensterWeg(BuildContext ctx) {
    if (!ctx.mounted) return;
    final seite = ModalRoute.of(ctx);
    if (seite != null && seite.isActive) Navigator.of(ctx).removeRoute(seite);
  }

  /// Legt eine echte Identitaet an und zeigt danach die zwoelf Woerter.
  ///
  /// Der Entwurf sprang von hier direkt zu den Anmeldeverfahren. Das ging
  /// nicht: die Phrase ist der EINZIGE Weg zurueck, wenn das Telefon weg ist,
  /// und wer sie nie zu sehen bekommt, verliert seine Identitaet beim ersten
  /// kaputten Bildschirm. Deshalb liegt jetzt ein Schritt dazwischen.
  ///
  /// EIN DOPPELKLICK LEGT EINMAL AN. Gefragt wird, ob [screen] noch
  /// 'onboard' ist, und nicht, ob gerade etwas laeuft: im Browser rechnet das
  /// Anlegen auf demselben Faden, der auch zeichnet. Der zweite Klick kommt
  /// dann oft erst an, wenn die Identitaet schon FERTIG ist, trifft aber noch
  /// den alten Knopf. Bis 21.12.2026 setzte er den Bildschirm zurueck auf
  /// "wird angelegt", der Kern warf ("es gibt bereits eine Identitaet"), und
  /// dabei blieb es.
  Future<void> doCreate() async {
    if (screen != 'onboard') return;
    phraseCtl.clear();
    _probe?.vergiss();
    setState(() {
      screen = 'creating';
      _anlegenGescheitert = false;
      wiped = false;
      woerterKopiert = null;
      _probe = null;
      _probeFalsch = const [];
      _probeGeschafft = false;
      _schutzNachUmzug = false;
    });
    // In DIESEM Lauf steht die Kontrolle auf dem Weg; erinnert wird erst beim
    // naechsten Start ([_erinnereAnWoerter]).
    _woerterErinnert = true;
    try {
      try {
        await st.identitaetAnlegen(kontrolleOffen: true);
      } on AlteDatenException {
        // Hier liegen noch verschluesselte Nachrichten. Bis 2.2.0 loeschte
        // dieser Knopf sie ohne ein Wort.
        if (!mounted) return;
        final wahl = await _frageAlteDaten();
        if (!mounted) return;
        if (wahl != _AlteDatenWahl.loeschen) {
          setState(() => screen = 'onboard');
          if (wahl == _AlteDatenWahl.woerter) _zurWiederherstellung();
          return;
        }
        await st.identitaetAnlegen(alteDatenVerwerfen: true, kontrolleOffen: true);
      }
    } on Object {
      // STEHEN DIE WOERTER SCHON DA, gibt es die Identitaet, und es scheiterte
      // nur etwas danach: dann muss man sie sehen. Sonst zurueck an den
      // Anfang, von dort geht es noch einmal — der Kern laesst nach einem
      // Fehlschlag nichts liegen (RealMessengerCore._nimmZurueck).
      if (st.frischePhrase == null) {
        if (!mounted) return;
        setState(() {
          screen = 'onboard';
          _anlegenGescheitert = true;
        });
        return;
      }
    }
    if (!mounted) return;
    setState(() => screen = 'phrase');
  }

  /// Zeigt die zwoelf Woerter — nach frischer Anmeldung und mit erzwungenem
  /// Screenshot-Schutz, gleich was in den Einstellungen steht.
  Future<void> _zeigeWoerter() async {
    if (!await frischBestaetigt()) return;
    final List<String> woerter;
    try {
      woerter = await st.phraseAusEinstellungen();
    } catch (_) {
      _hinweis(t('phraseShowFailed'));
      return;
    }
    if (!mounted) return;
    await st.geheimnisSichtbar(true);
    // Ob in DIESEM Dialog schon kopiert wurde — fuer den Hinweis darunter.
    // Lokal und nicht im _HomeState: jedes Oeffnen faengt ohne an.
    DateTime? kopiert;
    try {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, neu) {
            _woerterZu = () => _nimmFensterWeg(ctx);
            return Rueckfrage(
              key: const ValueKey('woerter-dialog'),
              backgroundColor: p.surf,
              title: Text(t('phraseTitle'), style: doto(size: 17, color: p.ink)),
              content: SizedBox(
                width: 340,
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t('phraseShowWarn'), style: mono(size: 11.5, color: p.tintInk, height: 1.5)),
                    const SizedBox(height: 12),
                    _woerterListe(woerter, imDialog: true),
                    const SizedBox(height: 12),
                    ..._woerterKopierknopf(woerter, kopiert, () {
                      if (ctx.mounted) neu(() => kopiert = Home.jetzt());
                    }),
                  ]),
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('close'))),
              ],
            );
          },
        ),
      );
    } finally {
      _woerterZu = null;
      await st.geheimnisSichtbar(false);
    }
  }

  /// Die Zeile "Deine 12 Woerter zeigen" in den Einstellungen.
  ///
  /// DIE ZWOELF WOERTER NOCH EINMAL. Zuerst standen sie genau einmal da,
  /// direkt nach dem Anlegen; wer sie damals nicht sauber notiert hatte, kam
  /// nie wieder heran — obwohl die App sie die ganze Zeit hatte. Hinter einer
  /// frischen Anmeldung und mit Screenshot-Schutz ([_zeigeWoerter]).
  Widget _woerterZeile() => KeyedSubtree(
        key: const ValueKey('woerter-zeigen'),
        child: settingCard(
          onTap: _zeigeWoerter,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('phraseShow'), style: _zeilenTitel),
                Text(t('phraseShowSub'), style: mono(size: 11, color: p.dim)),
              ]),
            ),
            _weiterPfeil,
          ]),
        ),
      );

  /// Alles, was jemand Zeichen fuer Zeichen abschreibt oder vergleicht:
  /// Woerter, eigene ID, Pruefnummer.
  ///
  /// NICHT IN DER PUNKTSCHRIFT ([doto]). Deren Punkte sind in dieser Groesse so
  /// fein, dass vom Kontrast 14 rund 3 uebrig blieb, und 0 und O, 5 und S
  /// sehen sich darin aehnlich (Nachttest t12-5). Doto bleibt den
  /// Ueberschriften.
  TextStyle _abschreibStil({double size = 17, Color? color, double spacing = 0.4}) =>
      _alsKennung(mono(size: size, weight: FontWeight.w500, color: color ?? p.ink, spacing: spacing));

  /// Die zwoelf Woerter mit ihren Nummern — auf 'phrase' und in den Dialogen.
  ///
  /// JEDES WORT IN EINER ZEILE, bei jeder Schriftgroesse: gemessen wird das
  /// laengste Wort, und passen keine zwei Kaesten nebeneinander, steht einer
  /// je Zeile da ([_zweiSpaltenGitter]). Auch die Nummer waechst mit; in
  /// festen 20 Punkten brach die "12" bei grosser Schrift um.
  Widget _woerterListe(List<String> woerter, {bool imDialog = false}) {
    final wortStil = _abschreibStil(size: imDialog ? 15 : 17);
    final nummerStil = mono(size: 10, color: p.dim);
    final rand = imDialog ? 9.0 : 11.0;
    var nummer = _textBreite('12', nummerStil) + 6;
    if (nummer < 20) nummer = 20;
    return _zweiSpaltenGitter(
      woerter.length,
      (i) => Container(
        padding: EdgeInsets.symmetric(horizontal: rand, vertical: imDialog ? 7 : 9),
        decoration: _deko(color: p.surf2, borderRadius: BorderRadius.circular(4)),
        child: Row(children: [
          SizedBox(width: nummer, child: Text('${i + 1}', style: nummerStil)),
          Expanded(child: Text(woerter[i], style: wortStil)),
        ]),
      ),
      mindestBreite: 2 * rand + nummer + _breitestes(woerter, wortStil),
    );
  }

  /// Wie breit [text] in einer Zeile wird — mit der Schriftgroesse, die
  /// System und Einstellungen gerade verlangen.
  double _textBreite(String text, TextStyle stil) {
    final maler = TextPainter(
      text: TextSpan(text: text, style: stil),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final breite = maler.width.ceilToDouble();
    maler.dispose();
    return breite;
  }

  double _breitestes(Iterable<String> texte, TextStyle stil) => texte
      .map((w) => _textBreite(w, stil))
      .fold(0, (a, b) => a > b ? a : b);

  /// Der Knopf "Kopieren" unter den zwoelf Woertern, und nach dem Kopieren
  /// der Hinweis darunter — auf 'phrase' und im Dialog der Einstellungen.
  ///
  /// DER HINWEIS STEHT AM KNOPF und nicht als Leiste am unteren Rand: im
  /// Dialog laege die Leiste hinter dessen Abdunklung, und auf 'phrase' weit
  /// weg von dem, worauf er sich bezieht. ER GEHT MIT DER FRIST: "Wird in 60 s
  /// geloescht" stand sonst noch minutenlang da, und niemand wusste, ob es
  /// geschehen ist. Nur wo die Ablage nicht sicher geleert wird (im Browser),
  /// bleibt er stehen, denn dort gilt er weiter.
  ///
  /// [kopiert]: wann zuletzt. Jedes Kopieren beginnt die Frist von vorn, ein
  /// neues Bild derselben Woerter nicht.
  ///
  /// NICHT HERVORGEHOBEN (accent: false): der Hauptweg bleibt Papier, und auf
  /// 'phrase' ist der Hauptknopf "Habe ich notiert".
  List<Widget> _woerterKopierknopf(
      List<String> woerter, DateTime? kopiert, VoidCallback danach) {
    final rest = kopiert == null || !GeheimeAblage.leertSicher
        ? null
        : GeheimeAblage.frist - Home.jetzt().difference(kopiert);
    return [
      KeyedSubtree(
        key: const ValueKey('woerter-kopieren'),
        child: _knopfBreite(outlineBtn(
          t('copy'),
          woerter.isEmpty
              ? null
              : () async {
                  // Mit einfachen Leerzeichen, klein, ohne Nummern — so nimmt
                  // sie jede Wiederherstellung an, auch die dieser App.
                  final ok = await GeheimeAblage.kopiere(woerter.join(' '));
                  if (!mounted) return;
                  if (!ok) {
                    _hinweis(t('copySecretFailed'));
                    return;
                  }
                  danach();
                },
          accent: false,
          padding: const EdgeInsets.all(11),
          weight: FontWeight.w400,
        )),
      ),
      if (kopiert != null && (rest == null || rest > Duration.zero))
        _Fluechtig(
          key: ValueKey('kopiert-$kopiert'),
          dauer: rest,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                t(GeheimeAblage.leertSicher ? 'copiedWords' : 'copiedWordsWeb')
                    .replaceFirst('{s}', '${((rest?.inMilliseconds ?? 0) / 1000).ceil()}'),
                key: const ValueKey('woerter-kopiert'),
                style: mono(size: 11, color: p.tintInk, height: 1.5),
              ),
            ),
          ),
        ),
    ];
  }

  /// Die eigene Adresse, wie der Entwurf sie zeigt: Vierergruppen mit
  /// Bindestrichen. Solange noch keine Identitaet da ist, bleibt es leer.
  String get meineAdresseAnzeige =>
      st.meineAdresse.isEmpty ? '' : adresseFormatiert(st.meineAdresse);

  void copyId() {
    if (st.meineAdresse.isEmpty) return;
    // MIT Bindestrichen, genau wie die App sie ueberall zeigt.
    //
    // Bis zum 25.07.2026 ging die rohe Adresse in die Zwischenablage. Das war
    // gut gemeint — sie sollte anderswo ohne Nacharbeit funktionieren — hatte
    // aber eine Folge, die einen Tester gekostet hat: das Beispiel im
    // Eingabefeld zeigte Striche, das Eingefuegte hatte keine, und es sah aus,
    // als waere beim Kopieren etwas schiefgegangen.
    //
    // Die Striche schaden nirgends: jedes Eingabefeld dieser App entfernt sie
    // wieder, und ueber 56 Zeichen hinweg machen sie den Unterschied zwischen
    // lesbar und nicht lesbar. Im QR-Code steht weiterhin die rohe Adresse —
    // dort zaehlt Dichte, nicht Lesbarkeit.
    Clipboard.setData(ClipboardData(text: adresseFormatiert(st.meineAdresse)));
    setState(() => copied = true);
    Future.delayed(const Duration(milliseconds: 1400), () { if (mounted) setState(() => copied = false); });
  }

  /// "Freund einladen": das Blatt mit QR-Code, Link und Bild
  /// (einladen_blatt.dart). Auf Android und dem iPhone steht Mail im Teilen-Dialog, sonst
  /// bekommt das Blatt einen Knopf dafuer.
  Future<void> freundEinladen() async {
    if (st.meineAdresse.isEmpty) return;
    final eingeladen = await zeigeEinladenBlatt(context, st,
        perMail: _teilenDialogDa ? null : freundPerMail);
    // Erst wenn das Blatt zu ist: wer eingeladen hat, wartet auf eine Antwort.
    // Wer es nur angesehen hat, nicht (Nachttest r10, 22.12.2026).
    if (eingeladen && mounted) await _frageHinweise('Einladung');
  }

  /// "Per E-Mail": oeffnet einen Entwurf im Mailprogramm, nur mit Betreff und
  /// Text, ohne Empfaenger. Gesendet wird er vom Menschen. Rueckgabe: ob ein
  /// Mailprogramm da war.
  Future<bool> freundPerMail() async {
    final link = einladungsMailto(st.meineAdresse, lang);
    try {
      // Wie bei der Wallet (zahlung.dart): Linux und Windows melden bei
      // launchUrl auch Erfolg, wenn kein Programm zustaendig ist.
      if (!kIsWeb && !await _Zahlung._hatZustaendigen(link.scheme)) return false;
      return await launchUrl(link, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }

  // ---- ONBOARD ----
  Widget onboardScreen() {
    // Im Browser steht anderes im Vordergrund (home/browser_start.dart).
    if (imBrowser) return _apple == null ? _browserStart() : _glasBrowserStart();
    if (_apple != null) return _appleWillkommen();
    return LayoutBuilder(builder: (ctx, con) {
      // IM FENSTER OBEN ANSCHLAGEN. Der Inhalt ist etwa 700 px hoch; in dem
      // 984x1040 grossen Fenster vom 30.07.2026 blieben durch die Zentrierung
      // oben und unten je ueber 160 px tote Flaeche, die die Seitenlinien der
      // Spalte als fast leeren Kasten mitzeichneten.
      //
      // Damit fallen ConstrainedBox und IntrinsicHeight im Fenster weg: sie
      // sind nur fuer die Zentrierung auf niedrigen Telefonen da, und
      // IntrinsicHeight kostet bei jedem Aufbau einen zweiten Layout-Durchgang
      // ueber den ganzen Teilbaum.
      //
      // PASST ES AM TELEFON NICHT AUF EIN BILD, stehen die Knoepfe fest unten,
      // wie im Browser (browser_start.dart). Bei grosser Schrift lag
      // "Identitaet erstellen" sonst unter dem Rand, und nichts sagte, dass da
      // noch etwas kommt (Nachttest t12-13). Reicht der Platz nur fuer einen,
      // bleibt der zweite Weg im Text; im Querformat rollt alles.
      final skala = MediaQuery.textScalerOf(ctx).scale(13) / 13;
      final fest = !_imFenster &&
          con.maxHeight < 700 * skala &&
          con.maxHeight - 20 - 70 * skala >= 200;
      final beideFest = fest && con.maxHeight - 40 - 130 * skala >= 280;
      final erstellen = _knopfBreite(
          outlineBtn(t('create'), doCreate, padding: const EdgeInsets.all(15), fontSize: 13));
      final zurueckholen = [
        _knopfBreite(outlineBtn(t('restoreLink'), _zurWiederherstellung,
            accent: false,
            textColor: p.ink,
            padding: const EdgeInsets.all(15),
            fontSize: 13)),
        const SizedBox(height: 8),
        Text(t('restoreLinkSub'), style: mono(size: 11, color: p.dim, height: 1.5)),
      ];
      final Widget inhalt = Padding(
              // 40 px Kopfabstand im Fenster, gemessen an 1040 px Fensterhoehe:
              // weniger klebte das Zeichen an der Fensterkante, mehr fing an,
              // wieder wie Zentrierung auszusehen. Die 22 sind der Rand der
              // Abfolgen (Masse.rand).
              padding: EdgeInsets.fromLTRB(22, _imFenster ? 40 : 22, 22, 22),
              child: Column(
                mainAxisAlignment: _imFenster
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46, height: 46, alignment: Alignment.center,
                    decoration: _deko(color: p.tint, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.tintLine)),
                    child: Text('B', style: doto(size: 22, weight: FontWeight.w900, color: p.accLight)),
                  ),
                  const SizedBox(height: 16),
                  // DIE UEBERSCHRIFT WAECHST NICHT MIT. [_schriftFaktor] ist
                  // fuer Lesetext gedacht; 36 mal 1.15 waeren 41 pt und
                  // brachen "SECURE MESSAGING" in der 560er Spalte um. 28 mal
                  // 1.15 sind 32 pt — im Fenster also bewusst KLEINER als auf
                  // dem Telefon, wo die Ueberschrift den ganzen Bildschirm
                  // traegt (30.07.2026).
                  Text('${t('h1a')}\n${t('h1b')}', style: doto(size: _imFenster ? 28 : 36, weight: FontWeight.w800, color: p.ink, height: 1.05, spacing: 0.4)),
                  const SizedBox(height: 10),
                  Text(t('intro'), style: mono(size: 13.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
                  const SizedBox(height: 16),
                  bullet(t('b1')), bullet(t('b2')), bullet(t('b3')),
                  // Ein Einladungslink wartet, bis BitDM eingerichtet ist
                  // (home/einladungslink.dart).
                  ..._einladungWartet('einladungslink_app.wartetEinrichtung'),
                  // Gerade abgemeldet (geraete_seite.dart): warum die App
                  // aussieht wie frisch installiert, und wie es zurueckgeht.
                  if (st.abgemeldetHinweis) ...[
                    const SizedBox(height: 12),
                    _hinweisKasten(abgemeldetText(st, t)),
                  ] else if (st.alteDaten) ...[
                    const SizedBox(height: 12),
                    KeyedSubtree(
                      key: const ValueKey('alte-daten-hinweis'),
                      child: _hinweisKasten(t('n_sicher.alteDaten')),
                    ),
                  ],
                  if (wiped) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: _deko(color: p.tint, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.tintLine)),
                      child: Text(t('wiped'), style: mono(size: 12, color: p.tintInk)),
                    ),
                  ],
                  if (_anlegenGescheitert) ...[
                    const SizedBox(height: 12),
                    // Der Knopf steht fest unten, die Meldung im Text darueber:
                    // ungerollt saehe es aus, als haette er nichts getan.
                    _RolltInsBild(child: _hinweisKasten(t('createFailed'))),
                  ],
                  const SizedBox(height: 20),
                  // Der Satz gehoert zum Knopf: steht der fest unten, sagte
                  // er allein im Text nichts mehr (Nachtest r9).
                  if (!fest) ...[
                    erstellen,
                    const SizedBox(height: 8),
                    Text(t('createNote'), style: mono(size: 11, color: p.dim)),
                  ],

                  // DER WEG ZURUECK. Er fehlte bis zum 25.07.2026 ganz —
                  // waehrend der Bildschirm mit den zwoelf Woertern sagte,
                  // sie seien "der einzige Weg zurueck, wenn dieses Telefon
                  // verloren ist". Wer sie brav aufgeschrieben hatte, stand
                  // auf einem neuen Telefon vor einer App, die sie nirgends
                  // annahm.
                  //
                  // SEIT 20.12.2026 EIN ZWEITER KNOPF, GLEICH GROSS. Bis dahin
                  // war das ein kleiner Verweis in 11 Punkt unter einer Linie —
                  // leiser gesetzt, weil die meisten hier zum ersten Mal
                  // ankommen. Im Erstnutzer-Bericht vom 20.12.2026 suchten ihn
                  // aber gerade die, die ihn dringend brauchten (Telefon weg,
                  // neues Geraet). Gleich gross, gleich lesbar; nur der Rahmen
                  // bleibt ruhiger, damit "Identitaet erstellen" der erste Weg
                  // bleibt.
                  if (!beideFest) ...[const SizedBox(height: 16), ...zurueckholen],
                  // AM RECHNER ist BitDM oft das ZWEITE Geraet. "Verloren oder
                  // gewechselt?" trifft das nicht, und wer stattdessen neu
                  // anfaengt, hat zwei Identitaeten.
                  if (defaultTargetPlatform != TargetPlatform.android) ...[
                    const SizedBox(height: 6),
                    Text(
                        t('n_geraete.startMitbenutzen')
                            .replaceFirst('{knopf}', t('restoreLink')),
                        key: const ValueKey('start-mitbenutzen'),
                        style: mono(size: 11, color: p.dim, height: 1.5)),
                  ],
                  // Im Browser fehlt das: der kann weder SOCKS noch .onion.
                  ..._torBeimStart(),
                  ..._einladungAusAblage(),
                ],
              ),
      );

      if (fest) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: _ScrollMitLeiste(farbe: p.dim, child: inhalt)),
          Container(
            key: const ValueKey('start-fuss'),
            decoration: _deko(border: Border(top: BorderSide(color: p.lineSoft))),
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              erstellen,
              if (beideFest) ...[const SizedBox(height: 10), ...zurueckholen],
            ]),
          ),
        ]);
      }
      return SingleChildScrollView(
        child: _imFenster
            ? inhalt
            : ConstrainedBox(
                constraints: BoxConstraints(minHeight: con.maxHeight),
                child: IntrinsicHeight(child: inhalt),
              ),
      );
    });
  }

  /// Tor VOR der ersten Verbindung (AppState.torBeimStart).
  ///
  /// EINE LEISE ZEILE GANZ UNTEN und kein eigener Schritt: die wenigsten
  /// brauchen sie, und wer sie braucht, sucht sie. Die Erklaerung kommt erst
  /// mit dem Haken dazu.
  List<Widget> _torBeimStart() {
    void um() => st.waehleTorBeimStart(!st.torBeimStart);
    return [
      const SizedBox(height: 8),
      MergeSemantics(
        child: InkWell(
          key: const ValueKey('tor-beim-start'),
          // Den Fokus nimmt der Haken selbst, sonst hielte Tab hier zweimal.
          canRequestFocus: false,
          onTap: um,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              SizedBox(
                width: 18,
                height: 18,
                child: Checkbox(
                  value: st.torBeimStart,
                  onChanged: (_) => um(),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(t('torTitle'), style: mono(size: 11.5, color: p.muted))),
            ]),
          ),
        ),
      ),
      if (st.torBeimStart)
        Text(t('n_sicher.torBeimStart'),
            key: const ValueKey('tor-beim-start-text'),
            style: mono(size: 11, color: p.dim, height: 1.5)),
    ];
  }

  /// Der Weg zur Wiederherstellung auf 'onboard'.
  ///
  /// WAS SCHON IM FELD STAND, BLEIBT: wer aus Versehen zurueckging, soll seine
  /// zwoelf Woerter nicht noch einmal tippen. Geleert wird beim Anlegen
  /// ([doCreate]), nach dem Wiederherstellen und beim Sperren.
  void _zurWiederherstellung() {
    setState(() { screen = 'restore'; restoreFehler = null; });
  }

  /// Ein Verweis in Akzentfarbe, etwa "Mehr erfahren".
  ///
  /// EIN VERWEIS MUSS SICH WIE EINER VERHALTEN: im Fenster mit Hand-Zeiger,
  /// Fokus und Unterstrich beim Ueberfahren (so stand es bis 20.12.2026 am
  /// Weg zur Wiederherstellung, der jetzt ein Knopf ist). Dauerhaft
  /// unterstrichen wird nicht — auf dem Telefon sah der Verweis nie so aus.
  ///
  /// IN EINER Row, damit die Trefferflaeche (48 dp, [Masse.trefferflaeche])
  /// links anschlaegt, statt sich ueber die ganze Breite zu legen. So breit wie
  /// der Text (IntrinsicWidth), hoechstens aber wie der Platz (Flexible): bei
  /// grosser Schrift bricht ein laengerer Verweis um, statt ueberzulaufen.
  Widget _textVerweis(String text, VoidCallback hin, {Key? key}) {
    return Row(key: key, children: [
      Flexible(child: IntrinsicWidth(child: _Bedienbar(
        imFenster: _imFenster,
        onTap: hin,
        bau: (ueber, fokus) => Semantics(
          link: true,
          child: Masse.trefferflaeche(
            onTap: hin,
            child: Text(
              gross(text),
              style: mono(
                size: 11,
                weight: FontWeight.w600,
                color: ueber || fokus ? p.accHover : p.accLight,
                spacing: 1.2,
              ).copyWith(
                decoration: ueber || fokus
                    ? TextDecoration.underline
                    : TextDecoration.none,
                decorationColor: p.accHover,
              ),
            ),
          ),
        ),
      ))),
    ]);
  }

  /// "Mehr erfahren": die Webseite im Browser des Systems. Nur auf Tippen —
  /// von sich aus fragt die App keine Webseite an.
  Future<void> _oeffneWebseite() async {
    final ok = await Webseite.oeffne(Uri.parse(webseiteUrl));
    if (!ok && mounted) _hinweis(t('einstieg.seiteFehlt'));
  }

  /// "Ueber BitDM" am Ende der Einstellungen: die Version und der Weg zur
  /// Webseite.
  ///
  /// KEIN HINWEIS AUF "VORABVERSION" ODER FEHLENDES AUDIT IN DER APP
  /// (Henriks Entscheidung vom 22.12.2026). Das steht im Kleingedruckten der
  /// Webseite, unter "Was BitDM nicht kann".
  ///
  /// EIN EIGENER BLOCK und nicht in [settingsScreen] ausgeschrieben, damit
  /// weitere Zeilen (Nutzungsregeln, Lizenzen) hier dazukommen und nicht als
  /// zweiter Abschnitt gleichen Namens.
  Widget ueberBitdmBlock() => _ausserhalb(Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _gruppiert([
          KeyedSubtree(
            key: const ValueKey('ueber-bitdm'),
            child: settingCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('BitDM · ${t('einstieg.fassung').replaceFirst('{v}', appFassung)}',
                    style: _zeilenTitel),
                _textVerweis(t('einstieg.mehrErfahren'), _oeffneWebseite,
                    key: const ValueKey('ueber-mehr')),
              ]),
            ),
          ),
          const SizedBox(height: 3),
          // NUTZUNGSREGELN UND DATENSCHUTZ: liegen auf der Webseite. Tippen
          // öffnet sie im Browser, sonst geht nichts ins Netz.
          _webseitenZeile('nutzungsregeln-zeile', t('nutzungsregeln.zeile'),
              t('nutzungsregeln.zeileSub'), nutzungsregelnUrl),
          const SizedBox(height: 3),
          _webseitenZeile('datenschutz-zeile', t('n_rest.datenschutz'),
              t('n_rest.datenschutzSub'), datenschutzUrl),
        ]),
      ));

  Widget _webseitenZeile(String schluessel, String titel, String sub, String url) =>
      KeyedSubtree(
        key: ValueKey(schluessel),
        child: settingCard(
          onTap: () => _oeffneLink(url),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titel, style: _zeilenTitel),
                Text(sub, style: mono(size: 11, color: p.dim, height: 1.4)),
              ]),
            ),
            _weiterPfeil,
          ]),
        ),
      );

  // ---- WIRD ANGELEGT ----
  //
  // EIN DREHENDER RING GEHOERT DAZU. Vorher war das eine einzige graue Zeile
  // in der Mitte — in einem 984x1040 grossen Fenster ein winziger Schriftzug
  // in einer leeren Flaeche, nicht zu unterscheiden von einer haengenden App.
  // Der Bildschirm steht beim Anlegen, beim Wiederherstellen und beim
  // Loeschen, und das Wiederherstellen dauert wegen PBKDF2 merkbar laenger als
  // die versprochene Sekunde.
  //
  // KEIN BALKEN UND KEINE PROZENTE: die Dauer ist nicht bekannt. Dieselben
  // Masse wie der Ring in `methodRow` (strokeWidth 1.6, p.accLight), damit es
  // nicht nach einem zweiten Entwurf aussieht.
  //
  // NUR IM FENSTER, und diesmal nicht nur wegen Android: ein Ring dreht sich
  // endlos, und `pumpAndSettle` wartet auf das Ende einer Animation. Im
  // Widget-Test meldet Flutter android — dort bleibt dieser Bildschirm die
  // eine Zeile, und kein Test wartet auf etwas, das nie aufhoert.
  Widget arbeitetScreen() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_imFenster) ...[
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                  strokeWidth: 1.6, color: p.accLight),
            ),
            const SizedBox(height: 16),
          ],
          Text(
              gross(t(_loescht
                  ? 'n_notfall.loescht'
                  : _richtetEin
                      ? 'n_update.richtetEin'
                      : 'creating')),
              textAlign: TextAlign.center,
              style: mono(size: 12, color: p.dim, spacing: 1.8)),
        ]),
      );

  // ---- WIEDERHERSTELLUNGSPHRASE ----
  //
  // Diesen Bildschirm gab es im Entwurf nicht. Er ist trotzdem nicht optional:
  // die zwoelf Woerter sind der einzige Weg zurueck, wenn das Telefon
  // verloren, kaputt oder geloescht ist. Es gibt keinen Server, bei dem man
  // sich ausweisen und die Identitaet zurueckholen koennte — wer sie nicht
  // notiert hat, ist weg.
  //
  // Gestaltet mit denselben Bausteinen wie der Rest, damit sich nichts
  // Fremdes anfuehlt.
  //
  // DREI STAENDE AUF EINEM BILDSCHIRM (seit 20.12.2026): die Liste, danach
  // die Kontrolle ([_probe], lib/core/woerter_probe.dart) und, wenn sie
  // stimmt, der freiwillige naechste Schritt ([_probeGeschafft]). Alles bleibt
  // 'phrase' — damit gelten Screenshot-Schutz (build in home.dart) und das
  // gesperrte Zurueck (navigation.dart) fuer alle drei, ohne zweite Regel.
  Widget phraseScreen() {
    final hand = _apple != null && appleHand;
    final probe = _probe;
    if (probe != null) return hand ? _handProbe(probe) : _probeScreen(probe);
    if (_probeGeschafft) return hand ? _handProbeGut() : _probeGeschafftScreen();

    final woerter = st.frischePhrase ?? const <String>[];
    if (hand) return _handWoerter(woerter);

    final Widget knopf = _knopfBreite(outlineBtn(
        t('phraseDone'), _woerterNotiert,
        padding: const EdgeInsets.all(13)));

    final Widget inhalt = Padding(
      padding: EdgeInsets.fromLTRB(22, 17, 22, _imFenster ? 2 : 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        h2(t('phraseTitle')),
        // DIE KONTROLLE GING DANEBEN: zurueck bei der Liste, und ganz oben
        // steht, welche Nummer nicht stimmte.
        if (_probeFalsch.isNotEmpty) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: _hinweisKasten(_probeFalschText(_probeFalsch)),
          ),
        ],
        const SizedBox(height: 6),
        // HIER NUR EIN KURZER SATZ, die Erklaerung steht UNTER den Woertern:
        // darueber schob sie bei grosser Schrift alle zwoelf aus dem Bild.
        Text(t('n_einstieg.woerterSub'),
            style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
        const SizedBox(height: 12),
        _woerterListe(woerter),
        const SizedBox(height: 12),
        ..._woerterKopierknopf(woerter, woerterKopiert, () {
          setState(() => woerterKopiert = Home.jetzt());
        }),
        const SizedBox(height: 12),
        Text(t('phraseSub'),
            style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: _deko(
            color: p.tint,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: p.tintLine),
          ),
          child: Text(t('phraseWarn'), style: mono(size: 11.5, color: p.tintInk, height: 1.5)),
        ),
      ]),
    );

    // DER SCHLUESSEL TRENNT DIE LISTE VON DER KONTROLLE. Ohne ihn hielt Flutter
    // beide fuer dasselbe Rollfeld und behielt die Stelle: im niedrigen
    // Fenster kam man nach einer falschen Antwort unten heraus, und welche
    // Nummer nicht stimmte, stand ueber dem Bild.
    //
    // IM FENSTER STEHT DER KNOPF BEI DEN WOERTERN, nicht am unteren
    // Fensterrand: dort klebte er weit weg von dem, worauf er sich bezieht.
    // PASST NICHT ALLES HINEIN, bleibt er unten stehen, und nur der Text
    // darueber rollt. Bis 25.12.2026 rollte er mit: im Fenster ab Werk (1280 x
    // 720) war er nicht zu sehen, und nichts sagte, dass noch etwas kommt.
    if (_imFenster) {
      return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: _ScrollMitLeiste(
                  key: const ValueKey('woerter-lauf'), farbe: p.dim, child: inhalt),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(22, 10, 22, 22), child: knopf),
          ]);
    }
    // AUF DEM TELEFON SCROLLT ALLES, UND DER KNOPF STEHT FEST DARUNTER.
    //
    // Bis 22.12.2026 scrollten nur die Woerter, und zwar in dem, was die Texte
    // darum herum uebrig liessen: bei Schrift 2,0 (oder 1,3 auf einem kleinen
    // Telefon) war das NICHTS. "Habe ich notiert" stand da, und kein einziges
    // Wort war zu sehen. Die sichtbare Leiste und die Linie ueber dem Knopf
    // sagen, dass darunter noch etwas kommt.
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: _ScrollMitLeiste(farbe: p.dim, child: inhalt)),
      Container(
        key: const ValueKey('woerter-fuss'),
        decoration: _deko(border: Border(top: BorderSide(color: p.lineSoft))),
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 14),
        child: knopf,
      ),
    ]);
  }

  /// Welche Nummern bei der Kontrolle nicht stimmten, als Satz.
  ///
  /// DIE NUMMERN ZU NENNEN VERRAET NICHTS: gleich darunter stehen die Woerter
  /// selbst. Ohne sie muesste man alle zwoelf noch einmal vergleichen.
  String _probeFalschText(List<int> nummern) {
    if (nummern.length == 1) {
      return t('einstieg.probeFalsch').replaceFirst('{n}', '${nummern.single}');
    }
    final vorn = nummern.sublist(0, nummern.length - 1).join(', ');
    return t('n_einstieg.probeFalschMehr')
        .replaceFirst('{n}', '$vorn ${t('n_einstieg.und')} ${nummern.last}');
  }

  /// "Habe ich notiert": statt sofort weiter erst die kurze Kontrolle.
  ///
  /// Ohne Woerter (das kommt auf 'phrase' nicht vor) geht es weiter wie
  /// frueher — eine Kontrolle ohne etwas zu pruefen haelt nur auf.
  void _woerterNotiert() {
    final woerter = st.frischePhrase;
    if (woerter == null || woerter.isEmpty) {
      _probeWeiter();
      return;
    }
    _probe?.vergiss();
    setState(() {
      _probe = WoerterProbe.neu(woerter);
      _probeFalsch = const [];
      _probeGeschafft = false;
      _woerterMehr = false;
    });
  }

  /// "Pruefen": stimmt alles, kommt der naechste Schritt; sonst zurueck zur
  /// Liste, mit dem Hinweis darueber.
  void _probePruefen() {
    final probe = _probe;
    if (probe == null || !probe.vollstaendig) return;
    final ok = probe.stimmt;
    final falsch = probe.falscheNummern;
    probe.vergiss();
    setState(() {
      _probe = null;
      _probeFalsch = falsch;
      _probeGeschafft = ok;
    });
    // ERST JETZT ist die Kontrolle erledigt — der Merker steht seit dem
    // Anlegen ([doCreate]).
    if (ok) unawaited(st.merkeWoerterPruefen(false));
  }

  /// "Woerter noch einmal zeigen": zurueck zur Liste, ohne Fehler.
  void _probeZurListe() {
    _probe?.vergiss();
    setState(() {
      _probe = null;
      _probeFalsch = const [];
    });
  }

  /// "Spaeter": weiter ohne Kontrolle — und beim naechsten Start EINMAL die
  /// Erinnerung ([_erinnereAnWoerter]). In diesem Lauf nicht mehr: sie kaeme
  /// sonst, sobald der erste Reiter aufgeht, also eine Minute nach dem Nein.
  void _probeSpaeter() {
    // Beides steht seit dem Anlegen; hier noch einmal, damit "Spaeter" auch
    // dann erinnert, wenn das Speichern dort scheiterte.
    _woerterErinnert = true;
    unawaited(st.merkeWoerterPruefen(true));
    _probeWeiter();
  }

  /// Weiter zur Absicherung — die Woerter sind ab hier vergessen
  /// ([AppState.phraseBestaetigt]).
  void _probeWeiter() {
    _probe?.vergiss();
    setState(() {
      _probe = null;
      _probeFalsch = const [];
      _probeGeschafft = false;
    });
    st.phraseBestaetigt();
    go('secure');
  }

  /// Was die Eingabetaste auf 'phrase' tut (tastatur.dart, [_hauptKnopf]):
  /// dasselbe wie der Hauptknopf des jeweiligen Stands.
  VoidCallback? get _phraseHauptknopf {
    final probe = _probe;
    if (probe != null) return probe.vollstaendig ? _probePruefen : null;
    if (_probeGeschafft) return _probeWeiter;
    return _woerterNotiert;
  }

  /// Die Fragen der Kontrolle: je Stelle "Wort 4" und vier Woerter zur Wahl,
  /// zwei je Zeile — dieselbe Anordnung wie die Liste davor.
  ///
  /// [neu] baut neu: auf 'phrase' ist das setState, im Dialog der
  /// StatefulBuilder. Die Schluessel sind auch fuer die Tests da
  /// (test/support/woerter_probe_hilfe.dart): `probe-frage-<k>-<stelle>` und
  /// `probe-wahl-<k>-<wort>`.
  Widget _probeFragen(WoerterProbe probe, void Function(VoidCallback) neu) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var k = 0; k < probe.stellen.length; k++) ...[
        if (k > 0) const SizedBox(height: 14),
        Text(
          gross(t('einstieg.probeWort').replaceFirst('{n}', '${probe.stellen[k] + 1}')),
          key: ValueKey('probe-frage-$k-${probe.stellen[k]}'),
          style: mono(size: 11, weight: FontWeight.w600, color: p.dim, spacing: 1.2),
        ),
        const SizedBox(height: 4),
        _zweiSpaltenGitter(probe.auswahl[k].length, (i) {
          final wort = probe.auswahl[k][i];
          return _probeWahl(
            wort,
            probe.gewaehlt(k) == wort,
            () => neu(() => probe.waehle(k, wort)),
            ValueKey('probe-wahl-$k-$wort'),
          );
        },
            // Rand, Rahmen und Platz fuer den Haken — sonst braeche das Wort
            // gerade beim Antippen um.
            mindestBreite: 24 +
                _textBreite('✓', mono(size: 13, weight: FontWeight.w700)) +
                _breitestes(probe.auswahl[k], _abschreibStil())),
      ],
    ]);
  }

  /// Ein Wort zur Wahl. Gewaehlt: Akzentrahmen, getoente Flaeche und ein
  /// Haken — nicht nur eine Farbe, damit es auch ohne Farbsehen zu erkennen
  /// ist; der Screenreader hoert "ausgewaehlt".
  ///
  /// DER RAHMEN IST IMMER 1 PX BREIT, nur seine Farbe wechselt: eine breitere
  /// Linie ruecke den Inhalt ein (Container zaehlt den Rahmen zum Abstand),
  /// und die Woerter sprangen beim Antippen.
  Widget _probeWahl(String wort, bool gewaehlt, VoidCallback onTap, Key key) =>
      KeyedSubtree(
        key: key,
        child: Semantics(
          button: true,
          selected: gewaehlt,
          child: _Bedienbar(
            imFenster: _imFenster,
            onTap: onTap,
            bau: (ueber, fokus) => GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: Container(
                constraints: const BoxConstraints(minHeight: Masse.antippMass),
                padding: const EdgeInsets.symmetric(horizontal: 11),
                alignment: Alignment.centerLeft,
                decoration: _deko(
                  color: gewaehlt
                      ? p.tint
                      : (ueber || fokus ? Color.alphaBlend(p.wash, p.surf2) : p.surf2),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                      color: gewaehlt
                          ? p.accent
                          : (ueber || fokus ? p.accHover : p.surf2)),
                ),
                child: Row(children: [
                  Expanded(
                    child: Text(wort,
                        // Auf der getoenten Flaeche die Farbe, die fuer sie
                        // gemacht ist: Akzent auf Akzent war kaum zu lesen.
                        style: _abschreibStil(color: gewaehlt ? p.tintInk : p.ink)),
                  ),
                  if (gewaehlt)
                    ExcludeSemantics(
                      child: _symbol('✓', 'checkmark',
                          mono(size: 13, weight: FontWeight.w700, color: p.tintInk)),
                    ),
                ]),
              ),
            ),
          ),
        ),
      );

  /// Der Stand "Kontrolle" auf 'phrase'.
  ///
  /// SCROLLT IMMER, auch auf dem Telefon: drei Fragen mit je zwei Zeilen
  /// Woertern, dazu drei Knoepfe — auf einem kleinen Bildschirm laeuft das
  /// sonst in den Ueberlaufbalken.
  Widget _probeScreen(WoerterProbe probe) {
    final fertig = probe.vollstaendig;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 17, 22, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        h2(t('einstieg.probeTitel')),
        const SizedBox(height: 6),
        Text(t('einstieg.probeSub'),
            style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
        const SizedBox(height: 16),
        _probeFragen(probe, setState),
        const SizedBox(height: 18),
        // ERST BEDIENBAR, WENN JEDE FRAGE EINE WAHL HAT — und dann auch so
        // gezeichnet. Ein Knopf, der aussieht wie sonst und nichts tut, liest
        // sich als kaputt.
        KeyedSubtree(
          key: const ValueKey('probe-pruefen'),
          child: _knopfBreite(outlineBtn(
            t('einstieg.probePruefen'),
            fertig ? _probePruefen : null,
            padding: const EdgeInsets.all(13),
            textColor: fertig ? null : p.dim,
            rahmen: fertig ? null : p.line,
          )),
        ),
        const SizedBox(height: 8),
        KeyedSubtree(
          key: const ValueKey('probe-liste'),
          child: _knopfBreite(outlineBtn(t('einstieg.probeListe'), _probeZurListe,
              accent: false, padding: const EdgeInsets.all(11), weight: FontWeight.w400)),
        ),
        const SizedBox(height: 8),
        KeyedSubtree(
          key: const ValueKey('probe-spaeter'),
          child: _knopfBreite(outlineBtn(t('einstieg.probeSpaeter'), _probeSpaeter,
              accent: false, padding: const EdgeInsets.all(11), weight: FontWeight.w400)),
        ),
        const SizedBox(height: 6),
        Text(t('einstieg.probeSpaeterSub'), style: mono(size: 11, color: p.dim, height: 1.5)),
      ]),
    );
  }

  /// Der Stand "Alles richtig" auf 'phrase': die Bestaetigung und der
  /// freiwillige naechste Schritt.
  Widget _probeGeschafftScreen() => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 17, 22, 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          h2(t('einstieg.probeTitel')),
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Text(t('einstieg.probeGut'),
                key: const ValueKey('probe-gut'),
                style: mono(size: 13, color: p.ink, height: 1.5)),
          ),
          const SizedBox(height: 16),
          _vertrauenHinweis(),
          const SizedBox(height: 18),
          KeyedSubtree(
            key: const ValueKey('probe-weiter'),
            child: _knopfBreite(outlineBtn(t('einstieg.weiter'), _probeWeiter,
                padding: const EdgeInsets.all(13))),
          ),
        ]),
      );

  /// Der freiwillige naechste Schritt nach den zwoelf Woertern: die Teile
  /// fuer Vertrauenspersonen (lib/core/crypto/teilgeheimnis.dart).
  ///
  /// NUR EIN HINWEIS MIT DEM WEG, KEIN KNOPF. Die Teile gehen verschluesselt
  /// an Kontakte (wiederherstellung.dart, `_sendeTeil`), und direkt nach dem
  /// Anlegen gibt es noch keinen; uebrig bliebe die Zwischenablage, und dort
  /// haben Teile der Woerter nichts verloren. Der Weg wird aus denselben
  /// Texten gebaut wie die Einstellungen selbst — heisst die Karte dort
  /// einmal anders, stimmt er trotzdem.
  Widget _vertrauenHinweis() => Container(
        key: const ValueKey('vertrauen-hinweis'),
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: _deko(
            color: p.surf2, borderRadius: BorderRadius.circular(8)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('einstieg.vertrauenTitel'),
              style: _zeilenTitel),
          const SizedBox(height: 4),
          Text(
              t('einstieg.vertrauenText')
                  .replaceFirst('{weg}', '${t('settings')} › ${t('n_einst.konto')} › ${t('n_einst.aufteilen')}'),
              style: mono(size: 11.5, color: p.dim, height: 1.5)),
        ]),
      );

  // ---- ERINNERUNG AN DIE OFFENE KONTROLLE ----

  /// Erinnert EINMAL an die Kontrolle, wenn sie beim Anlegen offen blieb: mit
  /// "Spaeter", oder weil die App auf den Woertern oder mitten in der
  /// Kontrolle geschlossen wurde ([AppPreferences.woerterPruefen]).
  ///
  /// Gerufen bei jeder Regung des AppState und nach dem Start (home.dart).
  /// Nur auf den Reitern, entsperrt und mit Identitaet — nicht mitten in
  /// einer Abfolge und nicht ueber dem Sperrbildschirm. Und nur einmal je
  /// Lauf ([_woerterErinnert]); gespeichert "einmal" heisst: beim Zeigen
  /// wird die Marke geloescht.
  void _erinnereAnWoerter() {
    if (_woerterErinnert) return;
    if (!st.bereit || st.gesperrt || !st.hatIdentitaet) return;
    if (!st.einstellungen.woerterPruefen) return;
    if (!reiter.contains(screen)) return;
    // Laeuft eine Fernloeschung, zaehlt nur ihr Balken. Ein Dialog darueber
    // verdeckte ihn, und die Woerter fragt die App danach immer noch ab.
    // ERST, WENN SIE GELESEN IST: bis 25.12.2026 kam die Erinnerung beim Start
    // davor und legte sich in den letzten 60 Sekunden ueber "Abbrechen".
    if (!st.fernloeschungBekannt || st.fernloeschung.faellig != null) return;
    _woerterErinnert = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_zeigeWoerterErinnerung());
    });
  }

  Future<void> _zeigeWoerterErinnerung() async {
    // GELOESCHT SCHON BEIM ZEIGEN, nicht erst bei einer Antwort: wer die App
    // ueber dem Dialog schliesst, ist erinnert worden.
    unawaited(st.merkeWoerterPruefen(false));
    final jetzt = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('woerter-erinnerung'),
        backgroundColor: p.surf,
        title: Text(t('einstieg.erinnerungTitel'), style: doto(size: 17, color: p.ink)),
        content: SizedBox(
          width: 340,
          // Bei grosser Schrift laenger als das Bild; ohne Rollen fehlte das
          // Ende, und damit der Weg zu den Woertern.
          child: SingleChildScrollView(
            child: Text(
                '${t('einstieg.erinnerungText')}\n\n${t('einstieg.erinnerungNurEinmal')}',
                style: mono(size: 12, color: p.muted, height: 1.5)),
          ),
        ),
        actions: [
          TextButton(
              key: const ValueKey('erinnerung-nein'),
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('einstieg.erinnerungNein'))),
          TextButton(
              key: const ValueKey('erinnerung-jetzt'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('einstieg.erinnerungJetzt'))),
        ],
      ),
    );
    if (jetzt == true && mounted) await _pruefeWoerterNachtraeglich();
  }

  /// Die Kontrolle nachtraeglich, in einem Dialog — dieselben Fragen wie auf
  /// 'phrase'. Die Woerter kommen wie bei "Woerter zeigen" ([_zeigeWoerter])
  /// nach frischer Anmeldung aus dem Schluesselspeicher und bleiben nur, so
  /// lange der Dialog offen ist; der Screenshot-Schutz gilt so lange auch.
  ///
  /// Geht sie daneben, zeigt der Dialog die Liste — "zurueck zur Liste" wie
  /// auf 'phrase' — und bietet die Kontrolle noch einmal an.
  Future<void> _pruefeWoerterNachtraeglich() async {
    if (!await frischBestaetigt()) return;
    final List<String> woerter;
    try {
      woerter = await st.phraseAusEinstellungen();
    } catch (_) {
      _hinweis(t('phraseShowFailed'));
      return;
    }
    if (!mounted || woerter.isEmpty) return;
    await st.geheimnisSichtbar(true);
    var probe = WoerterProbe.neu(woerter);
    // 'probe', 'liste' (danebengegangen oder "Woerter noch einmal zeigen")
    // oder 'gut'.
    var stand = 'probe';
    var falsch = const <int>[];
    try {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, neu) {
            // Nur mit der Liste: bei den Fragen darf man in den eigenen Notizen nachsehen.
            _woerterZu = stand == 'liste' ? () => _nimmFensterWeg(ctx) : null;
            void pruefe() => neu(() {
                  final ok = probe.stimmt;
                  falsch = probe.falscheNummern;
                  probe.vergiss();
                  stand = ok ? 'gut' : 'liste';
                });
            final Widget inhalt = switch (stand) {
              'gut' => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('einstieg.probeGut'),
                      key: const ValueKey('probe-gut'),
                      style: mono(size: 12.5, color: p.ink, height: 1.5)),
                  const SizedBox(height: 12),
                  _vertrauenHinweis(),
                ]),
              'liste' => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (falsch.isNotEmpty) ...[
                    _hinweisKasten(_probeFalschText(falsch)),
                    const SizedBox(height: 12),
                  ],
                  _woerterListe(woerter, imDialog: true),
                  const SizedBox(height: 12),
                  Text(t('phraseShowWarn'), style: mono(size: 11.5, color: p.tintInk, height: 1.5)),
                ]),
              _ => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('einstieg.probeSub'), style: mono(size: 12, color: p.muted, height: 1.5)),
                  const SizedBox(height: 12),
                  _probeFragen(probe, neu),
                ]),
            };
            return Rueckfrage(
              key: const ValueKey('probe-dialog'),
              backgroundColor: p.surf,
              title: Text(t('einstieg.probeTitel'), style: doto(size: 17, color: p.ink)),
              // JEDER STAND FAENGT OBEN AN. Mit derselben Rollstellung stand
              // nach einer falschen Antwort Wort 11 oben, und der Kasten mit
              // "Wort 7 stimmt nicht" lag darueber (r9, 22.12.2026).
              content: SizedBox(
                  width: 340,
                  child: SingleChildScrollView(
                      key: ValueKey('probe-stand-$stand'), child: inhalt)),
              actions: [
                if (stand == 'probe') ...[
                  TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
                  // WER DIE WOERTER NIE NOTIERT HAT, kommt hier an, wenn er die
                  // App auf der Woerterseite schloss. Ohne diesen Weg saehe er
                  // die Liste erst nach geratenen Antworten.
                  TextButton(
                      key: const ValueKey('probe-liste'),
                      onPressed: () => neu(() {
                            probe.vergiss();
                            falsch = const [];
                            stand = 'liste';
                          }),
                      child: Text(t('einstieg.probeListe'))),
                  TextButton(
                      key: const ValueKey('probe-pruefen'),
                      onPressed: probe.vollstaendig ? pruefe : null,
                      child: Text(t('einstieg.probePruefen'))),
                ] else if (stand == 'liste') ...[
                  TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('close'))),
                  TextButton(
                      key: const ValueKey('probe-nochmal'),
                      onPressed: () => neu(() {
                            probe = WoerterProbe.neu(woerter);
                            stand = 'probe';
                          }),
                      child: Text(t('einstieg.probeNochmal'))),
                ] else
                  TextButton(
                      key: const ValueKey('probe-schliessen'),
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(t('close'))),
              ],
            );
          },
        ),
      );
    } finally {
      _woerterZu = null;
      probe.vergiss();
      await st.geheimnisSichtbar(false);
    }
  }

  // ---- MY ID ----
  Widget idScreen() {
    // OHNE IDENTITAET GIBT ES NICHTS ZU ZEIGEN. Vorher stand hier ein QR-Code
    // aus einer leeren Zeichenkette und darunter leere Kaestchen — eine Seite,
    // die aussah, als waere sie kaputt. Erreichbar ist dieser Zustand ueber
    // die Reiter, bevor eine Identitaet angelegt wurde.
    if (st.meineAdresse.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
            Masse.rand, Masse.block, Masse.rand, Masse.rand),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          h2(t('myId')),
          const SizedBox(height: Masse.block),
          _hinweisKasten(t('myIdEmpty'), warnend: false),
        ]),
      );
    }

    if (_apple != null) return _appleMeineId();
    final bloecke = meineAdresseAnzeige.split('-');

    return SingleChildScrollView(
      padding: _seitenRand(const EdgeInsets.fromLTRB(22, 17, 22, 22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        h2(t('myId')),
        const SizedBox(height: 4),
        Text(t('myIdSub'), style: mono(size: 12, color: p.dim)),
        const SizedBox(height: 16),
        // HELLE KARTE, DUNKLE MODULE — auch im dunklen Thema.
        //
        // Ein QR-Code ist nach Norm dunkel auf hell. Umgekehrt lesen ihn viele
        // Kameras nicht; ZXing kehrt nicht von sich aus um. Der Code hier soll
        // aber von JEDER App gelesen werden koennen, nicht nur von BitDM.
        // Deshalb bricht diese eine Flaeche mit dem dunklen Thema.
        Center(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: _deko(
                color: const Color(0xFFF2F2F2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.line)),
            child: QrBild(
              st.meineAdresse,
              vordergrund: const Color(0xFF0B0B10),
              hintergrund: const Color(0xFFF2F2F2),
              kante: 220,
              ansage: t('n_vorlesen.qrMeineId'),
            ),
          ),
        ),
        // DIE NACKTE ID, nicht der Einladungslink: 2.0.0 bis 2.2.0 nehmen
        // beim Scannen nur sie an. Eine gewoehnliche Kamera zeigt damit nur
        // Buchstaben — fuer Neue gibt es den Code unter "Freund einladen".
        const SizedBox(height: 8),
        Center(
            child: Text(t('n_einladen.nurFuerNutzer'),
                textAlign: TextAlign.center,
                style: mono(size: 11, color: p.dim, height: 1.5))),
        const SizedBox(height: 16),

        // EINE BESCHRIFTUNG FUER DIE GANZE ADRESSE, nicht vierzehn.
        //
        // Die Vierergruppen sind eine Lesehilfe fuer die AUGEN — sie machen
        // aus 56 Zeichen etwas, das man abtippen und vergleichen kann. Fuer
        // einen Screenreader sind sie das Gegenteil: vierzehn
        // zusammenhanglose Haeppchen, zwischen denen er jedes Mal neu
        // ansetzt. `excludeSemantics` blendet sie deshalb aus und legt EINEN
        // Text darueber.
        //
        // Aufgefallen ist es an einer anderen Ecke: die Adresse liess sich auf
        // dem Galaxy S10 nicht aus dem Bedienungsbaum lesen (auf dem S25
        // schon), und damit war ein Zwei-Telefon-Test nicht zu fahren. Der
        // Grund war derselbe wie beim Screenreader — die Gruppen sind
        // vierzehn beilaeufige Textknoten und keine Angabe. Ein Testkniff
        // haette mein Problem geloest und das der Nutzer stehen gelassen.
        //
        // DIESELBE BREITENRECHNUNG WIE AUF 'phrase', und das ist der Punkt:
        // hier stand bis zum 30.07.2026 noch die Fensterbreite. Ab 1402 px
        // Fenster fielen die vierzehn Vierergruppen zu vierzehn spaltenbreiten
        // Zeilen zusammen — auf dem Bildschirm, dessen Zweck das Vergleichen
        // der Adresse ist. Zahlen und Herleitung an [_zweiSpaltenGitter].
        Semantics(
          label: adresseFormatiert(st.meineAdresse),
          excludeSemantics: true,
          child: _zweiSpaltenGitter(
            bloecke.length,
            (i) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: _deko(
                  color: p.surf2, borderRadius: BorderRadius.circular(4)),
              child: Text(bloecke[i], style: _abschreibStil(spacing: 1.2)),
            ),
            mindestBreite: 22 + _breitestes(bloecke, _abschreibStil(spacing: 1.2)),
          ),
        ),
        const SizedBox(height: 16),
        // Das Schluesselbild: wer die Adresse weitergibt, kann das Bild gleich
        // mit vergleichen lassen — schneller als 56 Zeichen.
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SchluesselbildAnsicht(schluessel: st.meineAdresse, farbe: p.accLight, leer: p.line, punkt: 9, beschriftung: t('keyArtLabel')),
          const SizedBox(width: 14),
          Expanded(child: Text(t('keyArtSelf'), style: mono(size: 11, color: p.dim, height: 1.5))),
        ]),
        const SizedBox(height: 16),
        // TEILEN NUR AUF ANDROID UND IPHONE: nur dort gibt es den Dialog.
        // Am Rechner und im Browser war der Knopf da und tat nichts — die
        // Meldung ging in `lockFehler`, und den zeigt dieser Bildschirm nicht.
        if (!_teilenDialogDa)
          outlineBtn(copied ? t('copied') : t('copy'), copyId, padding: const EdgeInsets.all(11))
        else
          _knopfPaar(
            outlineBtn(copied ? t('copied') : t('copy'), copyId, padding: const EdgeInsets.all(11)),
            outlineBtn(t('share'), () async {
              // GETEILT WIRD DER LINK, "Kopieren" nebenan gibt die ID. Bis
              // 22.12.2026 ging auch hier die nackte ID hinaus: 56 Zeichen,
              // mit denen jemand ohne BitDM nichts anfangen kann. Der Link
              // laesst sich genauso einfuegen und fuehrt alle anderen auf die
              // Seite, die beim Einrichten hilft.
              final ok = await FremdeApp.teile(einladungsLink(st.meineAdresse),
                  titel: t('share'));
              if (!ok && mounted) _hinweis(t('shareFailed'));
            }, accent: false, padding: const EdgeInsets.all(11), weight: FontWeight.w400),
          ),
        const SizedBox(height: 8),
        // FREUND EINLADEN: fuer alle, die BitDM noch nicht haben. Der Mensch
        // gibt den Link selbst weiter; die App verschickt nichts.
        KeyedSubtree(
            key: const ValueKey('freund-einladen'),
            child: outlineBtn(t('freund_einladen.knopf'), freundEinladen,
                padding: const EdgeInsets.all(11))),
        const SizedBox(height: 16),

        // WIE VIELE GERAETE AUF DIESER IDENTITAET SITZEN — und seit der
        // Geraeteabmeldung (docs/GERAETEABMELDUNG.md) der Weg, eines davon
        // abzumelden. Die Zahl bleibt verpflichtend: aus einem unsichtbaren
        // Mitleser wird eine sichtbare Zahl, die nicht stimmt. Ohne
        // Geraeteliste (alter Relay) bleibt es bei der Warnung, dass Abmelden
        // nicht geht. Nichts steht da, solange niemand gefragt hat. Alles
        // Weitere in geraete_seite.dart.
        if (st.geraeteZahl != null || st.hatGeraeteliste) ...[
          GeraeteKachel(st: st, stil: _geraeteStil),
          const SizedBox(height: 16),
        ],

        Text(t('idNote'), style: mono(size: 11, color: p.dim, height: 1.5)),
      ]),
    );
  }
}

/// Eine scrollende Flaeche mit einer Leiste, die IMMER zu sehen ist.
///
/// Fuer die zwoelf Woerter auf dem Telefon: dort sagt sonst nichts, dass die
/// Liste weitergeht. Ein eigenes Widget, weil die Leiste einen Controller
/// braucht und der mit ihr verschwinden soll.
class _ScrollMitLeiste extends StatefulWidget {
  const _ScrollMitLeiste({super.key, required this.farbe, required this.child});

  final Color farbe;
  final Widget child;

  @override
  State<_ScrollMitLeiste> createState() => _ScrollMitLeisteState();
}

class _ScrollMitLeisteState extends State<_ScrollMitLeiste> {
  final _lauf = ScrollController();

  @override
  void dispose() {
    _lauf.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawScrollbar(
        controller: _lauf,
        thumbVisibility: true,
        thickness: 4,
        radius: const Radius.circular(2),
        crossAxisMargin: 4,
        thumbColor: widget.farbe,
        child: SingleChildScrollView(controller: _lauf, child: widget.child),
      );
}

/// Zeigt [child] und nimmt es nach [dauer] weg; `null` laesst es stehen.
class _Fluechtig extends StatefulWidget {
  const _Fluechtig({super.key, required this.dauer, required this.child});

  final Duration? dauer;
  final Widget child;

  @override
  State<_Fluechtig> createState() => _FluechtigState();
}

class _FluechtigState extends State<_Fluechtig> {
  Timer? _ende;
  bool _da = true;

  @override
  void initState() {
    super.initState();
    if (widget.dauer case final dauer?) {
      _ende = Timer(dauer, () {
        if (mounted) setState(() => _da = false);
      });
    }
  }

  @override
  void dispose() {
    _ende?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _da ? widget.child : const SizedBox.shrink();
}
