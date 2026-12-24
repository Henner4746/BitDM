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
const _appleKnopf = 36.0;

enum _Platz { inhalt, glas, kanteOben, kanteUnten, kopf, fuss, nachUnten, seite }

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
  _AppleAnordnung({required this.links});

  /// Bis hierhin reicht die Seitenleiste; 0 ohne eine.
  final double links;

  @override
  void performLayout(Size size) {
    final breite = BoxConstraints(
        minWidth: size.width - links, maxWidth: size.width - links, maxHeight: size.height * 0.7);
    var kopf = 0.0, fuss = 0.0;
    if (hasChild(_Platz.kopf)) {
      kopf = layoutChild(_Platz.kopf, breite).height;
      positionChild(_Platz.kopf, Offset(links, 0));
    }
    if (hasChild(_Platz.fuss)) {
      fuss = layoutChild(_Platz.fuss, breite).height;
      positionChild(_Platz.fuss, Offset(links, size.height - fuss));
    }
    layoutChild(_Platz.inhalt, _Verdeckt(size, kopf: kopf, fuss: fuss));
    layoutChild(_Platz.glas, BoxConstraints.tight(size));
    // BIS UNTER DIE SEITENLEISTE: finge der weiche Rand erst neben ihr an, saehe man
    // dort eine senkrechte Kante.
    if (hasChild(_Platz.kanteOben)) {
      layoutChild(_Platz.kanteOben, BoxConstraints.tight(Size(size.width, kopf + 18)));
    }
    if (hasChild(_Platz.kanteUnten)) {
      final h = fuss + 14;
      layoutChild(_Platz.kanteUnten, BoxConstraints.tight(Size(size.width, h)));
      positionChild(_Platz.kanteUnten, Offset(0, size.height - h));
    }
    if (hasChild(_Platz.nachUnten)) {
      final g = layoutChild(_Platz.nachUnten, BoxConstraints.loose(size));
      positionChild(_Platz.nachUnten,
          Offset(size.width - g.width - 14, size.height - fuss - g.height - 6));
    }
    if (hasChild(_Platz.seite)) {
      layoutChild(_Platz.seite,
          BoxConstraints.tight(Size(_appleSeite, size.height - 2 * _appleAbstand)));
      positionChild(_Platz.seite, const Offset(_appleAbstand, _appleAbstand));
    }
  }

  @override
  bool shouldRelayout(_AppleAnordnung alt) => alt.links != links;
}

extension _AppleRahmen on _HomeState {
  /// Bildschirme, die neben der Seitenleiste stehen. "Hinzufuegen", Hilfe und
  /// Verbindungstest gehoeren hier dazu: eine Unterseite nimmt bei Apple nicht die
  /// ganze Leiste weg.
  static const _nebenDerLeiste = {'chats', 'chat', 'id', 'set', 'add', 'test', 'nahHilfe', 'hilfe'};

  /// Ob gerade die Seitenleiste zu sehen ist.
  bool get _appleMitSeite =>
      _zweiSpalten && st.bereit && !st.gesperrt && _nebenDerLeiste.contains(screen);

  double get _appleLinks => _appleMitSeite ? _appleAbstand + _appleSeite : 0;

  /// So rund wie das Fenster minus dem Abstand: dann laufen beide Ecken gleich weit
  /// auseinander.
  double get _appleSeitenRund => math.max(8, _apple!.stand.ecke - _appleAbstand);

  /// Hoehe der Titelzone. Im Vollbild gibt es keine, ein Rand bleibt trotzdem.
  double get _appleOben => _appleKnopf + 2 * _appleAbstand;

  /// Ein Stueck Glas im Fenster — oder dieselbe Flaeche deckend.
  Widget _glasForm(Widget kind,
          {Key? key, double? rundung, int rang = 1, bool griff = false, Color? ton}) =>
      GlasForm(
          key: key,
          formen: _glas,
          rundung: rundung,
          rang: rang,
          griff: griff,
          ton: ton,
          schleier: ton == null && rang > 0 ? _apple!.schleier : null,
          deckend: _apple!.deckend ? ton ?? _apple!.tafel : null,
          linie: _apple!.linie,
          child: kind);

  /// Etwas zum Anklicken in der Titelzone, das kein eigenes Glas hat.
  Widget _imTitel(Widget kind) =>
      GlasForm(formen: _glas, griff: true, ohneGlas: true, child: kind);

