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
    final r = mq.viewPadding, quer = mq.size.width > mq.size.height;
    final rand = !quer && mq.size.width > 413 ? 20.0 : 16.0;
    double seite(double s) => math.max(rand, quer ? s - 24 : s);
    return (oben: quer ? 24 : r.top, links: seite(r.left), rechts: seite(r.right), quer: quer);
  }

  double get _handTastatur => MediaQuery.viewInsetsOf(context).bottom;

  Widget _handGeruest() {
    if (!_appleImInneren) return _handBuehne();
    final wurzel = switch (screen) {
      'chat' || 'add' => 'chats',
      'test' || 'nahHilfe' || 'hilfe' => 'set',
      final s => s,
    };
    return _HandStapel(
      oben: reiter.contains(screen) ? null : screen,
      grund: _apple!.grund,
      wurzel: () => _handSeite(wurzel, darunter: !reiter.contains(screen)),
      seite: (s) => s == 'chat' && chat == null ? null : _handSeite(s),
      zurueck: () => go(wurzel),
    );
  }

  /// IN DIESER REIHENFOLGE LIEST DIE VORLESEFUNKTION, von klein nach gross. Nach der Lage
  /// geordnet kaeme der Inhalt zuerst: er beginnt am Rand des Schirms, unter dem Kopf. "Zurück"
  /// und der Name standen deshalb hinter allen Nachrichten.
  ///
  /// NICHT IN EINER VERDECKTEN SEITE ([an] false): Flutter stolpert ueber einen Behaelter, der
  /// sich aendert, waehrend er nicht im Vorlesebaum steht (Null in
  /// `_RenderObjectSemantics._buildSemanticsSubtree`, Flutter 3.44.8, etwa jeder sechste Lauf).
  Widget _vorgelesen(double wann, Widget kind, {bool an = true}) =>
      Semantics(container: an, sortKey: an ? OrdinalSortKey(wann) : null, child: kind);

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
            child: CustomMultiChildLayout(
              delegate: _AppleAnordnung(links: 0, hand: true, rechts: _handRand.rechts),
              children: [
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
                        1, _mitSchirm(id, () => chatDa ? _appleChatKopf() : _handKopf(id)),
                        an: !darunter)),
                if (chatDa)
                  LayoutId(id: _Platz.fuss, child: _vorgelesen(4, _mitSchirm(id, _appleChatFuss)))
                else if (unten)
                  LayoutId(id: _Platz.fuss, child: _vorgelesen(4, _handReiter(id), an: !darunter)),
                if (chatDa) LayoutId(id: _Platz.nachUnten, child: _appleNachUnten()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Apples weicher Rand unter Kopf und Fuss, und darunter unser Anteil ([GlasSchwund],
  /// [GlasWeich]). Der untere sitzt bei offener Tastatur auf ihr.
  Widget _handKanten(double kopf, double fuss, bool chatDa, Color grund) {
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
      _ => 'settings',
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
  /// Titel klein in der Mitte, und der Inhalt rollt darunter durch.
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
                padding: EdgeInsets.fromLTRB(r.links, kopf + 10, r.rechts, mq.padding.bottom + 28),
                child: kind,
              ),
              _handKanten(kopf, 0, false, f.seitengrund),
              const GlasEbeneHier(),
              Positioned(
                top: r.oben,
                left: r.links,
                right: r.rechts,
                height: _appleKnopf,
                child: Stack(children: [
                  Positioned.fill(left: 52, right: 52, child: Center(child: _handTitel(titel))),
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
      padding: EdgeInsets.only(left: 16, right: 16, bottom: quer ? 20 : 21),
      child: Center(
        heightFactor: 1,
        child: KeyedSubtree(
          key: _navSchluessel,
          child: _glasForm(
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
                            Text(vorschau,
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

  /// Alles, bevor BitDM offen ist: dieselbe Glastafel wie am Mac, fast so breit wie der
  /// Schirm. Mit der Tastatur rueckt sie nach oben.
  Widget _handBuehne() {
    final f = _apple!;
    final r = _handRand, mq = MediaQuery.of(context);
    _appleKopfHoehe = 0;
    _appleFussHoehe = 0;
    return GlasSeite(
      child: Stack(fit: StackFit.expand, children: [
        CustomPaint(painter: _AppleGrund(f)),
        const GlasEbeneHier(),
        AnimatedPadding(
          duration: const Duration(milliseconds: 90),
          padding: EdgeInsets.fromLTRB(math.max(12, r.links - 4), math.max(mq.viewPadding.top, 12) + 4,
              math.max(12, r.rechts - 4), math.max(mq.viewInsets.bottom, mq.viewPadding.bottom) + 10),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _buehneBreite),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ..._appleFernBalken(rand: const EdgeInsets.only(bottom: 10)),
                Flexible(
                  child: _glasForm(
                    ClipRSuperellipse(
                      borderRadius: BorderRadius.circular(38),
                      child: MediaQuery(
                        data: mq.copyWith(padding: EdgeInsets.zero, viewInsets: EdgeInsets.zero),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (r) => ui.Gradient.linear(
                                r.bottomCenter - const Offset(0, 24),
                                r.bottomCenter,
                                const [Color(0xFF000000), Color(0x00000000)]),
                            child: _mitPalette(f.palAufGlas, buildScreen),
                          ),
                        ),
                      ),
                    ),
                    rundung: 38,
                  ),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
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
    required this.grund,
    required this.wurzel,
    required this.seite,
    required this.zurueck,
  });

  /// Welche Seite ueber dem Haus steht, oder null.
  final String? oben;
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
    if (widget.oben case final neu?) {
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
      if (ziel == 0) _da = null;
      return;
    }
    // Die Feder, mit der iOS seine Seiten schiebt.
    unawaited(_zeigt
        .animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 522, damping: 45.7),
            _zeigt.value, ziel, schwung,
            tolerance: const Tolerance(distance: .001, velocity: .01), snapToEnd: true))
        .then((_) {
      if (mounted && ziel == 0 && widget.oben == null) setState(() => _da = null);
    }));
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
    final haus = widget.wurzel();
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
                      child: IgnorePointer(ignoring: w > 0, child: haus)),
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
                      ignoring: widget.oben == null,
                      child: KeyedSubtree(key: ValueKey('hand-$_da'), child: seite)),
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
