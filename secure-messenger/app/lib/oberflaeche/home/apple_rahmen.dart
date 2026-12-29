// apple_rahmen.dart — das Thema "Liquid Glass": wie das Fenster aufgebaut ist.
//
// Teil von home.dart (part). Nur mit [_Thema._apple]; jedes andere Thema baut sich
// weiter in rahmen.dart.
//
// DREI SCHICHTEN. Unten der Inhalt ueber das ganze Fenster, darueber Apples Glas
// (glas_ebene.dart), darueber Schrift und Knoepfe. Nachrichten laufen deshalb
// wirklich UNTER Kopf- und Schreibzeile durch und werden dort gebrochen.
//
// DERSELBE BAUM MIT UND OHNE GLAS: mit "Transparenz reduzieren" zeichnet
// [GlasForm] eine deckende Flaeche, sonst aendert sich nichts.
part of '../home.dart';

/// Breite der Seitenleiste und ihr Abstand zum Fensterrand.
const _appleSeite = 300.0;
const _appleAbstand = 8.0;

/// Hoehe der schwebenden Knoepfe und Kapseln, wie in Apples Werkzeugleisten.
double get _appleKnopf => mass(36, 44);

/// Rundung der Seitenleiste. VON AUSSEN NACH INNEN GERECHNET: was mit [_appleAbstand]
/// Luft darin liegt (Auswahl, Karten), ist um so viel weniger rund ([_appleInnen]). Aus
/// der Rundung des Fensters (16) kaemen 8 heraus, und dann waere innen alles runder
/// als aussen.
const _appleRund = 18.0;
const _appleInnen = _appleRund - _appleAbstand;

/// So viel Luft bleibt in Ruhe unter dem Kopf und ueber der Schreibzeile: mehr, als der
/// weiche Rand hinausreicht ([GlasRand.auslauf]).
const _appleLuft = 14.0;

enum _Platz { inhalt, rand, glas, ampel, kopf, fuss, nachUnten, seite }

/// Der ganze Platz, und wie viel davon Kopf und Fuss verdecken. Im selben Bild
/// gemessen, in dem der Inhalt gelegt wird: sonst liefe die letzte Nachricht einem
/// wachsenden Schreibfeld ein Bild hinterher.
class _Verdeckt extends BoxConstraints {
  _Verdeckt(super.size, {required this.kopf, required this.fuss}) : super.tight();

  final double kopf, fuss;

  @override
  bool operator ==(Object other) =>
      super == other && other is _Verdeckt && other.kopf == kopf && other.fuss == fuss;

  @override
  int get hashCode => Object.hash(super.hashCode, kopf, fuss);
}

class _AppleAnordnung extends MultiChildLayoutDelegate {
  _AppleAnordnung(
      {required this.links, this.hand = false, this.rechts = 0, this.buendig = false});

  /// Bis hierhin reicht die Seitenleiste; 0 ohne eine.
  final double links;

  /// Unter dem Finger zaehlt im Fuss die Tastatur mit (apple_hand.dart). [rechts] ist dort der
  /// Rand, an dem auch das Mikrofon steht.
  final bool hand;
  final double rechts;

  /// Die Seitenleiste reicht bis an den Rand ([GlasStand.buendig]). Ihr Glas geht dann noch
  /// [_ueberstand] darueber hinaus: sein eigener Rand waere sonst als Linie am Fenster zu sehen.
  final bool buendig;
  static const _ueberstand = 12.0;

