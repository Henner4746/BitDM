// apple_bogen.dart — das Thema "Liquid Glass" auf dem iPhone: ein Blatt ueber die ganze
// Hoehe, und der runde Glasknopf dafuer und fuer die Kameraseiten.
//
// EIN HALBES BLATT IST GLAS, EIN GANZES NICHT. So macht es Apple seit iOS 26: das halbe
// schwebt mit Luft darum, das ganze schliesst an die Raender an, und sein Grund deckt. Lange
// Texte und Gruppen standen vorher auf Glas, und die blauen Blasen darunter sahen aus wie
// Flecken (Pruefung vom 25.12.2026). Aus Glas sind hier nur noch die Knoepfe in der Kopfzeile.
//
// AUCH ZUM AUSFUELLEN: Umfrage, Gruppe, Passwort. In der Mitte schwebend, mit den Knoepfen
// unten, blieb neben der Tastatur im Querformat kein Feld uebrig. Hier stehen die Knoepfe
// oben und bleiben immer zu sehen.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide showDialog;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../bewegung.dart';
import '../core/glas.dart' show appleHand, eigenesGlas;
import 'apple_stil.dart';
import 'apple_teile.dart';
import 'glas_bewegung.dart';
import 'glas_ebene.dart';
import 'glas_rand.dart';
import 'systemschrift.dart';

/// Ein runder Knopf aus Glas, 44 Punkt. Braucht eine [GlasSeite] darum. [ton] faerbt ihn.
class GlasKnopf extends StatelessWidget {
  const GlasKnopf(this.zeichen, this.name, this.tun,
      {super.key,
      this.ton,
      this.farbe,
      this.groesse = 44,
      this.zeichenGroesse = 19,
      this.aufSchwarz = false});

  final String zeichen, name;
  final VoidCallback? tun;
  final Color? ton, farbe;
  final double groesse, zeichenGroesse;

  /// Auf einer schwarzen Seite: dunkles Glas mit weissem Zeichen, auch wenn das iPhone hell ist.
  final bool aufSchwarz;

  static final _leer = GlasFormen('leer');

  @override
  Widget build(BuildContext context) {
    final f = AppleStil.fest(context);
    final schrift = aufSchwarz ? const Color(0xFFFFFFFF) : farbe ?? f.glasText;
    return Semantics(
      container: true,
      button: true,
      enabled: tun != null,
      label: name,
      child: AppleDruck(
        onTap: tun,
        bau: (_, druck, fokus) => ExcludeSemantics(
          child: AppleRing(
            an: fokus,
            farbe: f.akzent,
            child: GlasDruck(druck: druck, child: GlasForm(
              formen: _leer,
              lebendig: tun != null,
              zeichen: zeichen,
              zeichenGroesse: zeichenGroesse,
              zeichenGewicht: .23,
              // Ohne die Farbe des Glases stuende Weiss auf Weiss.
              zeichenFarbe: tun == null
                  ? (aufSchwarz ? schrift : f.glasText).withValues(alpha: .35)
                  : schrift,
              ton: tun == null ? null : ton,
              dunkel: aufSchwarz ? true : null,
              schleier: aufSchwarz
                  ? const Color(0x42000000)
                  : ton == null || tun == null
                      ? f.schleier
                      : null,
              child: SizedBox.square(dimension: groesse),
            )),
          ),
        ),
      ),
    );
  }
}

/// Was rechts oben steht: der Haken.
typedef BogenHaken = ({String name, VoidCallback? tun, Key? key});

/// Solange [bis] nein sagt, ist er grau. Gefragt wird bei jedem Bauen und wenn sich [auf]
/// meldet, also mit jedem Buchstaben.
typedef HakenWartet = ({Listenable auf, bool Function() bis});

/// Der Inhalt eines Blatts ueber die ganze Hoehe. Hinein kommt er mit [zeigeBogen] oder als
/// [HandUeberlager.bogen].
class HandBogen extends StatelessWidget {
  const HandBogen({
    super.key,
    required this.titel,
    this.titelAb = 0,
    required this.schliessen,
    required this.zu,
    this.zuKey,
    this.haken,
    this.hakenWartet,
    this.laufKey,
    required this.kinder,
  });

