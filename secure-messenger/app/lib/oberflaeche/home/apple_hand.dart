// apple_hand.dart — das Thema "Liquid Glass" unter dem Finger: wie das iPhone aufgebaut ist.
//
// Teil von home.dart (part). Nur mit [_Thema._apple] und [appleHand]; am Mac baut
// apple_rahmen.dart. Blasen, Zeilen, Knoepfe und Blaetter sind dieselben wie dort, nur
// groesser ([mass]).
//
// UNTEN DAS HAUS mit den drei Reitern, darueber faehrt eine Seite von rechts herein: der
// Chat, "Hinzufuegen", die Hilfe. JEDE DER BEIDEN HAT IHRE EIGENE GLASEBENE ([GlasSeite]):
// beim Zurueckwischen bewegt sich die eine ueber der anderen, und das Glas geht mit.
//
// DER INHALT REICHT BIS AN ALLE RAENDER, auch unter Uhr, Balken und Tastatur. Abstand
// halten nur Kopf und Fuss.
part of '../home.dart';

extension _AppleHand on _HomeState {
  /// Was [bau] baut, haelt [s] fuer den Bildschirm. Unter dem Finger stehen beim Wischen
  /// zwei da: der, zu dem es geht, und der, den man verlaesst.
  T _mitSchirm<T>(String s, T Function() bau) {
    final vorher = _schirmDarin;
    _schirmDarin = s;
    try {
      return bau();
    } finally {
      _schirmDarin = vorher;
    }
  }

  /// Wo Apple seine Leisten hinsetzt, abgemessen an UIKit unter iOS 27.3: hochkant am
  /// sicheren Rand und 16 Punkt von der Seite (20 auf den grossen), quer 24 von oben und
  /// 24 Punkt NAEHER am Rand als der sichere Bereich.
  ({double oben, double links, double rechts, bool quer}) get _handRand {
    final mq = MediaQuery.of(context);
    if (eigenesGlas) return _glasSchirmRand(mq);
    final r = mq.viewPadding, quer = mq.size.width > mq.size.height;
    final rand = !quer && mq.size.width > 413 ? 20.0 : 16.0;
    double seite(double s) => math.max(rand, quer ? s - 24 : s);
    return (oben: quer ? 24 : r.top, links: seite(r.left), rechts: seite(r.right), quer: quer);
  }

  double get _handTastatur => MediaQuery.viewInsetsOf(context).bottom;

  /// Quer mit offener Tastatur: zwischen Kopf und Tasten passt gerade noch die Schreibzeile, mit
  /// einer Zeile Text.
  bool get _handEng =>
      _apple != null &&
      appleHand &&
      _handTastatur > 0 &&
      MediaQuery.sizeOf(context).height - _handTastatur < _handRand.oben + 168;

  Widget _handGeruest() {
    if (!_appleImInneren) return _handBuehne();
    final wurzel = switch (screen) {
      'chat' || 'add' => 'chats',
      'test' || 'nahHilfe' || 'hilfe' => _einstVon,
      final s when s != 'set' && istEinstellung(s) => 'set',
      final s => s,
    };
    return _HandStapel(
      oben: reiter.contains(screen) ? null : screen,
      grund: _apple!.grund,
      darunter: wurzel,
      wurzel: () => _handSeite(wurzel, darunter: !reiter.contains(screen)),
      seite: (s) => s == 'chat' && chat == null ? null : _handSeite(s),
      zurueck: () => go(wurzel),
    );
  }

  /// IN DIESER REIHENFOLGE LIEST DIE VORLESEFUNKTION, von klein nach gross. Nach der Lage
  /// geordnet kaeme der Inhalt zuerst: er beginnt am Rand des Schirms, unter dem Kopf. "Zurück"
  /// und der Name standen deshalb hinter allen Nachrichten.
  ///
  /// UND SO GEHT AUCH TAB ([_tabNachSchichten]). Nach der Lage sprang es bis 25.12.2026 in den
  /// Einstellungen zwischen der Chatliste und den Gruppen hin und her, Zeile fuer Zeile.
  ///
  /// NICHT IN EINER VERDECKTEN SEITE ([an] false): Flutter stolpert ueber einen Behaelter, der
  /// sich aendert, waehrend er nicht im Vorlesebaum steht (Null in
  /// `_RenderObjectSemantics._buildSemanticsSubtree`, Flutter 3.44.8, etwa jeder sechste Lauf).
  Widget _vorgelesen(double wann, Widget kind, {bool an = true}) =>
      Semantics(
          container: an,
          sortKey: an ? OrdinalSortKey(wann) : null,
          child: FocusTraversalOrder(
              order: NumericFocusOrder(wann), child: FocusTraversalGroup(child: kind)));

  /// Um alle Schichten einer Seite: Tab geht in der Reihenfolge von [_vorgelesen] durch sie.
  Widget _tabNachSchichten(Widget schichten) =>
      FocusTraversalGroup(policy: OrderedTraversalPolicy(), child: schichten);

