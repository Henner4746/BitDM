// m3_rahmen.dart — das Thema "Material": wie eine Seite aufgebaut ist. Kopf, untere Leiste oder
// Schiene an der Seite, zwei Spalten, und wie eine Seite ueber die andere kommt.
//
// Teil von home.dart (part). Nur mit [_Thema._m3].
//
// DER KOPF STEHT AUF DEM GRUND, darunter liegt der Inhalt: Chatliste und Verlauf auf einer grossen
// Flaeche mit runden Ecken oben, die Einstellungen als Karten. So stehen Googles eigene Apps seit
// Material 3 Expressive.
//
// JEDE ANDERE SEITE BEKOMMT DEN KOPF VON SELBST. Ihre Ueberschrift ([_Bausteine.h2]) steht gross
// im Inhalt und rollt weg, dann erscheint sie klein im Kopf (AppBarMediumFlexible). Ihr eigener
// Zurueck-Knopf faellt weg ([_Bausteine.iconBtn]). AUF DEN DREI REITERN steht der Titel gleich
// klein im Kopf: dort gibt es keinen Weg zurueck, und die Zeile darueber waere leer.
part of '../home.dart';

extension _M3Rahmen on _HomeState {
  bool get _m3ImInneren => _appleImInneren;

  /// Ab hier steht die Leiste an der Seite (Googles "medium").
  bool get _m3MitSchiene => MediaQuery.sizeOf(context).width >= 600;

  double get _m3Schienenbreite => _zweiSpalten ? 96 : 80;

  /// Wie breit die Chatliste neben dem Chat steht.
  static const _m3Listenbreite = 360.0;

  double get _m3Tastatur => MediaQuery.viewInsetsOf(context).bottom;

  /// Wie breit eine Seite neben Schiene und Liste ist.
  double get _m3Seitenbreite {
    final mq = MediaQuery.of(context);
    return mq.size.width - mq.viewPadding.horizontal - (_m3MitSchiene ? _m3Schienenbreite : 0);
  }

  ValueNotifier<double> _m3Lauf(String id) => _m3Gerollt.putIfAbsent(id, () => ValueNotifier(0));

