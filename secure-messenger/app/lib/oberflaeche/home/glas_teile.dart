// glas_teile.dart — das Thema "Glas" auf Android, Windows, Linux und im Browser: was an der
// Oberflaeche aus apple_rahmen.dart und apple_hand.dart dort anders ist.
//
// Teil von home.dart (part). DIE ANORDNUNG IST DIESELBE wie auf Mac und iPhone. Anders sind nur
// der Rand des Schirms (Statusleiste, Knopfleiste, keine Fensterknoepfe im Fenster) und der
// weiche Rand: er liegt UEBER dem Glas und spart es aus, statt darunter (glas_eigen.dart).
part of '../home.dart';

extension _GlasTeile on _HomeState {
  /// Ob gerade eine Leiste ueber der Schreibzeile gebaut wird. SIE HAT SCHON IHRE EIGENE TAFEL: ein
  /// Kasten darin haette andere Ecken und stuende an ihren ueber.
  bool get _aufLeiste =>
      eigenesGlas && _palDarin != null && identical(_palDarin, _apple?.palInLeisten);

  /// Der weiche Rand im Fenster, ueber dem Glas.
  Widget _glasRandDarueber({required double kopf, required double fuss}) {
    final f = _apple!;
    return ValueListenableBuilder(
      valueListenable: GlasGuete.stufe,
      builder: (_, stufe, _) => GlasRand(
        formen: _glas,
        kopf: kopf,
        fuss: fuss,
        grund: f.grund,
        dunkel: f.dunkel,
        linie: f.deckend ? f.linie : null,
        unterGlas: false,
        weichHier: stufe == GlasStufe.flach ? 0 : GlasRand.weichDaneben,
      ),
    );
  }

  /// Die oberste Zeile der Chatliste im Fenster: links die Ueberschrift, wo am Mac die drei
  /// Knoepfe des Fensters liegen, rechts "Neu". Im schmalen Fenster steht "Neu" im Kopf darueber.
  Widget _glasListenKopf(Widget titel) {
    final mitSeite = _appleMitSeite;
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            18, mitSeite ? 0 : _appleAbstand, mitSeite ? 8 : 12 + _appleKnopf + 8, 0),
        child: SizedBox(
          height: _appleKnopf,
          child: Row(children: [
            Expanded(child: titel),
            if (mitSeite) ...[const SizedBox(width: 8), _appleNeu()],
          ]),
        ),
      ),
    );
  }

  /// Dasselbe unter dem Finger. NUR DER VERLAUF ZUM GRUND ([GlasSchwund]): was unter dem Glas
  /// liegt, daempft und bricht das Glas selbst, und ein Weichzeichner daneben waere hinter 86
  /// bis 95 Prozent Grund nicht zu sehen.
  Widget _glasKanten(double kopf, double fuss, bool chatDa, Color grund) => IgnorePointer(
        child: Builder(
          builder: (ctx) => CustomPaint(
            size: Size.infinite,
            painter: GlasSchwund(
                grund: grund,
                kopf: kopf,
                fuss: math.max(fuss, unterKnoepfen(ctx)),
                tastatur: chatDa ? _handTastatur : 0,
                gerollt: chatDa ? null : GlasSeite.gerollt(ctx),
                deckend: GlasWerte.deckt,
                dunkel: _apple!.dunkel,
                formen: GlasSeite.von(ctx),
                wo: () => ctx.mounted ? ctx.findRenderObject() as RenderBox? : null),
          ),
        ),
      );

  /// Der Rand des Schirms unter dem Finger, statt Apples Massen in [_handRand]. ANDROID ZEIGT
  /// DIE STATUSLEISTE AUCH QUER, und seine Knopfleiste kann dann an der Seite stehen: dort
  /// zaehlt der sichere Bereich ganz. Im Browser gibt es keinen.
  ({double oben, double links, double rechts, bool quer}) _glasSchirmRand(MediaQueryData mq) {
    final r = mq.viewPadding, quer = mq.size.width > mq.size.height;
    final rand = !quer && mq.size.width > 413 ? 20.0 : 16.0;
    double seite(double s) => s == 0 ? rand : math.max(rand, s + 8);
    return (oben: r.top == 0 ? 12 : r.top + 4, links: seite(r.left), rechts: seite(r.right), quer: quer);
  }

  /// Wie weit Leiste und Schreibzeile vom unteren Rand schweben. [apple] ist das Mass vom
  /// iPhone, das ueber dessen Balken liegt; so hoch ist auch der Strich fuer die Wischgesten.
  /// UEBER DREI KNOEPFEN stehen sie darueber, und wo gar nichts ist, rutschen sie herunter.
  double _handUnten(double apple) {
    if (!eigenesGlas) return apple;
    final unten = MediaQuery.viewPaddingOf(context).bottom;
    return unten > 32 ? unten + 6 : unten > 0 ? math.max(apple, unten + 4) : 12;
  }
}