  /// Eine Seite: Inhalt, weicher Rand, Glas, und darauf Kopf und Fuss.
  ///
  /// [darunter]: eine andere liegt darueber.
  Widget _handSeite(String id, {bool darunter = false}) {
    final f = _apple!;
    final chatDa = id == 'chat', unten = reiter.contains(id);
    final grund = chatDa || id == 'chats' ? f.grund : f.seitengrund;
    return GlasSeite(
      child: Builder(
        builder: (ctx) => NotificationListener<Notification>(
          // AUCH, WENN NIEMAND ROLLT: ein anderer Reiter bringt seine eigene Stelle mit.
          onNotification: (n) {
            final wo = switch (n) {
              ScrollNotification(depth: 0, :final metrics) => metrics,
              ScrollMetricsNotification(depth: 0, :final metrics) => metrics,
              _ => null,
            };
            if (wo != null && wo.axis == Axis.vertical) {
              GlasSeite.gerollt(ctx)?.value = wo.pixels;
            }
            if (chatDa && n is ScrollUpdateNotification && n.depth == 0) {
              _verlaufRollt(n.scrollDelta ?? 0);
            }
            return false;
          },
          child: ColoredBox(
            color: grund,
            child: _tabNachSchichten(_SeitenAnordnung(
              delegate: _AppleAnordnung(links: 0, hand: true, rechts: _handRand.rechts),
              children: _handOrdnung([
                LayoutId(
                  id: _Platz.inhalt,
                  child: LayoutBuilder(
                      builder: (_, c) => _vorgelesen(
                          2, _mitSchirm(id, () => _handInhalt(id, c as _Verdeckt)),
                          an: !darunter)),
                ),
                LayoutId(
                    id: _Platz.rand,
                    child: LayoutBuilder(
                        builder: (_, c) =>
                            _handKanten((c as _Verdeckt).kopf, c.fuss, chatDa, grund))),
                LayoutId(id: _Platz.glas, child: const GlasEbeneHier()),
                LayoutId(
                    id: _Platz.kopf,
                    child: _vorgelesen(
                        1,
                        _mitSchirm(
                            id,
                            () => !chatDa
                                ? _handKopf(id)
                                // DANN WEICHT DER KOPF: was man gerade beantwortet, die Befehle und was
                                // schiefging, sind wichtiger. Mit der Tastatur geht es vorbei.
                                : _handEng && _leistenDa(chat ?? c1)
                                    ? SizedBox(height: _handRand.oben)
                                    : _appleChatKopf()),
                        an: !darunter)),
                if (chatDa)
                  LayoutId(id: _Platz.fuss, child: _vorgelesen(4, _mitSchirm(id, _appleChatFuss)))
                else if (unten)
                  LayoutId(id: _Platz.fuss, child: _vorgelesen(4, _handReiter(id), an: !darunter)),
                if (chatDa) LayoutId(id: _Platz.nachUnten, child: _appleNachUnten()),
              ]),
            )),
          ),
        ),
      ),
    );
  }

  /// Die Schichten einer Seite: Inhalt, Rand, Glas, dann alles andere. EIGENES GLAS LIEGT UNTER
  /// DEM RAND (glas_teile.dart), dort tauschen der zweite und der dritte.
  List<Widget> _handOrdnung(List<Widget> s) =>
      eigenesGlas ? [s[0], s[2], s[1], ...s.skip(3)] : s;

  /// Apples weicher Rand unter Kopf und Fuss, und darunter unser Anteil ([GlasSchwund],
  /// [GlasWeich]). Der untere sitzt bei offener Tastatur auf ihr.
  Widget _handKanten(double kopf, double fuss, bool chatDa, Color grund) {
    if (eigenesGlas) return _glasKanten(kopf, fuss, chatDa, grund);
    final tastatur = chatDa ? _handTastatur : 0.0;
    final durchsicht = !_apple!.stand.ohneTransparenz;
    return IgnorePointer(
      child: Stack(children: [
        Positioned.fill(
          child: Builder(
            builder: (ctx) => CustomPaint(
              painter: GlasSchwund(
                  grund: grund,
                  kopf: kopf,
                  fuss: fuss,
                  tastatur: tastatur,
                  gerollt: chatDa ? null : GlasSeite.gerollt(ctx),
                  deckend: !durchsicht,
                  dunkel: _apple!.dunkel,
                  formen: GlasSeite.von(ctx),
                  wo: () => ctx.mounted ? ctx.findRenderObject() as RenderBox? : null),
            ),
          ),
        ),
        Positioned.fill(
          child: Builder(
              builder: (ctx) => GlasWeich(GlasSeite.von(ctx)!,
                  grund: grund, dunkel: _apple!.dunkel, an: durchsicht)),
        ),
        Positioned(
            top: 0, left: 0, right: 0, height: kopf + 12,
            child: GlasForm(formen: _glas, kante: 'oben', rundung: 0, child: const SizedBox.expand())),
        if (fuss > 0)
          Positioned(
              bottom: tastatur, left: 0, right: 0, height: math.max(0, fuss - tastatur) + 12,
              child:
                  GlasForm(formen: _glas, kante: 'unten', rundung: 0, child: const SizedBox.expand())),
      ]),
    );
  }

