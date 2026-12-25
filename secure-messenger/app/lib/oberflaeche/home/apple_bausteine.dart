// apple_bausteine.dart — das Thema "Liquid Glass": Schrift, Knoepfe, Schalter, Listen.
//
// Teil von home.dart (part). Die Bausteine in bausteine.dart fragen [_Thema._apple]
// und geben hierher ab; wer sie benutzt, merkt davon nichts.
//
// DIE MASSE SIND ABGEMESSEN, nicht geschaetzt: NSSwitch, NSSegmentedControl, NSButton
// und NSBox auf macOS 27.3.1 (24.12.2026).
part of '../home.dart';

extension _AppleBausteine on _HomeState {
  /// Die Schriftwuensche des Entwurfs in Apples Graden und Gewichten. Gesperrt wird
  /// nichts, und die Zeilen stehen enger als in der Pixelschrift.
  TextStyle _appleSchrift(double size, FontWeight weight, Color? color, double height) {
    final grad = appleGrad(size);
    return systemschrift(grad,
            gewicht: switch (weight.value) { < 450 => FontWeight.w400, > 700 => FontWeight.w700, _ => weight },
            farbe: color,
            // Unter 1,25 ist es eine Zeile, darueber ein Absatz.
            hoehe: height < 1.25 ? height : 1.32)
        .copyWith(fontFamilyFallback: symbolSchriften);
  }

  // ---- Knoepfe ----

  /// [AppleKapsel] mit den Farben, die hier gerade gelten: in einer eigenen Blase ist
  /// auch der Knopf Schrift auf dem Akzent.
  Widget _appleKapsel(String text, VoidCallback? tun,
      {bool haupt = false, bool klein = false, bool breit = false, String? zeichen, bool warnend = false, Key? key}) {
    final inBlase = identical(_palDarin, _apple!.palInBlase);
    return AppleKapsel(text, tun,
        key: key,
        haupt: haupt,
        klein: klein,
        breit: breit,
        zeichen: zeichen,
        warnend: warnend,
        fuellung: inBlase ? (haupt ? p.accent : p.tint) : null,
        schrift: inBlase ? (haupt ? p.onAcc : p.ink) : null);
  }

  /// [outlineBtn] in diesem Thema. IN DEN EINSTELLUNGEN SIND ALLE GRAU: dort steht in
  /// jeder zweiten Zeile einer, und ein Dutzend blauer Kapseln sagt nicht mehr, was
  /// wichtig ist.
  Widget _appleKnopfWie(String text, VoidCallback? tun,
      {required bool accent, EdgeInsets? padding, Color? fuellung}) {
    // IN EINEM BLATT AUF DEM IPHONE fuellen zwei Knoepfe die Zeile, wie in den Rueckfragen.
    final hoch = (padding?.vertical ?? 26) >= 24 || appleHand && (enroll != null || panic);
    final haupt = accent && !(istEinstellung(screen) && enroll == null && !panic) || fuellung != null;
    // "ALLES LOESCHEN" IST DORT ROT, wie jede andere Rueckfrage nach etwas, das weg ist.
    return _appleKapsel(text, tun,
        haupt: haupt, klein: !hoch, breit: hoch, warnend: appleHand && panic && haupt);
  }

  /// Ein runder Knopf aus Glas mit einem Zeichen. Das Zeichen liegt im Glas selbst:
  /// dann antwortet Apples Material auf den Druck, nicht eine Nachahmung.
  Widget _appleRundknopf(String zeichen, String name, VoidCallback? tun,
      {Key? key, double? groesse, double zeichenGroesse = 15, bool imTitel = true, Color? ton, Color? farbe,
      bool blende = false, bool weg = false}) {
    final f = _apple!;
    return _knopfAnsage(name, tun != null, AppleDruck(
      key: key,
      onTap: tun,
      bau: (ueber, druck, fokus) => _handFlaeche(ExcludeSemantics(
        child: AppleRing(
          an: fokus,
          farbe: f.akzent,
          child: GlasKommt(an: blende, weg: weg, bau: (sicht) => GlasDruck(druck: druck, child: GlasForm(
            formen: _glas,
            sicht: sicht,
            griff: imTitel,
            lebendig: !f.deckend,
            zeichen: f.deckend ? null : zeichen,
            zeichenGroesse: appleHand ? handGrad(zeichenGroesse) - 1 : zeichenGroesse,
            zeichenGewicht: Gewicht.mittel,
            zeichenFarbe: farbe ?? f.glasText,
            ton: ton,
            schleier: (appleHand || eigenesGlas) && ton == null ? f.schleier : null,
            blende: blende,
            weg: weg,
            deckend: f.deckend ? (druck ? f.gruppe : ton ?? f.tafel) : null,
            linie: f.linie,
            child: SizedBox.square(
              dimension: groesse ?? _appleKnopf,
              child: f.deckend
                  ? Center(
                      child: Zeichen(zeichen,
                          groesse: zeichenGroesse, gewicht: Gewicht.mittel, farbe: farbe ?? f.glasText))
                  : null,
            ),
          ))),
        ),
      )),
    ));
  }

