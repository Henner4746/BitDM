// m3_bausteine.dart — das Thema "Material": was aus den Bausteinen der App wird.
//
// Teil von home.dart (part). Die Bausteine in bausteine.dart fragen [_Thema._m3] und geben hierher
// ab. SO SIND AUCH SEITEN, DIE NIEMAND EIGENS FUER MATERIAL GEBAUT HAT, schon aus Googles Teilen.
part of '../home.dart';

extension _M3Bausteine on _HomeState {
  /// Eines der beiden Themen, die ihre Oberflaeche selbst mitbringen.
  bool get _eigeneForm => _apple != null || _m3 != null;

  bool get _m3InBlase => identical(_palDarin, _m3?.palInBlase);

  /// [outlineBtn] in diesem Thema. In den Einstellungen sind alle getoent, wie im Glas-Thema: dort
  /// steht in jeder zweiten Zeile einer.
  Widget _m3KnopfWie(String text, VoidCallback? tun, {required bool accent, EdgeInsets? padding, Color? fuellung}) {
    if (_m3InBlase) {
      return SizedBox(
        width: double.infinity,
        child: M3Knopf(gross(text), tun, ansage: text,
            farbe: accent ? p.accent : p.tint, auf: accent ? p.onAcc : p.ink, breit: true),
      );
    }
    final hoch = (padding?.vertical ?? 26) >= 24;
    // GESPERRT steht dahinter womoeglich noch die Einstellungen-Seite: "Entsperren" ist trotzdem
    // der eine Knopf.
    final haupt = accent && !(_m3ImInneren && istEinstellung(screen) && enroll == null && !panic) ||
        fuellung != null;
    return M3Knopf(gross(text), tun, ansage: text,
        art: haupt ? M3Art.gefuellt : M3Art.getoent, klein: !hoch, breit: hoch, warnend: panic && haupt);
  }

  Widget _m3KleinerKnopf(String text, VoidCallback tun) => M3Knopf(gross(text), tun, ansage: text,
      art: M3Art.getoent,
      farbe: _m3InBlase ? p.tint : null,
      auf: _m3InBlase ? p.ink : null);

  static const _m3Glyphen = {'×': 'xmark', '+': 'plus', '−': 'minus', '‹': 'zurueck', '›': 'chevron.right'};

