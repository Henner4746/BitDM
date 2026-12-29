// apple_teile.dart — das Thema "Liquid Glass": Knopf, Druck und Fokusring, dazu
// Rueckfragen, Blaetter und Menues auf Glas.
//
// EINE EIGENE DATEI und kein Teil von Home: Geraeteseite, Wallet und Einladungsblatt
// fragen auch nach, und sie sollen es genauso tun.
//
// [Rueckfrage], [Tafel], [Auswahl] und [zeigeBlatt] nehmen dieselben Angaben wie
// [AlertDialog], [Dialog], [SimpleDialog] und [showModalBottomSheet]. In jedem anderen
// Thema SIND sie genau das.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide showDialog;
import 'package:flutter/material.dart' as material show showDialog;
import 'package:flutter/rendering.dart' show RenderProxyBox;

import '../bewegung.dart';
import '../core/glas.dart';
import 'apple_haptik.dart';
import 'apple_stil.dart';
import 'apple_zeichen.dart';
import 'glas_bewegung.dart';
import 'glas_ebene.dart';
import 'm3_fenster.dart';
import 'm3_stil.dart';
import 'm3_teile.dart';
import 'retro_stil.dart';
import 'retro_teile.dart';
import 'systemschrift.dart';

/// Druecken, Ueberfahren und Tastaturfokus fuer etwas, das man anklickt.
///
/// DER ZEIGER BLEIBT EIN PFEIL: eine Hand gibt es bei Apple nur ueber Verweisen.
class AppleDruck extends StatefulWidget {
  const AppleDruck(
      {super.key,
      required this.onTap,
      required this.bau,
      this.onSecondaryTapUp,
      this.onLongPress,
      this.onHalten,
      this.autofokus = false});

  final VoidCallback? onTap;
  final GestureTapUpCallback? onSecondaryTapUp;
  final VoidCallback? onLongPress;

  /// Unter dem Finger statt [onLongPress]: sagt, wo gehalten wird, und das Geraet tippt
  /// zurueck.
  final ValueChanged<Offset>? onHalten;
  final bool autofokus;
  final Widget Function(bool ueber, bool druck, bool fokus) bau;

  @override
  State<AppleDruck> createState() => _AppleDruckState();
}

class _AppleDruckState extends State<AppleDruck> {
  bool _ueber = false, _druck = false, _fokus = false;

  void _setze({bool? ueber, bool? druck, bool? fokus}) {
    if (!mounted) return;
    final u = ueber ?? _ueber, d = druck ?? _druck, f = fokus ?? _fokus;
    if (u == _ueber && d == _druck && f == _fokus) return;
    setState(() {
      _ueber = u;
      _druck = d;
      _fokus = f;
    });
  }

  Object? _tu([Intent? _]) {
    widget.onTap?.call();
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final an = widget.onTap != null;
    return FocusableActionDetector(
      enabled: an,
      autofocus: widget.autofokus,
      mouseCursor: MouseCursor.defer,
      onShowHoverHighlight: (v) => _setze(ueber: v),
      onShowFocusHighlight: (v) => _setze(fokus: v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: _tu),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: _tu),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: an ? (_) => _setze(druck: true) : null,
        onTapUp: an ? (_) => _setze(druck: false) : null,
        onTapCancel: an ? () => _setze(druck: false) : null,
        onLongPress: appleHand && widget.onHalten != null ? null : widget.onLongPress,
        onLongPressStart: !appleHand || widget.onHalten == null
            ? null
            : (d) {
                _setze(druck: false);
                AppleHaptik.gehalten();
                widget.onHalten!(d.globalPosition);
              },
        onSecondaryTapUp: widget.onSecondaryTapUp,
        child: widget.bau(_ueber && an, _druck && an, _fokus),
      ),
    );
  }
}

/// Der Ring um das, was die Tastatur gerade meint. Ausserhalb, damit nichts
/// verrutscht.
class AppleRing extends StatelessWidget {
  const AppleRing(
      {super.key, required this.an, required this.farbe, this.rundung = 99, required this.child});

  final bool an;
  final double rundung;
  final Color farbe;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        child,
        if (an)
          Positioned(
            left: -3, top: -3, right: -3, bottom: -3,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(rundung),
                    border: Border.all(color: farbe.withValues(alpha: 0.55), width: 3)),
              ),
            ),
          ),
      ]);
}

/// Ein Knopf wie NSButton: eine Kapsel, gefuellt in der Akzentfarbe ([haupt]) oder
/// grau. [warnend]: danach ist etwas weg; als [haupt] ganz rot, sonst rote Schrift.
/// [klein]: 28 Punkt hoch statt 36, unter dem Finger 34 statt 50.
class AppleKapsel extends StatelessWidget {
  const AppleKapsel(this.text, this.onTap,
      {super.key,
      this.haupt = false,
      this.klein = false,
      this.breit = false,
      this.warnend = false,
      this.zeichen,
      this.fuellung,
      this.schrift,
      this.hoehe,
      this.autofokus = false});

