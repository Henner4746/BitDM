// m3_teile.dart — das Thema "Material": Knopf, Knopfgruppe, Schalter, Zeile, Chip, Menue, Feld,
// Ladeanzeige.
//
// EINE EIGENE DATEI und kein Teil von Home: Geraeteseite, Wallet und Einladungsblatt brauchen
// dieselben Teile. Sie holen ihre Farben aus [M3Stil].
//
// SELBST GEZEICHNET, WAS FLUTTER NICHT HAT: Formen, die beim Druecken eckiger werden und beim
// Waehlen rund, Zeilen in Gruppen, die verbundene Knopfgruppe, die Ladeanzeige. Masse und Federn
// sind Googles (m3_stil.dart). Es bewegt sich nur, was jemand gerade anfasst; die Ladeanzeige ist
// die eine Ausnahme, und die laeuft nur, solange etwas laedt.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show BoxHitTestResult, BoxParentData, RenderShiftedBox;

import '../bewegung.dart';
import 'apple_haptik.dart';
import 'apple_zeichen.dart';
import 'm3_stil.dart';

/// Ein Telefon oder ein Laptop. GEZEICHNET: die Zeichenschrift hat beides nicht.
class _Geraetebild extends CustomPainter {
  const _Geraetebild(this.rechner, this.farbe);
  final bool rechner;
  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) {
    final e = size.width / 24;
    final stift = Paint()
      ..color = farbe
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * e
      ..strokeCap = StrokeCap.round;
    RRect kasten(double l, double o, double r, double u, double rund) =>
        RRect.fromLTRBR(l * e, o * e, r * e, u * e, Radius.circular(rund * e));
    if (rechner) {
      canvas
        ..drawRRect(kasten(4.5, 5, 19.5, 15.5, 1.8), stift)
        ..drawLine(Offset(2.5 * e, 19 * e), Offset(21.5 * e, 19 * e), stift);
    } else {
      canvas
        ..drawRRect(kasten(6.5, 2.8, 17.5, 21.2, 2.6), stift)
        ..drawLine(Offset(10.6 * e, 18 * e), Offset(13.4 * e, 18 * e), stift);
    }
  }

  @override
  bool shouldRepaint(_Geraetebild alt) => alt.rechner != rechner || alt.farbe != farbe;
}

/// Ein Zeichen in Googles Kasten: [kasten] ist das Mass aus den Vorgaben (24, 20, 18), das Bild
/// darin so gross, wie Zeichen dort sind. Waechst nicht mit der Schrift, wie in jeder App dort.
class M3Zeichen extends StatelessWidget {
  const M3Zeichen(this.name, {super.key, this.kasten = 24, this.farbe, this.kraeftig = false});

  final String name;
  final double kasten;

  /// Ohne: die Farbe der Schrift darum.
  final Color? farbe;
  final bool kraeftig;

  @override
  Widget build(BuildContext context) {
    // DER PFEIL ZURUECK ist der nach oben, gedreht, und zeigt von rechts nach links andersherum.
    final zurueck = name == 'zurueck';
    if (name == 'telefon' || name == 'rechner') {
      return SizedBox.square(
          dimension: kasten,
          child: CustomPaint(painter: _Geraetebild(name == 'rechner',
              farbe ?? DefaultTextStyle.of(context).style.color ?? M3Stil.fest(context).s.onSurface)));
    }
    if (name == 'fragezeichen') {
      // GEZEICHNET: die Zeichenschrift hat keins. Strich und Kreis wie "info.circle" daneben.
      final f = farbe ?? DefaultTextStyle.of(context).style.color ?? M3Stil.fest(context).s.onSurface;
      return Container(
        width: kasten,
        height: kasten,
        padding: EdgeInsets.all(kasten * .1),
        child: DecoratedBox(
          decoration: ShapeDecoration(
              shape: CircleBorder(side: BorderSide(color: f, width: kasten / 13))),
          child: Center(
            child: Text('?',
                textScaler: TextScaler.noScaling,
                style: M3Schrift.wortGross(f).copyWith(
                    fontSize: kasten * .54, height: 1, letterSpacing: 0, fontWeight: FontWeight.w700)),
          ),
        ),
      );
    }
    final Widget bild = Zeichen(zurueck ? 'arrow.up' : name,
        groesse: kasten * .76,
        genau: true,
        gewicht: kraeftig ? Gewicht.halbfett : Gewicht.mittel,
        farbe: farbe ?? DefaultTextStyle.of(context).style.color ?? M3Stil.fest(context).s.onSurface);
    return SizedBox.square(
      dimension: kasten,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: zurueck
              ? RotatedBox(
                  quarterTurns: Directionality.of(context) == TextDirection.ltr ? 3 : 1, child: bild)
              : bild,
        ),
      ),
    );
  }
}

/// Eine Flaeche, die man antippt: Welle, Deckschicht und Ecken, die beim Druecken nachgeben.
///
/// DER RING STEHT NUR BEI TASTATURBEDIENUNG da ([Focus.onFocusChange] mit
/// [FocusHighlightMode.traditional]). Wer tippt oder klickt, sieht nie einen.
class M3Flaeche extends StatefulWidget {
  const M3Flaeche({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onHalten,
    this.onSecondaryTapUp,
    this.farbe,
    this.auf,
    this.rund = const BorderRadius.all(Radius.circular(M3Ecke.gross)),
    this.rundGedrueckt,
    this.rand,
    this.hoehe = 0,
    this.gewaehlt = false,
    this.autofokus = false,
    this.fokus,
  });

  final Widget child;
  final VoidCallback? onTap, onLongPress;

  /// Lange gehalten, mit der Stelle. Das Geraet tippt dabei zurueck.
  final ValueChanged<Offset>? onHalten;
  final GestureTapUpCallback? onSecondaryTapUp;

  /// Die Flaeche selbst und was darauf steht (daraus wird die Deckschicht).
  final Color? farbe, auf;
  final BorderRadius rund;