  Widget _appleGeruest() {
    final f = _apple!;
    if (!_appleImInneren) return _appleBuehne();
    final mitSeite = _appleMitSeite;
    final chatDa = screen == 'chat';
    final breit = _zweiSpalten;
    Widget kante(String wo) => IgnorePointer(
          child: GlasForm(
            formen: _glas,
            kante: wo,
            // HALB (dunkel etwas mehr): so sieht man noch, was darunter vorbeilaeuft, und zusammen mit
            // dem Hauch im Glas bleibt die Schrift ueber 4,5 : 1 (gemessen vor
            // weissen und schwarzen Fotos, docs/APPLE.md).
            staerke: f.dunkel ? 0.62 : 0.5,
            deckend: f.deckend ? f.grund : null,
            linie: f.linie,
            child: const SizedBox.expand(),
          ),
        );
    return CustomMultiChildLayout(
      delegate: _AppleAnordnung(links: _appleLinks),
      children: [
        LayoutId(
          id: _Platz.inhalt,
          child: LayoutBuilder(builder: (_, c) => _appleInhalt(c as _Verdeckt)),
        ),
        LayoutId(id: _Platz.glas, child: GlasEbene(_glas)),
        LayoutId(id: _Platz.kanteOben, child: kante('oben')),
        if (chatDa || !breit) LayoutId(id: _Platz.kanteUnten, child: kante('unten')),
        LayoutId(id: _Platz.kopf, child: chatDa ? _appleChatKopf() : _appleSeitenKopf()),
        if (chatDa)
          LayoutId(id: _Platz.fuss, child: _appleChatFuss())
        else if (!breit && reiter.contains(screen))
          LayoutId(id: _Platz.fuss, child: _appleReiterUnten()),
        if (chatDa) LayoutId(id: _Platz.nachUnten, child: _appleNachUnten()),
        if (mitSeite) LayoutId(id: _Platz.seite, child: _appleSeitenleiste()),
      ],
    );
  }

  /// Ob es ein "Drinnen" gibt: eingerichtet, offen, und keiner der Schritte davor.
  bool get _appleImInneren =>
      st.bereit && !st.gesperrt && _nebenDerLeiste.contains(screen);

