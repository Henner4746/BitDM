// einst_uebersicht.dart — die erste Seite der Einstellungen: Gruppen, ihr Stand, die Suche.
//
// Teil von home.dart (part). Was in den Gruppen steht, sagt einstellungen.dart ([_einstPunkte]).
//
// BIS 25.12.2026 WAR ALLES EINE SEITE, acht Bildschirme lang, und unter "Sicherheit" standen
// dreizehn Dinge. Henrik: "dass du die Einstellungen gruppierst, dass man die einfacher
// findet". Jetzt steht hier je Gruppe eine Zeile, mit dem, was gerade gilt, und jede Gruppe ist
// ein eigener Bildschirm ('set-sperre', 'set-privat' ...). Wer nicht weiss, wo etwas steht,
// tippt es ins Suchfeld.
part of '../home.dart';

/// Ob [schirm] die Einstellungen sind, die Uebersicht oder eine ihrer Gruppen.
bool istEinstellung(String schirm) => schirm == 'set' || schirm.startsWith('set-');

/// Eine Gruppe zaehlt fuer den Rahmen (zwei Spalten, Tastenkuerzel, Reiter) wie 'set'.
String schirmArt(String schirm) => istEinstellung(schirm) ? 'set' : schirm;

/// Die Gruppen und die Ueberschrift ihrer Seite, in der Reihenfolge der Uebersicht.
const Map<String, String> einstGruppen = {
  'konto': 'n_einst.konto',
  'sperre': 'n_einst.sperre',
  'privat': 'n_einst.privat',
  'sicherung': 'backup',
  'notfall': 'emergency',
  'meldungen': 'n_einst.meldungen',
  'chats': 'n_einst.chats',
  'verbindung': 'n_einst.verbindung',
  'aussehen': 'n_einst.aussehen',
  'ueber': 'einstieg.ueberTitel',
};

/// Der Textschluessel der Ueberschrift eines Bildschirms der Einstellungen.
String einstTitel(String schirm) =>
    schirm == 'set' ? 'settings' : einstGruppen[schirm.substring(4)] ?? 'settings';

/// Eine Einstellung: ihr Name, wonach jemand sie sonst sucht, und ihre Zeilen.
///
/// Die Zeilen erst auf Abruf: die Suche geht durch alle Gruppen und braucht nur die Namen.
class _EinstPunkt {
  const _EinstPunkt(this.id, this.titel, this.zeilen, {this.worte = '', this.kopf});

  final String id, titel;

  /// Andere Woerter dafuer (texte/n_einst.dart), fuer die Suche.
  final String worte;

  /// Steht darueber eine Zwischenueberschrift?
  final String? kopf;
  final List<Widget> Function() zeilen;
}

extension _EinstUebersicht on _HomeState {
  /// OBEN, auch wenn wenig dasteht. Das Geruest darum stellt eine kurze Seite in die Mitte:
  /// beim Suchen rutschte das Feld mit jedem Buchstaben nach unten, weil die Treffer weniger
  /// werden, und am Rechner fing jede Gruppe woanders an (im Browser gesehen, 25.12.2026).
  Widget _einstOben(Widget seite) => Align(
      alignment: Alignment.topCenter, child: SizedBox(width: double.infinity, child: seite));