  Widget _m3Geruest() {
    final mq = MediaQuery.of(context);
    // UEBER DER TASTATUR HOERT ALLES AUF: dann rollt Flutter ein Feld von selbst ins Bild.
    final Widget drin = !_m3ImInneren
        ? _m3Buehne()
        : _m3MitSchiene
            ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                FocusTraversalGroup(child: _m3Schiene()),
                Expanded(child: _zweiSpalten ? _m3ZweiSpalten() : _m3Seiten()),
              ])
            : _m3Seiten();
    return Padding(
      padding: EdgeInsets.only(
          left: mq.viewPadding.left, right: mq.viewPadding.right, bottom: mq.viewInsets.bottom),
      child: MediaQuery(
        data: mq.copyWith(
            viewInsets: EdgeInsets.zero,
            viewPadding: mq.viewPadding.copyWith(left: 0, right: 0),
            padding: EdgeInsets.only(
                top: mq.viewPadding.top, bottom: mq.viewInsets.bottom > 0 ? 0 : mq.viewPadding.bottom)),
        child: drin,
      ),
    );
  }

  /// Der Rand unten, den die Knopfleiste des Systems braucht. Mit Tastatur keiner.
  double get _m3Unten => _m3Tastatur > 0 ? 0 : MediaQuery.viewPaddingOf(context).bottom;

  // ---- Seiten uebereinander ----

  Widget _m3Seiten() {
    final wurzel = switch (screen) {
      'chat' || 'add' => 'chats',
      'test' || 'hilfe' => _einstVon,
      final s when s != 'set' && istEinstellung(s) => 'set',
      final s => s,
    };
    return _M3Stapel(
      oben: reiter.contains(screen) ? null : screen,
      grund: _m3!.grund,
      darunter: wurzel,
      wurzel: () => _m3Seite(wurzel),
      seite: (s) => s == 'chat' && chat == null ? null : _m3Seite(s),
      // NUR, WENN ZURUECK WIRKLICH EINE SEITE WEITER HEISST, und nicht: ein Blatt, eine Antwort
      // oder die Suche schliessen.
      gesteErlaubt: () {
        final ziel = _zurueckZiel();
        return ziel != null && !ziel.startsWith('#') && _homeObenauf;
      },
      zurueck: _gehZurueck,
    );
  }

  /// WAS ES NUR EINMAL GIBT, ZIEHT UM: dreht man das Telefon, kommt die Schiene an die Seite oder
  /// die Liste neben den Chat. Ohne den festen Schluessel finge [kind] dabei von vorn an, und ein
  /// Feld, in dem man gerade schreibt, verloere Tastatur und Text.
  Widget _m3Fest(String name, Widget kind) => KeyedSubtree(
      key: _m3Feste.putIfAbsent(name, () => GlobalKey(debugLabel: 'm3-$name')), child: kind);

  Widget _m3Seite(String id) => _m3Fest(
        'seite-$id',
        ColoredBox(
          color: _m3!.grund,
          child: id == 'chat' ? _m3Fest('unterhaltung', _unterhaltungsFlaeche()) : _m3AndereSeite(id),
        ),
      );

  /// Alles ausser dem Chat: Kopf, Balken der Fernloeschung, Inhalt, und auf den Reitern die Leiste.
  Widget _m3AndereSeite(String id) {
    final unten = reiter.contains(id) && !_m3MitSchiene && _m3Tastatur == 0;
    final Widget inhalt = _mitSchirm(id, () => _m3Inhalt(id));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FocusTraversalGroup(child: _mitSchirm(id, () => _m3Kopf(id))),
      if (st.fernloeschung.faellig != null) fernBanner(),
      Expanded(
        child: FocusTraversalGroup(
          child: NotificationListener<Notification>(
            onNotification: (n) {
              final wo = switch (n) {
                ScrollNotification(depth: 0, :final metrics) => metrics,
                ScrollMetricsNotification(depth: 0, :final metrics) => metrics,
                _ => null,
              };
              if (wo != null && wo.axis == Axis.vertical) {
                final lauf = _m3Lauf(id);
                if (n is ScrollNotification) {
                  lauf.value = wo.pixels;
                } else {
                  // Mitten im Legen darf niemand neu gebaut werden. GEFRAGT WIRD ERST DANN, wo die
                  // Seite steht: wird sie kuerzer, rollt sie bis dahin selbst zurueck, und der
                  // gemerkte Stand von vorher liesse den Titel im Kopf stehen.
                  final rolle = Scrollable.maybeOf((n as ScrollMetricsNotification).context)?.position;
                  WidgetsBinding.instance
                    ..addPostFrameCallback((_) {
                      if (mounted && rolle != null && rolle.hasPixels) lauf.value = rolle.pixels;
                    })
                    ..ensureVisualUpdate();
                }
              }
              return false;
            },
            child: inhalt,
          ),
        ),
      ),
      if (unten) KeyedSubtree(key: _navSchluessel, child: FocusTraversalGroup(child: _m3Leiste(id))),
    ]);
  }

  Widget _m3Inhalt(String id) => KeyedSubtree(
        key: ValueKey('bild-$id'),
        child: switch (id) {
          'chats' => _m3Fest('liste', _m3Chatliste()),
          'id' => idScreen(),
          'add' => addScreen(),
          'test' => testScreen(),
          'hilfe' => hilfeScreen(),
          final s when s != 'set' && istEinstellung(s) => einstSeiteScreen(s),
          _ => settingsScreen(),
        },
      );

  // ---- Kopf ----

  /// So hoch ist die Zeile des Kopfs ohne die Uhr darueber (AppBarSmallTokens).
  static const _m3KopfHoehe = 64.0;

  /// Schrift im Kopf waechst nur begrenzt mit, sonst passt neben die Knoepfe kein Name mehr. Der
  /// grosse Titel im Inhalt waechst ganz.
  Widget _m3ImKopf(Widget kind) =>
      MediaQuery.withClampedTextScaling(maxScaleFactor: 1.35, child: kind);

  Widget _m3Kopf(String id) {
    if (id == 'chats') return _m3Fest('kopf', _m3ListenKopf());
    final f = _m3!;
    final titel = t(switch (id) {
      'id' => 'myId',
      'add' => 'addTitle',
      'test' => 'connTest',
      'hilfe' => 'hilfe.titel',
      _ => einstTitel(id),
    });
    return Padding(
      padding: EdgeInsets.only(top: MediaQuery.viewPaddingOf(context).top),
      child: SizedBox(
        height: _m3KopfHoehe,
        child: Row(children: [
          const SizedBox(width: 4),
          // Der Titel steht ueber der Spalte darunter, auch wenn die in der Mitte liegt.
          if (!reiter.contains(id))
            _m3Zurueck()
          else
            SizedBox(width: math.max(8, (_m3Seitenbreite - 640) / 2 - 8)),
          const SizedBox(width: 8),
          if (reiter.contains(id))
            Expanded(
              child: Semantics(
                container: true,
                header: true,
                child: _m3ImKopf(Text(gross(titel),
                    semanticsLabel: titel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _m3KopfTitel)),
              ),
            )
          else
          Expanded(
            child: ValueListenableBuilder<double>(
              valueListenable: _m3Lauf(id),
              builder: (_, weit, _) => ExcludeSemantics(
                child: AnimatedOpacity(
                  opacity: weit > 40 ? 1 : 0,
                  duration: Bewegung.aus(context) ? Duration.zero : M3Feder.wirkung.dauer,
                  child: _m3ImKopf(Text(titel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: M3Schrift.titelGross(f.s.onSurface))),
                ),
              ),
            ),
          ),
          ?_m3Mehr(id),
          SizedBox(width: _m3Mehr(id) == null ? 16 : 4),
        ]),
      ),
    );
  }

  /// Zu welcher Antwort der Hilfe das Fragezeichen im Kopf der Seite [id] fuehrt. HOECHSTENS
  /// EINES JE SEITE (mehr_dazu.dart).
  static String? _m3MehrName(String? id) => switch (id) {
        'add' => 'finden',
        final s? when s.startsWith('set-') => mehrDazuSeiten[s.substring(4)],
        _ => null,
      };

  Widget? _m3Mehr(String id) => id == 'hilfe'
      ? (_hilfeSucht
          ? null
          : M3Symbolknopf('magnifyingglass', t('hilfe.suche'), _hilfeSucheUm,
              key: const ValueKey('hilfe-lupe')))
      : switch (_m3MehrName(id)) {
        final name? => _m3MehrKnopf(name),
        _ => null,
      };

  Widget _m3MehrKnopf(String name) => M3Symbolknopf(
      'fragezeichen', _mehrDazuName(name), () => _zeigeHilfe(name),
      key: ValueKey('mehr-dazu-$name'));

  /// Der Titel im Kopf der drei Reiter.
  TextStyle get _m3KopfTitel =>
      M3Schrift.titelGross(_m3!.s.onSurface).copyWith(fontWeight: FontWeight.w500, height: 26 / 22);

  Widget _m3Zurueck([VoidCallback? tun]) => M3Symbolknopf(
      'zurueck', t('barrierefreiheit_semantik.zurueck'), tun ?? _gehZurueck,
      farbe: _m3!.s.onSurface);

  // ---- Leiste unten, Schiene an der Seite ----

  static const _m3Bilder = {
    'chats': ('bubble.left.and.bubble.right', 'bubble.left.and.bubble.right.fill'),
    'id': ('qrcode', 'qrcode'),
    'set': ('gearshape', 'gearshape.fill'),
  };

  /// Der Reiter, auf dem man schon steht, rollt nach oben.
  void _m3Waehle(String id) {
    if (screen == id) {
      if (_handLauf.hasClients) {
        Bewegung.aus(context)
            ? _handLauf.jumpTo(0)
            : unawaited(_handLauf.animateTo(0,
                duration: M3Feder.raumLangsam.dauer, curve: Curves.easeOutCubic));
      }
      return;
    }
    AppleHaptik.auswahl();
    go(id);
  }

  String _m3ReiterName(String id) =>
      gross(t(switch (id) { 'chats' => 'navChats', 'id' => 'navId', _ => 'navSet' }));

  /// Die Leiste unten (NavigationBarTokens): 64 hoch, dazu der Rand des Systems.
  Widget _m3Leiste(String aktiv) => Material(
        color: _m3!.s.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        child: Padding(
          padding: EdgeInsets.only(bottom: _m3Unten),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Row(children: [
              for (final id in reiter)
                Expanded(child: _m3Reiter(id, an: aktiv == id, hoch: 64)),
            ]),
          ),
        ),
      );

  /// Die Schiene (NavigationRailCollapsedTokens). Oben der Knopf, der sonst ueber der Liste
  /// schwebt.
  Widget _m3Schiene() {
    final mq = MediaQuery.of(context);
    final aktiv = screen == 'chat' || screen == 'add' ? 'chats' : reiter.contains(screen) ? screen : 'set';
    final niedrig = mq.size.height < 480;
    return SizedBox(
      width: _m3Schienenbreite,
      child: SafeArea(
        left: false,
        right: false,
        child: SingleChildScrollView(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Column(children: [
              SizedBox(height: niedrig ? 8 : 24),
              M3Schwebeknopf('plus', '', _zumHinzufuegen,
                  ansage: t('addContact'), schmal: true, hoehe: 0),
              SizedBox(height: niedrig ? 4 : 28),
              for (final id in reiter)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _m3Reiter(id, an: aktiv == id, hoch: niedrig ? 56 : 64),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  /// Ein Reiter: Zeichen auf seiner Kapsel, darunter das Wort. DIE KAPSEL WAECHST AUS DER MITTE,
  /// wenn man ihn waehlt, und sonst bewegt sich nichts.
  Widget _m3Reiter(String id, {required bool an, required double hoch}) {
    final s = _m3!.s;
    final name = _m3ReiterName(id), neu = id == 'chats' ? _neuesInChats : 0;
    final (leer, voll) = _m3Bilder[id]!;
    return _reiterAnsage(name,
        gewaehlt: an,
        neu: neu,
        knopf: M3Flaeche(
          key: ValueKey('reiter-$id'),
          onTap: () => _m3Waehle(id),
          auf: an ? s.onSecondaryContainer : s.onSurfaceVariant,
          rund: BorderRadius.circular(M3Ecke.gross),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: hoch, minWidth: double.infinity),
            child: ExcludeSemantics(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                const SizedBox(height: 6),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: an ? 1 : 0),
                  duration: Bewegung.aus(context) ? Duration.zero : M3Feder.raumSchnell.dauer,
                  curve: an ? M3Feder.raumSchnell : M3Feder.wirkung,
                  builder: (_, w, kind) => SizedBox(
                    width: 64,
                    height: 32,
                    child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                      if (w > .01)
                        Container(
                            width: 32 + 24 * w.clamp(0, 1.2),
                            height: 32,
                            decoration: ShapeDecoration(
                                color: s.secondaryContainer.withValues(alpha: w.clamp(0, 1)),
                                shape: const StadiumBorder())),
                      kind!,
                    ]),
                  ),
                  child: Stack(clipBehavior: Clip.none, children: [
                    M3Zeichen(an ? voll : leer, farbe: an ? s.onSecondaryContainer : s.onSurfaceVariant),
                    if (neu > 0)
                      PositionedDirectional(
                          start: 14, top: -5, child: M3Marke(neu, key: const ValueKey('reiter-zahl'))),
                  ]),
                ),
                const SizedBox(height: 4),
                // NOTFALLS KLEINER, nie abgeschnitten: "Einstellu…" sagt in der Schiene zu wenig.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(name,
                        maxLines: 1,
                        style: M3Schrift.wortMittel(an ? s.secondary : s.onSurfaceVariant)
                            .copyWith(fontWeight: an ? FontWeight.w700 : FontWeight.w500, letterSpacing: .2)),
                  ),
                ),
                const SizedBox(height: 6),
              ]),
            ),
          ),
        ));
  }

  // ---- Zwei Spalten ----

  /// Tablet und Fenster: Liste und Chat nebeneinander, jede auf ihrer eigenen Flaeche. Alle
  /// anderen Seiten stehen in einer Spalte.
  Widget _m3ZweiSpalten() {
    final f = _m3!;
    if (!const {'chats', 'chat'}.contains(screen)) return _m3Seiten();
    final unten = math.max(12.0, _m3Unten);
    // DIE LEERE FLAECHE rechts, bis jemand einen Chat waehlt, hat denselben Umriss wie er.
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: _m3Listenbreite,
          child: FocusTraversalGroup(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _m3Fest('kopf', _m3ListenKopf()),
              if (st.fernloeschung.faellig != null) fernBanner(),
              Expanded(child: Padding(padding: EdgeInsets.only(bottom: unten), child: _m3Fest('liste', _m3Chatliste()))),
            ]),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FocusTraversalGroup(
            child: screen == 'chat'
                ? Padding(
                    padding: EdgeInsets.only(bottom: unten),
                    child: _m3Fest('unterhaltung', _unterhaltungsFlaeche()))
                : Padding(
                    padding: EdgeInsets.only(
                        top: MediaQuery.viewPaddingOf(context).top + 12, bottom: unten),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                          color: f.blatt, borderRadius: BorderRadius.circular(M3Ecke.sehrGross)),
                      child: _m3NichtsGewaehlt(),
                    ),
                  ),
          ),
        ),
      ]),
    );
  }

  Widget _m3NichtsGewaehlt() {
    final s = _m3!.s;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ExcludeSemantics(
            child: M3Keks(
                groesse: 96,
                farbe: s.secondaryContainer,
                child: M3Zeichen('bubble.left.and.bubble.right', kasten: 40, farbe: s.onSecondaryContainer)),
          ),
          const SizedBox(height: 20),
          Text(t(contacts.isEmpty && st.gruppen.isEmpty ? 'noChats' : 'chooseChat'),
              textAlign: TextAlign.center, style: M3Schrift.textGross(s.onSurfaceVariant)),
        ]),
      ),
    );
  }

  /// Alles, bevor BitDM offen ist: Einrichten, die zwoelf Woerter, der Sperrbildschirm.
  Widget _m3Buehne() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (st.fernloeschung.faellig != null && st.hatIdentitaet && !st.gesperrt)
          SafeArea(bottom: false, child: fernBanner()),
        Expanded(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560), child: buildScreen()),
            ),
          ),
        ),
      ]);
}