  @override
  void performLayout(Size size) {
    final hoechstens = size.height * (hand ? 1 : 0.7);
    final breite = BoxConstraints(
        minWidth: size.width - links, maxWidth: size.width - links, maxHeight: hoechstens);
    var kopf = 0.0, fuss = 0.0;
    if (hasChild(_Platz.kopf)) {
      kopf = layoutChild(_Platz.kopf, breite).height;
      positionChild(_Platz.kopf, Offset(links, 0));
    }
    if (hasChild(_Platz.fuss)) {
      // NIE IN DEN KOPF HINEIN: quer mit Tastatur ist dazwischen wenig, und die Leisten geben nach
      // ([LeistenSaeule]).
      fuss = layoutChild(_Platz.fuss,
              breite.copyWith(maxHeight: math.max(0, math.min(hoechstens, size.height - kopf))))
          .height;
      positionChild(_Platz.fuss, Offset(links, size.height - fuss));
    }
    layoutChild(_Platz.inhalt, _Verdeckt(size, kopf: kopf, fuss: fuss));
    layoutChild(_Platz.rand, _Verdeckt(size, kopf: kopf, fuss: fuss));
    layoutChild(_Platz.glas, BoxConstraints.tight(size));
    if (hasChild(_Platz.ampel)) {
      layoutChild(_Platz.ampel, BoxConstraints.tight(Size(_ampelBreite, _appleKnopf)));
      positionChild(_Platz.ampel, const Offset(_appleAbstand, _appleAbstand));
    }
    if (hasChild(_Platz.nachUnten)) {
      final g = layoutChild(_Platz.nachUnten, BoxConstraints.loose(size));
      positionChild(
          _Platz.nachUnten,
          hand
              // Zwischen Kopf und Leisten ist kein Platz mehr: dann ist er weg.
              ? size.height - fuss - g.height - 2 < kopf
                  ? Offset(size.width, 0)
                  : Offset(size.width - rechts - g.width, size.height - fuss - g.height - 2)
              : Offset(links + (size.width - links - g.width) / 2, size.height - fuss - g.height - 6));
    }
    if (hasChild(_Platz.seite)) {
      final weg = buendig ? -_ueberstand : _appleAbstand;
      layoutChild(
          _Platz.seite,
          BoxConstraints.tight(
              Size(_appleSeite + (buendig ? _ueberstand : 0), size.height - 2 * weg)));
      positionChild(_Platz.seite, Offset(weg, weg));
    }
  }

  @override
  bool shouldRelayout(_AppleAnordnung alt) =>
      alt.links != links || alt.rechts != rechts || alt.buendig != buendig;
}

/// Die Anordnung der Seite. SIE SAGT DER VORLESEHILFE NACH, WAS SICH VERSCHOBEN HAT, waehrend
/// ein Menue oder Fenster darueberlag.
///
/// Dahinter gilt die Seite als verdeckt, und Flutter 3.44.8 vergisst, was sich dort bewegt
/// (`PipelineOwner.flushSemantics` ueberspringt Knoten ohne `parentData` und leert die Liste).
/// "Antworten" legt die Leiste ein, bevor das Menue ganz weg ist: Schreibfeld und Senden standen
/// danach fuer TalkBack 68 Punkte zu tief, ausserhalb des Schirms.
class _SeitenAnordnung extends CustomMultiChildLayout {
  const _SeitenAnordnung({required super.delegate, super.children});

  @override
  RenderCustomMultiChildLayoutBox createRenderObject(BuildContext context) =>
      _RenderSeitenAnordnung(delegate: delegate);
}

class _RenderSeitenAnordnung extends RenderCustomMultiChildLayoutBox {
  _RenderSeitenAnordnung({required super.delegate});

  /// In welchem Bild zuletzt gelegt wurde, bis die Vorlesehilfe danach gefragt hat.
  Duration? _gelegt;

  Duration get _bild => SchedulerBinding.instance.currentSystemFrameTimeStamp;

  @override
  void performLayout() {
    super.performLayout();
    _gelegt = _bild;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    super.visitChildrenForSemantics(visitor);
    final gelegt = _gelegt;
    _gelegt = null;
    if (gelegt == null || gelegt == _bild) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (attached) markNeedsSemanticsUpdate();
    });
  }
}

extension _AppleRahmen on _HomeState {
  /// Bildschirme, die neben der Seitenleiste stehen. "Hinzufuegen", Hilfe und
  /// Verbindungstest gehoeren hier dazu: eine Unterseite nimmt bei Apple nicht die
  /// ganze Leiste weg.
  static const _nebenDerLeiste = {'chats', 'chat', 'id', 'set', 'add', 'test', 'hilfe'};

  /// Ob gerade die Seitenleiste zu sehen ist.
  bool get _appleMitSeite =>
      _zweiSpalten && st.bereit && !st.gesperrt && _nebenDerLeiste.contains(schirmArt(screen));