  final String text;
  final VoidCallback? onTap;
  final bool haupt, klein, breit, warnend, autofokus;
  final String? zeichen;

  /// Eigene Farben, etwa in einer eigenen Blase.
  final Color? fuellung, schrift;
  final double? hoehe;

  @override
  Widget build(BuildContext context) {
    final f = AppleStil.fest(context);
    final an = onTap != null;
    final farbe = !an
        ? (schrift ?? f.text2).withValues(alpha: 0.6)
        : schrift ?? (haupt ? (warnend ? Colors.white : f.aufAkzent) : warnend ? f.rotText : f.text);
    return Semantics(
      container: true,
      button: true,
      enabled: an,
      label: text,
      child: AppleDruck(
        // DER ROTE HAUPTKNOPF IST DIE BESTAETIGUNG: danach ist etwas weg, und das spuert man.
        onTap: an && haupt && warnend
            ? () {
                AppleHaptik.warnung();
                onTap!();
              }
            : onTap,
        autofokus: autofokus,
        bau: (ueber, druck, fokus) => ExcludeSemantics(
          child: AppleRing(
            an: fokus,
            farbe: f.akzent,
            child: Container(
              constraints: BoxConstraints(
                  minHeight: appleHand
                      ? (klein ? 34 : hoehe == null ? 50 : 44)
                      : hoehe ?? (klein ? 28 : 36)),
              width: breit ? double.infinity : null,
              alignment: breit ? Alignment.center : null,
              padding: EdgeInsets.symmetric(
                  horizontal: klein ? mass(13, 15) : mass(18, 20), vertical: klein ? mass(5, 6) : 8),
              decoration: ShapeDecoration(
                // NICHT BEDIENBAR heisst blass, wie ueberall am Mac.
                color: fuellung ?? (haupt && an ? (warnend ? f.rotFlaeche : f.blase) : f.fuell),
                shape: const StadiumBorder(),
              ),
              foregroundDecoration: druck || ueber
                  ? ShapeDecoration(
                      color: (f.dunkel ? Colors.white : Colors.black)
                          .withValues(alpha: druck ? 0.12 : 0.03),
                      shape: const StadiumBorder())
                  : null,
              child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (zeichen case final z?) ...[
                      Zeichen(z, groesse: klein ? 11 : 13, gewicht: Gewicht.mittel, farbe: farbe),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(text,
                          textAlign: TextAlign.center,
                          style: systemschrift(klein ? 12 : 13,
                              gewicht: FontWeight.w500, farbe: farbe, hoehe: 1.2)),
                    ),
                  ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Eigenes Glas fuer alles, was ueber dem Fenster liegt: eine Ansicht ueber den ganzen
/// Platz, darauf [child]. [GlasTafel] darin findet sie von selbst.
class GlasBlatt extends StatefulWidget {
  const GlasBlatt({super.key, required this.child});

  final Widget child;

  /// Ob [context] in einem Blatt oder Dialog auf Glas steht. In einem Blatt ueber die ganze
  /// Hoehe nicht: dessen Grund deckt.
  static bool umgibt(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_GlasHier>() != null &&
      context.getInheritedWidgetOfExactType<HandGrund>() == null;

  @override
  State<GlasBlatt> createState() => _GlasBlattState();
}

class _GlasBlattState extends State<GlasBlatt> {
  final _formen = GlasFormen.blatt();

  @override
  Widget build(BuildContext context) => _GlasHier(
        formen: _formen,
        child: Stack(fit: StackFit.expand, children: [GlasEbene(_formen), widget.child]),
      );
}

/// iPhone: was unter einem [GlasBlatt] liegt, wird weich und dunkler, samt Kopf und Glas der
/// Seite darunter. Kommt und geht mit [auf].
class GlasGrund extends StatelessWidget {
  const GlasGrund({super.key, required this.auf});
  final Animation<double> auf;

  @override
  Widget build(BuildContext context) {
    final formen = context.dependOnInheritedWidgetOfExactType<_GlasHier>()!.formen;
    return AnimatedBuilder(
      animation: auf,
      builder: (_, _) => GlasForm(
          formen: formen,
          kante: 'grund',
          rundung: 0,
          blende: true,
          weg: auf.status == AnimationStatus.reverse,
          child: const SizedBox.expand()),
    );
  }
}

class _GlasHier extends InheritedWidget {
  const _GlasHier({required this.formen, required super.child});

  final GlasFormen formen;

  @override
  bool updateShouldNotify(_GlasHier alt) => alt.formen != formen;
}

/// Eine Tafel aus Glas in einem [GlasBlatt], mit Flutters Boden fuer Felder und Listen.
class GlasTafel extends StatelessWidget {
  const GlasTafel(
      {super.key,
      required this.child,
      this.rundung,
      this.menue = false,
      this.blende = true,
      this.auf});

  final Widget child;
  final double? rundung;

  /// Ein Menue: klein, und deshalb dichter ([AppleFarben.schleierMenue]).
  final bool menue;

  /// Unter dem Finger kommt und geht das Glas weich, wie bei Apple. Ein Blatt, das von unten
  /// hereinfaehrt, tut das nicht.
  final bool blende;

  /// Wie weit sie da ist. Ohne: die Route darum.
  final Animation<double>? auf;

  @override
  Widget build(BuildContext context) {
    final f = AppleStil.fest(context);
    final rundung = this.rundung ?? mass(26, 34);
    final formen = context.dependOnInheritedWidgetOfExactType<_GlasHier>()!.formen;
    Widget tafel({bool blende = false, bool weg = false, Animation<double>? sicht}) => GlasForm(
          sicht: sicht,
          formen: formen,
          rundung: rundung,
          schleier: menue ? f.schleierMenue : f.schleierTafel,
          deckend: f.deckend ? f.tafel : null,
          linie: f.linie,
          blende: blende,
          weg: weg,
          child: ClipRSuperellipse(
            borderRadius: BorderRadius.circular(rundung),
            child: Material(
                type: MaterialType.transparency,
                child: sicht == null
                    ? child
                    : eigenesGlas
                        ? GlasAbbild(an: !sicht.isCompleted, sicht: sicht, child: child)
                        : FadeTransition(opacity: sicht, child: child)),
          ),
        );
    // EIGENES GLAS AUCH UNTER DEM ZEIGER: was Flutter als Ganzes ueberblendet, bricht nichts.
    final auf = (appleHand || eigenesGlas) && blende && !Bewegung.aus(context)
        ? this.auf ?? GlasAuf.von(context) ?? ModalRoute.of(context)?.animation
        : null;
    return auf == null
        ? tafel()
        : AnimatedBuilder(
            animation: auf,
            builder: (_, _) {
              // BEIM GEHEN SIND WORTE UND GLAS ZUGLEICH WEG, nach gut 0,1 s (GlasEbene.swift,
              // blende). Sonst steht die Schrift ohne ihr Glas ueber dem, was darunter liegt.
              final weg = auf.status == AnimationStatus.reverse;
              return tafel(
                  blende: true,
                  weg: weg,
                  sicht: weg
                      ? AlwaysStoppedAnimation(((auf.value - .6) / .4).clamp(0.0, 1.0))
                      : auf);
            });
  }
}

/// [child] in der Mitte auf Glas, hoechstens [breite] breit, mit der kleinen Bewegung,
/// mit der bei Apple ein Fenster aufgeht.
class _Mitte extends StatelessWidget {
  const _Mitte({required this.child, required this.breite, this.auf});

  final Widget child;
  final double breite;

  /// Wie weit sie da ist. Ohne: die Route darum.
  final Animation<double>? auf;

  @override
  Widget build(BuildContext context) {
    final auf = this.auf ?? ModalRoute.of(context)?.animation;
    Widget tafel = GlasTafel(auf: this.auf, child: child);
    if (auf != null && !Bewegung.aus(context)) {
      tafel = ScaleTransition(
          scale: Tween(begin: mass(0.95, 0.9), end: 1.0)
              .animate(CurvedAnimation(parent: auf, curve: Curves.easeOutCubic)),
          child: tafel);
    }
    if (appleHand) {
      final sicher = MediaQuery.viewPaddingOf(context), tastatur = MediaQuery.viewInsetsOf(context);
      return GlasBlatt(
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 100),
          padding: EdgeInsets.fromLTRB(math.max(20, sicher.left), sicher.top + 10,
              math.max(20, sicher.right), math.max(tastatur.bottom, sicher.bottom) + 10),
          child: Center(
            child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: breite <= 300 ? 320 : 400),
                child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true, removeBottom: true, removeLeft: true, removeRight: true,
                    child: tafel)),
          ),
        ),
      );
    }
    return GlasBlatt(
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 100),
        // Mehr Luft, als Kopf und Schreibzeile hoch sind: ein langes Blatt laege sonst
        // halb darauf. Im niedrigen Fenster geht der Inhalt vor.
        padding: MediaQuery.viewInsetsOf(context) +
            EdgeInsets.symmetric(
                horizontal: 24, vertical: MediaQuery.sizeOf(context).height >= 600 ? 68 : 24),
        child: Center(
          child: ConstrainedBox(constraints: BoxConstraints(maxWidth: breite), child: tafel),
        ),
      ),
    );
  }
}

/// Eine Rueckfrage. Ausserhalb von "Liquid Glass" ein [AlertDialog].
///
/// Der LETZTE Knopf ist der, um den es geht: er bekommt die Akzentfarbe, oder Rot, wenn
/// danach etwas weg ist ([warnend]).
class Rueckfrage extends StatelessWidget {
  const Rueckfrage({
    super.key,
    this.title,
    this.content,
    this.actions,
    this.backgroundColor,
    this.scrollable = false,
    this.insetPadding,
    this.shape,
    this.warnend = false,
    this.vollbild = false,
  });