  Widget _handInhalt(String id, _Verdeckt platz) {
    _appleKopfHoehe = platz.kopf;
    _appleFussHoehe = platz.fuss;
    if (id == 'chat') return _appleVerlauf(platz);
    final Widget inhalt = switch (id) {
      'chats' => _handListe(),
      'id' => idScreen(),
      'add' => addScreen(),
      'test' => testScreen(),
      'nahHilfe' => nahHilfeScreen(),
      'hilfe' => hilfeScreen(),
      final s when s != 'set' && istEinstellung(s) => einstSeiteScreen(s),
      _ => settingsScreen(),
    };
    final mq = MediaQuery.of(context);
    return Padding(
      // UEBER DER TASTATUR HOERT DIE SEITE AUF: dann rollt Flutter ein Feld von selbst so,
      // dass man sieht, was man schreibt.
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: MediaQuery(
        data: mq.copyWith(
            padding: EdgeInsets.only(top: platz.kopf, bottom: platz.fuss),
            viewInsets: EdgeInsets.zero),
        child: KeyedSubtree(key: ValueKey('bild-$id'), child: inhalt),
      ),
    );
  }

  // ---- Kopf ----

  /// Der Kopf ueber allem, was kein Chat ist: zurueck, "Neu", und der kleine Titel, sobald
  /// der grosse weggerollt ist.
  Widget _handKopf(String id) {
    final r = _handRand;
    final titel = t(switch (id) {
      'chats' => 'chats',
      'id' => 'myId',
      'add' => 'addTitle',
      'test' => 'connTest',
      'nahHilfe' => 'nearGuide',
      'hilfe' => 'hilfe.titel',
      _ => einstTitel(id),
    });
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(r.links, r.oben, r.rechts, 6),
        child: SizedBox(
          height: _appleKnopf,
          child: Stack(children: [
            // DER KLEINE TITEL STEHT OHNE GLAS, wie in Apples Apps: eine Kapsel laege als
            // Deckel auf den Namen der Liste. Lesbar macht ihn der Rand dahinter
            // ([GlasSchwund]).
            Positioned.fill(
              left: 52,
              right: 52,
              child: Builder(
                builder: (ctx) => ValueListenableBuilder<double>(
                  valueListenable: GlasSeite.gerollt(ctx)!,
                  builder: (_, weit, _) => weit <= 44
                      ? const SizedBox.shrink()
                      : ExcludeSemantics(
                          child: Center(
                            child: _Einblenden(child: _handTitel(titel)),
                          ),
                        ),
                ),
              ),
            ),
            if (!reiter.contains(id))
              Align(
                alignment: Alignment.centerLeft,
                child: _appleRundknopf(
                    'chevron.left', t('barrierefreiheit_semantik.zurueck'), _gehZurueck),
              ),
            if (id == 'chats') Align(alignment: Alignment.centerRight, child: _appleNeu()),
          ]),
        ),
      ),
      ..._appleFernBalken(rand: EdgeInsets.fromLTRB(r.links, 2, r.rechts, 8)),
    ]);
  }

  /// Eine Seite, die als eigene Route ueber allem liegt (die Wallet): Zurueck auf Glas, der
  /// grosse Titel im Inhalt, und klein in der Mitte, sobald er weggerollt ist.
  Widget _handUnterseite(BuildContext ctx, {required String titel, required Widget kind, Key? key}) {
    final f = _apple!;
    final r = _handRand, mq = MediaQuery.of(ctx);
    final kopf = r.oben + _appleKopfZeile;
    return Scaffold(
      key: key,
      backgroundColor: f.seitengrund,
      body: GlasSeite(
        child: Builder(
          builder: (ctx) => NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.depth == 0) GlasSeite.gerollt(ctx)?.value = n.metrics.pixels;
              return false;
            },
            child: Stack(fit: StackFit.expand, children: [
              SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(r.links, kopf, r.rechts, mq.padding.bottom + 28),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  h2(titel),
                  const SizedBox(height: 14),
                  kind,
                ]),
              ),
              ..._handOrdnung([
                const SizedBox.shrink(),
                _handKanten(kopf, 0, false, f.seitengrund),
                const GlasEbeneHier(),
              ]),
              Positioned(
                top: r.oben,
                left: r.links,
                right: r.rechts,
                height: _appleKnopf,
                child: Stack(children: [
                  Positioned.fill(
                    left: 52,
                    right: 52,
                    child: ValueListenableBuilder(
                      valueListenable: GlasSeite.gerollt(ctx)!,
                      builder: (_, weit, _) => weit <= 44
                          ? const SizedBox.shrink()
                          : ExcludeSemantics(
                              child: Center(child: _Einblenden(child: _handTitel(titel)))),
                    ),
                  ),
                  Align(
                      alignment: Alignment.centerLeft,
                      child: _appleRundknopf('chevron.left', t('barrierefreiheit_semantik.zurueck'),
                          () => Navigator.maybePop(ctx))),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// Knopf und Luft darunter: so hoch ist der Kopf unter dem oberen Rand.
  static double get _appleKopfZeile => _appleKnopf + 6;

  Widget _handTitel(String titel) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.35,
        child: Text(titel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: systemschrift(17,
                genau: true, gewicht: FontWeight.w600, farbe: _apple!.text, hoehe: 1.2)),
      );

  // ---- Reiter ----

  /// Die Leiste unten, gemessen an UITabBar: 312 mal 62, 21 vom Rand; quer 44 hoch, 20 vom
  /// Rand und die Namen neben den Zeichen.
  Widget _handReiter(String aktiv) {
    final f = _apple!;
    final quer = _handRand.quer;
    const ziele = ['chats', 'id', 'set'];
    final neu = _neuesInChats;
    Widget feld(String id, String name, String zeichen) {
      final an = aktiv == id;
      final farbe = an ? f.wahlZeichen : f.glasText;
      final bild = Stack(clipBehavior: Clip.none, children: [
        Zeichen(zeichen, groesse: quer ? 16 : 20, genau: true, gewicht: Gewicht.mittel, farbe: farbe),
        if (id == 'chats' && neu > 0) Positioned(
              left: quer ? 14 : 20,
              top: -6,
              child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: _reiterZahl(neu))),
      ]);
      final wort = MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.1,
          child: Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: systemschrift(quer ? 12 : 10,
                  genau: true, gewicht: FontWeight.w600, farbe: farbe, hoehe: 1.2)));
      return _reiterAnsage(name,
          gewaehlt: an,
          neu: id == 'chats' ? neu : 0,
          knopf: AppleDruck(
            key: ValueKey('reiter-$id'),
            onTap: () => _handWaehle(id),
            bau: (_, _, _) => ExcludeSemantics(
              child: quer
                  ? Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: ShapeDecoration(
                          color: an ? f.fuellWahl : null, shape: const StadiumBorder()),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        bild,
                        const SizedBox(width: 7),
                        wort,
                      ]),
                    )
                  : SizedBox(
                      height: 54,
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        SizedBox(height: 28, child: Center(child: bild)),
                        const SizedBox(height: 1),
                        wort,
                      ]),
                    ),
            ),
          ));
    }

    final felder = [
      feld('chats', t('navChats'), 'bubble.left.and.bubble.right.fill'),
      feld('id', t('navId'), 'qrcode'),
      feld('set', t('navSet'), 'gearshape.fill'),
    ];
    return Padding(
      padding: EdgeInsets.only(left: 16, right: 16, bottom: _handUnten(quer ? 20 : 21)),
      child: Center(
        heightFactor: 1,
        child: KeyedSubtree(
          key: _navSchluessel,
          child: _glasForm(
            schleier: f.schleierReiter,
            Padding(
              padding: const EdgeInsets.all(4),
              child: quer
                  ? Row(mainAxisSize: MainAxisSize.min, children: felder)
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 304),
                      child: LayoutBuilder(builder: (ctx, c) {
                        // Bei Apple ueberlappen die Felder um acht Punkt.
                        final breit = (c.maxWidth + 16) / 3, schritt = breit - 8;
                        return SizedBox(
                          height: 54,
                          child: Stack(children: [
                            // DIE WAHL GLEITET: eine Fuellung AUF dem Glas, kein zweites
                            // Glas darin.
                            AnimatedPositioned(
                              duration:
                                  Bewegung.aus(ctx) ? Duration.zero : const Duration(milliseconds: 380),
                              curve: const Cubic(.2, 1.15, .35, 1),
                              left: schritt * ziele.indexOf(aktiv),
                              top: 0,
                              bottom: 0,
                              width: breit,
                              child: DecoratedBox(
                                  decoration: ShapeDecoration(
                                      color: f.fuellWahl, shape: const StadiumBorder())),
                            ),
                            Row(children: [for (final w in felder) Expanded(child: w)]),
                          ]),
                        );
                      }),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  /// Der Reiter, auf dem man schon steht, rollt nach oben — wie ueberall auf dem iPhone.
  void _handWaehle(String id) {
    if (screen != id) return go(id);
    if (_handLauf.hasClients) {
      unawaited(_handLauf.animateTo(0,
          duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic));
    }
  }

  // ---- Chatliste ----

  /// Grosse Ueberschrift, Suche, Filter und die Zeilen in EINER rollenden Liste, wie in
  /// Nachrichten: alles laeuft unter dem Glas durch.
  Widget _handListe() {
    final r = _handRand;
    final kinder = _sucht
        ? _suchKinder()
        : _wirksamerFilter == 'stern'
            ? _sternKinder()
            : _listenInhalt();
    return ListView(
      key: const PageStorageKey('hand-chatliste'),
      controller: _handLauf,
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(math.max(0, r.links - 16), _appleKopfHoehe,
          math.max(0, r.rechts - 16), _appleFussHoehe + 14),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Flexible(child: h2(t('chats'))),
            const SizedBox(width: 12),
            Flexible(child: Padding(padding: const EdgeInsets.only(top: 6), child: _verbindungsKnopf())),
          ]),
        ),
        _appleSuchfeld(),
        if (!_sucht && !_zeigeArchiv) ...[const SizedBox(height: 10), _appleFilter()],
        const SizedBox(height: 8),
        ...kinder,
      ],
    );
  }

  /// Eine Zeile wie in Nachrichten: 56 Punkt Bild, Name mit der Zeit rechts, zwei Zeilen
  /// Vorschau, und die Haarlinie beginnt beim Namen.
  Widget _handChatZeile({
    required String id,
    required String ansage,
    required Widget bild,
    required String titel,
    required bool titelIstId,
    required String vorschau,
    required String zeit,
    required int zahl,
    required bool angeheftet,
    required bool stumm,
    required bool blass,
    Widget? rechts,
    required VoidCallback onTap,
    void Function(Offset? stelle)? menue,
    Key? key,
  }) {
    final f = _apple!;
    final vorschauStil = systemschrift(15, genau: true, farbe: f.text2, hoehe: 1.28);
    return Semantics(
      container: true,
      button: true,
      label: ansage,
      child: AppleDruck(
        key: key,
        onTap: onTap,
        onLongPress: menue == null ? null : () => menue(null),
        onHalten: menue,
        bau: (_, druck, fokus) => ExcludeSemantics(
          child: ColoredBox(
            color: druck || fokus ? f.fuellZart : const Color(0x00000000),
            child: Abzug(
              kennung: 'chat-$id',
              child: Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: bild),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 76),
                    padding: const EdgeInsets.fromLTRB(0, 10, 16, 10),
                    decoration: BoxDecoration(border: Border(bottom: _haarlinie)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                        Expanded(
                          child: Text(titel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _alsKennung(
                                  systemschrift(17,
                                      genau: true,
                                      gewicht: FontWeight.w600,
                                      farbe: blass ? f.text2 : f.text,
                                      hoehe: 1.25),
                                  wenn: titelIstId)),
                        ),
                        const SizedBox(width: 8),
                        Text(zeit, style: systemschrift(15, genau: true, farbe: f.text2, hoehe: 1.25)),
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
                                padding: const EdgeInsets.only(left: 8, top: 3),
                                child: Zeichen(z, groesse: 13, genau: true, farbe: f.text2)),
                        if (zahl > 0)
                          Padding(padding: const EdgeInsets.only(left: 8), child: _appleZahl(zahl)),
                        ?rechts,
                      ]),
                    ]),
                  ),
                ),
              ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  BorderSide get _haarlinie => BorderSide(
      color: _apple!.trenner, width: 1 / MediaQuery.devicePixelRatioOf(context));

  // ---- Einrichtung und Sperre ----

  /// Alles, bevor BitDM offen ist. OHNE KARTE, ANDERS ALS AM MAC: dort schwebt die Tafel in
  /// einem Fenster, hier fuellte sie den Schirm, und Glas unter Absaetzen ist keins. Mit der
  /// Tastatur rueckt alles nach oben.
  Widget _handBuehne() {
    final mq = MediaQuery.of(context);
    final r = _handRand;
    _appleKopfHoehe = 0;
    _appleFussHoehe = 0;
    return GlasSeite(
      child: ColoredBox(
        color: _apple!.seitengrund,
        child: Stack(fit: StackFit.expand, children: [
          const GlasEbeneHier(),
          AnimatedPadding(
            duration: const Duration(milliseconds: 90),
            padding: EdgeInsets.fromLTRB(
                math.max(0, r.links - 16),
                r.quer ? 8 : math.max(mq.viewPadding.top, 12),
                math.max(0, r.rechts - 16),
                mq.viewInsets.bottom),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: r.quer ? 780 : 480),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ..._appleFernBalken(rand: const EdgeInsets.fromLTRB(16, 0, 16, 10)),
                  Expanded(
                    child: MediaQuery(
                      data: mq.copyWith(padding: EdgeInsets.zero, viewInsets: EdgeInsets.zero),
                      child: buildScreen(),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  /// Ein Schirm davon, wie Apples Willkommensseiten: der Inhalt steht in der Mitte und rollt,
  /// wenn er nicht passt, und [fuss] mit den Knoepfen bleibt unten stehen, auch ueber der
  /// Tastatur. Quer stehen sie daneben.
  Widget _handSchirm({Key? key, required List<Widget> kinder, required List<Widget> fuss}) {
    final quer = _handRand.quer && _handTastatur == 0;
    final luft = _handTastatur == 0 ? 16.0 : 4.0;
    final inhalt = LayoutBuilder(
      builder: (_, c) => RolltMitRand(
        child: SingleChildScrollView(
          key: key,
          padding: EdgeInsets.fromLTRB(24, luft, 24, luft),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: math.max(0, c.maxHeight - 2 * luft)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: kinder),
          ),
        ),
      ),
    );
    // Kleiner Schirm, grosse Schrift, vier Arten zu entsperren: dann rollt auch, was unten steht.
    final hoechstens = MediaQuery.sizeOf(context).height * .62;
    final unten = Padding(
      padding: EdgeInsets.fromLTRB(
          24, 6, 24, _handTastatur > 0 ? 8 : math.max(14, MediaQuery.viewPaddingOf(context).bottom)),
      child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: fuss),
    );
    // DERSELBE BAUM HOCHKANT UND QUER: geht die Tastatur auf, wechselt es, und ein neu gebautes
    // Feld verloere den Fokus. Dann ginge sie gleich wieder zu.
    return Flex(
      direction: quer ? Axis.horizontal : Axis.vertical,
      crossAxisAlignment: quer ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
      children: [
        Expanded(child: inhalt),
        quer
            ? SizedBox(width: 330, child: SingleChildScrollView(child: unten))
            : ConstrainedBox(
                constraints: BoxConstraints(maxHeight: hoechstens),
                child: SingleChildScrollView(clipBehavior: Clip.none, child: unten)),
      ],
    );
  }

  /// Der erste Schirm: das Zeichen, der Titel, drei Zeilen. Unten der eine Knopf und der Weg
  /// fuer alle, die schon da sind.
  Widget _handWillkommen(List<Widget> hinweise) {
    final f = _apple!;
    Text leise(String s, {Key? key}) => Text(s,
        key: key,
        textAlign: TextAlign.center,
        style: systemschrift(13, genau: true, farbe: p.muted, hoehe: 1.35));
    return _handSchirm(kinder: [
      const ExcludeSemantics(child: Zeichen.derApp(groesse: 80)),
      const SizedBox(height: 18),
      Semantics(
        container: true,
        header: true,
        child: Text('${t('h1a')}\n${t('h1b')}',
            textAlign: TextAlign.center,
            style: systemschrift(34, genau: true, gewicht: FontWeight.w700, farbe: p.ink, hoehe: 1.12)),
      ),
      const SizedBox(height: 10),
      Text(t('intro'),
          textAlign: TextAlign.center,
          style: systemschrift(16, genau: true, farbe: p.muted, hoehe: 1.35)),
      const SizedBox(height: 26),
      for (final (zeichen, text) in [
        ('person.crop.circle.badge.xmark', t('b1')),
        ('key.fill', t('b2')),
        ('arrow.clockwise', t('b3')),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(children: [
            SizedBox(
                width: 40,
                child: Center(child: Zeichen(zeichen, groesse: 24, genau: true, farbe: f.akzentText))),
            const SizedBox(width: 12),
            Expanded(
                child: Text(text, style: systemschrift(16, genau: true, farbe: p.ink, hoehe: 1.3))),
          ]),
        ),
      ...hinweise,
      const SizedBox(height: 12),
      ..._gruppiert(_appleStartZeilen()),
      if (st.torBeimStart) ...[
        const SizedBox(height: 8),
        leise(t('n_sicher.torBeimStart'), key: const ValueKey('tor-beim-start-text')),
      ],
      const SizedBox(height: 14),
      leise(t('n_geraete.startMitbenutzen').replaceFirst('{knopf}', t('restoreLink')),
          key: const ValueKey('start-mitbenutzen')),
    ], fuss: [
      _appleBuehnenKnopf(t('create'), doCreate, haupt: true),
      const SizedBox(height: 4),
      Center(child: _appleTextKnopf(t('restoreLink'), _zurWiederherstellung)),
    ]);
  }

  /// Der Sperrschirm. Das Passwortfeld steht gleich da, und der Knopf darunter bleibt ueber der
  /// Tastatur stehen. IST SIE OFFEN, GEHEN ZEICHEN UND SAETZE WEG: auf dem kleinen iPhone lag
  /// das Feld sonst dahinter, und man tippte blind.
  ///
  /// [pin] und [stick] gibt es auf dem iPhone nicht, aber unter Android im Thema "Glas". Wer
  /// nur eins davon hat, kaeme ohne den Knopf nicht mehr hinein.
  Widget _handSperre({
    required List<Widget> hinweise,
    required bool bio,
    required bool pin,
    required bool pw,
    required bool stick,
  }) {
    final keiner = !bio && !pin && !pw && !stick;
    // Der erste traegt die Betonung.
    final arten = [
      if (bio) (t('unlockBio'), _entsperreMitBiometrie),
      if (pin) (t('unlockDevPin'), _entsperreMitGeraetePin),
      if (pw && !_sperreNurPasswort) (t('unlockPw'), _fragePasswort),
      if (stick) (t('unlockStick'), _entsperreMitStick),
    ];
    final tippt = _handTastatur > 0;
    final hoch = MediaQuery.sizeOf(context).height - _handTastatur;
    final kurz = systemschrift(16, genau: true, farbe: p.muted, hoehe: 1.35);
    final lang = systemschrift(14, genau: true, farbe: p.muted, hoehe: 1.4);
    // QUER MIT GROSSER SCHRIFT STEHT DAS FELD VOR DER ERKLAERUNG: sonst lag es unter dem Rand,
    // und zu sehen waren nur Text und "Entsperren".
    final eng = !tippt &&
        _sperreNurPasswort &&
        _handRand.quer &&
        hoch / (MediaQuery.textScalerOf(context).scale(16) / 16) < 340;
    final erklaerung = [
      const SizedBox(height: 8),
      Text(t('n_apple.gesperrtKurz'),
          key: const ValueKey('sperre-erklaerung'), textAlign: TextAlign.center, style: kurz),
      if (_sperrMehr) ...[
        const SizedBox(height: 10),
        Text('${t('lockedSub')}\n\n${t('n_sperre.empfangGesperrt')}',
            key: const ValueKey('sperre-mehr-text'), textAlign: TextAlign.center, style: lang),
      ] else
        _appleTextKnopf(t('einstieg.mehrErfahren'), () => setState(() => _sperrMehr = true),
            key: const ValueKey('sperre-mehr')),
      const SizedBox(height: 14),
      ...hinweise,
    ];
    return _handSchirm(kinder: [
      if (!tippt && !eng) ...[
        _appleSchlossZeichen(80),
        const SizedBox(height: 16),
      ],
      if (!tippt || hoch > 330) h2(t('locked'), size: 28),
      if (!tippt && !eng) ...erklaerung else const SizedBox(height: 10),
      if (_sperreNurPasswort) ...[
        KeyedSubtree(
          key: const ValueKey('sperr-feld'),
          child: _geheimFeld(pwCtl, t('pwHint'),
              feldKey: const ValueKey('sperre-passwort'),
              fokus: _pwFokus,
              beiFertig: _entsperreMitFeld, beiAenderung: () {
            if (lockFehler != null) setState(() => lockFehler = null);
          }),
        ),
        if (lockFehler == null && !tippt) ...[
          const SizedBox(height: 8),
          Text(t('pwUnlockHint'),
              textAlign: TextAlign.center,
              style: systemschrift(13, genau: true, farbe: p.muted, hoehe: 1.35)),
        ],
      ],
      if (lockFehler case final fehler?) ...[
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(fehler,
              textAlign: TextAlign.center,
              style: systemschrift(15, genau: true, farbe: _apple!.rotText, hoehe: 1.3)),
        ),
      ],
      if (keiner) _hinweisKasten(t('lockedNoFactor')),
      if (eng) ...erklaerung,
    ], fuss: [
      if (_sperreNurPasswort)
        _appleBuehnenKnopf(t(_oeffnetGerade ? 'n_sperre.laeuft' : 'unlock'),
            _oeffnetGerade ? null : _entsperreMitFeld, haupt: true),
      for (final (i, (name, tun)) in arten.indexed) ...[
        if (i > 0) const SizedBox(height: 8),
        _appleBuehnenKnopf(name, tun, haupt: i == 0),
      ],
      if (stick) ...[const SizedBox(height: 8), _appleStickWeg()],
      if (!tippt) ...[
        const SizedBox(height: 4),
        Center(
          child: _appleTextKnopf(
              t(keiner ? 'n_sperre.woerterKnopf' : 'n_sperre.anders'), _oeffneSperrHilfe,
              key: const ValueKey('sperre-anders')),
        ),
      ],
    ]);
  }
}

/// Das Haus und darueber die eine Seite, die von rechts hereinfaehrt. Sie laesst sich vom
/// linken Rand aus zurueckwischen, wie ueberall auf dem iPhone.
///
/// NICHT DER NAVIGATOR: BitDM wechselt seine Bildschirme ueber eine Variable
/// ([_Navigation.go]), auf jeder Plattform gleich. Hier wird nur daraus, was man sieht.
class _HandStapel extends StatefulWidget {
  const _HandStapel({
    required this.oben,
    required this.darunter,
    required this.grund,
    required this.wurzel,
    required this.seite,
    required this.zurueck,
  });

  /// Welche Seite ueber dem Haus steht, oder null.
  final String? oben;

  /// Und auf welcher sie liegt: das Haus, oder eine Gruppe der Einstellungen.
  final String darunter;
  final Color grund;
  final Widget Function() wurzel;

  /// Null: die gibt es nicht mehr, etwa nach dem Entfernen des Kontakts.
  final Widget? Function(String) seite;
  final VoidCallback zurueck;

  @override
  State<_HandStapel> createState() => _HandStapelState();
}

class _HandStapelState extends State<_HandStapel> with SingleTickerProviderStateMixin {
  late final AnimationController _zeigt;

  /// Die Seite, die gerade zu sehen ist — auch noch, waehrend sie hinausfaehrt.
  String? _da;

  /// Welche Seite darunter hervorkommt, wenn es nur eine Stufe zurueckgeht.
  String? _zurueckZu;

  /// Punkte je Sekunde, geteilt durch die Breite: so schnell war der Finger beim Loslassen.
  double _schwung = 0;

  @override
  void initState() {
    super.initState();
    _da = widget.oben;
    _zeigt = AnimationController.unbounded(vsync: this, value: _da == null ? 0 : 1);
  }

  @override
  void didUpdateWidget(_HandStapel alt) {
    super.didUpdateWidget(alt);
    if (widget.oben == alt.oben) return;
    _zurueckZu = null;
    if (widget.oben case final neu?) {
      if (alt.oben != null && alt.darunter == neu) {
        // EINE STUFE ZURUECK, aber nicht bis zum Haus (Verbindungstest auf "Verbindung"): die
        // alte Seite faehrt hinaus, darunter steht schon die neue.
        _zurueckZu = neu;
        FocusManager.instance.primaryFocus?.unfocus();
        _fahre(0);
        return;
      }
      // Eine Stufe tiefer: sie kommt ueber die, die gerade noch oben war.
      if (alt.oben != null && widget.darunter == alt.oben) _zeigt.value = 0;
      _da = neu;
      _fahre(1);
    } else {
      // Die Seite steht noch da, solange sie faehrt; die Tastatur soll nicht warten.
      FocusManager.instance.primaryFocus?.unfocus();
      _fahre(0);
    }
  }

  @override
  void dispose() {
    _zeigt.dispose();
    super.dispose();
  }

  void _fahre(double ziel) {
    final schwung = _schwung;
    _schwung = 0;
    if (Bewegung.aus(context)) {
      _zeigt.value = ziel;
      if (ziel == 0) _angekommen();
      return;
    }
    // Die Feder, mit der iOS seine Seiten schiebt.
    unawaited(_zeigt
        .animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 522, damping: 45.7),
            _zeigt.value, ziel, schwung,
            tolerance: const Tolerance(distance: .001, velocity: .01), snapToEnd: true))
        .then((_) {
      if (mounted && ziel == 0 && (widget.oben == null || _zurueckZu != null)) setState(_angekommen);
    }));
  }

  /// Unten angekommen: ohne Seite steht das Haus da, sonst wird die darunter zur oberen.
  void _angekommen() {
    _da = _zurueckZu;
    if (_zurueckZu != null) _zeigt.value = 1;
    _zurueckZu = null;
  }

  void _los(double schwung) {
    _schwung = schwung;
    final zu = schwung.abs() > 1 ? schwung < 0 : _zeigt.value < .5;
    zu ? widget.zurueck() : _fahre(1);
  }

  @override
  Widget build(BuildContext context) {
    final breite = MediaQuery.sizeOf(context).width;
    final rand = 24 + MediaQuery.viewPaddingOf(context).left;
    final haus = switch (_zurueckZu) {
      final s? => widget.seite(s) ?? widget.wurzel(),
      _ => widget.wurzel(),
    };
    final seite = switch (_da) { null => null, final id => widget.seite(id) };
    return ColoredBox(
      color: widget.grund,
      child: AnimatedBuilder(
        animation: _zeigt,
        builder: (_, _) {
          final w = seite == null ? 0.0 : _zeigt.value.clamp(0.0, 1.0);
          return Stack(fit: StackFit.expand, children: [
            // GANZ VERDECKT HEISST GANZ WEG: sonst zeichnete iOS zwei Glasebenen.
            Offstage(
              offstage: w >= 1,
              child: TickerMode(
                enabled: w < 1,
                // UND OHNE FOKUS: [Offstage] nimmt ihn nicht weg. Wer einen Chat aus der Suche
                // oeffnete, schrieb seine Nachricht sonst ins verdeckte Suchfeld, und mit
                // einer Tastatur wanderte Tab durch die Liste darunter.
                child: ExcludeFocus(
                  excluding: widget.oben != null,
                  child: Transform.translate(
                      offset: Offset(-breite * .3 * w, 0),
                      transformHitTests: false,
                      child: IgnorePointer(
                          ignoring: w > 0, child: GlasAbbild(an: w > 0 && w < 1, child: haus))),
                ),
              ),
            ),
            if (w > 0 && w < 1)
              IgnorePointer(
                  child: ColoredBox(
                      color: const Color(0xFF000000).withValues(alpha: .12 * w))),
            if (seite != null && w > 0)
              Transform.translate(
                offset: Offset(breite * (1 - w), 0),
                child: Stack(fit: StackFit.expand, children: [
                  IgnorePointer(
                      ignoring: widget.oben == null || _zurueckZu != null,
                      child: GlasAbbild(
                          an: w < 1,
                          child: KeyedSubtree(key: ValueKey('hand-$_da'), child: seite))),
                  if (widget.oben != null)
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: rand,
                      child: GestureDetector(
                        excludeFromSemantics: true,
                        behavior: HitTestBehavior.translucent,
                        dragStartBehavior: DragStartBehavior.down,
                        onHorizontalDragStart: (_) => _zeigt.stop(),
                        onHorizontalDragUpdate: (d) =>
                            _zeigt.value = (_zeigt.value - d.primaryDelta! / breite).clamp(0, 1),
                        onHorizontalDragEnd: (d) => _los(-d.primaryVelocity! / breite),
                        onHorizontalDragCancel: () => _los(0),
                      ),
                    ),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}
