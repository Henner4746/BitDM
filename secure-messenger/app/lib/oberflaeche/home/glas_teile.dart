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

/// Merkt sich, was dieses Geraet schafft, und faerbt die Titelleiste des Systems.
extension _GlasGeraet on _HomeState {
  /// Bei jedem Bauen; getan wird nur, was neu ist.
  void _glasNachfuehren() {
    final f = _apple;
    unawaited(Fenster.titelfarbe((f?.grund ?? _m3?.grund)?.toARGB32(),
        dunkel: f?.dunkel ?? _m3?.dunkel ?? false));
    if (f == null) return GlasGuete.halt();
    GlasGuete.gemerkt = () {
      if (!st.bereit || st.gesperrt) return;
      unawaited(st.setzeEinstellungen(
          st.einstellungen.copyWith(glasStufe: GlasGuete.stufe.value.name)));
    };
    GlasGuete.sieh();
  }
}