  /// Klein in der Mitte. Ab wie viel gerollten Punkten er kommt, sagt [titelAb]: steht der
  /// Name gross im Inhalt, erst danach.
  final String titel;
  final double titelAb;

  /// Wie der Knopf links heisst, und was er tut. Null: gerade nichts.
  final String schliessen;
  final VoidCallback? zu;
  final Key? zuKey, laufKey;
  final BogenHaken? haken;
  final HakenWartet? hakenWartet;
  final List<Widget> kinder;

  static final _nie = Listenable.merge(const []);

  /// Ob [context] in einem steht. Gruppen und Felder sind dort weiss auf Grau.
  static bool umgibt(BuildContext context) =>
      context.getInheritedWidgetOfExactType<HandGrund>() != null;

  @override
  Widget build(BuildContext context) {
    final f = AppleStil.fest(context);
    final mq = MediaQuery.of(context);
    final quer = mq.size.width > mq.size.height;
    final oben = quer ? 10.0 : 16.0, kopf = oben + 44 + 8;
    // MIT DER TASTATUR IM QUERFORMAT bleiben keine zweihundert Punkt. Dort rollt der Inhalt
    // nicht unter die Kopfzeile: ein Feld, das Flutter ins Bild holt, laege sonst darunter.
    final eng = mq.size.height - mq.viewInsets.bottom < 420;
    final rand = mq.size.width > 413 && !quer ? 20.0 : 16.0;
    final seite = math.max(0.0, (mq.size.width - 640) / 2);
    final links = [rand, mq.viewPadding.left, seite].reduce(math.max);
    final rechts = [rand, mq.viewPadding.right, seite].reduce(math.max);
    final thema = Theme.of(context);
    return HandGrund(
      child: Theme(
        data: thema.copyWith(
            inputDecorationTheme: thema.inputDecorationTheme.copyWith(fillColor: f.gruppeHoch)),
        child: Material(
          type: MaterialType.transparency,
          child: GlasSeite(
            child: Builder(
              builder: (ctx) => NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.depth == 0) GlasSeite.gerollt(ctx)?.value = n.metrics.pixels;
                  return false;
                },
                child: Stack(fit: StackFit.expand, children: [
                  ClipRSuperellipse(
                    borderRadius: HandGrund.ecken,
                    child: ColoredBox(
                      color: f.blattgrund,
                      child: Stack(fit: StackFit.expand, children: [
                        Padding(
                          padding: EdgeInsets.only(top: eng ? kopf : 0, bottom: mq.viewInsets.bottom),
                          child: MediaQuery(
                            data: mq.copyWith(viewInsets: EdgeInsets.zero, padding: EdgeInsets.zero),
                            child: SingleChildScrollView(
                              key: laufKey,
                              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: EdgeInsets.fromLTRB(links, eng ? 4 : kopf + 6, rechts,
                                  (mq.viewInsets.bottom > 0 ? 0 : mq.viewPadding.bottom) + 24),
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: kinder),
                            ),
                          ),
                        ),
                        if (!eng) ...[
                          IgnorePointer(
                            child: Builder(
                              builder: (ctx) => CustomPaint(
                                painter: GlasSchwund(
                                    grund: f.blattgrund,
                                    kopf: kopf,
                                    fuss: unterKnoepfen(ctx),
                                    bogen: true,
                                    gerollt: GlasSeite.gerollt(ctx),
                                    dunkel: f.dunkel,
                                    deckend: f.stand.ohneTransparenz,
                                    formen: GlasSeite.von(ctx),
                                    wo: () =>
                                        ctx.mounted ? ctx.findRenderObject() as RenderBox? : null),
                              ),
                            ),
                          ),
                          IgnorePointer(
                              child: GlasWeich(GlasSeite.von(ctx)!,
                                  grund: f.blattgrund,
                                  dunkel: f.dunkel,
                                  an: !eigenesGlas && !f.stand.ohneTransparenz)),
                        ],
                      ]),
                    ),
                  ),
                  const IgnorePointer(child: GlasEbeneHier()),
                  // Der Griff: ziehen laesst es sich an der ganzen Kopfzeile.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: kopf,
                    child: ColoredBox(
                      color: const Color(0x00000000),
                      child: Stack(children: [
                        if (!quer)
                          Align(
                            alignment: Alignment.topCenter,
                            child: Container(
                                width: 36,
                                height: 5,
                                margin: const EdgeInsets.only(top: 5),
                                decoration:
                                    ShapeDecoration(color: f.fuell, shape: const StadiumBorder())),
                          ),
                        Positioned(
                          left: links,
                          right: rechts,
                          top: oben,
                          height: 44,
                          child: Stack(children: [
                            Positioned.fill(
                              left: 54,
                              right: 54,
                              child: ValueListenableBuilder(
                                valueListenable: GlasSeite.gerollt(ctx)!,
                                builder: (_, weit, _) => AnimatedOpacity(
                                  opacity: weit >= titelAb ? 1 : 0,
                                  duration: Bewegung.aus(ctx)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 140),
                                  child: Center(
                                    child: Semantics(
                                      namesRoute: titelAb == 0,
                                      header: true,
                                      child: MediaQuery.withClampedTextScaling(
                                        maxScaleFactor: 1.35,
                                        child: Text(titel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: systemschrift(17,
                                                genau: true,
                                                gewicht: FontWeight.w600,
                                                farbe: f.text,
                                                hoehe: 1.2)),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Align(
                                alignment: Alignment.centerLeft,
                                child: GlasKnopf('xmark', schliessen, zu,
                                    key: zuKey, zeichenGroesse: 17)),
                            if (haken case final h?)
                              Align(
                                  alignment: Alignment.centerRight,
                                  child: ListenableBuilder(
                                    listenable: hakenWartet?.auf ?? _nie,
                                    builder: (_, _) => GlasKnopf('checkmark', h.name,
                                        hakenWartet?.bis() ?? true ? h.tun : null,
                                        key: h.key,
                                        zeichenGroesse: 17,
                                        ton: f.blase,
                                        farbe: f.aufTon),
                                  )),
                          ]),
                        ),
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
}

/// Eine schwarze Seite auf dem iPhone: Kamera, QR-Code, ein Bild. Sie reicht bis an alle
/// Raender, darauf liegen nur Glasknoepfe, und Uhr und Balken sind weiss.
class HandSchwarz extends StatelessWidget {
  const HandSchwarz(
      {super.key,
      required this.schliessen,
      this.zuKey,
      this.titel,
      this.rechts,
      this.unten,
      required this.child});

  final String schliessen;
  final Key? zuKey;
  final String? titel;
  final Widget? rechts, unten;
  final Widget child;

  static const schrift = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: GlasSeite(
            child: Stack(fit: StackFit.expand, children: [
              child,
              const IgnorePointer(child: GlasEbeneHier()),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Column(children: [
                    SizedBox(
                      height: 44,
                      child: Stack(children: [
                        Align(
                            alignment: Alignment.centerLeft,
                            child: GlasKnopf('xmark', schliessen, () => Navigator.of(context).pop(),
                                key: zuKey, zeichenGroesse: 17, aufSchwarz: true)),
                        if (titel case final t?)
                          Center(
                              child: Semantics(
                                  header: true,
                                  child: Text(t,
                                      maxLines: 1,
                                      style: systemschrift(17,
                                          genau: true, gewicht: FontWeight.w600, farbe: schrift)))),
                        if (rechts case final r?) Align(alignment: Alignment.centerRight, child: r),
                      ]),
                    ),
                    const Spacer(),
                    ?unten,
                  ]),
                ),
              ),
            ]),
          ),
        ),
      );
}

/// Ob gerade "Liquid Glass" auf dem iPhone gilt. Fuer die Seiten ausserhalb von Home.
bool glasHand(BuildContext context) => appleHand && AppleStil.von(context) != null;

/// Zeigt ein Blatt ueber die ganze Hoehe. [builder] gibt einen [HandBogen] zurueck.
Future<T?> zeigeBogen<T>({required BuildContext context, required WidgetBuilder builder}) =>
    showDialog<T>(
      context: context,
      builder: (ctx) => Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        child: HandBlatt(bogen: true, child: Builder(builder: builder)),
      ),
    );