  Widget settingsScreen() {
    final frage = einstSuchCtl.text.trim();
    return _einstOben(_MerktStelle(
      key: const ValueKey('einst-uebersicht'),
      stelle: _einstellungenStelle,
      merke: (s) => _einstellungenStelle = s,
      padding: _seitenRand(const EdgeInsets.fromLTRB(22, 11, 22, 22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: _gruppiert([
        // Ein einziges langes Wort: bei grosser Schrift lieber kleiner als
        // "EINSTELLUNG / EN".
        _ausserhalb(FittedBox(fit: BoxFit.scaleDown, child: h2(t('settings')))),
        if (_m3 == null && _retro == null) const SizedBox(height: 11),
        _ausserhalb(_suchfeldMit(einstSuchCtl, t('n_einst.suche'), 'einst-suche')),
        const SizedBox(height: 15),
        if (frage.isNotEmpty)
          ..._einstTreffer(frage)
        else ...[
          // OBEN, WEIL SONST NIEMAND MERKT, warum nichts gemeldet wird.
          if (_m3Anbieten) ...[_ausserhalb(_m3Angebot()), const SizedBox(height: 15)],
          if (_hinweiseAn == false) ...[
            _hinweiseAus(wegklickbar: false),
            const SizedBox(height: 15),
          ],
          _einstZeile('konto', 'person.crop.circle',
              t(st.eigeneGeraete.length > 1 ? 'n_einst.kontoMehr' : 'n_einst.kontoSub')
                  .replaceFirst('{n}', '${st.eigeneGeraete.length}')),
          const SizedBox(height: 17),
          label6(t('n_einst.schutz')),
          _einstZeile('sperre', 'lock.fill', _sperreStand),
          const SizedBox(height: 3),
          _einstZeile('privat', 'hand.raised', _privatStand),
          const SizedBox(height: 3),
          _einstZeile('sicherung', 'archivebox', t('n_einst.sicherungSub')),
          const SizedBox(height: 3),
          _einstZeile('notfall', 'exclamationmark.octagon.fill', _notfallStand),
          const SizedBox(height: 17),
          label6(t('n_einst.nachrichten')),
          _einstZeile('meldungen', 'bell', _meldungenStand),
          const SizedBox(height: 3),
          _einstZeile('chats', 'bubble.left.and.bubble.right', t('n_einst.chatsSub')),
          const SizedBox(height: 3),
          // Dieselbe Weltkugel; bei Apple ist 'safari' der Kompass des Browsers.
          _einstZeile('verbindung', eigenesGlas ? 'safari' : 'network', _verbindungStand),
          const SizedBox(height: 17),
          label6('App'),
          _einstZeile('aussehen', 'eye', _aussehenStand),
          const SizedBox(height: 3),
          // DIE EINGEBAUTE WALLET (experimentell). Eine Zeile, die auf eine
          // eigene Seite fuehrt; aus, bis dort jemand eine anlegt.
          _einstZeile('wallet', 'creditcard', t(st.walletMoeglich ? 'walletSub' : 'walletWeb'),
              titel: t('wallet'), tun: oeffneWallet, key: const ValueKey('wallet-zeile')),
          const SizedBox(height: 3),
          _einstZeile('hilfe', 'info.circle',
              t('hilfe.zeileSub'),
              titel: t('hilfe.zeile'),
              tun: () => go('hilfe'),
              key: const ValueKey('hilfe-zeile')),
          const SizedBox(height: 3),
          _einstZeile('ueber', 'note.text', t('einstieg.fassung').replaceFirst('{v}', appFassung)),
          const SizedBox(height: 17),
          // AUCH HIER UND NICHT NUR UNTER "NOTFALL": wer sie braucht, hat es eilig.
          panikZeile(),
        ],
      ])),
    ));
  }

  /// Eine Gruppe in der Uebersicht: Zeichen, Name, und was gerade gilt.
  Widget _einstZeile(String gruppe, String zeichen, String stand,
          {String? titel, VoidCallback? tun, Key? key}) =>
      KeyedSubtree(
        key: key ?? ValueKey('einst-$gruppe'),
        child: settingCard(
          onTap: tun ??
              () {
                // Von Hand geoeffnet: was die Suche zuletzt anleuchten wollte, gilt nicht mehr.
                _einstZiel = null;
                go('set-$gruppe');
              },
          child: Row(children: [
            einstKachel(zeichen),
            SizedBox(width: _m3 != null ? 16 : _apple == null ? 12 : 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titel ?? t(einstGruppen[gruppe]!), style: _zeilenTitel),
                if (stand.isNotEmpty) ...[
                  if (_m3 == null) const SizedBox(height: 2),
                  Text(stand,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _m3 != null ? _zeilenText : mono(size: 11, color: p.dim, height: 1.35)),
                ],
              ]),
            ),
            const SizedBox(width: 8),
            _weiterPfeil,
          ]),
        ),
      );

  /// Das Zeichen einer Gruppe auf seiner Kachel. In jedem Thema dasselbe Zeichen.
  Widget einstKachel(String zeichen) => _retro != null
      ? _retroEinstBild(zeichen)
      : _m3 != null
      ? _m3EinstKachel(zeichen)
      : ExcludeSemantics(
        child: Container(
          width: _apple == null ? 32 : mass(26, 30),
          height: _apple == null ? 32 : mass(26, 30),
          alignment: Alignment.center,
          decoration: _apple == null
              ? _deko(color: p.tint, borderRadius: BorderRadius.circular(8))
              : ShapeDecoration(
                  color: _apple!.fuell,
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(mass(7, 8)))),
          // Breite Zeichen (die zwei Sprechblasen) fuellten sonst die ganze Kachel.
          child: SizedBox.square(
            dimension: _apple == null ? 20 : mass(17, 20),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Zeichen(zeichen,
                  groesse: _apple == null ? 16 : 14,
                  gewicht: Gewicht.mittel,
                  farbe: _apple == null ? p.accLight : p.ink),
            ),
          ),
        ),
      );

  // ---- Was gerade gilt ----

  String get _sperreStand {
    final arten = {
      for (final s in st.sichtbareFaktoren)
        for (final z in zeilenArt.entries)
          if (z.value == s.kind) t(z.key),
    };
    if (arten.isEmpty) return t('n_einst.sperreAus');
    final frist = switch (st.sperrfristAlsZahl) {
      0 => t('n_einst.sperrtSofort'),
      < 0 => t('n_einst.sperrtNie'),
      <= 60 => t('n_einst.sperrtNach').replaceFirst('{frist}', t('delay1m')),
      _ => t('n_einst.sperrtNach').replaceFirst('{frist}', t('delay5m')),
    };
    return '${arten.join(', ')}, $frist';
  }

  // MIT KOMMA UND NICHT MIT PUNKT IN DER MITTE: brach die Zeile um, blieb der Punkt am Ende haengen.
  String _anAus(bool an) => t(an ? 'n_einst.an' : 'n_einst.aus');

  String get _privatStand => [
        '${t('n_einst.selbstKurz')} ${{'1h': t('h1'), '24h': t('h24'), '7d': t('d7')}[_fristSchluessel] ?? _anAus(false)}',
        '${t('n_einst.leseKurz')} ${_anAus(st.einstellungen.readReceipts)}',
      ].join(', ');

  String get _notfallStand => [
        '${t('panicPw')} ${_anAus(st.hatPanikPasswort)}',
        '${t('n_einst.fernloeschung')} ${_anAus(st.fernloeschung.an)}',
      ].join(', ');

  String get _meldungenStand => [
        if (_hinweiseAn == false) t('n_einst.hinweiseAus'),
        if (_nurAufAndroid)
          switch (st.empfangsTakt) {
            EmpfangsTakt.aus => t('n_einst.nurOffen'),
            EmpfangsTakt.staendig => t('n_einst.staendig'),
            EmpfangsTakt.viertelstunde => t('n_einst.alle').replaceFirst('{frist}', t('bg15')),
            EmpfangsTakt.stunde => t('n_einst.alle').replaceFirst('{frist}', '60 min'),
            EmpfangsTakt.vierStunden => t('n_einst.alle').replaceFirst('{frist}', t('bg240')),
            EmpfangsTakt.push => t('n_einst.perPush'),
          }
        else
          t(st.webPushAn && st.webPushAngeboten ? 'n_einst.perPush' : 'n_einst.nurOffen'),
        if (!_aufIphone)
          st.einstellungen.ruheAn
              ? '${t('n_einst.ruhe')} ${_uhr(st.einstellungen.ruheVon)}–${_uhr(st.einstellungen.ruheBis)}'
              : '${t('quietHours')} ${_anAus(false)}',
      ].join(', ');

  String get _verbindungStand => [
        if (!kIsWeb) 'Tor ${_anAus(st.einstellungen.tor)}',
        if (_nurAufAndroid) 'Bluetooth ${_anAus(st.einstellungen.naheAn)}',
        if (!_nurAufAndroid) '${t('coverTitle')} ${_anAus(st.einstellungen.tarnverkehr)}',
      ].join(', ');

  String get _aussehenStand => [
        _gewaehltesThema.nameIn(lang),
        lang == 'de' ? 'Deutsch' : 'English',
        '${t('n_einst.schrift')} ${t(switch (st.einstellungen.schriftGroesse) {
          'gross' => 'barrierefreiheit_darstellung.schrift_gross',
          'sehrgross' => 'barrierefreiheit_darstellung.schrift_sehrgross',
          _ => 'barrierefreiheit_darstellung.schrift_normal',
        }).toLowerCase()}',
      ].join(', ');

  // ---- Eine Gruppe ----

  /// Der Bildschirm einer Gruppe, [schirm] ist 'set-...'.
  Widget einstSeiteScreen(String schirm) {
    final gruppe = schirm.substring(4);
    final punkte = _einstPunkte(gruppe);
    return _einstOben(_MerktStelle(
      key: ValueKey('einst-seite-$gruppe'),
      stelle: _einstStellen[gruppe] ?? 0,
      merke: (s) => _einstStellen[gruppe] = s,
      padding: _seitenRand(const EdgeInsets.fromLTRB(22, 17, 22, 22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: _gruppiert([
        _ausserhalb(Row(children: [
          iconBtn('‹', _gehZurueck),
          if (_apple == null) const SizedBox(width: 11),
          Expanded(child: h2(t(einstTitel(schirm)), size: 20, neben: mehrDazuSeiten[gruppe] == null ? 41 : 41 + Masse.antippMass)),
          if (mehrDazuSeiten[gruppe] case final n?) _mehrDazu(n),
        ])),
        const SizedBox(height: 14),
        for (final (i, punkt) in punkte.indexed) ...[
          if (punkt.kopf case final k?) ...[
            if (i > 0) const SizedBox(height: 14),
            label6(k),
          ],
          ..._mitZiel(punkt),
          const SizedBox(height: 3),
        ],
      ])),
    ));
  }

  /// Die Zeilen eines Punkts. Kommt jemand aus der Suche, rollt die erste ins Bild und
  /// leuchtet kurz auf: sonst suchte man auf der Seite noch einmal.
  List<Widget> _mitZiel(_EinstPunkt punkt) {
    final zeilen = punkt.zeilen();
    if (_einstZiel != punkt.id) return zeilen;
    final i = zeilen.indexWhere((z) => z is! SizedBox && z is! _Ausserhalb);
    if (i < 0) return zeilen;
    return [
      ...zeilen.take(i),
      _EinstZiel(
          key: ValueKey('einst-ziel-${punkt.id}'),
          farbe: p.accent,
          rund: _m3 != null ? M3Ecke.sehrKlein : _apple == null ? 8 : 0,
          fertig: () => _einstZiel = null,
          child: zeilen[i]),
      ...zeilen.skip(i + 1),
    ];
  }

  // ---- Suche ----

  /// Das Feld der Einstellungen und das der Hilfe ([_hilfeSucht]).
  Widget _suchfeldMit(TextEditingController ctl, String name, String key,
      {FocusNode? fokusKnoten, VoidCallback? zu}) {
    // DASSELBE KREUZ leert das Feld und schliesst, wenn es leer ist ([zu], in der Hilfe).
    final schliesst = zu != null && ctl.text.isEmpty;
    void leeren() => schliesst ? zu() : setState(ctl.clear);
    if (_m3 != null) {
      return _m3EinstSuche(ctl, name, key,
          fokusKnoten: fokusKnoten, leerbar: ctl.text.isNotEmpty || schliesst, schliesst: schliesst, leeren: leeren);
    }
    final f = _apple;
    final feld = Feldname(
        name,
        TextField(
          autofillHints: ausfuellen,
          key: ValueKey(key),
          controller: ctl,
          focusNode: fokusKnoten,
          enableIMEPersonalizedLearning: false,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          style: f == null ? mono(size: 13, color: p.ink) : systemschrift(13, farbe: p.ink),
          cursorColor: p.accent,
          decoration: InputDecoration.collapsed(
              hintText: name,
              hintMaxLines: 1,
              hintStyle: f == null
                  ? mono(size: 13, color: p.dim)
                  : systemschrift(13, farbe: f.platzhalter)),
        ));
    return Container(
      constraints: BoxConstraints(minHeight: f == null ? 40 : mass(30, 44)),
      padding: EdgeInsets.only(left: f == null ? 11 : mass(9, 14)),
      decoration: f == null
          ? _deko(
              color: p.surf2,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: p.line))
          : ShapeDecoration(color: f.fuellZart, shape: const StadiumBorder()),
      child: Row(children: [
        ExcludeSemantics(
            child: _retro != null ? const RetroZeichen('magnifyingglass') : Zeichen('magnifyingglass',
                groesse: f == null ? 14 : 12,
                gewicht: Gewicht.mittel,
                farbe: f == null ? p.dim : f.text2)),
        SizedBox(width: f == null ? 9 : mass(6, 8)),
        Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: feld)),
        if (ctl.text.isNotEmpty || schliesst)
          _knopfAnsage(t(schliesst ? 'hilfe.sucheZu' : 'n_liste.sucheLeeren'), true, _Bedienbar(
            imFenster: _imFenster,
            onTap: leeren,
            bau: (ueber, fokus) => GestureDetector(
              key: ValueKey('$key-leeren'),
              onTap: leeren,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: ExcludeSemantics(
                    child: _retro != null
                        ? const RetroZeichen('xmark')
                        : Zeichen('xmark', groesse: 12, farbe: ueber || fokus ? p.accLight : p.muted)),
              ),
            ),
          )),
      ]),
    );
  }

  /// Was zu [frage] passt: Einstellungen aus allen Gruppen, danach die Fragen der Hilfe.
  ///
  /// Gesucht wird im Namen, in anderen Woertern dafuer und im Namen der Gruppe. Jedes Wort der
  /// Frage muss vorkommen, die Reihenfolge ist gleich.
  List<Widget> _einstTreffer(String frage) {
    if (_stattTreffer(frage) case final statt?) return statt;
    final woerter = suchwoerter(frage);
    bool passt(String text) {
      final form = einstSuchform(text);
      return woerter.every(form.contains);
    }

    final treffer = [
      for (final g in einstGruppen.entries)
        for (final punkt in _einstPunkte(g.key))
          if (passt('${punkt.titel} ${punkt.worte} ${t(g.value)}'))
            _einstTrefferZeile('${g.key}-${punkt.id}', punkt.titel, t(g.value), () {
              _einstZiel = punkt.id;
              _einstStellen.remove(g.key);
              go('set-${g.key}');
            }),
      if (passt('${t('wallet')} bitcoin btc'))
        _einstTrefferZeile('wallet', t('wallet'), t('settings'), oeffneWallet),
    ];
    final hilfe = [
      // Neben Einstellungen nur die drei besten, sonst ginge unter, was man sucht.
      for (final n in hilfeSuche(frage, lang, hoechstens: 3))
          _einstTrefferZeile('hilfe-$n', t('hilfe.$n.frage'), t('hilfe.zeile'), () {
            _hilfeOffen = n;
            go('hilfe');
          }),
    ];
    if (treffer.isEmpty && hilfe.isEmpty) {
      return [
        _ausserhalb(Padding(
          key: const ValueKey('einst-nichts'),
          padding: const EdgeInsets.symmetric(vertical: 22),
          child: Text(_ei(frage) ?? t('n_einst.nichts'), style: mono(size: 12, color: p.muted, height: 1.5)),
        )),
      ];
    }
    return [
      for (final z in treffer) ...[z, const SizedBox(height: 3)],
      if (hilfe.isNotEmpty) ...[
        if (treffer.isNotEmpty) const SizedBox(height: 14),
        label6(t('hilfe.zeile')),
        for (final z in hilfe) ...[z, const SizedBox(height: 3)],
      ],
    ];
  }

  Widget _einstTrefferZeile(String id, String titel, String wo, VoidCallback tun) => KeyedSubtree(
        key: ValueKey('einst-treffer-$id'),
        child: settingCard(
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            tun();
          },
          child: Row(children: [
            Expanded(child: settingHead(titel, wo)),
            const SizedBox(width: 8),
            _weiterPfeil,
          ]),
        ),
      );
}

/// Rollt [child] einmal ins Bild und laesst es kurz aufleuchten.
class _EinstZiel extends StatefulWidget {
  const _EinstZiel(
      {super.key, required this.farbe, required this.rund, required this.fertig, required this.child});

  final Color farbe;
  final double rund;
  final VoidCallback fertig;
  final Widget child;

  @override
  State<_EinstZiel> createState() => _EinstZielState();
}

class _EinstZielState extends State<_EinstZiel> with SingleTickerProviderStateMixin {
  late final _schein =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(context, alignment: .25);
      unawaited(_schein.forward().then((_) => widget.fertig()));
    });
  }

  @override
  void dispose() {
    _schein.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _schein,
        builder: (_, kind) => DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
              color: widget.farbe.withValues(alpha: .28 * (1 - Curves.easeIn.transform(_schein.value))),
              borderRadius: BorderRadius.circular(widget.rund)),
          child: kind,
        ),
        child: widget.child,
      );
}