  final Widget? title, content;
  final List<Widget>? actions;
  final Color? backgroundColor;
  final bool scrollable, warnend;

  /// Viel Inhalt: in "Material" auf dem Handy eine ganze Seite ([M3Fenster]).
  final bool vollbild;
  final EdgeInsets? insetPadding;
  final ShapeBorder? shape;

  @override
  Widget build(BuildContext context) {
    final f = AppleStil.von(context);
    if (f == null && M3Stil.von(context) != null) {
      if ((vollbild, title) case (true, Text(data: final titel?))) {
        return M3Fenster(
            titel: titel,
            knoepfe: [...?actions].cast<TextButton>(),
            kind: switch (content!) {
              // Die Breite gibt das Fenster vor.
              SizedBox(width: _?, height: null, child: final c?) => c,
              final c => c,
            });
      }
      return M3Rueckfrage(
          title: title, content: content, actions: actions, scrollable: scrollable,
          insetPadding: insetPadding, warnend: warnend);
    }
    if (f == null && RetroStil.von(context) != null) {
      return RetroRueckfrage(
          title: title, content: content, actions: actions, scrollable: scrollable,
          insetPadding: insetPadding, warnend: warnend);
    }
    if (f == null) {
      return AlertDialog(
        title: title,
        content: content,
        actions: actions,
        backgroundColor: backgroundColor,
        scrollable: scrollable,
        insetPadding: insetPadding,
        shape: shape,
      );
    }
    final knoepfe = [...?actions];
    final namen = [for (final k in knoepfe) _text(k)];
    // ZWEI KURZE NEBENEINANDER, sonst untereinander, der wichtige zuoberst.
    // Mit sehr grosser Schrift bricht sonst "Löschen" mitten im Wort um.
    final gross = eigenesGlas && MediaQuery.textScalerOf(context).scale(17) > 23;
    final nebeneinander = !gross &&
        knoepfe.length == 2 &&
        namen.every((n) => n != null && n.characters.length <= mass(14, 12));
    Widget knopf(int i) {
      final k = knoepfe[i], name = namen[i];
      final letzter = i == knoepfe.length - 1;
      if (k is! TextButton || name == null) return k;
      return AppleKapsel(name, k.onPressed,
          key: k.key,
          haupt: letzter,
          warnend: letzter && warnend,
          breit: true,
          hoehe: 32,
          autofokus: k.autofocus);
    }

    final nurText = content is Text || content == null || _reinerText(content!);
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: MaterialLocalizations.of(context).alertDialogLabel,
      child: _Mitte(
        breite: nurText ? 300 : 440,
        child: Padding(
          padding: appleHand
              ? const EdgeInsets.fromLTRB(18, 22, 18, 18)
              : const EdgeInsets.fromLTRB(16, 18, 16, 16),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title case final t?)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Semantics(
                      container: true,
                      child: DefaultTextStyle.merge(
                          style: systemschrift(15, gewicht: FontWeight.w700, farbe: f.text), child: t),
                    ),
                  ),
                if (content case final c?) ...[
                  const SizedBox(height: 6),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: DefaultTextStyle.merge(
                        style: systemschrift(12, farbe: f.text2, hoehe: 1.32),
                        child: scrollable || c is Text || c is Column
                            ? SingleChildScrollView(child: c)
                            : c,
                      ),
                    ),
                  ),
                ],
                if (knoepfe.isNotEmpty) const SizedBox(height: 16),
                if (nebeneinander)
                  Row(children: [
                    Expanded(child: knopf(0)),
                    const SizedBox(width: 8),
                    Expanded(child: knopf(1)),
                  ])
                else
                  for (var i = knoepfe.length - 1; i >= 0; i--) ...[
                    if (i < knoepfe.length - 1) const SizedBox(height: 8),
                    knopf(i),
                  ],
              ]),
        ),
      ),
    );
  }

  static bool _reinerText(Widget w) => switch (w) {
        Text() => true,
        SingleChildScrollView(child: final k?) => _reinerText(k),
        _ => false,
      };

  static String? _text(Widget w) => switch (w) {
        TextButton(child: final Text t) => t.data,
        _ => null,
      };
}