/// Der Anfang im Browser (browser_start.dart), aufgebaut wie der auf Mac und iPhone.
extension _GlasBrowserStart on _HomeState {
  Widget _glasBrowserStart() {
    final f = _apple!;
    final verlust = st.alteDaten && !st.abgemeldetHinweis;
    Text satz(String s, double fenster, double hand, {Color? farbe, Key? key}) => Text(s,
        key: key,
        textAlign: TextAlign.center,
        style: systemschrift(mass(fenster, hand),
            genau: true, farbe: farbe ?? p.muted, hoehe: 1.35));
    final kinder = <Widget>[
      ExcludeSemantics(child: Zeichen.derApp(groesse: mass(72, 80))),
      SizedBox(height: mass(14, 18)),
      Semantics(
        container: true,
        header: true,
        child: Text('${t('h1a')}\n${t('h1b')}',
            textAlign: TextAlign.center,
            style: systemschrift(mass(26, 34),
                genau: true, gewicht: FontWeight.w700, farbe: p.ink, hoehe: 1.13)),
      ),
      // DIESELBE REIHENFOLGE WIE IN [_browserStart]: erst, was fuer diesen Menschen gilt.
      if (st.abgemeldetHinweis) ...[
        const SizedBox(height: 14),
        _hinweisKasten(abgemeldetText(st, t)),
      ] else if (verlust) ...[
        const SizedBox(height: 14),
        KeyedSubtree(
            key: const ValueKey('alte-daten-hinweis'),
            child: _hinweisKasten(t('n_browser.verlust'), warnend: false)),
      ],
      if (wiped) ...[
        const SizedBox(height: 14),
        webHinweis(t('wiped')),
        if (st.dateienNochDa) ...[
          const SizedBox(height: 8),
          _hinweisKasten(t('n_browser.dateienNochDa')),
        ],
      ],
      if (_anlegenGescheitert) ...[
        const SizedBox(height: 14),
        _hinweisKasten(t('createFailed')),
      ],
      ..._einladungWartet('einladungslink_app.wartetEinrichtung'),
      if (!verlust && alsHomeApp && _einladungen.wartend == null) ..._linkEinfuegen(),
      if (!verlust) _homeHinweis(),
      const SizedBox(height: 12),
      satz(t('intro'), 13, 16),
      SizedBox(height: mass(20, 24)),
      for (final (zeichen, text) in [
        ('person.crop.circle.badge.xmark', t('b1')),
        ('key.fill', t('b2')),
        ('arrow.clockwise', t('b3')),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(children: [
            SizedBox(
                width: mass(34, 40),
                child: Center(
                    child: Zeichen(zeichen,
                        groesse: mass(19, 24), genau: true, farbe: f.akzentText))),
            const SizedBox(width: 12),
            Expanded(
                child: Text(text,
                    style: systemschrift(mass(13, 16), genau: true, farbe: p.ink, hoehe: 1.3))),
          ]),
        ),
      const SizedBox(height: 4),
      satz(t('webOnboard'), 11, 13),
    ];
    final haupt = verlust
        ? _appleBuehnenKnopf(t('n_sicher.mitWoertern'), _zurWiederherstellung, haupt: true)
        : _appleBuehnenKnopf(t('create'), doCreate, haupt: true);
    final zweiter = verlust
        ? _appleTextKnopf(t('n_browser.neuAnfangen'), doCreate,
            key: const ValueKey('browser-neu-anfangen'))
        : _appleTextKnopf(t('restoreLink'), _zurWiederherstellung);
    final rest = [
      if (!verlust) ...[
        const SizedBox(height: 10),
        satz(t('n_geraete.startMitbenutzen').replaceFirst('{knopf}', t('restoreLink')), 11, 13,
            key: const ValueKey('start-mitbenutzen')),
        if (!alsHomeApp && _einladungen.wartend == null)
          _appleTextKnopf(t('n_einladen.habeEinladung'), _nimmEinladungAusAblage,
              key: const ValueKey('onboard-einladung')),
      ],
    ];
    if (appleHand) {
      return _handSchirm(
          kinder: [...kinder, ...rest],
          fuss: [haupt, const SizedBox(height: 4), Center(child: zweiter)]);
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 32, 22, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _buehneKnopf + 60),
          child: Column(children: [
            ...kinder,
            const SizedBox(height: 16),
            haupt,
            const SizedBox(height: 10),
            zweiter,
            ...rest,
          ]),
        ),
      ),
    );
  }
}

/// Merkt sich, was dieses Geraet schafft, und faerbt die Titelleiste des Systems.
extension _GlasGeraet on _HomeState {
  /// Bei jedem Bauen; getan wird nur, was neu ist.
  void _glasNachfuehren() {
    final f = _apple;
    unawaited(Fenster.titelfarbe(f?.grund.toARGB32(), dunkel: f?.dunkel ?? false));
    if (f == null) return GlasGuete.halt();
    GlasGuete.gemerkt = () {
      if (!st.bereit || st.gesperrt) return;
      unawaited(st.setzeEinstellungen(
          st.einstellungen.copyWith(glasStufe: GlasGuete.stufe.value.name)));
    };
    GlasGuete.sieh();
  }
}