  /// Die Form, solange gedrueckt wird. Null: sie bleibt.
  final BorderRadius? rundGedrueckt;
  final BorderSide? rand;

  /// Schatten, in Punkten (0, 1, 3, 6).
  final double hoehe;

  /// Aendert nichts am Aussehen, sagt nur der Vorlesefunktion nichts Falsches: das tut der Rufer.
  final bool gewaehlt, autofokus;
  final FocusNode? fokus;

  @override
  State<M3Flaeche> createState() => _M3FlaecheState();
}

class _M3FlaecheState extends State<M3Flaeche> with SingleTickerProviderStateMixin {
  // NICHT FAUL: ein `late final` mit Startwert entstuende sonst erst in dispose().
  late final AnimationController _druck;
  bool _ring = false;
  Offset _wo = Offset.zero;

  @override
  void initState() {
    super.initState();
    _druck = AnimationController.unbounded(vsync: this, value: 0);
  }

  @override
  void dispose() {
    _druck.dispose();
    super.dispose();
  }

  void _setze(bool an) {
    if (widget.rundGedrueckt == null) return;
    final ziel = an ? 1.0 : 0.0;
    if (Bewegung.aus(context)) {
      _druck.value = ziel;
      return;
    }
    // Der erste Ruck kommt sofort: sonst saehe man bei einem kurzen Tipp gar nichts.
    _druck.animateWith(M3Feder.raumSchnell.von(_druck.value, ziel, _druck.velocity));
  }

  @override
  Widget build(BuildContext context) {
    final f = M3Stil.fest(context);
    final auf = widget.auf ?? f.s.onSurface;
    final an = widget.onTap != null || widget.onHalten != null || widget.onLongPress != null;
    final halten = widget.onHalten;
    final kind = widget.child;
    Widget flaeche(BorderRadius rund) {
      final form = RoundedRectangleBorder(
          borderRadius: rund, side: widget.rand ?? BorderSide.none);
      final Widget innen = !an
          ? kind
          : InkWell(
              customBorder: form,
              autofocus: widget.autofokus,
              focusNode: widget.fokus,
              onTap: widget.onTap,
              onTapDown: (d) {
                _wo = d.globalPosition;
                _setze(true);
              },
              onTapUp: (_) => _setze(false),
              onTapCancel: () => _setze(false),
              onLongPress: halten != null
                  ? () {
                      _setze(false);
                      AppleHaptik.gehalten();
                      halten(_wo);
                    }
                  : widget.onLongPress,
              onSecondaryTapUp: widget.onSecondaryTapUp,
              // KEIN DOPPELTES TICKEN: Flutter brummte beim langen Druck sonst noch einmal.
              enableFeedback: halten == null,
              onFocusChange: (da) {
                final ring =
                    da && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
                if (ring != _ring) setState(() => _ring = ring);
              },
              splashColor: auf.withValues(alpha: .10),
              hoverColor: auf.withValues(alpha: .08),
              focusColor: _ring ? auf.withValues(alpha: .10) : Colors.transparent,
              highlightColor: Colors.transparent,
              child: kind,
            );
      return Material(
        color: widget.farbe ?? Colors.transparent,
        type: widget.farbe == null && widget.rand == null ? MaterialType.transparency : MaterialType.canvas,
        elevation: widget.hoehe,
        shadowColor: widget.hoehe > 0 ? const Color(0xFF000000) : Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: widget.farbe == null && widget.rand == null ? null : form,
        clipBehavior: Clip.none,
        child: innen,
      );
    }

    final Widget fertig = widget.rundGedrueckt == null
        ? flaeche(widget.rund)
        : AnimatedBuilder(
            animation: _druck,
            // NICHT UNTER NULL: schwingt die Feder ueber, waeren die Ecken sonst negativ.
            builder: (_, _) => flaeche(_ecken(
                BorderRadius.lerp(widget.rund, widget.rundGedrueckt, _druck.value) ?? widget.rund)));
    // DIE HUELLE IST IMMER DA, nur der Pinsel kommt und geht. Kaeme sie erst mit dem Ring, baute
    // Flutter den Knopf darin neu, und der Fokus waere wieder weg: mit Tab kam man nirgends hin.
    return CustomPaint(
        foregroundPainter: _ring ? _Ring(widget.rund, f.s.secondary) : null, child: fertig);
  }

  static BorderRadius _ecken(BorderRadius r) {
    Radius h(Radius x) => Radius.circular(math.max(0, x.x));
    return BorderRadius.only(
        topLeft: h(r.topLeft), topRight: h(r.topRight),
        bottomLeft: h(r.bottomLeft), bottomRight: h(r.bottomRight));
  }
}

/// Googles Fokusring: drei Punkt stark, zwei Punkt Luft.
class _Ring extends CustomPainter {
  const _Ring(this.rund, this.farbe);
  final BorderRadius rund;
  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
      rund.toRRect(Offset.zero & size).inflate(3.5),
      Paint()
        ..color = farbe
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3);

  @override
  bool shouldRepaint(_Ring alt) => alt.rund != rund || alt.farbe != farbe;
}

/// Wie viel ein Knopf sagt: [gefuellt] ist der eine, um den es geht.
enum M3Art { gefuellt, getoent, erhaben, umrandet, text }

/// Ein Knopf, 40 Punkt hoch ([klein]) oder 56. Beschriftet in gewoehnlicher Schreibweise.
class M3Knopf extends StatelessWidget {
  const M3Knopf(
    this.text,
    this.onTap, {
    super.key,
    this.art = M3Art.gefuellt,
    this.klein = true,
    this.breit = false,
    this.warnend = false,
    this.zeichen,
    this.laeuft = false,
    this.farbe,
    this.auf,
    this.autofokus = false,
    this.ansage,
  });

  final String text;

  /// Was vorgelesen wird, wenn es anders geschrieben ist als [text].
  final String? ansage;
  final VoidCallback? onTap;
  final M3Art art;
  final bool klein, breit, autofokus;