  /// Eine Ueberschrift ueber einer Gruppe: klein, in der Akzentfarbe, an der Schrift der Zeilen
  /// darunter ausgerichtet.
  Widget _m3Ueberschrift(String s) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 16, end: 16, bottom: 8, top: 4),
        child: Semantics(
          container: true,
          header: true,
          child: Text(gross(s), semanticsLabel: s, style: M3Schrift.titelKlein(p.accLight)),
        ),
      );

  /// Eine Zeile in ihrer Gruppe ([_gruppiert]) oder allein.
  Widget _m3Zeile(Widget kind, VoidCallback? onTap, {bool knopf = true, Color? farbe, Color? auf}) {
    final zeile = Builder(
        builder: (ctx) => M3Zeile(
            onTap: onTap,
            platz: M3InGruppe.von(ctx) ?? M3Platz.allein,
            farbe: farbe,
            auf: auf,
            // 56 mit einer Zeile, rund 72 mit zweien, 90 mit dreien: Googles Hoehen.
            innen: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: SizedBox(width: double.infinity, child: kind)));
    return onTap == null
        ? zeile
        : knopf
            ? Semantics(container: true, button: true, child: zeile)
            : zeile;
  }

  /// Wie [_AppleBausteine._gruppiert]: 3 Punkt Abstand trennen Zeilen einer Gruppe, alles darueber
  /// trennt Gruppen.
  List<Widget> _m3Gruppiert(List<Widget> kinder) {
    final aus = <Widget>[];
    var gruppe = <Widget>[];
    void schliesse() {
      final n = gruppe.length;
      for (final (i, z) in gruppe.indexed) {
        if (i > 0) aus.add(const SizedBox(height: 2));
        aus.add(M3InGruppe(
            key: z.key == null ? null : ValueKey(('m3-zeile', z.key)),
            platz: n == 1
                ? M3Platz.allein
                : i == 0
                    ? M3Platz.oben
                    : i == n - 1
                        ? M3Platz.unten
                        : M3Platz.mitten,
            child: z));
      }
      gruppe = [];
    }

    for (final k in kinder) {
      switch (k) {
        case SizedBox(height: final h?, child: null):
          if (h <= 6) continue;
          schliesse();
          aus.add(SizedBox(height: h < 14 ? h : math.max(20, h)));
        case _Ausserhalb():
          schliesse();
          aus.add(k);
        default:
          gruppe.add(k);
      }
    }
    schliesse();
    return aus;
  }

  /// Ein Hinweis, ruhig oder warnend.
  Widget _m3Hinweis(String text, {bool warnend = false, bool fett = false, Widget? dazu}) {
    final f = _m3!, s = f.s;
    final auf = warnend ? s.onErrorContainer : s.onSurfaceVariant;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
          color: warnend ? s.errorContainer : (f.dunkel ? s.surfaceContainerHigh : s.surfaceContainerHighest),
          borderRadius: BorderRadius.circular(M3Ecke.gross)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(
            child: M3Zeichen(warnend ? 'exclamationmark.triangle.fill' : 'info.circle', kasten: 20, farbe: auf)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: fett ? M3Schrift.titelKlein(auf) : M3Schrift.textMittel(auf)),
            ?dazu,
          ]),
        ),
      ]),
    );
  }

  /// Ein Hinweis mit einem Weg dahinter ([_Bausteine.webHinweis]).
  Widget _m3WebKasten(String text, String? knopf) {
    final s = _m3!.s;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16, 14, 16, knopf == null ? 14 : 12),
      decoration: BoxDecoration(
          color: s.tertiaryContainer, borderRadius: BorderRadius.circular(M3Ecke.gross)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(child: M3Zeichen('info.circle', kasten: 20, farbe: s.onTertiaryContainer)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: M3Schrift.textMittel(s.onTertiaryContainer)),
            if (knopf != null) ...[
              const SizedBox(height: 8),
              Text(knopf, style: M3Schrift.wortGross(s.onTertiaryContainer)),
            ],
          ]),
        ),
      ]),
    );
  }

  /// Das runde Bild eines Gegenuebers, aus seiner Adresse.
  Widget _m3Bild(String id, double groesse) => Identicon(id, groesse, avp, groesse / 2);

  /// Ein Zeichen auf einem Kreis: Gruppe, Liste, "Neue Gruppe".
  Widget _m3Zeichenbild(String zeichen, int farbzahl, double groesse, {bool leise = false}) {
    final s = _m3!.s;
    final (grund, auf) = leise
        ? (_m3!.dunkel ? s.surfaceContainerHighest : s.surfaceContainerHigh, s.onSurfaceVariant)
        : switch (farbzahl.abs() % 3) {
            0 => (s.primaryContainer, s.onPrimaryContainer),
            1 => (s.tertiaryContainer, s.onTertiaryContainer),
            _ => (s.secondaryContainer, s.onSecondaryContainer),
          };
    return Container(
      width: groesse,
      height: groesse,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: grund, shape: BoxShape.circle),
      // Mehrere Koepfe nebeneinander sind breit und wuerden sonst winzig.
      child: M3Zeichen(zeichen, kasten: groesse * (zeichen.startsWith('person.') ? .62 : .5), farbe: auf),
    );
  }

  /// Das Blatt von unten, das keine eigene Seite im Navigator ist ([_Bausteine.sheetCard]).
  Widget _m3Blatt(List<Widget> kinder) {
    final s = _m3!.s;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .88),
      child: Material(
        color: s.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(M3Ecke.sehrGross)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 32,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(color: s.onSurfaceVariant, borderRadius: BorderRadius.circular(2))),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + _m3Unten),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [for (final k in kinder) if (!_Bausteine._istGriff(k)) k]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  // ---- Menue ----

  /// Ein Menue an der Stelle, an der gehalten oder geklickt wurde. Es waechst von dort.
  ///
  /// [oben]: was darueber auf einer eigenen Kapsel steht (die Reaktionen).
  void _zeigeM3Menue(
    List<List<Widget>> Function(BuildContext ctx) gruppen, {
    required Offset stelle,
    bool ueber = false,
    double breite = 256,
    Widget Function(BuildContext ctx, StateSetter neu)? oben,
  }) {
    _tastaturBleibtZu();
    final thema = _m3!;
    unawaited(showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.transparent,
      transitionDuration: Bewegung.aus(context) ? Duration.zero : const Duration(milliseconds: 200),
      transitionBuilder: (_, _, _, kind) => kind,
      pageBuilder: (ctx, auf, _) {
        final skala = MediaQuery.textScalerOf(ctx).scale(16) / 16;
        final weit = math.min(MediaQuery.sizeOf(ctx).width - 24, breite * skala.clamp(1, 1.5));
        return MediaQuery.removePadding(
          context: ctx,
          removeTop: true, removeBottom: true, removeLeft: true, removeRight: true,
          child: CustomSingleChildLayout(
            delegate: _AnDerMaus(stelle, ueber: ueber, rand: MediaQuery.viewPaddingOf(context)),
            child: _M3Aufgehen(
              auf: auf,
              child: SingleChildScrollView(
                key: const ValueKey('maus-menue'),
                clipBehavior: Clip.none,
                child: StatefulBuilder(
                  builder: (ctx, neu) => Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (oben != null) ...[
                          Material(
                            color: thema.dunkel ? thema.s.surfaceContainerHighest : thema.s.surfaceContainerHigh,
                            surfaceTintColor: Colors.transparent,
                            elevation: 3,
                            borderRadius: BorderRadius.circular(M3Ecke.sehrGross),
                            child: Padding(padding: const EdgeInsets.all(4), child: oben(ctx, neu)),
                          ),
                          const SizedBox(height: 8),
                        ],
                        M3Menue(gruppen: gruppen(ctx), breite: weit),
                      ]),
                ),
              ),
            ),
          ),
        );
      },
    ));
  }

  /// Reisst eine Reihe von Zeilen in Gruppen: was etwas wegnimmt, steht fuer sich.
  static List<List<Widget>> _m3Gruppen(List<Widget> zeilen) {
    bool warnt(Widget w) => w is M3MenueZeile ? w.warnend : w is KeyedSubtree && warnt(w.child);
    return [
      [for (final z in zeilen) if (!warnt(z)) z],
      [for (final z in zeilen) if (warnt(z)) z],
    ];
  }

  Widget _m3MenueZeile(BuildContext ctx, String text, VoidCallback? los, String? zeichen, bool warnend,
          {String? grund}) =>
      M3MenueZeile(text, los,
          zeichen: zeichen,
          warnend: warnend,
          grund: grund,
          imBlatt: ctx.findAncestorWidgetOfExactType<BottomSheet>() != null);
}

/// Blendet ein und waechst ein wenig, von der oberen Ecke aus. Beim Schliessen nur blenden.
class _M3Aufgehen extends StatelessWidget {
  const _M3Aufgehen({required this.auf, required this.child});
  final Animation<double> auf;
  final Widget child;

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: CurvedAnimation(parent: auf, curve: Curves.easeOut, reverseCurve: Curves.easeIn),
        child: AnimatedBuilder(
          animation: auf,
          builder: (_, kind) => Transform.scale(
            scale: auf.status == AnimationStatus.reverse
                ? 1
                : .92 + .08 * Curves.easeOutCubic.transform(auf.value),
            alignment: AlignmentDirectional.topStart.resolve(Directionality.of(context)),
            child: kind,
          ),
          child: child,
        ),
      );
}