/// Ein Fenster mit eigenem Inhalt. Ausserhalb von "Liquid Glass" ein [Dialog].
class Tafel extends StatelessWidget {
  const Tafel({super.key, this.backgroundColor, this.insetPadding, required this.child});

  final Color? backgroundColor;
  final EdgeInsets? insetPadding;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppleStil.von(context) == null
      ? Dialog(
          backgroundColor: M3Stil.von(context) != null || RetroStil.von(context) != null ? null : backgroundColor,
          insetPadding: insetPadding,
          child: child)
      : Semantics(
          scopesRoute: true,
          explicitChildNodes: true,
          child: _Mitte(breite: 440, child: child));
}

/// Eine Wahl aus ein paar Zeilen. Ausserhalb von "Liquid Glass" ein [SimpleDialog].
class Auswahl extends StatelessWidget {
  const Auswahl({super.key, this.title, this.backgroundColor, this.children});

  final Widget? title;
  final Color? backgroundColor;
  final List<Widget>? children;

  @override
  Widget build(BuildContext context) {
    final f = AppleStil.von(context);
    if (f == null) {
      return SimpleDialog(
          title: title,
          backgroundColor: M3Stil.von(context) != null || RetroStil.von(context) != null ? null : backgroundColor,
          children: children);
    }
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      child: _Mitte(
        breite: 340,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 10),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title case final t?)
                  Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: DefaultTextStyle.merge(
                          style: systemschrift(15, gewicht: FontWeight.w700, farbe: f.text), child: t)),
                ...?children,
              ]),
        ),
      ),
    );
  }
}