  /// Ein Zeichen zum Anklicken ohne eigenes Glas: auf einer Tafel, die schon welches
  /// ist.
  Widget _appleZeichenKnopf(String zeichen, String name, VoidCallback? tun,
      {Key? key, double flaeche = 30, double groesse = 14, Color? farbe, bool grund = false}) {
    final f = _apple!, pal = p;
    return _knopfAnsage(name, tun != null, AppleDruck(
      key: key,
      onTap: tun,
      bau: (ueber, druck, fokus) => _handFlaeche(ExcludeSemantics(
        child: AppleRing(
          an: fokus,
          farbe: f.akzent,
          child: Container(
            width: mass(flaeche, flaeche * 1.1),
            height: mass(flaeche, flaeche * 1.1),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
                color: druck
                    ? f.fuellWahl
                    : grund
                        ? f.fuell
                        : ueber
                            ? f.fuellHauch
                            : null,
                shape: const CircleBorder()),
            child: Zeichen(zeichen,
                groesse: groesse, gewicht: Gewicht.mittel, farbe: farbe ?? pal.ink),
          ),
        ),
      )),
    ));
  }

  /// EIN FINGER BRAUCHT 44 PUNKTE, gleich, wie klein der Knopf aussieht.
  Widget _handFlaeche(Widget kind) => appleHand
      ? ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Center(widthFactor: 1, heightFactor: 1, child: kind))
      : kind;

  /// Der Kasten eines Eingabefelds. Auf dem iPhone ohne Rand: weiss in einem Blatt, sonst grau.
  Widget _appleFeldkasten({required Widget child}) => Builder(builder: (ctx) {
        final f = _apple!;
        return DecoratedBox(
          decoration: ShapeDecoration(
            color: appleHand
                ? (HandBogen.umgibt(ctx)
                    ? f.gruppeHoch
                    : _appleImInneren
                        ? f.fuell
                        : f.gruppe)
                : f.dunkel ? const Color(0x33000000) : const Color(0xB3FFFFFF),
            shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(mass(11, 16)),
                side: appleHand && !f.hoch && !f.stand.mehrKontrast
                    ? BorderSide.none
                    : BorderSide(color: p.lineSoft)),
          ),
          child: child,
        );
      });

  /// Eine Menuezeile wie in NSMenu: unter dem Zeiger in der Akzentfarbe.
  Widget _appleMenueZeile(String text, VoidCallback? tun, String? zeichen, bool warnend,
      {String? grund}) {
    final f = _apple!;
    return Semantics(
      container: true,
      button: true,
      enabled: tun != null,
      child: AppleDruck(
        onTap: tun,
        bau: (ueber, druck, fokus) {
          final an = !appleHand && (ueber || druck || fokus);
          final farbe = tun == null
              ? f.glasText2.withValues(alpha: 0.5)
              : an
                  ? f.aufAkzent
                  : warnend
                      ? f.rotText
                      : f.glasText;
          return Container(
            constraints: BoxConstraints(minHeight: mass(28, 44)),
            padding: EdgeInsets.symmetric(horizontal: mass(9, 14), vertical: mass(5, 8)),
            decoration: ShapeDecoration(
                color: an ? f.blase : druck || fokus ? f.fuell : null,
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(mass(8, 20)))),
            child: Row(children: [
              SizedBox(
                  width: mass(26, 36),
                  child: zeichen == null
                      ? null
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: Zeichen(zeichen, groesse: 13, farbe: farbe))),
              Expanded(
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(text, style: systemschrift(13, farbe: farbe, hoehe: 1.25)),
                      if (grund != null)
                        Text(grund, style: systemschrift(11, farbe: f.glasText2, hoehe: 1.3)),
                    ]),
              ),
            ]),
          );
        },
      ),
    );
  }

  // ---- Listen, wie in den Systemeinstellungen ----

  Widget _appleUeberschrift(String s) => Builder(
        builder: (ctx) => Padding(
          // In einem Blatt steht darunter meist kein Kasten, an dem sie sich ausrichtet.
          padding: EdgeInsets.fromLTRB(
              GlasBlatt.umgibt(ctx) && !_AppleBlatt.umgibt(ctx) ? 0 : mass(12, 16), 0, 12, mass(7, 8)),
          child: Semantics(
              container: true,
              header: true,
              child: Text(s, style: systemschrift(13, gewicht: FontWeight.w600, farbe: p.ink))),
        ),
      );

  /// Eine Zeile einer gruppierten Liste, ohne eigene Flaeche: die zeichnet die Gruppe
  /// ([_gruppiert]). Steht sie allein da ([allein]), bringt sie sie mit.
  Widget _appleZeile(Widget kind, VoidCallback? onTap, {bool knopf = true}) {
    final f = _apple!;
    Widget zeile(bool ueber, bool druck, bool fokus) => Container(
          width: double.infinity,
          constraints: BoxConstraints(minHeight: mass(40, 52)),
          padding: EdgeInsets.symmetric(horizontal: mass(12, 16), vertical: mass(10, 12)),
          alignment: Alignment.centerLeft,
          color: druck ? f.fuell : ueber || fokus ? f.fuellHauch : null,
          child: kind,
        );
    final Widget inhalt = onTap == null
        ? zeile(false, false, false)
        : AppleDruck(onTap: onTap, bau: zeile);
    final fertig = onTap == null || !knopf
        ? inhalt
        : Semantics(container: true, button: true, child: inhalt);
    return Builder(builder: (ctx) => _AppleInGruppe.von(ctx) ? fertig : _appleKasten(fertig));
  }

  Widget _appleKasten(Widget kind) => ClipRSuperellipse(
        borderRadius: BorderRadius.circular(mass(12, 24)),
        // Auf Glas nur ein Hauch: eine deckende Flaeche naehme ihm die Durchsicht.
        child: Builder(
            builder: (ctx) => ColoredBox(
                color: GlasBlatt.umgibt(ctx) || _AufGlas.umgibt(ctx)
                    ? _apple!.fuellZart
                    : HandBogen.umgibt(ctx)
                        ? _apple!.gruppeHoch
                        : _apple!.gruppe,
                child: kind)),
      );

  /// Macht aus der flachen Kinderliste der Einstellungen gruppierte Listen.
  ///
  /// DER ENTWURF SAGT SCHON, WAS ZUSAMMENGEHOERT: 3 Punkt Abstand trennen Zeilen,
  /// alles darueber trennt Gruppen, und [label6] ist eine Ueberschrift. Daran haengt
  /// sich das hier, statt fuenfhundert Zeilen Einstellungen ein zweites Mal zu
  /// schreiben. Was keine Zeile ist, steckt in [_ausserhalb].
  List<Widget> _gruppiert(List<Widget> kinder) {
    if (_apple == null) return kinder;
    final f = _apple!;
    final aus = <Widget>[];
    var gruppe = <Widget>[];
    void schliesse() {
      if (gruppe.isEmpty) return;
      final zeilen = gruppe;
      aus.add(_AppleInGruppe(
        child: _appleKasten(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, z) in zeilen.indexed) ...[
            if (i > 0)
              Padding(
                  padding: EdgeInsets.symmetric(horizontal: mass(12, 16)),
                  child: SizedBox(
                      height: appleHand ? _haarlinie.width : 1, child: ColoredBox(color: f.trenner))),
            z,
          ],
        ])),
      ));
      gruppe = [];
    }

    for (final k in kinder) {
      switch (k) {
        case SizedBox(height: final h?, child: null):
          if (h <= 6) continue;
          schliesse();
          aus.add(SizedBox(height: math.max(mass(20, 28), h)));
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

  /// Etwas in der Liste der Einstellungen, das keine Zeile ist: Ueberschriften und
  /// Fussnoten. In anderen Themen unveraendert.
  Widget _ausserhalb(Widget kind) => _apple == null ? kind : _Ausserhalb(child: kind);

  /// Eine Art zu entsperren, wie eine Zeile in den Systemeinstellungen: ihr Zeichen auf
  /// einer farbigen Kachel, und rechts, was ein Klick tut.
  Widget _appleMethode(String key,
      {required bool an,
      required bool laeuft,
      required bool blockiert,
      required bool ungueltig,
      required String rechts}) {
    final f = _apple!;
    final (zeichen, farbe) = key == 'bio'
        ? _bioSorte == BiometrieSorte.gesicht
            ? ('faceid', const Color(0xFF34A853))
            : ('touchid', const Color(0xFFE5484D))
        : switch (key) {
            // Beide gibt es nur im Thema "Glas": Geraetesperre und Sicherheitsschluessel.
            'devpin' => ('lock.fill', const Color(0xFF3478F6)),
            'hw' => ('key.fill', const Color(0xFFD97706)),
            _ => ('key.fill', const Color(0xFF7C7C82)),
          };
    final tut = [
      if (an && !ungueltig && !laeuft) ...[
        ExcludeSemantics(
            child: Zeichen('checkmark.circle.fill', groesse: 13, farbe: f.akzentText)),
        const SizedBox(width: 8),
      ],
      // Sieht aus wie ein Knopf, die ganze Zeile ist einer.
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: ShapeDecoration(color: f.fuell, shape: const StadiumBorder()),
        child: Text(rechts, style: systemschrift(12, gewicht: FontWeight.w500, farbe: p.ink, hoehe: 1.2)),
      ),
    ];
    final drunter = appleHand && _grosseSchrift;
    return Semantics(
      container: true,
      button: true,
      enabled: !blockiert,
      child: Opacity(
        opacity: blockiert ? 0.4 : 1,
        child: _appleZeile(
          Row(children: [
            Container(
              width: mass(26, 30),
              height: mass(26, 30),
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                  color: farbe,
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(mass(7, 8)))),
              child: laeuft
                  ? const SizedBox.square(
                      dimension: 12,
                      child: CircularProgressIndicator(strokeWidth: 1.6, color: Colors.white))
                  : Zeichen(zeichen, groesse: 14, gewicht: Gewicht.mittel, farbe: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t(key), style: _zeilenTitel),
                const SizedBox(height: 2),
                Text(t(ungueltig ? 'n_sperre.bioZeile' : '${key}Sub'),
                    style: systemschrift(11,
                        farbe: ungueltig ? f.rotText : p.muted, hoehe: 1.32)),
                if (drunter) ...[
                  const SizedBox(height: 8),
                  Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: tut),
                ],
              ]),
            ),
            if (!drunter) ...[const SizedBox(width: 12), ...tut],
          ]),
          blockiert ? null : () => methodAct(key),
          knopf: false,
        ),
      ),
    );
  }

  /// NSSwitch: 54 mal 24, der Knopf 33 mal 20. UISwitch unter iOS 26: 63 mal 28 und 39 mal 24.
  Widget _appleSchalter(bool an) {
    final f = _apple!;
    return AnimatedContainer(
      duration: Bewegung.aus(context) ? Duration.zero : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      width: mass(54, 63),
      height: mass(24, 28),
      padding: const EdgeInsets.all(2),
      alignment: an ? Alignment.centerRight : Alignment.centerLeft,
      decoration: ShapeDecoration(
          // AUF DEM IPHONE GRUEN, wie jeder Schalter dort.
          color: an ? (appleHand ? f.gruen : f.akzent) : f.fuell,
          shape: StadiumBorder(
              side: f.stand.mehrKontrast || f.hoch ? BorderSide(color: f.text2) : BorderSide.none)),
      child: Container(
        width: mass(33, 39),
        height: mass(20, 24),
        decoration: const ShapeDecoration(
          color: Colors.white,
          shape: StadiumBorder(),
          shadows: [BoxShadow(color: Color(0x26000000), blurRadius: 4, offset: Offset(0, 1))],
        ),
      ),
    );
  }

  /// NSSegmentedControl in Kapselform: grauer Grund, die Wahl eine Stufe kraeftiger.
  ///
  /// [nachText]: jedes so breit wie sein Wort und der Rest gleich verteilt, statt alle
  /// gleich breit. Dann passen auch vier verschieden lange, ohne dass eins kleiner wird.
  Widget _appleSegmente(List<String> keys, List<String> labels, String cur, ValueChanged<String> onPick,
      {List<Widget?>? zeichen,
      List<Key>? schluessel,
      double? hoehe,
      bool nachText = false}) {
    final f = _apple!;
    hoehe ??= mass(28, 36);
    final wahl = keys.indexOf(cur);
    TextStyle stil(bool an) => systemschrift(mass(12, 14),
        genau: true,
        gewicht: an ? FontWeight.w600 : FontWeight.w500, farbe: an ? f.glasText : f.text);
    // So viel Luft hat ein Wort mindestens an jeder Seite, auch wenn es eng wird. Dann wird
    // die Schrift kleiner.
    const rand = 6.0;
    final breit = [
      for (final (i, l) in labels.indexed)
        !nachText
            ? 1.0
            : 2 * rand + (zeichen?[i] != null ? 18.0 : _textBreite(l, stil(true))),
    ];
    final summe = breit.reduce((a, b) => a + b);
    final segmente = LayoutBuilder(builder: (_, c) {
      // Was uebrig bleibt, bekommen alle zu gleichen Teilen.
      final luft = nachText ? math.max(0.0, c.maxWidth - summe) / keys.length : 0.0;
      final teil = nachText ? math.min(1.0, c.maxWidth / summe) : c.maxWidth / summe;
      final w = [for (final b in breit) b * teil + luft];
      return Stack(children: [
        // Die Wahl gleitet, wie im System.
        if (wahl >= 0)
          AnimatedPositioned(
            duration: Bewegung.aus(context) ? Duration.zero : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            left: w.take(wahl).fold(0.0, (a, b) => a! + b),
            width: w[wahl],
            top: 0,
            bottom: 0,
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: f.dunkel ? const Color(0xFF636366) : Colors.white,
                  shape: StadiumBorder(
                      side: f.stand.mehrKontrast || f.hoch ? BorderSide(color: f.text2) : BorderSide.none),
                  shadows: const [
                    BoxShadow(color: Color(0x1F000000), blurRadius: 4, offset: Offset(0, 1)),
                  ],
                ),
              ),
            ),
          ),
        Row(children: [
          for (final (i, k) in keys.indexed)
            SizedBox(
              width: w[i],
              child: Semantics(
                container: true,
                button: true,
                selected: i == wahl,
                child: AppleDruck(
                  key: schluessel?[i],
                  onTap: () => onPick(k),
                  bau: (ueber, druck, fokus) => AppleRing(
                    an: fokus,
                    farbe: f.akzent,
                    child: Container(
                      height: hoehe,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: rand),
                      child: zeichen?[i] ??
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(labels[i], maxLines: 1, style: stil(i == wahl)),
                          ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ]);
    });
    return Container(
        height: hoehe,
        decoration: ShapeDecoration(color: f.fuellZart, shape: const StadiumBorder()),
        child: segmente);
  }

  /// Ein ruhiger Hinweis oder eine Warnung, mit dem Zeichen, das Apple dafuer nimmt.
  Widget _appleHinweis(String text, {bool warnend = false, Widget? dazu}) {
    final f = _apple!;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: mass(12, 14), vertical: mass(10, 12)),
      decoration: ShapeDecoration(
        color: warnend ? f.orange.withValues(alpha: f.dunkel ? 0.18 : 0.14) : f.fuellHauch,
        shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(_aufLeiste ? 18 : mass(12, 18))),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: ExcludeSemantics(
            child: Zeichen(warnend ? 'exclamationmark.triangle.fill' : 'info.circle',
                groesse: 13, farbe: warnend ? f.orange : p.muted),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: systemschrift(12, farbe: p.ink, hoehe: 1.32)),
            ?dazu,
          ]),
        ),
      ]),
    );
  }
}

/// Siehe [_AppleBausteine._ausserhalb].
class _Ausserhalb extends StatelessWidget {
  const _Ausserhalb({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Sagt einer Zeile, dass ihre Flaeche schon da ist.
class _AppleInGruppe extends InheritedWidget {
  const _AppleInGruppe({required super.child});

  static bool von(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AppleInGruppe>() != null;

  @override
  bool updateShouldNotify(_AppleInGruppe alt) => false;
}

/// Blendet [child] einmal ein, wenn es dazukommt.
class _Einblenden extends StatelessWidget {
  const _Einblenden({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: Bewegung.aus(context) ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        builder: (_, w, kind) => Opacity(opacity: w, child: kind),
        child: child,
      );
}
