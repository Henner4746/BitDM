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
    setState(() {
      screen = 'creating';
      _anlegenGescheitert = false;
      wiped = false;
      woerterKopiert = null;
      _pmErgebnis = null;
      _woerterKarteZu = false;
      _ebenEingerichtet = true;
      _erstGeteilt = false;
    });
    try {
      try {
        await st.identitaetAnlegen(ungesichert: true);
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
        await st.identitaetAnlegen(alteDatenVerwerfen: true, ungesichert: true);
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
    // DER ZWEITE KLICK EINES DOPPELKLICKS auf "Los geht’s" soll hier nichts
    // treffen: an derselben Stelle steht jetzt "Aufgeschrieben".
    DoppeltippSchutz.geoeffnet(context);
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
                    Text(t(_pmHier ? 'passwortmanager.zeigenWarn' : 'phraseShowWarn'), style: mono(size: 11.5, color: p.tintInk, height: 1.5)),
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
                // Solange sie nirgends stehen, geht hier auch die Karte ueber
                // den Chats weg.
                if (st.einstellungen.woerterPruefen)
                  TextButton(
                      key: const ValueKey('woerter-aufgeschrieben'),
                      onPressed: () {
                        st.merkeWoerterGesichert(true);
                        Navigator.pop(ctx);
                      },
                      child: Text(t('phraseDone'))),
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
    final wortStil = _m3 != null ? _m3WortStil(imDialog) : _abschreibStil(size: imDialog ? 15 : 17);
    final nummerStil = _m3 != null ? M3Schrift.wortMittel() : mono(size: 10, color: p.dim);
    final rand = _m3 != null ? (imDialog ? 10.0 : 14.0) : imDialog ? 9.0 : 11.0;
    var nummer = _textBreite('12', nummerStil) + 6;
    if (nummer < 20) nummer = 20;
    return _zweiSpaltenGitter(
      woerter.length,
      (i) => _m3 != null
          ? _m3WortFeld(i + 1, woerter[i], imDialog: imDialog, nummerBreit: nummer)
          : Container(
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

  /// Kopiert die zwoelf Woerter in die geheime Ablage.
  Future<void> _kopiereWoerter(List<String> woerter, VoidCallback danach) async {
    if (woerter.isEmpty) return;
    // Mit einfachen Leerzeichen, klein, ohne Nummern — so nimmt sie jede
    // Wiederherstellung an, auch die dieser App.
    final ok = await GeheimeAblage.kopiere(woerter.join(' '));
    if (!mounted) return;
    ok ? danach() : _hinweis(t('copySecretFailed'));
  }

  /// Nach dem Kopieren: wie lange die Woerter in der Ablage bleiben. In Schritt
  /// 2 und im Dialog der Einstellungen.
  ///
  /// DER HINWEIS STEHT AM KNOPF und nicht als Leiste am unteren Rand: im
  /// Dialog laege die Leiste hinter dessen Abdunklung, und in Schritt 2 weit
  /// weg von dem, worauf er sich bezieht. ER GEHT MIT DER FRIST: "Wird in 60 s
  /// geloescht" stand sonst noch minutenlang da, und niemand wusste, ob es
  /// geschehen ist. Nur wo die Ablage nicht sicher geleert wird (im Browser),
  /// bleibt er stehen, denn dort gilt er weiter.
  ///
  /// [kopiert]: wann zuletzt. Jedes Kopieren beginnt die Frist von vorn, ein
  /// neues Bild derselben Woerter nicht.
  List<Widget> _kopiertHinweis(DateTime? kopiert) {
    final rest = kopiert == null || !GeheimeAblage.leertSicher
        ? null
        : GeheimeAblage.frist - Home.jetzt().difference(kopiert);
    return [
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

  /// "Kopieren" und der Passwortmanager unter den Woertern, im Dialog der
  /// Einstellungen. NICHT HERVORGEHOBEN: der Hauptweg bleibt Papier.
  List<Widget> _woerterKopierknopf(
          List<String> woerter, DateTime? kopiert, VoidCallback danach) =>
      [
        KeyedSubtree(
          key: const ValueKey('woerter-kopieren'),
          child: _knopfBreite(outlineBtn(
              t('copy'), () => unawaited(_kopiereWoerter(woerter, danach)),
              accent: false, padding: const EdgeInsets.all(11), weight: FontWeight.w400)),
        ),
        ..._kopiertHinweis(kopiert),
        if (!_pmHier)
          ..._pmSpeichern(woerter)
        else ...[
          const SizedBox(height: 8),
          KeyedSubtree(
            key: const ValueKey('pm-speichern'),
            child: _knopfBreite(outlineBtn(t('passwortmanager.speichern'), _pmTun(woerter),
                accent: false, padding: const EdgeInsets.all(11), weight: FontWeight.w400)),
          ),
          if (Passwortmanager.dieser.weg == PmWeg.browser)
            _textVerweis(t('passwortmanager.anderer'),
                () => _pmTun(woerter, anderer: true)?.call(),
                key: const ValueKey('pm-speichern-anderer')),
        ],
      ];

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
  Widget _textVerweis(String text, VoidCallback hin, {Key? key, bool mittig = false}) {
    return Row(
        key: key,
        mainAxisAlignment: mittig ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
      Flexible(child: IntrinsicWidth(child: _Bedienbar(
        imFenster: _imFenster,
        onTap: hin,
        bau: (ueber, fokus) => Semantics(
          link: true,
          child: Masse.trefferflaeche(
            onTap: hin,
            child: Text(
              gross(text),
              textAlign: mittig ? TextAlign.center : null,
              style: mono(
                size: 11,
                weight: FontWeight.w600,
                color: ueber || fokus ? p.accHover : p.accLight,
                spacing: 1.2,
              ).copyWith(
                decoration: ueber || fokus || _retro != null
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
                _VersionsZeile(
                    'BitDM · ${t('einstieg.fassung').replaceFirst('{v}', appFassung)}', _zeilenTitel),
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
                _m3 != null ? M3Worte(titel, stil: _zeilenTitel) : Text(titel, style: _zeilenTitel),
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
  // SCHRITT 2 DES EINSTIEGS (einstieg.dart). KEINE ABFRAGE MEHR (27.12.2026):
  // "Später" geht ohne ein Wort weiter, und die Karte ueber den Chats bleibt,
  // bis die Woerter irgendwo stehen (woerter_sichern.dart). Die drei Fragen
  // gibt es in den Einstellungen.
  Widget phraseScreen() {
    final woerter = st.frischePhrase ?? const <String>[];
    final pm = _pmHier;
    final List<Widget> fuss;
    if (_pmErgebnis == PmStand.gespeichert) {
      fuss = [
        _einstiegKnopf(t('einstieg.weiter'), () => _woerterWeiter(gesichert: true),
            key: const ValueKey('woerter-weiter')),
      ];
    } else {
      // OB DER BROWSER WIRKLICH GESPEICHERT HAT, sagt er nicht. Dann sagt es
      // der Mensch, mit diesem Knopf.
      final gefragt = _pmErgebnis == PmStand.browserFragt;
      fuss = [
        if (pm) ...[
          _einstiegKnopf(t('passwortmanager.speichern'), _pmTun(woerter),
              key: const ValueKey('pm-speichern'), haupt: !gefragt),
          const SizedBox(height: 10),
        ],
        _einstiegKnopf(t(gefragt ? 'n_einstieg.gesichert' : 'phraseDone'),
            () => _woerterWeiter(gesichert: true),
            key: const ValueKey('woerter-aufgeschrieben'), haupt: !pm || gefragt),
        _einstiegLeise(t('n_einstieg.spaeter'), () => _woerterWeiter(gesichert: false),
            key: const ValueKey('woerter-spaeter')),
      ];
    }
    return _einstiegSeite(
      nr: 2,
      titel: t('phraseTitle'),
      satz: t('n_einstieg.s2Satz'),
      fussHoehe: pm ? 190 : 130,
      kinder: [
        // UEBER DEN WOERTERN: auf einem iPhone lag es sonst unter dem Rand, und
        // wer nicht rollte, erfuhr es nicht. Die Woerter sucht jeder.
        if (imBrowser) ...[_passwortImEinstieg(), const SizedBox(height: 14)],
        _woerterListe(woerter),
        ..._woerterKopieren(woerter),
      ],
      fuss: fuss,
    );
  }

  /// "Kopieren" klein unter den Woertern und daneben "Mehr dazu"; im
  /// Browser dazwischen der Weg fuer Passwortmanager, die als Erweiterung
  /// laufen.
  List<Widget> _woerterKopieren(List<String> woerter) => [
        const SizedBox(height: 4),
        Wrap(spacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
          IntrinsicWidth(
            key: const ValueKey('woerter-kopieren'),
            child: _knopfMitZeichen(t('copy'),
                () => unawaited(_kopiereWoerter(woerter, () {
                      setState(() => woerterKopiert = Home.jetzt());
                    })), 'doc.on.doc'),
          ),
          if (Passwortmanager.dieser.weg == PmWeg.browser)
            IntrinsicWidth(
              key: const ValueKey('pm-speichern-anderer'),
              child: smallBtn(t('passwortmanager.anderer'),
                  () => _pmTun(woerter, anderer: true)?.call()),
            ),
          IntrinsicWidth(child: _mehrDazuImFenster(context, 'woerter')),
        ]),
        ..._kopiertHinweis(woerterKopiert),
      ];

  /// Im Browser ist die Identitaet ohne App-Passwort nach dem Neuladen weg
  /// (browser_start.dart). EIN SATZ UND EIN KNOPF, hier und nicht als eigene
  /// Seite; ueber den Chats bleibt die Karte, die sich nicht wegtippen laesst.
  Widget _passwortImEinstieg() => KeyedSubtree(
        key: const ValueKey('einstieg-passwort'),
        child: st.faktoren.isEmpty
            ? webHinweis(t('n_einstieg.s2Passwort'),
                knopf: t('n_browser.passwortKnopf'), beiKnopf: _richtePasswortEin)
            : _hinweisKasten(t('n_browser.passwortDa'), warnend: false),
      );

  /// Weiter zu Schritt 3. Die Woerter sind ab hier vergessen
  /// ([AppState.vergissFrischePhrase]).
  void _woerterWeiter({required bool gesichert}) {
    if (screen != 'phrase') return;
    st.merkeWoerterGesichert(gesichert);
    st.vergissFrischePhrase();
    _zumErstenKontakt();
  }

  /// Speichert ueber den Passwortmanager und merkt sich, was herauskam. Null,
  /// solange es nichts zu speichern gibt.
  ///
  /// Warnen, ausweisen und uebergeben macht [_PasswortmanagerWeg._pmSpeichere].
  VoidCallback? _pmTun(List<String> woerter, {bool anderer = false}) => woerter.isEmpty
      ? null
      : () async {
          final stand = await _pmSpeichere(woerter, anderer: anderer);
          if (!mounted || stand == null) return;
          if (stand == PmStand.gespeichert) st.merkeWoerterGesichert(true);
          if (screen == 'phrase') setState(() => _pmErgebnis = stand);
        };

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
                // IN MATERIAL ALLE FRAGEN GLEICH: eine in einer Spalte unter einer in zweien
                // sah aus wie zwei verschiedene Listen.
                _breitestes(_m3 != null ? probe.auswahl.expand((w) => w).toList() : probe.auswahl[k],
                    _m3 != null ? M3Schrift.wortGross() : _abschreibStil())),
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
        child: _m3 != null ? _m3ProbeWahl(wort, gewaehlt, onTap) : Semantics(
          button: true,
          selected: gewaehlt,
          value: _gewaehltAmMac(gewaehlt),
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

  /// Die Wortabfrage aus den Einstellungen, in einem Dialog. Die Woerter kommen wie bei "Woerter zeigen" ([_zeigeWoerter])
  /// nach frischer Anmeldung aus dem Schluesselspeicher und bleiben nur, so
  /// lange der Dialog offen ist; der Screenshot-Schutz gilt so lange auch.
  ///
  /// Geht sie daneben, zeigt der Dialog die Liste und bietet die Abfrage noch
  /// einmal an.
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
                  if (ok) st.merkeWoerterGesichert(true);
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
    if (_m3 != null) return _m3MeineId();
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