/// Von wo in diesem Bild schon ein Fenster aufging.
BuildContext? _geradeVon;

/// EIN DOPPELKLICK OEFFNET EINMAL. Mit eingeschalteter Vorlesehilfe gehen Klicks am
/// [DoppeltippSchutz] vorbei, und der zweite kommt, bevor das Fenster des ersten gezeichnet
/// ist: dann lagen zwei gleiche uebereinander (Funktionstest vom 25.12.2026, B-021).
bool _gehtSchonAuf(BuildContext context) {
  if (identical(_geradeVon, context)) return true;
  _geradeVon = context;
  WidgetsBinding.instance
    ..addPostFrameCallback((_) => _geradeVon = null)
    ..ensureVisualUpdate();
  return false;
}

/// Wie [material.showDialog]. AUF DEM IPHONE OHNE UEBERBLENDEN: das machte das Glas darin
/// durchsichtig, und was darunter liegt, schiene scharf durch. Dort kommt die Tafel selbst
/// weich ([GlasTafel.blende]).
///
/// HEISST WIE DAS ORIGINAL, damit niemand daran vorbeibaut: wer apple_teile.dart benutzt,
/// blendet das von Flutter aus (`hide showDialog`).
Future<T?> showDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  bool useSafeArea = true,
}) {
  if (_gehtSchonAuf(context)) return Future.value();
  if (!appleHand && !eigenesGlas || AppleStil.von(context) == null) {
    return material.showDialog<T>(
        context: context,
        builder: builder,
        barrierDismissible: barrierDismissible,
        useSafeArea: useSafeArea,
        barrierColor: barrierColor);
  }
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push<T>(_OhneBlende<T>(
    context: context,
    builder: builder,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    barrierDismissible: barrierDismissible,
    barrierColor: barrierColor ?? Theme.of(context).dialogTheme.barrierColor ?? Colors.black26,
  ));
}

class _OhneBlende<T> extends DialogRoute<T> {
  _OhneBlende({
    required super.context,
    required super.builder,
    super.themes,
    super.barrierDismissible,
    super.barrierColor,
  }) : super(useSafeArea: false);

  @override
  Duration get transitionDuration => Duration(milliseconds: appleHand ? 300 : 170);
  @override
  Duration get reverseTransitionDuration => Duration(milliseconds: appleHand ? 220 : 130);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      child;
}

/// iPhone: sagt allem darin, dass es auf dem deckenden Grund eines Blatts steht, das an die
/// Raender anschliesst.
class HandGrund extends InheritedWidget {
  const HandGrund({super.key, required super.child});

  static const ecken = BorderRadius.vertical(top: Radius.circular(38));

  @override
  bool updateShouldNotify(HandGrund alt) => false;
}