  /// Der Inhalt unter dem Glas, ueber das ganze Fenster.
  Widget _appleInhalt(_Verdeckt platz) {
    if (screen == 'chat') return _appleVerlauf(platz);
    final Widget inhalt = switch (screen) {
      'chats' => _zweiSpalten ? _nichtsGewaehlt() : _appleListe(),
      'id' => idScreen(),
      'add' => addScreen(),
      'test' => testScreen(),
      'nahHilfe' => nahHilfeScreen(),
      'hilfe' => hilfeScreen(),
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
    if (_apple == null) return normal;
    final frei = MediaQuery.sizeOf(context).width - _appleLinks;
    final seitlich = math.max(20.0, (frei - 640) / 2);
    final unten = !_zweiSpalten && reiter.contains(screen) ? 76.0 : 0.0;
    return EdgeInsets.fromLTRB(seitlich, _appleImInneren ? _appleOben + 8 : 0, seitlich, 28 + unten);
  }

  /// Der Kopf ueber allem, was kein Chat ist: nur die Titelzone. Unterseiten haben
  /// dort ihren Weg zurueck.
  Widget _appleSeitenKopf() {
    final ziel = reiter.contains(screen) ? null : _zurueckZiel();
    return SizedBox(
      height: _appleOben,
      child: Align(
        alignment: Alignment.centerLeft,
        child: ziel == null
            ? null
            : Padding(
                padding: EdgeInsets.only(left: _appleMitSeite ? 12 : _appleAmpel),
                child: _appleRundknopf('chevron.left', t('barrierefreiheit_semantik.zurueck'),
                    _gehZurueck),
              ),
      ),
    );
  }

  /// Platz fuer die drei Knoepfe des Fensters, wo keine Seitenleiste steht.
  double get _appleAmpel => _apple!.stand.oben > 0 ? 88 : 12;

  // ---- Die Seitenleiste ----

  Widget _appleSeitenleiste() => _glasForm(
        // NICHT DURCHKLICKBAR: darunter laeuft der Verlauf weiter.
        Listener(
          behavior: HitTestBehavior.opaque,
          child: Column(children: [
            Expanded(child: _appleListe()),
            KeyedSubtree(key: _navSchluessel, child: _appleReiter()),
          ]),
        ),
        rundung: _appleSeitenRund,
        rang: 0,
      );

  /// Chats, Meine ID, Einstellungen: Zeichen mit Namen darunter, unten in der Leiste.
  Widget _appleReiter() {
    final f = _apple!;
    final aktiv = screen == 'chat' || screen == 'add' ? 'chats' : reiter.contains(screen) ? screen : 'set';
    final neu = _neuesInChats;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(children: [
        for (final (id, name, zeichen, voll) in [
          ('chats', t('navChats'), 'bubble.left.and.bubble.right', 'bubble.left.and.bubble.right.fill'),
          ('id', t('navId'), 'qrcode', 'qrcode'),
          ('set', t('navSet'), 'gearshape', 'gearshape.fill'),
        ])
          Expanded(
            child: _reiterAnsage(name,
                gewaehlt: aktiv == id,
                neu: id == 'chats' ? neu : 0,
                knopf: AppleDruck(
                  onTap: () => go(id),
                  bau: (ueber, druck, fokus) {
                    final farbe = aktiv == id ? f.akzentText : f.glasText2;
                    return ExcludeSemantics(
                      child: Container(
                        height: 46,
                        decoration: ShapeDecoration(
                          color: druck
                              ? f.fuell
                              : aktiv == id || ueber || fokus
                                  ? f.fuellHauch
                                  : null,
                          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Stack(clipBehavior: Clip.none, children: [
                            SizedBox(
                                height: 20,
                                child: Center(
                                    child: Zeichen(aktiv == id ? voll : zeichen,
                                        groesse: 15, gewicht: Gewicht.mittel, farbe: farbe))),
                            if (id == 'chats' && neu > 0)
                              Positioned(left: 17, top: -4, child: _reiterZahl(neu)),
                          ]),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(name,
                                maxLines: 1,
                                style: systemschrift(10, gewicht: FontWeight.w500, farbe: farbe)),
                          ),
                        ]),
                      ),
                    );
                  },
                )),
          ),
      ]),
    );
  }

  /// Im schmalen Fenster schwebt dieselbe Leiste als Glaskapsel unten.
  Widget _appleReiterUnten() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: _glasForm(
              Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: KeyedSubtree(key: _navSchluessel, child: _appleReiter())),
              rundung: 29,
            ),
          ),
        ),
      );

  // ---- Einrichtung und Sperre ----

  /// Alles, bevor BitDM offen ist: eine Glastafel in der Mitte auf einem ruhigen
  /// Farbverlauf im Akzent des Macs.
  Widget _appleBuehne() {
    final f = _apple!;
    return Stack(fit: StackFit.expand, children: [
      CustomPaint(painter: _AppleGrund(f)),
      GlasEbene(_glas),
      LayoutBuilder(
        builder: (_, c) => Center(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, f.stand.oben, 16, 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: _glasForm(
                ClipRSuperellipse(
                  borderRadius: BorderRadius.circular(26),
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: _mitPalette(f.palAufGlas, buildScreen),
                    ),
                  ),
                ),
                rundung: 26,
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Ein weicher Verlauf aus dem Akzent und seinen Nachbarn. Er steht still.
class _AppleGrund extends CustomPainter {
  const _AppleGrund(this.f);
  final AppleFarben f;

  @override
  void paint(Canvas canvas, Size size) {
    final flaeche = Offset.zero & size;
    canvas.drawRect(flaeche, Paint()..color = f.grund);
    final h = HSLColor.fromColor(f.akzent);
    Color t(double dreh) => h
        .withHue((h.hue + dreh) % 360)
        .withLightness(f.dunkel ? 0.34 : 0.72)
        .toColor()
        .withValues(alpha: f.dunkel ? 0.55 : 0.6);
    final r = size.longestSide;
    for (final (wo, dreh, weit) in [
      (const Alignment(-0.75, -0.8), 0.0, 0.62), (const Alignment(0.85, -0.45), 38.0, 0.52),
      (const Alignment(0.55, 0.95), -30.0, 0.6), (const Alignment(-0.9, 0.8), 70.0, 0.42),
    ]) {
      final m = wo.withinRect(flaeche);
      canvas.drawRect(
          flaeche,
          Paint()
            ..shader = ui.Gradient.radial(
                m, r * weit, [t(dreh), t(dreh).withValues(alpha: 0)], const [0, 1]));
    }
  }

  @override
  bool shouldRepaint(_AppleGrund alt) => !identical(alt.f, f);
}