  /// Danach ist etwas weg.
  final bool warnend;
  final String? zeichen;

  /// Statt des Zeichens die Ladeanzeige.
  final bool laeuft;

  /// Eigene Farben, etwa in einer eigenen Blase.
  final Color? farbe, auf;

  @override
  Widget build(BuildContext context) {
    final f = M3Stil.fest(context), s = f.s;
    final an = onTap != null;
    final (Color? grund, Color vorn) = switch (art) {
      M3Art.gefuellt => warnend ? (s.error, s.onError) : (s.primary, s.onPrimary),
      M3Art.getoent => warnend
          ? (s.errorContainer, s.onErrorContainer)
          : (s.secondaryContainer, s.onSecondaryContainer),
      M3Art.erhaben => (s.surfaceContainerLow, warnend ? f.warnText : s.primary),
      M3Art.umrandet => (null, warnend ? f.warnText : s.onSurfaceVariant),
      M3Art.text => (null, warnend ? f.warnText : s.primary),
    };
    final flaeche = farbe ?? grund;
    // GESPERRT: 10 Prozent Flaeche, 38 Prozent Schrift (FilledButtonTokens.Disabled…).
    final schrift = an ? auf ?? vorn : (auf ?? s.onSurface).withValues(alpha: .38);
    final hoch = klein ? 40.0 : 56.0;
    final stil = (klein ? M3Schrift.wortGross() : M3Schrift.titelMittel()).copyWith(color: schrift);
    final seite = art == M3Art.text ? 12.0 : klein ? 16.0 : 24.0;
    return Semantics(
      container: true,
      button: true,
      enabled: an,
      label: ansage ?? text,
      child: M3Treffer(
        // MIT GROSSER SCHRIFT IST ER HOEHER ALS 48. Ohne die vier Punkt oben und unten klebten zwei
        // untereinander aneinander.
        mindest: Size(48, klein ? math.max(48, MediaQuery.textScalerOf(context).scale(20) + 24) : 48),
        child: M3Flaeche(
          onTap: an && warnend && art == M3Art.gefuellt
              ? () {
                  AppleHaptik.warnung();
                  onTap!();
                }
              : onTap,
          autofokus: autofokus,
          farbe: flaeche == null
              ? null
              : an
                  ? flaeche
                  : s.onSurface.withValues(alpha: .1),
          auf: schrift,
          hoehe: art == M3Art.erhaben && an ? 1 : 0,
          rand: art == M3Art.umrandet
              ? BorderSide(color: an ? s.outlineVariant : s.onSurface.withValues(alpha: .12))
              : null,
          rund: BorderRadius.circular(hoch / 2),
          rundGedrueckt: BorderRadius.circular(klein ? M3Ecke.klein : M3Ecke.mittel),
          child: ConstrainedBox(
            constraints: BoxConstraints(
                minHeight: hoch, minWidth: breit ? double.infinity : 48),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: seite, vertical: klein ? 8 : 14),
              child: ExcludeSemantics(
                child: Row(
                    mainAxisSize: breit ? MainAxisSize.max : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (laeuft) ...[
                        M3Ladeanzeige(groesse: klein ? 20 : 24, farbe: schrift),
                        const SizedBox(width: 8),
                      ] else if (zeichen case final z?) ...[
                        M3Zeichen(z, kasten: klein ? 20 : 24, farbe: schrift),
                        const SizedBox(width: 8),
                      ],
                      Flexible(child: Text(text, textAlign: TextAlign.center, style: stil)),
                    ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 48 PUNKT ZUM TREFFEN, auch wenn das Sichtbare kleiner oder rund ist. EIN TIPP DANEBEN GILT AUCH:
/// er landet in der Mitte des Knopfs, wie bei Flutters eigenen Knoepfen. Ohne das gehoerten Rand
/// und Ecken zwar zum Mass, aber der Tipp dort ging ins Leere.
class M3Treffer extends SingleChildRenderObjectWidget {
  const M3Treffer({super.key, this.mindest = const Size(48, 48), super.child});
  final Size mindest;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderM3Treffer(mindest);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) =>
      (renderObject as _RenderM3Treffer).mindest = mindest;
}

class _RenderM3Treffer extends RenderShiftedBox {
  _RenderM3Treffer(this._mindest) : super(null);

  Size _mindest;
  set mindest(Size w) {
    if (w == _mindest) return;
    _mindest = w;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(super.computeMinIntrinsicWidth(height), _mindest.width);
  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(super.computeMaxIntrinsicWidth(height), _mindest.width);
  @override
  double computeMinIntrinsicHeight(double width) =>
      math.max(super.computeMinIntrinsicHeight(width), _mindest.height);
  @override
  double computeMaxIntrinsicHeight(double width) =>
      math.max(super.computeMaxIntrinsicHeight(width), _mindest.height);

  Size _groesse(BoxConstraints c, Size kind) => c.constrain(
      Size(math.max(kind.width, _mindest.width), math.max(kind.height, _mindest.height)));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _groesse(constraints, child?.getDryLayout(constraints.loosen()) ?? Size.zero);

  @override
  void performLayout() {
    final k = child;
    if (k == null) {
      size = _groesse(constraints, Size.zero);
      return;
    }
    k.layout(constraints.loosen(), parentUsesSize: true);
    size = _groesse(constraints, k.size);
    (k.parentData! as BoxParentData).offset = Alignment.center.alongOffset(size - k.size as Offset);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (super.hitTest(result, position: position)) return true;
    final k = child;
    if (k == null || !size.contains(position)) return false;
    final mitte = k.size.center(Offset.zero);
    return result.addWithRawTransform(
        transform: MatrixUtils.forceToPoint(mitte),
        position: mitte,
        hitTest: (r, _) => k.hitTest(r, position: mitte));
  }
}

enum M3KnopfFlaeche { keine, getoent, gefuellt, hell }

/// Ein Knopf, der nur aus einem Zeichen besteht: 40 Punkt zu sehen, 48 zu treffen.
class M3Symbolknopf extends StatelessWidget {
  const M3Symbolknopf(
    this.zeichen,
    this.name,
    this.onTap, {
    super.key,
    this.flaeche = M3KnopfFlaeche.keine,
    this.groesse = 40,
    this.breite,
    this.kasten = 24,
    this.farbe,
    this.grund,
    this.onLongPress,
    this.onSecondaryTapUp,
    this.gewaehlt,
  });

  final String zeichen, name;
  final VoidCallback? onTap, onLongPress;
  final GestureTapUpCallback? onSecondaryTapUp;
  final M3KnopfFlaeche flaeche;
  final double groesse, kasten;
  final double? breite;
  final Color? farbe, grund;

  /// Ein Umschalter. Null: ein gewoehnlicher Knopf.
  final bool? gewaehlt;

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    final an = onTap != null;
    final (Color? unter, Color vorn) = switch (flaeche) {
      M3KnopfFlaeche.keine => (null, gewaehlt == true ? s.primary : s.onSurfaceVariant),
      M3KnopfFlaeche.getoent => gewaehlt == true
          ? (s.secondary, s.onSecondary)
          : (s.secondaryContainer, s.onSecondaryContainer),
      M3KnopfFlaeche.gefuellt => (s.primary, s.onPrimary),
      M3KnopfFlaeche.hell => (s.surfaceContainerHighest, s.onSurfaceVariant),
    };
    final schrift = an ? farbe ?? vorn : s.onSurface.withValues(alpha: .38);
    return Semantics(
      container: true,
      button: true,
      enabled: an,
      selected: gewaehlt,
      label: name,
      onTap: onTap,
      onLongPress: onLongPress,
      child: ExcludeSemantics(
        child: M3Treffer(
          mindest: Size(math.max(48, breite ?? groesse), math.max(48, groesse)),
          child: M3Flaeche(
              onTap: onTap,
              onLongPress: onLongPress,
              onSecondaryTapUp: onSecondaryTapUp,
              farbe: grund ?? (unter == null ? null : an ? unter : s.onSurface.withValues(alpha: .1)),
              auf: schrift,
              rund: BorderRadius.circular(groesse / 2),
              rundGedrueckt: BorderRadius.circular(groesse >= 56 ? M3Ecke.mittel : M3Ecke.klein),
              child: SizedBox(
                width: breite ?? groesse,
                height: groesse,
                child: Center(child: M3Zeichen(zeichen, kasten: kasten, farbe: schrift)),
              ),
          ),
        ),
      ),
    );
  }
}

/// Die verbundene Knopfgruppe (ConnectedButtonGroupSmallTokens): zwei Punkt Abstand, innen kleine
/// Ecken, und der gewaehlte wird rund und dunkel.
class M3Knopfgruppe extends StatelessWidget {
  const M3Knopfgruppe({
    super.key,
    required this.namen,
    required this.wahl,
    required this.beiWahl,
    this.zeichen,
    this.schluessel,
    this.ansagen,
  });

  final List<String> namen;
  final int wahl;
  final ValueChanged<int> beiWahl;
  final List<String?>? zeichen;
  final List<Key?>? schluessel;
  final List<String>? ansagen;

  @override
  Widget build(BuildContext context) {
    // BEI GROSSER SCHRIFT UNTEREINANDER, statt in drei zu schmalen Spalten kleiner zu werden.
    final skala = MediaQuery.textScalerOf(context);
    return LayoutBuilder(builder: (context, c) {
      double breit(int i) {
        final m = TextPainter(
            text: TextSpan(text: namen[i], style: DefaultTextStyle.of(context).style.merge(M3Schrift.wortGross())),
            textDirection: Directionality.of(context),
            textScaler: skala,
            maxLines: 1)
          ..layout();
        final w = m.width + 28 + (zeichen?[i] == null ? 0 : 26);
        m.dispose();
        return w;
      }

      final weiten = [for (var i = 0; i < namen.length; i++) breit(i)];
      final platz = c.maxWidth.isFinite ? c.maxWidth - 2.0 * (namen.length - 1) : double.infinity;
      final summe = weiten.fold(0.0, (a, b) => a + b);
      final stapel = summe > platz;
      Widget knopf(int i) => _GruppenKnopf(
            key: schluessel?[i],
            name: namen[i],
            ansage: ansagen?[i],
            zeichen: zeichen?[i],
            an: i == wahl,
            erster: i == 0,
            letzter: i == namen.length - 1,
            stapel: stapel,
            onTap: () {
              if (i != wahl) AppleHaptik.auswahl();
              beiWahl(i);
            },
          );
      if (stapel) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < namen.length; i++) ...[if (i > 0) const SizedBox(height: 2), knopf(i)],
        ]);
      }
      // Gleich breit, solange jeder in seinen Teil passt; sonst nach der Laenge der Worte.
      final gleich = weiten.every((w) => w <= platz / namen.length);
      return Row(children: [
        for (var i = 0; i < namen.length; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Expanded(flex: gleich ? 1 : weiten[i].ceil(), child: knopf(i)),
        ],
      ]);
    });
  }
}

class _GruppenKnopf extends StatelessWidget {
  const _GruppenKnopf({
    super.key,
    required this.name,
    required this.an,
    required this.erster,
    required this.letzter,
    required this.stapel,
    required this.onTap,
    this.zeichen,
    this.ansage,
  });

  final String name;
  final String? zeichen, ansage;
  final bool an, erster, letzter, stapel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    const ganz = Radius.circular(20), innen = Radius.circular(M3Ecke.klein), eng = Radius.circular(M3Ecke.sehrKlein);
    final ltr = Directionality.of(context) == TextDirection.ltr;
    BorderRadius ecken(Radius i) => stapel
        ? BorderRadius.vertical(top: erster ? ganz : i, bottom: letzter ? ganz : i)
        : BorderRadius.horizontal(
            left: (ltr ? erster : letzter) ? ganz : i, right: (ltr ? letzter : erster) ? ganz : i);
    final farbe = an ? s.onPrimary : s.onSurfaceVariant;
    return Semantics(
      container: true,
      button: true,
      selected: an,
      label: ansage ?? name,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: an ? 1 : 0),
        duration: Bewegung.aus(context) ? Duration.zero : M3Feder.raumSchnell.dauer,
        curve: M3Feder.raumSchnell,
        builder: (_, w, _) => M3Treffer(
          child: M3Flaeche(
            onTap: onTap,
            farbe: Color.lerp(s.surfaceContainerHighest, s.primary, w.clamp(0, 1)),
            auf: farbe,
            rund: BorderRadius.lerp(ecken(innen), BorderRadius.circular(20), w.clamp(0, 1))!,
            rundGedrueckt: ecken(eng),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: ExcludeSemantics(
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (zeichen case final z?) ...[
                      M3Zeichen(z, kasten: 20, farbe: farbe),
                      if (name.isNotEmpty) const SizedBox(width: 6),
                    ],
                    Flexible(
                      // NIE MITTEN IM WORT UMBRECHEN.
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(name, maxLines: 1, style: M3Schrift.wortGross(farbe))),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Der Schalter (SwitchTokens): 52 mal 32, der Griff 16 im Aus, 24 im An, 28 unter dem Finger, im
/// An mit einem Haken. NUR DAS BILD: antippen laesst sich die ganze Zeile.
class M3Schalter extends StatelessWidget {
  const M3Schalter({super.key, required this.an, this.aktiv = true});

  final bool an, aktiv;

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: an ? 1 : 0),
        duration: Bewegung.aus(context) ? Duration.zero : M3Feder.raumSchnell.dauer,
        curve: M3Feder.raumSchnell,
        builder: (_, w, _) {
          final e = w.clamp(0.0, 1.0);
          final griff = 16 + 8 * e;
          // Die Mitte des Griffs wandert von 16 auf 36; die Feder darf ein wenig darueber.
          final mitte = 16 + 20 * w.clamp(-.06, 1.06);
          return Opacity(
            opacity: aktiv ? 1 : .38,
            child: SizedBox(
              width: 52,
              height: 32,
              child: Stack(children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color.lerp(s.surfaceContainerHighest, s.primary, e),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(width: 2, color: Color.lerp(s.outline, s.primary, e)!),
                  ),
                  child: const SizedBox.expand(),
                ),
                Positioned(
                  left: (ltr ? mitte : 52 - mitte) - griff / 2,
                  top: 16 - griff / 2,
                  width: griff,
                  height: griff,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: Color.lerp(s.outline, s.onPrimary, e), shape: BoxShape.circle),
                    child: e < .5
                        ? null
                        : Center(
                            child: M3Zeichen('checkmark',
                                kasten: 16,
                                kraeftig: true,
                                farbe: s.onPrimaryContainer.withValues(alpha: (e - .5) * 2))),
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// Wo eine Zeile in ihrer Gruppe steht: danach richten sich ihre Ecken.
enum M3Platz { allein, oben, mitten, unten }

/// Eine Zeile in einer Gruppe (ListTokens, "segmented"): zwei Punkt Abstand zur naechsten, aussen
/// runde Ecken, innen kleine, und unter dem Finger rundum runde.
///
/// AUSSEN 20 STATT 16 wie in den Einstellungen von Android 16.
class M3Zeile extends StatelessWidget {
  const M3Zeile({
    super.key,
    required this.child,
    this.onTap,
    this.platz = M3Platz.allein,
    this.farbe,
    this.auf,
    this.innen = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.mindestens = 56,
  });

  final Widget child;
  final VoidCallback? onTap;
  final M3Platz platz;
  final Color? farbe, auf;
  final EdgeInsets innen;
  final double mindestens;

  static BorderRadius ecken(M3Platz platz) {
    const aussen = Radius.circular(M3Ecke.groesser), innen = Radius.circular(M3Ecke.sehrKlein);
    return BorderRadius.vertical(
        top: platz == M3Platz.allein || platz == M3Platz.oben ? aussen : innen,
        bottom: platz == M3Platz.allein || platz == M3Platz.unten ? aussen : innen);
  }

  @override
  Widget build(BuildContext context) {
    final f = M3Stil.fest(context);
    return M3Flaeche(
      onTap: onTap,
      farbe: farbe ?? f.karte,
      auf: auf,
      rund: ecken(platz),
      rundGedrueckt: onTap == null ? null : BorderRadius.circular(M3Ecke.groesser),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: mindestens, minWidth: double.infinity),
        child: Padding(
          padding: innen,
          child: Align(
              alignment: AlignmentDirectional.centerStart, widthFactor: 1, heightFactor: 1, child: child),
        ),
      ),
    );
  }
}

/// Sagt einer Zeile, wo in ihrer Gruppe sie steht.
class M3InGruppe extends InheritedWidget {
  const M3InGruppe({super.key, required this.platz, required super.child});
  final M3Platz platz;

  static M3Platz? von(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<M3InGruppe>()?.platz;

  @override
  bool updateShouldNotify(M3InGruppe alt) => alt.platz != platz;
}

/// Der Filterchip (FilterChipTokens): 32 hoch, Ecken 8, gewaehlt gefuellt und mit Haken.
class M3Chip extends StatelessWidget {
  const M3Chip(this.text, {super.key, required this.an, required this.onTap, this.zeichen, this.ansage});

  final String text;
  final String? zeichen, ansage;
  final bool an;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    final farbe = an ? s.onSecondaryContainer : s.onSurfaceVariant;
    final vorn = an ? 'checkmark' : zeichen;
    return Semantics(
      container: true,
      button: true,
      enabled: true,
      selected: an,
      label: ansage ?? text,
      child: M3Treffer(
        child: M3Flaeche(
          onTap: () {
            if (!an) AppleHaptik.auswahl();
            onTap();
          },
          farbe: an ? s.secondaryContainer : null,
          auf: farbe,
          rand: an ? null : BorderSide(color: s.outlineVariant),
          rund: BorderRadius.circular(M3Ecke.klein),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32, minWidth: 48),
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                  start: vorn == null ? 16 : 8, end: text.isEmpty ? 8 : 16, top: 5, bottom: 5),
              child: ExcludeSemantics(
                child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (vorn != null)
                    M3Zeichen(text.isEmpty ? zeichen! : vorn,
                        kasten: 18, farbe: an ? farbe : s.primary),
                  if (vorn != null && text.isNotEmpty) const SizedBox(width: 8),
                  if (text.isNotEmpty) Text(text, maxLines: 1, style: M3Schrift.wortGross(farbe)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Der grosse Knopf ueber einer Liste, mit Zeichen und Wort (ExtendedFabSmallTokens). Rollt die
/// Liste weg ([schmal]), bleibt nur das Zeichen.
class M3Schwebeknopf extends StatelessWidget {
  const M3Schwebeknopf(this.zeichen, this.text, this.onTap,
      {super.key, this.schmal = false, this.ansage, this.hoehe = 3});

  final String zeichen, text;
  final String? ansage;
  final VoidCallback onTap;
  final bool schmal;
  final double hoehe;

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    final dauer = Bewegung.aus(context) ? Duration.zero : M3Feder.raumSchnell.dauer;
    return Semantics(
      container: true,
      button: true,
      label: ansage ?? text,
      child: M3Flaeche(
        onTap: onTap,
        farbe: s.primaryContainer,
        auf: s.onPrimaryContainer,
        hoehe: hoehe,
        rund: BorderRadius.circular(M3Ecke.gross),
        rundGedrueckt: BorderRadius.circular(M3Ecke.mittel),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56, minWidth: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ExcludeSemantics(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                M3Zeichen(zeichen, farbe: s.onPrimaryContainer),
                AnimatedSize(
                  duration: dauer,
                  curve: M3Feder.wirkung,
                  alignment: AlignmentDirectional.centerStart,
                  child: schmal
                      ? const SizedBox(height: 24)
                      : Padding(
                          padding: const EdgeInsetsDirectional.only(start: 8),
                          child: Text(text, maxLines: 1, style: M3Schrift.wortGross(s.onPrimaryContainer)),
                        ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Eine Zahl oder ein Punkt an einem Zeichen oder in einer Zeile (BadgeTokens).
class M3Marke extends StatelessWidget {
  const M3Marke(this.zahl, {super.key, this.farbe, this.auf, this.hoch = 16});

  final int zahl;
  final Color? farbe, auf;
  final double hoch;

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    return Container(
      constraints: BoxConstraints(minWidth: hoch, minHeight: hoch),
      padding: EdgeInsets.symmetric(horizontal: hoch > 16 ? 6 : 4),
      alignment: Alignment.center,
      decoration: ShapeDecoration(color: farbe ?? s.error, shape: const StadiumBorder()),
      child: Text(zahl > 99 ? '99+' : '$zahl',
          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
          style: M3Schrift.wortKlein(auf ?? s.onError).copyWith(letterSpacing: 0)),
    );
  }
}

/// Das Suchfeld (AppBarSmallTokens.Search…): eine Kapsel, 56 hoch, ohne Rahmen und ohne Strich.
/// [kind] ist das nackte Eingabefeld.
class M3Suchkapsel extends StatelessWidget {
  const M3Suchkapsel({super.key, required this.kind, this.hinten, this.farbe});

  final Widget kind;
  final Widget? hinten;
  final Color? farbe;

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
      decoration: ShapeDecoration(color: farbe ?? s.surfaceContainerHigh, shape: const StadiumBorder()),
      child: Row(children: [
        ExcludeSemantics(child: M3Zeichen('magnifyingglass', farbe: s.onSurfaceVariant)),
        const SizedBox(width: 16),
        Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: kind)),
        hinten ?? const SizedBox(width: 12),
      ]),
    );
  }
}

/// Die Ladeanzeige (LoadingIndicatorTokens): eine Form, die alle 0,65 Sekunden zur naechsten wird
/// und sich dabei dreht. Mit abgeschalteter Bewegung steht sie still und atmet nicht.
class M3Ladeanzeige extends StatefulWidget {
  const M3Ladeanzeige({super.key, this.groesse = 38, this.farbe});

  final double groesse;
  final Color? farbe;

  @override
  State<M3Ladeanzeige> createState() => _M3LadeanzeigeState();
}

class _M3LadeanzeigeState extends State<M3Ladeanzeige> with SingleTickerProviderStateMixin {
  static const _schritt = Duration(milliseconds: 650);
  late final AnimationController _lauf =
      AnimationController(vsync: this, duration: _schritt * _formen.length);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Bewegung.aus(context)) {
      _lauf.stop();
    } else if (!_lauf.isAnimating) {
      _lauf.repeat();
    }
  }

  @override
  void dispose() {
    _lauf.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
            size: Size.square(widget.groesse),
            painter: _LadeForm(_lauf, widget.farbe ?? M3Stil.fest(context).s.primary)),
      );
}

/// Googles Reihe: Strahlen, Keks mit neun Ecken, Fuenfeck, Pille, Sonne, Keks mit vier Ecken, Oval.
/// Jede ist hier ein Radius je Winkel. Das sind eigene Naeherungen, keine Kopien der Formen aus
/// AndroidX.
final List<double Function(double)> _formen = [
  (w) => .90 + .10 * math.cos(10 * w),
  (w) => .93 + .07 * math.cos(9 * w),
  (w) => _vieleck(5, w, .30),
  (w) => _kapsel(w),
  (w) => .90 + .09 * math.cos(8 * w),
  (w) => .87 + .13 * math.cos(4 * w),
  (w) => 1 / math.sqrt(math.pow(math.cos(w - .785), 2) + math.pow(math.sin(w - .785) / .68, 2)),
];

double _vieleck(int n, double w, double weich) {
  final teil = 2 * math.pi / n;
  final a = (w % teil) - teil / 2;
  final kante = math.cos(teil / 2) / math.cos(a);
  return kante * (1 - weich) + .92 * weich;
}

double _kapsel(double w) {
  final a = w - .785;
  const b = .62;
  final x = math.cos(a).abs(), y = math.sin(a).abs();
  // Ein Rechteck mit Halbkreisen an den Enden.
  if (y > 0 && b / y * x <= 1 - b) return b / y;
  const m = 1 - b;
  return m * x + math.sqrt(math.max(0, b * b - m * m * y * y));
}

class _LadeForm extends CustomPainter {
  _LadeForm(this.lauf, this.farbe) : super(repaint: lauf);

  final Animation<double> lauf;
  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) {
    final t = lauf.value * _formen.length;
    final i = t.floor() % _formen.length;
    // Verwandlung mit Googles Feder (Daempfung 0,6, Steife 200) in den 0,65 Sekunden.
    const feder = _Verwandlung();
    final m = feder.x(t - t.floor());
    final von = _formen[i], zu = _formen[(i + 1) % _formen.length];
    // Je Form eine Vierteldrehung, dazu eine ganze Runde in 4,67 Sekunden.
    final dreh = (t.floor() + m) * math.pi / 2 + lauf.value * 2 * math.pi;
    final r = size.width / 2;
    final weg = Path();
    const n = 120;
    for (var k = 0; k < n; k++) {
      final w = 2 * math.pi * k / n;
      final d = r * (von(w) + (zu(w) - von(w)) * m);
      final p = Offset(r + d * math.cos(w + dreh), r + d * math.sin(w + dreh));
      k == 0 ? weg.moveTo(p.dx, p.dy) : weg.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(weg..close(), Paint()..color = farbe);
  }

  @override
  bool shouldRepaint(_LadeForm alt) => alt.farbe != farbe || alt.lauf != lauf;
}

class _Verwandlung {
  const _Verwandlung();
  double x(double t) {
    final s = t * .65;
    const w0 = 14.142, z = .6; // Wurzel aus 200
    final wd = w0 * math.sqrt(1 - z * z);
    return 1 - math.exp(-z * w0 * s) * (math.cos(wd * s) + z * w0 / wd * math.sin(wd * s));
  }
}

/// Der Balken (LinearProgressIndicatorTokens): vier hoch, runde Enden, eine Luecke zwischen dem,
/// was geschafft ist, und dem Rest, und ein Punkt am Ziel.
class M3Balken extends StatelessWidget {
  const M3Balken(this.anteil, {super.key, this.farbe, this.spur});

  final double anteil;
  final Color? farbe, spur;

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    return SizedBox(
      width: double.infinity,
      height: 4,
      child: CustomPaint(
          painter: _BalkenMaler(anteil.clamp(0, 1), farbe ?? s.primary, spur ?? s.secondaryContainer,
              Directionality.of(context) == TextDirection.rtl)),
    );
  }
}

class _BalkenMaler extends CustomPainter {
  const _BalkenMaler(this.anteil, this.farbe, this.spur, this.rtl);
  final double anteil;
  final Color farbe, spur;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final da = size.width * anteil;
    void stueck(double a, double b, Color c) {
      if (b - a < .5) return;
      canvas.drawRRect(
          RRect.fromLTRBR(a, 0, math.max(b, a + 4), 4, const Radius.circular(2)), Paint()..color = c);
    }

    stueck(da <= 0 ? 0 : da + 4, size.width, spur);
    stueck(0, da, farbe);
    if (anteil < 1) canvas.drawCircle(Offset(size.width - 2, 2), 2, Paint()..color = farbe);
  }

  @override
  bool shouldRepaint(_BalkenMaler alt) =>
      alt.anteil != anteil || alt.farbe != farbe || alt.spur != spur || alt.rtl != rtl;
}

/// Eine Form mit weichen Zacken, als Grund fuer ein grosses Zeichen (Sperrbildschirm).
class M3Keks extends StatelessWidget {
  const M3Keks({super.key, required this.groesse, required this.farbe, required this.child});
  final double groesse;
  final Color farbe;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
      painter: _KeksMaler(farbe), child: SizedBox.square(dimension: groesse, child: Center(child: child)));
}

class _KeksMaler extends CustomPainter {
  const _KeksMaler(this.farbe);
  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final weg = Path();
    for (var k = 0; k < 240; k++) {
      final w = 2 * math.pi * k / 240;
      final d = r * (.955 + .045 * math.cos(12 * w));
      final p = Offset(r + d * math.cos(w - math.pi / 2), r + d * math.sin(w - math.pi / 2));
      k == 0 ? weg.moveTo(p.dx, p.dy) : weg.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(weg..close(), Paint()..color = farbe);
  }

  @override
  bool shouldRepaint(_KeksMaler alt) => alt.farbe != farbe;
}

/// Ein Menue (SegmentedMenuTokens, StandardMenuTokens): Ecken 16, Schatten 3, und je Gruppe eine
/// eigene Flaeche mit zwei Punkt Abstand. [gruppen] ohne leere.
class M3Menue extends StatelessWidget {
  const M3Menue({super.key, required this.gruppen, this.breite});

  final List<List<Widget>> gruppen;
  final double? breite;

  @override
  Widget build(BuildContext context) {
    final f = M3Stil.fest(context);
    final da = gruppen.where((g) => g.isNotEmpty).toList();
    return SizedBox(
      width: breite,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, g) in da.indexed) ...[
          if (i > 0) const SizedBox(height: 2),
          Material(
            color: f.menue,
            surfaceTintColor: Colors.transparent,
            elevation: 3,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.vertical(
                top: Radius.circular(i == 0 ? M3Ecke.gross : M3Ecke.klein),
                bottom: Radius.circular(i == da.length - 1 ? M3Ecke.gross : M3Ecke.klein)),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: g),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Eine Zeile darin, oder in einem Blatt. Null als [onTap]: grau, und [grund] sagt, warum.
class M3MenueZeile extends StatelessWidget {
  const M3MenueZeile(this.text, this.onTap,
      {super.key, this.zeichen, this.warnend = false, this.grund, this.imBlatt = false, this.gewaehlt = false});

  final String text;
  final String? zeichen, grund;
  final VoidCallback? onTap;
  final bool warnend, imBlatt, gewaehlt;

  @override
  Widget build(BuildContext context) {
    final f = M3Stil.fest(context), s = f.s;
    final an = onTap != null;
    final farbe = !an
        ? s.onSurface.withValues(alpha: .38)
        : gewaehlt
            ? s.onTertiaryContainer
            : warnend
                ? f.warnText
                : s.onSurface;
    return Semantics(
      container: true,
      button: true,
      enabled: an,
      selected: gewaehlt ? true : null,
      child: M3Flaeche(
        onTap: onTap,
        auf: farbe,
        farbe: gewaehlt ? s.tertiaryContainer : null,
        rund: BorderRadius.circular(imBlatt ? 0 : M3Ecke.mittel),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: imBlatt ? 56 : 48),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: imBlatt ? 24 : 12, vertical: 8),
            child: Row(children: [
              if (zeichen case final z?) ...[
                ExcludeSemantics(
                    child: M3Zeichen(z,
                        kasten: imBlatt ? 24 : 20,
                        farbe: !an || warnend || gewaehlt ? farbe : s.onSurfaceVariant)),
                SizedBox(width: imBlatt ? 16 : 12),
              ],
              Expanded(
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(text, style: M3Schrift.textGross(farbe).copyWith(letterSpacing: .15)),
                      if (grund != null) Text(grund!, style: M3Schrift.textMittel(s.onSurfaceVariant)),
                    ]),
              ),
              if (gewaehlt) M3Zeichen('checkmark', kasten: 20, farbe: farbe),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Eine Rueckfrage (DialogTokens): Ecken 28, Ueberschrift gross, Knoepfe rechts unten, bei langen
/// Worten untereinander.
///
/// DIE STILE DER RUFER GELTEN HIER NICHT: sie sind fuer die Pixelschrift gesetzt. Uebernommen wird
/// ihr Text.
class M3Rueckfrage extends StatelessWidget {
  const M3Rueckfrage({
    super.key,
    this.title,
    this.content,
    this.actions,
    this.scrollable = false,
    this.insetPadding,
    this.warnend = false,
  });

  final Widget? title, content;
  final List<Widget>? actions;
  final bool scrollable, warnend;
  final EdgeInsets? insetPadding;

  static Widget? _ohneStil(Widget? w) => switch (w) {
        Text(data: final d?) => Text(d, key: w.key),
        SingleChildScrollView(child: final Text k) => SingleChildScrollView(child: _ohneStil(k)),
        _ => w,
      };

  @override
  Widget build(BuildContext context) {
    final f = M3Stil.fest(context), s = f.s;
    final knoepfe = [...?actions];
    Widget knopf(int i) {
      final k = knoepfe[i];
      if (k is! TextButton) return k;
      final letzter = i == knoepfe.length - 1;
      final text = switch (k.child) { Text(data: final d?) => d, _ => null };
      if (text == null) return k;
      final rot = letzter && warnend;
      return M3Knopf(text, k.onPressed == null || !rot
              ? k.onPressed
              : () {
                  AppleHaptik.warnung();
                  k.onPressed!();
                },
          key: k.key, art: M3Art.text, warnend: rot, autofokus: k.autofocus);
    }

    // MIT GROSSER SCHRIFT ROLLT DER TITEL MIT: Titel und drei hohe Knoepfe waren sonst zusammen
    // hoeher als ein kleines Telefon, und der unterste Knopf lag ausserhalb.
    final rollt = scrollable || MediaQuery.textScalerOf(context).scale(16) > 20;
    // FLUTTER DRITTELT DEN INNENRAND bei doppelter Schrift, und dann klebt der Text am Rand. Hier
    // bleiben es 20, und das Fenster wird dafuer breiter.
    final schrift = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 2.0);
    final innen = 20 / (1 - (schrift - 1) * 2 / 3);
    return AlertDialog(
      // Was rollt, endet an der runden Ecke.
      clipBehavior: Clip.antiAlias,
      // EINE FESTE BREITE, sobald das Ganze rollt: sonst fragt das Fenster seinen Inhalt, wie breit
      // er sein will, und die zwoelf Woerter (LayoutBuilder) haben darauf keine Antwort. Dann blieb
      // das Fenster leer.
      constraints: rollt && schrift > 1.25
          ? BoxConstraints.tightFor(width: math.min(400, MediaQuery.sizeOf(context).width - 32))
          : null,
      titlePadding: rollt && schrift > 1.25
          ? EdgeInsets.fromLTRB(innen, innen, innen, content == null ? 20 : 0)
          : null,
      contentPadding:
          rollt && schrift > 1.25 ? EdgeInsets.fromLTRB(innen, title == null ? innen : 16, innen, 16) : null,
      title: _ohneStil(title),
      content: content == null
          ? null
          : DefaultTextStyle.merge(style: M3Schrift.textMittel(s.onSurfaceVariant), child: _ohneStil(content)!),
      actions: [for (var i = 0; i < knoepfe.length; i++) knopf(i)],
      actionsOverflowButtonSpacing: 0,
      scrollable: rollt,
      insetPadding: insetPadding ??
          (schrift > 1.25 ? const EdgeInsets.symmetric(horizontal: 16, vertical: 24) : null),
    );
  }
}