/// Meldet nach dem Legen, wie hoch [child] ist.
class _Misst extends SingleChildRenderObjectWidget {
  const _Misst({required this.melde, super.child});
  final ValueChanged<double> melde;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMisst(melde);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderMisst).melde = melde;
}

class _RenderMisst extends RenderProxyBox {
  _RenderMisst(this.melde);
  ValueChanged<double> melde;

  @override
  void performLayout() {
    super.performLayout();
    melde(size.height);
  }
}

/// Ein Blatt vom unteren Rand, wie unter iOS 26: es schwebt, ringsum bleibt etwas Luft, und
/// nach unten ziehen schliesst es.
///
/// REICHT ES FAST BIS OBEN, SCHWEBT ES NICHT MEHR: dann schliesst es an die Raender an, und sein
/// Grund deckt, wie bei Apple. [bogen]: von vornherein so, und der Inhalt ist ein `HandBogen`
/// (apple_bogen.dart).
class HandBlatt extends StatefulWidget {
  const HandBlatt(
      {super.key, required this.child, this.auf, this.zu, this.fest = false, this.bogen = false});
  final Widget child;
  final bool bogen;

  /// Laesst sich gerade nicht schliessen: losgelassen federt es zurueck.
  final bool fest;

  /// Wie weit es da ist, und was es schliesst. Ohne: die Route darum.
  final Animation<double>? auf;
  final VoidCallback? zu;

  @override
  State<HandBlatt> createState() => _HandBlattState();
}

class _HandBlattState extends State<HandBlatt> with SingleTickerProviderStateMixin {
  late final AnimationController _zurueck =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
  double _weg = 0, _von = 0;

  @override
  void initState() {
    super.initState();
    _zurueck.addListener(() =>
        setState(() => _weg = _von * (1 - Curves.easeOutCubic.transform(_zurueck.value))));
    widget.auf?.addStatusListener(_wiederDa);
  }

  /// Schloss es sich doch nicht ([_HandUeberlagerState._zu]), kommt es dort wieder herein, wo es
  /// vor dem Ziehen stand.
  void _wiederDa(AnimationStatus s) {
    if (s == AnimationStatus.forward && _weg != 0) setState(() => _weg = 0);
  }

  @override
  void dispose() {
    widget.auf?.removeStatusListener(_wiederDa);
    _zurueck.dispose();
    super.dispose();
  }

  void _los(double schwung) {
    if (!widget.fest && (_weg > 110 || schwung > 700)) {
      if (widget.zu case final zu?) return zu();
      // FRAGT ES ERST NACH ("Eingaben verwerfen?"), bleibt es so lange stehen, wo es war.
      unawaited(Navigator.maybePop(context).then((_) {
        if (mounted && (ModalRoute.of(context)?.isActive ?? false)) _federeZurueck();
      }));
      return;
    }
    _federeZurueck();
  }

  void _federeZurueck() {
    _von = _weg;
    unawaited(_zurueck.forward(from: 0));
  }

  /// Ob es fast bis oben reicht, und womit der Inhalt den Wechsel uebersteht.
  bool _voll = false;
  final _inhalt = GlobalKey();