  double get _appleLinks => !_appleMitSeite ? 0 : _appleSeite + (_leisteBuendig ? 0 : _appleAbstand);

  bool get _leisteBuendig => _apple!.stand.buendig;

  /// Hoehe der Titelzone. Im Vollbild gibt es keine, ein Rand bleibt trotzdem.
  double get _appleOben => _appleKnopf + 2 * _appleAbstand;

  /// Ein Stueck Glas im Fenster — oder dieselbe Flaeche deckend.
  Widget _glasForm(Widget kind,
          {Key? key,
          double? rundung,
          int rang = 1,
          bool griff = false,
          bool buendig = false,
          Color? ton,
          Color? schleier}) =>
      GlasForm(
          key: key,
          formen: _glas,
          rundung: rundung,
          rang: rang,
          griff: griff,
          buendig: buendig,
          ton: ton,
          schleier: ton == null && rang > 0 ? schleier ?? _apple!.schleier : null,
          deckend: _apple!.deckend ? ton ?? _apple!.tafel : null,
          linie: _apple!.linie,
          child: kind);

  Widget _appleGeruest() {
    final f = _apple!;
    if (!_appleImInneren) return _appleBuehne();
    final mitSeite = _appleMitSeite;
    final chatDa = screen == 'chat';
    final breit = _zweiSpalten;
    // Die Liste im schmalen Fenster rollt nicht unter den Kopf: dort stehen Titel, Suche
    // und Filter.
    final rollt = breit || screen != 'chats';
    final glas = LayoutId(id: _Platz.glas, child: GlasEbene(_glas));
    return _tabNachSchichten(_SeitenAnordnung(
      delegate: _AppleAnordnung(links: _appleLinks, buendig: _leisteBuendig),
      children: [
        LayoutId(
          id: _Platz.inhalt,
          child: LayoutBuilder(builder: (_, c) => _vorgelesen(2, _appleInhalt(c as _Verdeckt))),
        ),
        // EIGENES GLAS LIEGT UNTER DEM RAND, Apples darueber (glas_teile.dart).
        if (eigenesGlas) glas,
        LayoutId(
          id: _Platz.rand,
          child: LayoutBuilder(
            builder: (_, c) => eigenesGlas
                ? _glasRandDarueber(
                    kopf: rollt ? (c as _Verdeckt).kopf : 0, fuss: (c as _Verdeckt).fuss)
                : GlasRand(
              formen: _glas,
              kopf: rollt ? (c as _Verdeckt).kopf : 0,
              fuss: (c as _Verdeckt).fuss,
              grund: f.grund,
              dunkel: f.dunkel,
              linie: f.deckend ? f.linie : null,
            ),
          ),
        ),
        if (!eigenesGlas) glas,
        // DIE DREI KNOEPFE DES FENSTERS AUF EIGENEM GLAS, wo keine Seitenleiste
        // darunter liegt. Sonst stuenden sie mitten in einer Nachricht.
        if (!mitSeite && f.stand.oben > 0)
          LayoutId(
              id: _Platz.ampel,
              child: IgnorePointer(child: _glasForm(const SizedBox.expand()))),
        LayoutId(
            id: _Platz.kopf,
            child: _vorgelesen(1, chatDa ? _appleChatKopf() : _appleSeitenKopf())),
        if (chatDa)
          LayoutId(id: _Platz.fuss, child: _vorgelesen(4, _appleChatFuss()))
        else if (!breit && reiter.contains(screen))
          LayoutId(id: _Platz.fuss, child: _vorgelesen(4, _appleReiterUnten())),
        if (chatDa) LayoutId(id: _Platz.nachUnten, child: _appleNachUnten()),
        if (mitSeite)
          LayoutId(id: _Platz.seite, child: _vorgelesen(0, _appleSeitenleiste())),
      ],
    ));
  }

  /// Ob es ein "Drinnen" gibt: eingerichtet, offen, und keiner der Schritte davor.
  bool get _appleImInneren =>
      st.bereit && !st.gesperrt && _nebenDerLeiste.contains(schirmArt(screen));