/// Das Haus mit den Reitern und darueber die eine Seite, die hereinkommt. Wie [_HandStapel] auf
/// dem iPhone, aber mit Androids Bewegung: beide schieben sich ein Stueck und blenden ueber, und
/// die Zurueck-Geste zeigt schon beim Wischen, wohin es geht.
///
/// NICHT DER NAVIGATOR, aus demselben Grund wie dort.
class _M3Stapel extends StatefulWidget {
  const _M3Stapel({
    required this.oben,
    required this.darunter,
    required this.grund,
    required this.wurzel,
    required this.seite,
    required this.gesteErlaubt,
    required this.zurueck,
  });

  final String? oben;
  final String darunter;
  final Color grund;
  final Widget Function() wurzel;
  final Widget? Function(String) seite;
  final bool Function() gesteErlaubt;
  final VoidCallback zurueck;

  @override
  State<_M3Stapel> createState() => _M3StapelState();
}

class _M3StapelState extends State<_M3Stapel>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _zeigt;

  /// Die Seite, die gerade zu sehen ist, auch noch, waehrend sie geht.
  String? _da;

  /// Welche darunter hervorkommt, wenn es nur eine Stufe zurueckgeht.
  String? _zurueckZu;

  /// Die laufende Zurueck-Geste: wie weit (0 bis 1), und von welchem Rand.
  double _geste = 0;
  bool _vonRechts = false, _wischt = false;

  @override
  void initState() {
    super.initState();
    _da = widget.oben;
    _zeigt = AnimationController.unbounded(vsync: this, value: _da == null ? 0 : 1);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _zeigt.dispose();
    super.dispose();
  }

  // ---- Androids vorhersagende Zurueck-Geste (ab Android 14, wo das System sie meldet) ----

  @override
  bool handleStartBackGesture(PredictiveBackEvent e) {
    if (e.isButtonEvent || widget.oben == null || !widget.gesteErlaubt()) return false;
    setState(() {
      _wischt = true;
      _geste = 0;
      _vonRechts = e.swipeEdge == SwipeEdge.right;
    });
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent e) {
    if (_wischt) setState(() => _geste = e.progress.clamp(0, 1));
  }

  @override
  void handleCommitBackGesture() {
    if (!_wischt) return;
    setState(() => _wischt = false);
    widget.zurueck();
  }

  @override
  void handleCancelBackGesture() {
    if (_wischt) setState(() { _wischt = false; _geste = 0; });
  }

  @override
  void didUpdateWidget(_M3Stapel alt) {
    super.didUpdateWidget(alt);
    if (widget.oben == alt.oben) return;
    _zurueckZu = null;
    if (widget.oben case final neu?) {
      if (alt.oben != null && alt.darunter == neu) {
        _zurueckZu = neu;
        FocusManager.instance.primaryFocus?.unfocus();
        _fahre(0);
        return;
      }
      if (alt.oben != null && widget.darunter == alt.oben) _zeigt.value = 0;
      _geste = 0;
      _da = neu;
      _fahre(1);
    } else {
      FocusManager.instance.primaryFocus?.unfocus();
      _fahre(0);
    }
  }

  void _fahre(double ziel) {
    if (Bewegung.aus(context)) {
      _zeigt.value = ziel;
      if (ziel == 0) _angekommen();
      return;
    }
    unawaited(_zeigt.animateWith(M3Feder.raum.von(_zeigt.value, ziel)).then((_) {
      if (mounted && ziel == 0 && (widget.oben == null || _zurueckZu != null)) setState(_angekommen);
    }));
  }

  void _angekommen() {
    _da = _zurueckZu;
    if (_zurueckZu != null) _zeigt.value = 1;
    _zurueckZu = null;
    _geste = 0;
  }

  @override
  Widget build(BuildContext context) {
    final haus = switch (_zurueckZu) {
      final s? => widget.seite(s) ?? widget.wurzel(),
      _ => widget.wurzel(),
    };
    final seite = switch (_da) { null => null, final id => widget.seite(id) };
    final breite = MediaQuery.sizeOf(context).width;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    return ColoredBox(
      color: widget.grund,
      child: AnimatedBuilder(
        animation: _zeigt,
        builder: (_, _) {
          final w = seite == null ? 0.0 : _zeigt.value.clamp(0.0, 1.0);
          final g = Curves.easeOutCubic.transform(_geste);
          // Mit der Geste ist darunter schon alles da.
          final verdeckt = w >= 1 && !_wischt && _geste == 0;
          final darunter = widget.oben != null && _zurueckZu == null;
          final hausDa = _geste > 0 || _wischt ? 1.0 : (1 - w / .5).clamp(0.0, 1.0);
          return Stack(fit: StackFit.expand, children: [
            Offstage(
              offstage: verdeckt,
              child: TickerMode(
                enabled: !verdeckt,
                child: ExcludeFocus(
                  excluding: darunter,
                  child: IgnorePointer(
                    // NICHT ERST, WENN DIE FEDER RUHT: wer zurueckgeht, tippt sofort weiter.
                    ignoring: darunter,
                    child: ExcludeSemantics(
                      excluding: darunter,
                      child: _Blende(
                        da: hausDa,
                        schub: _geste > 0 ? 0 : (ltr ? -1 : 1) * breite * .12 * w,
                        child: haus,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (seite != null && (w > 0 || widget.oben != null))
              IgnorePointer(
                ignoring: widget.oben == null || _zurueckZu != null,
                child: _Blende(
                  da: _geste > 0 && !_wischt ? w : ((w - .25) / .5).clamp(0.0, 1.0),
                  schub: (ltr ? 1 : -1) * breite * .12 * (1 - w) + (_vonRechts ? -1 : 1) * 24 * g,
                  weite: 1 - .1 * g,
                  rund: 32 * g,
                  child: KeyedSubtree(key: ValueKey('seite-$_da'), child: seite),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

/// Verschiebt, verkleinert und blendet [child], IMMER MIT DEMSELBEN BAUM: sonst finge eine Seite
/// bei jedem Wechsel von vorn an. In Ruhe kostet es nichts.
class _Blende extends StatelessWidget {
  const _Blende({required this.da, required this.schub, this.weite = 1, this.rund = 0, required this.child});
  final double da, schub, weite, rund;
  final Widget child;

  @override
  Widget build(BuildContext context) => Transform.translate(
        offset: Offset(schub, 0),
        child: Transform.scale(
          scale: weite,
          child: Opacity(
            opacity: da,
            child: ClipRRect(
                clipBehavior: rund > 0 ? Clip.antiAlias : Clip.none,
                borderRadius: BorderRadius.circular(rund),
                child: child),
          ),
        ),
      );
}