  void _miss(double hoch, double platz) {
    // Mit Abstand zwischen An und Aus, sonst kippte es an der Grenze hin und her.
    final voll = hoch >= platz * (_voll ? .8 : .85);
    if (voll == _voll) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _voll = voll);
    });
  }

  /// Herein, hinaus, und mit dem Finger.
  Widget _faehrt(Widget blatt, {required double weit}) {
    final auf = widget.auf ?? ModalRoute.of(context)!.animation!;
    return AnimatedBuilder(
      animation: auf,
      builder: (_, kind) => FractionalTranslation(
        translation: Offset(
            0,
            Bewegung.aus(context) && auf.status != AnimationStatus.dismissed
                ? 0
                : weit * (1 - const Cubic(.2, .85, .3, 1).transform(auf.value))),
        child: Transform.translate(offset: Offset(0, _weg), child: kind),
      ),
      child: GestureDetector(
        excludeFromSemantics: true,
        onVerticalDragUpdate: (d) => setState(() => _weg = math.max(0, _weg + d.delta.dy)),
        onVerticalDragEnd: (d) => _los(d.primaryVelocity ?? 0),
        onVerticalDragCancel: () => _los(0),
        child: blatt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = AppleStil.fest(context);
    final mq = MediaQuery.of(context);
    const luft = 8.0;
    final oben = mq.viewPadding.top + luft;
    if (widget.bogen) {
      return Padding(
          padding: EdgeInsets.only(top: oben), child: _faehrt(widget.child, weit: 1));
    }
    final tastatur = mq.viewInsets.bottom > 0;
    // DER INHALT HAELT SELBST ABSTAND vom Balken unten (SafeArea), aber nur so viel, wie
    // das Blatt nicht schon hat.
    final inhalt = MediaQuery(
      data: mq.copyWith(
          padding: EdgeInsets.only(
              bottom: tastatur ? 0 : math.max(0, mq.viewPadding.bottom - (_voll ? 0 : luft))),
          viewInsets: EdgeInsets.zero),
      child: Column(key: _inhalt, mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 36,
            height: 5,
            margin: const EdgeInsets.only(top: 6, bottom: 5),
            decoration: ShapeDecoration(color: f.fuell, shape: const StadiumBorder())),
        Flexible(child: widget.child),
      ]),
    );
    final platz = mq.size.height - oben - mq.viewInsets.bottom;
    final seite = _voll ? 0.0 : luft;
    return GlasBlatt(
      child: Padding(
        padding: EdgeInsets.fromLTRB(math.max(seite, mq.viewPadding.left - 24), oben,
            math.max(seite, mq.viewPadding.right - 24), _voll ? 0 : mq.viewInsets.bottom + luft),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: _faehrt(
              weit: 1.15,
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: _voll ? 640 : 480),
                child: _Misst(
                  melde: (h) => _miss(h - (_voll ? mq.viewInsets.bottom : 0), platz),
                  child: _voll
                      ? HandGrund(
                          child: ClipRSuperellipse(
                            borderRadius: HandGrund.ecken,
                            child: Material(
                              color: f.blattgrund,
                              child: Padding(
                                  padding: EdgeInsets.only(bottom: mq.viewInsets.bottom), child: inhalt),
                            ),
                          ),
                        )
                      : GlasTafel(rundung: 38, blende: false, child: inhalt),
                ),
              )),
        ),
      ),
    );
  }
}

/// iPhone: ein Blatt oder eine Rueckfrage, die keine eigene Seite im Navigator ist, sondern
/// in Home obenauf liegt ([_Bausteine.scrim]). Kommt und geht wie die anderen.
class HandUeberlager extends StatefulWidget {
  const HandUeberlager(
      {super.key,
      required this.child,
      required this.grund,
      this.mitte = false,
      this.bogen = false,
      this.zu});

  final Widget child;
  final Color grund;

  /// In der Mitte statt von unten.
  final bool mitte;

  /// Ueber die ganze Hoehe ([HandBlatt.bogen]).
  final bool bogen;

  /// Was ein Tipp daneben tut. Null: nichts, dann laesst es sich auch nicht wegziehen.
  final VoidCallback? zu;

  @override
  State<HandUeberlager> createState() => _HandUeberlagerState();
}

class _HandUeberlagerState extends State<HandUeberlager> with SingleTickerProviderStateMixin {
  late final AnimationController _auf = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_auf.status != AnimationStatus.dismissed) return;
    Bewegung.aus(context) ? _auf.value = 1 : unawaited(_auf.forward());
  }

  @override
  void dispose() {
    _auf.dispose();
    super.dispose();
  }

  void _zu() {
    final zu = widget.zu;
    if (zu == null || _auf.status == AnimationStatus.reverse) return;
    if (Bewegung.aus(context)) return zu();
    unawaited(_auf.reverse().then((_) {
      if (!mounted) return;
      zu();
      // HAT ES SICH NICHT SCHLIESSEN LASSEN, KOMMT ES WIEDER: sonst laege es unsichtbar ueber
      // allem, und die Meldung darauf saehe niemand.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted) unawaited(_auf.forward());
        })
        ..ensureVisualUpdate();
    }));
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTap: _zu,
          child: FadeTransition(opacity: _auf, child: ColoredBox(color: widget.grund)),
        ),
        if (widget.mitte)
          _Mitte(breite: 400, auf: _auf, child: widget.child)
        else
          HandBlatt(
              auf: _auf, zu: _zu, fest: widget.zu == null, bogen: widget.bogen, child: widget.child),
      ]);
}