  /// Der Inhalt unter dem Glas, ueber das ganze Fenster.
  Widget _appleInhalt(_Verdeckt platz) {
    _appleKopfHoehe = platz.kopf;
    final inhalt = screen == 'chat' ? _appleVerlauf(platz) : _appleAndereSeite(platz);
    final f = _apple!;
    // DERSELBE BAUM MIT UND OHNE, sonst finge der Verlauf bei jedem Wechsel von vorn an.
    return CustomPaint(
      painter: _UnterDerLeiste(
          _appleMitSeite && !f.deckend ? f : null, _appleLinks, buendig: _leisteBuendig),
      child: inhalt,
    );
  }

  Widget _appleAndereSeite(_Verdeckt platz) {
    final Widget inhalt = switch (screen) {
      'chats' => _zweiSpalten ? _nichtsGewaehlt() : _appleListe(),
      'id' => idScreen(),
      'add' => addScreen(),
      'test' => testScreen(),
      'hilfe' => hilfeScreen(),
      final s when s != 'set' && istEinstellung(s) => einstSeiteScreen(s),
      _ => settingsScreen(),
    };
    // ROLLT UNTER DEM KOPF DURCH: der Abstand liegt im Inhalt ([_rand]), nicht um
    // ihn herum. Die Rollbalken halten ihn von selbst ein (MediaQuery).
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(padding: EdgeInsets.only(top: platz.kopf, bottom: platz.fuss)),
      child: Padding(
        padding: EdgeInsets.only(left: _appleLinks),
        child: KeyedSubtree(key: ValueKey('bild-$screen'), child: inhalt),
      ),
    );
  }

  /// Der Rand einer rollenden Seite. [normal] ist der aus dem Entwurf; mit Glas kommt
  /// dazu, was Kopf und Fuss verdecken, und die Spalte steht in der Mitte.
  EdgeInsets _seitenRand(EdgeInsets normal) {
    if (_m3 != null) {
      if (!_m3ImInneren) return const EdgeInsets.fromLTRB(24, 16, 24, 24);
      final seite = math.max(16.0, (_m3Seitenbreite - 640) / 2);
      // Auf den Reitern haelt schon die Leiste Abstand zum Rand des Systems.
      final unten = reiter.contains(screen) && !_m3MitSchiene ? 0.0 : _m3Unten;
      return EdgeInsets.fromLTRB(seite, 0, seite, 24 + unten);
    }
    if (_retro != null) return EdgeInsets.fromLTRB(10, _schirmDarin == null ? 14 : 4, 10 + RetroRollen.rand, 14);
    if (_apple == null) return normal;
    if (appleHand) {
      if (!_appleImInneren) return EdgeInsets.fromLTRB(16, 0, 16, 28);
      final r = _handRand;
      final seite = math.max(0.0, (MediaQuery.sizeOf(context).width - 640) / 2);
      // Die grosse Ueberschrift beginnt gleich unter den Knoepfen, wie bei Apple.
      return EdgeInsets.fromLTRB(math.max(r.links, seite), _appleKopfHoehe,
          math.max(r.rechts, seite), math.max(28, _appleFussHoehe + 18));
    }
    final frei = MediaQuery.sizeOf(context).width - _appleLinks;
    final seitlich = math.max(20.0, (frei - 640) / 2);
    final unten = !_zweiSpalten && reiter.contains(screen) ? 76.0 : 0.0;
    // Mit dem Balken der Fernloeschung ist der Kopf hoeher als sonst.
    return EdgeInsets.fromLTRB(
        seitlich, _appleImInneren ? _appleKopfHoehe + _appleLuft : 0, seitlich, 28 + unten);
  }

  /// Der Kopf ueber allem, was kein Chat ist: nur die Titelzone. Unterseiten haben
  /// dort ihren Weg zurueck.
  Widget _appleSeitenKopf() {
    final ziel = reiter.contains(screen) ? null : _zurueckZiel();
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: _appleOben,
        child: Padding(
          padding: EdgeInsets.only(left: _appleMitSeite ? 12 : _appleAmpel, right: 12),
          child: Row(children: [
            if (ziel != null)
              _appleRundknopf('chevron.left', t('barrierefreiheit_semantik.zurueck'), _gehZurueck),
            const Spacer(),
            if (screen == 'chats' && !_zweiSpalten) _appleNeu(),
          ]),
        ),
      ),
      ..._appleFernBalken(),
    ]);
  }

  /// Der Balken einer laufenden Fernloeschung, UNTER JEDEM KOPF. Nur ueber ihn laesst
  /// sie sich anhalten; dieselbe Regel wie in [_Notfall.mitFernBanner].
  List<Widget> _appleFernBalken({EdgeInsets rand = const EdgeInsets.fromLTRB(12, 0, 12, 8)}) => [
        if (st.fernloeschung.faellig != null && st.hatIdentitaet && !st.gesperrt)
          Padding(
              padding: rand,
              child: _glasForm(fernBanner(), rundung: 18)),
      ];

  /// Platz fuer die drei Knoepfe des Fensters, wo keine Seitenleiste steht.
  double get _appleAmpel => _apple!.stand.oben > 0 ? _appleAbstand + _ampelBreite + 8 : 12;

  /// "Neu": jemanden hinzufuegen. In der Titelzone, wie in Nachrichten.
  Widget _appleNeu() => _mitHinweis(
      t('addContact'),
      _appleRundknopf('square.and.pencil', t('addContact'), _zumHinzufuegen,
          key: const ValueKey('neu')));

  /// Ein Zeichen ohne Wort sagt beim Verweilen, was es ist. Vorgelesen wird es am Knopf.
  Widget _mitHinweis(String text, Widget kind) =>
      Tooltip(message: text, excludeFromSemantics: true, child: kind);

  // ---- Die Seitenleiste ----

  /// BUENDIG AB macOS 27, SCHWEBEND AUF macOS 26, wie in Apples eigenen Programmen. Was darin
  /// steht, bleibt an derselben Stelle.
  Widget _appleSeitenleiste() {
    // NICHT DURCHKLICKBAR: darunter laeuft der Verlauf weiter.
    final inhalt = Listener(
      behavior: HitTestBehavior.opaque,
      child: Column(children: [
        Expanded(child: _appleListe()),
        Padding(
          padding: const EdgeInsets.fromLTRB(_appleAbstand, 4, _appleAbstand, _appleAbstand),
          child: _appleReiter(),
        ),
      ]),
    );
    if (!_leisteBuendig) return _glasForm(inhalt, rundung: _appleRund, rang: 0);
    const u = _AppleAnordnung._ueberstand;
    return _glasForm(
      rundung: 0,
      rang: 0,
      buendig: true,
      Container(
        padding: const EdgeInsets.fromLTRB(u, u + _appleAbstand, 0, u),
        decoration: BoxDecoration(border: Border(right: BorderSide(color: _apple!.trenner))),
        child: inhalt,
      ),
    );
  }

  /// Chats, Meine ID, Einstellungen: eine Gruppe aus Glas. MIT WORT, solange es passt: vor
  /// einem QR-Code allein weiss niemand, dass dahinter die eigene ID steht. Bei sehr grosser
  /// Schrift bleiben die Zeichen, und das Wort steht im Hinweis.
  Widget _appleReiter() => LayoutBuilder(builder: (_, c) => _appleReiterIn(c.maxWidth));

  Widget _appleReiterIn(double platz) {
    final f = _apple!;
    final aktiv = screen == 'chat' || screen == 'add' ? 'chats' : reiter.contains(screen) ? screen : 'set';
    final neu = _neuesInChats;
    final hoch = _appleKnopf - 6;
    const ziele = ['chats', 'id', 'set'];
    TextStyle stil(bool an) => systemschrift(11.5,
        gewicht: an ? FontWeight.w600 : FontWeight.w500, farbe: an ? f.wahlZeichen : f.glasText, hoehe: 1.2);
    final namen = [t('navChats'), t('navId'), t('navSet')];
    // Zeichen, Luft, Wort, Luft. Die Zahl der neuen Nachrichten braucht auch Platz.
    final worte = [for (final n in namen) 15 + 5 + _textBreite(n, stil(true)) + 18];
    final summe = worte.reduce((a, b) => a + b);
    final mitWort = summe + 6 <= platz;
    final rest = mitWort ? math.min(10.0, (platz - 6 - summe) / 3) : 0.0;
    final breiten = [for (final w in worte) mitWort ? w + rest : 60.0];
    double links(int i) => breiten.take(i).fold(0, (a, b) => a + b);
    return KeyedSubtree(
      key: _navSchluessel,
      child: _glasForm(
        rang: 1,
        schleier: f.schleierReiter,
        Padding(
          padding: const EdgeInsets.all(3),
          child: SizedBox(
            width: links(3),
            height: hoch,
            child: GleitWahl(
              links: [links(0), links(1), links(2)],
              breiten: breiten,
              wahl: ziele.indexOf(aktiv),
              beiWahl: (i) => go(ziele[i]),
              beiNochmal: () => go(aktiv),
              fuellung: f.fuellWahl,
              waechst: 4,
              bau: (hervor) => Row(children: [
                for (final (i, (id, zeichen, voll)) in const [
                  ('chats', 'bubble.left.and.bubble.right', 'bubble.left.and.bubble.right.fill'),
                  ('id', 'qrcode', 'qrcode'),
                  ('set', 'gearshape', 'gearshape.fill'),
                ].indexed)
                  _reiterAnsage(namen[i],
                      gewaehlt: aktiv == id,
                      neu: id == 'chats' ? neu : 0,
                      knopf: _mitHinweis(namen[i], AppleDruck(
                        key: ValueKey('reiter-$id'),
                        onTap: () => go(id),
                        bau: (ueber, druck, fokus) => ExcludeSemantics(
                          child: AppleRing(
                            an: fokus,
                            farbe: f.akzent,
                            child: Container(
                              width: breiten[i],
                              height: hoch,
                              alignment: Alignment.center,
                              decoration: ShapeDecoration(
                                  color: druck
                                      ? f.fuell
                                      : ueber && i != hervor
                                          ? f.fuellHauch
                                          : null,
                                  shape: const StadiumBorder()),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Stack(clipBehavior: Clip.none, children: [
                                  Zeichen(i == hervor ? voll : zeichen,
                                      groesse: mitWort ? 12 : 14,
                                      gewicht: Gewicht.mittel,
                                      farbe: i == hervor ? f.wahlZeichen : f.glasText),
                                  if (id == 'chats' && neu > 0)
                                    Positioned(left: mitWort ? 8 : 15, top: -8, child: _reiterZahl(neu)),
                                ]),
                                if (mitWort) ...[
                                  const SizedBox(width: 5),
                                  Text(namen[i], maxLines: 1, style: stil(i == hervor)),
                                ],
                              ]),
                            ),
                          ),
                        ),
                      ))),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// Im schmalen Fenster schwebt dieselbe Gruppe unten in der Mitte.
  Widget _appleReiterUnten() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Center(heightFactor: 1, child: _appleReiter()),
      );

  // ---- Einrichtung und Sperre ----

  /// Alles, bevor BitDM offen ist: eine Glastafel in der Mitte, dahinter nur ein Hauch
  /// der Akzentfarbe.
  Widget _appleBuehne() {
    final f = _apple!;
    _appleKopfHoehe = 0;
    return Stack(fit: StackFit.expand, children: [
      CustomPaint(painter: _AppleGrund(f)),
      GlasEbene(_glas),
      Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, math.max(16, f.stand.oben), 16, 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _buehneBreite),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ..._appleFernBalken(rand: const EdgeInsets.only(bottom: 10)),
              Flexible(
                child: _glasForm(
                  ClipRSuperellipse(
                    borderRadius: BorderRadius.circular(26),
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        // Reicht sie nicht, laeuft sie unten weich aus.
                        child: ShaderMask(
                          blendMode: BlendMode.dstIn,
                          shaderCallback: (r) => ui.Gradient.linear(
                              r.bottomCenter - const Offset(0, 24),
                              r.bottomCenter,
                              const [Color(0xFF000000), Color(0x00000000)]),
                          child: _AufGlas(child: _mitPalette(f.palAufGlas, buildScreen)),
                        ),
                      ),
                    ),
                  ),
                  rundung: 26,
                ),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// Hier liegt der Inhalt auf einer Tafel aus Glas. Gruppen darauf bekommen nur einen Hauch
/// Farbe, eine deckende Flaeche saehe aus wie aufgeklebt.
class _AufGlas extends InheritedWidget {
  const _AufGlas({required super.child});

  static bool umgibt(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_AufGlas>() != null;

  @override
  bool updateShouldNotify(_AufGlas alt) => false;
}

/// So breit ist die Tafel vor dem Anfang, und so breit sind ihre Knoepfe.
const _buehneBreite = 460.0;
const _buehneKnopf = 300.0;

/// Die Kapsel unter den drei Knoepfen des Fensters.
const _ampelBreite = 82.0;

/// Ein Hauch der Akzentfarbe, oben am staerksten. Er steht still.
class _AppleGrund extends CustomPainter {
  const _AppleGrund(this.f);
  final AppleFarben f;

  @override
  void paint(Canvas canvas, Size size) {
    final flaeche = Offset.zero & size;
    final farbe = Color.lerp(f.akzent, f.grund, f.dunkel ? 0.35 : 0.1)!;
    canvas
      ..drawRect(flaeche, Paint()..color = f.grund)
      ..drawRect(
          flaeche,
          Paint()
            ..shader = ui.Gradient.linear(flaeche.topCenter, flaeche.bottomCenter, [
              farbe.withValues(alpha: f.dunkel ? 0.34 : 0.26),
              farbe.withValues(alpha: f.dunkel ? 0.12 : 0.08),
            ]))
      ..drawRect(
          flaeche,
          Paint()
            ..shader = ui.Gradient.radial(
                const Alignment(-0.5, -0.9).withinRect(flaeche),
                size.longestSide * 0.62,
                [farbe.withValues(alpha: f.dunkel ? 0.26 : 0.18), farbe.withValues(alpha: 0)]));
  }

  @override
  bool shouldRepaint(_AppleGrund alt) => !identical(alt.f, f);
}

/// Was unter der Seitenleiste liegt, wo gerade kein Inhalt hinreicht: ein Hauch Ton, der
/// zum Inhalt hin auslaeuft. OHNE IHN laege sie weiss auf weiss, und Glas, das nichts
/// zu brechen hat, ist eine Karte mit grauem Rand. BUENDIG ENDET ER AN DER LINIE: daneben ist
/// der Inhalt so weiss wie ueberall.
class _UnterDerLeiste extends CustomPainter {
  const _UnterDerLeiste(this.f, this.links, {required this.buendig});
  final AppleFarben? f;
  final double links;
  final bool buendig;

  @override
  void paint(Canvas canvas, Size size) {
    final f = this.f;
    if (f == null) return;
    final flaeche = Rect.fromLTWH(0, 0, links + (buendig ? 0 : 40), size.height);
    final ton = f.dunkel ? Colors.white : Colors.black;
    Color misch(double grau, double bunt) => Color.alphaBlend(
        f.akzent.withValues(alpha: bunt), Color.alphaBlend(ton.withValues(alpha: grau), f.grund));
    final oben = misch(f.dunkel ? 0.01 : 0.045, f.dunkel ? 0.12 : 0.09);
    final unten = misch(f.dunkel ? 0.01 : 0.055, f.dunkel ? 0.03 : 0.02);
    canvas
      ..drawRect(
          flaeche,
          Paint()
            ..shader = ui.Gradient.linear(flaeche.topCenter, flaeche.bottomCenter, [oben, unten]))
      // UNTER EINER TITELLEISTE DES SYSTEMS (Thema "Glas") auch nach oben: sie hat die Farbe des
      // Grunds, und der Ton begaenne sonst mit einer Kante.
      ..drawRect(
          Rect.fromLTWH(0, 0, flaeche.width, f.stand.eigen && !kIsWeb ? 70 : 0),
          Paint()
            ..shader = ui.Gradient.linear(
                Offset.zero, const Offset(0, 70), [f.grund, f.grund.withValues(alpha: 0)]));
    if (buendig) return;
    // Zum Inhalt hin laeuft er aus.
    canvas.drawRect(
        Rect.fromLTWH(links - 60, 0, 100, size.height),
        Paint()
          ..shader = ui.Gradient.linear(Offset(links - 60, 0), Offset(links + 40, 0),
              [f.grund.withValues(alpha: 0), f.grund]));
  }

  @override
  bool shouldRepaint(_UnterDerLeiste alt) =>
      !identical(alt.f, f) || alt.links != links || alt.buendig != buendig;
}