/// Zeigt ein Blatt von unten. IN "LIQUID GLASS" STEHT ES AM MAC IN DER MITTE: dort kommt
/// nichts vom unteren Rand. IN JEDEM ANDEREN THEMA HAELT EIN HOHES BLATT ABSTAND ZUR
/// STATUSLEISTE: neben der Dynamic Island nimmt iOS die Beruehrungen fuer sich, und bis
/// 25.12.2026 lag der Griff genau dort. Ein Blatt ueber den ganzen Schirm liess sich dann gar
/// nicht mehr schliessen. [bogen]: auf dem iPhone ueber die ganze Hoehe, [builder] gibt dann
/// einen `HandBogen` zurueck.
Future<T?> zeigeBlatt<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  bool isScrollControlled = false,
  bool useSafeArea = false,
  ShapeBorder? shape,
  bool bogen = false,
}) {
  if (AppleStil.von(context) == null) {
    if (_gehtSchonAuf(context)) return Future.value();
    // MATERIAL HAT SEINE EIGENE FLAECHE UND FORM fuer ein Blatt (m3_stil.dart).
    // "RETRO" EBENSO (retro_stil.dart).
    final m3 = M3Stil.von(context) != null || RetroStil.von(context) != null;
    return showModalBottomSheet<T>(
        context: context,
        backgroundColor: m3 ? null : backgroundColor,
        isScrollControlled: isScrollControlled,
        useSafeArea: useSafeArea || isScrollControlled,
        shape: m3 ? null : shape,
        // Flutters Vorgabe liest die Flaeche daneben als "Gitter" vor.
        barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
        showDragHandle: RetroStil.von(context) != null ? false : null,
        builder: RetroStil.von(context) != null ? (_) => RetroBlatt(builder: builder) : builder);
  }
  return showDialog<T>(
    context: context,
    builder: (ctx) => Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: appleHand
          ? HandBlatt(bogen: bogen, child: Builder(builder: builder))
          : _Mitte(breite: 460, child: Builder(builder: builder)),
    ),
  );
}

/// Ein Kontextmenue auf Glas. [platz] legt es an den Zeiger.
class GlasMenue extends StatelessWidget {
  const GlasMenue(
      {super.key, required this.platz, required this.breite, this.aus, required this.child});

  final SingleChildLayoutDelegate platz;
  final double breite;

  /// Der Knopf oder der Finger, im Fenster gezaehlt: von dort waechst es.
  final Offset? aus;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!appleHand) {
      return GlasBlatt(
        child: CustomSingleChildLayout(
          delegate: platz,
          child: GlasTafel(rundung: 13, menue: true, child: SizedBox(width: breite, child: child)),
        ),
      );
    }
    final auf = ModalRoute.of(context)?.animation;
    Widget tafel = GlasTafel(rundung: 28, menue: true, child: SizedBox(width: breite, child: child));
    if (auf != null && !Bewegung.aus(context)) {
      tafel = WaechstAus(
          punkt: aus,
          weite: Tween(begin: aus == null ? 0.8 : 0.5, end: 1.0)
              .animate(CurvedAnimation(parent: auf, curve: const Cubic(.2, .9, .3, 1.15))),
          child: tafel);
    }
    // Den Abstand zu Uhr und Balken haelt [platz]; der Inhalt nicht noch einmal.
    return GlasBlatt(
      child: MediaQuery.removePadding(
        context: context,
        removeTop: true, removeBottom: true, removeLeft: true, removeRight: true,
        child: CustomSingleChildLayout(delegate: platz, child: tafel),
      ),
    );
  }
}

/// Eine Seite ueber dem ganzen Fenster. In "Liquid Glass" reicht es am Mac bis unter die
/// Titelleiste: dort oben liegen die drei Knoepfe des Fensters, und einen Klick nimmt
/// sich der Mac. Alles Bedienbare beginnt darunter.
class UnterDemTitel extends StatelessWidget {
  const UnterDemTitel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Am Rechner ohne Apple steht die Titelleiste des Systems darueber.
    if (appleHand || eigenesGlas || AppleStil.von(context) == null) return child;
    final mq = MediaQuery.of(context);
    return MediaQuery(data: mq.copyWith(padding: mq.padding.copyWith(top: 52)), child: child);
  }
}

/// Der Name eines Eingabefelds: ueberall die Beschriftung, die beim Schreiben nach oben
/// rutscht. IN "LIQUID GLASS" EIN PLATZHALTER, am Mac schwebt keine; die Vorlesefunktion
/// bekommt den Namen von [mitFeldnamen].
InputDecoration feldName(BuildContext context, String name, TextStyle stil,
        {String? hintText, String? counterText, String? errorText}) =>
    AppleStil.von(context) == null
        ? InputDecoration(
            labelText: name,
            labelStyle: stil,
            hintText: hintText,
            counterText: counterText,
            errorText: errorText)
        : InputDecoration(
            // Neben der Schreibmarke, nicht darunter.
            hint: ExcludeSemantics(
                child: Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: stil))),
            counterText: counterText,
            errorText: errorText);

/// [feld] mit seinem Namen fuer die Vorlesefunktion, wo ihn [feldName] nur als
/// Platzhalter zeigt: der ist mit dem ersten Buchstaben weg.
Widget mitFeldnamen(BuildContext context, String name, Widget feld) =>
    AppleStil.von(context) == null
        ? feld
        : MergeSemantics(child: Semantics(label: name, child: feld));
