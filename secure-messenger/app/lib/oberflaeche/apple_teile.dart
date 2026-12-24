// apple_teile.dart — das Thema "Liquid Glass": Knopf, Druck und Fokusring, dazu
// Rueckfragen, Blaetter und Menues auf Glas.
//
// EINE EIGENE DATEI und kein Teil von Home: Geraeteseite, Wallet und Einladungsblatt
// fragen auch nach, und sie sollen es genauso tun.
//
// [Rueckfrage], [Tafel], [Auswahl] und [zeigeBlatt] nehmen dieselben Angaben wie
// [AlertDialog], [Dialog], [SimpleDialog] und [showModalBottomSheet]. In jedem anderen
// Thema SIND sie genau das.

import 'package:flutter/material.dart';

import '../bewegung.dart';
import 'apple_stil.dart';
import 'apple_zeichen.dart';
import 'glas_ebene.dart';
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
      this.autofokus = false});

  final VoidCallback? onTap;
  final GestureTapUpCallback? onSecondaryTapUp;
  final VoidCallback? onLongPress;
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
        onLongPress: widget.onLongPress,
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
/// [klein]: 28 Punkt hoch statt 36.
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
        onTap: onTap,
        autofokus: autofokus,
        bau: (ueber, druck, fokus) => ExcludeSemantics(
          child: AppleRing(
            an: fokus,
            farbe: f.akzent,
            child: Container(
              constraints: BoxConstraints(minHeight: hoehe ?? (klein ? 28 : 36)),
              width: breit ? double.infinity : null,
              alignment: breit ? Alignment.center : null,
              padding: EdgeInsets.symmetric(horizontal: klein ? 13 : 18, vertical: klein ? 5 : 8),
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

  /// Ob [context] in einem Blatt oder Dialog auf Glas steht.
  static bool umgibt(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_GlasHier>() != null;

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

class _GlasHier extends InheritedWidget {
  const _GlasHier({required this.formen, required super.child});

  final GlasFormen formen;

  @override
  bool updateShouldNotify(_GlasHier alt) => alt.formen != formen;
}

/// Eine Tafel aus Glas in einem [GlasBlatt], mit Flutters Boden fuer Felder und Listen.
class GlasTafel extends StatelessWidget {
  const GlasTafel({super.key, required this.child, this.rundung = 26, this.menue = false});

  final Widget child;
  final double rundung;

  /// Ein Menue: klein, und deshalb dichter ([AppleFarben.schleierMenue]).
  final bool menue;

  @override
  Widget build(BuildContext context) {
    final f = AppleStil.fest(context);
    return GlasForm(
      formen: context.dependOnInheritedWidgetOfExactType<_GlasHier>()!.formen,
      rundung: rundung,
      schleier: menue ? f.schleierMenue : f.schleierTafel,
      deckend: f.deckend ? f.tafel : null,
      linie: f.linie,
      child: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(rundung),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

/// [child] in der Mitte auf Glas, hoechstens [breite] breit, mit der kleinen Bewegung,
/// mit der bei Apple ein Fenster aufgeht.
class _Mitte extends StatelessWidget {
  const _Mitte({required this.child, required this.breite});

  final Widget child;
  final double breite;

  @override
  Widget build(BuildContext context) {
    final auf = ModalRoute.of(context)?.animation;
    Widget tafel = GlasTafel(child: child);
    if (auf != null && !Bewegung.aus(context)) {
      tafel = ScaleTransition(
          scale: Tween(begin: 0.95, end: 1.0)
              .animate(CurvedAnimation(parent: auf, curve: Curves.easeOutCubic)),
          child: tafel);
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
  });

  final Widget? title, content;
  final List<Widget>? actions;
  final Color? backgroundColor;
  final bool scrollable, warnend;
  final EdgeInsets? insetPadding;
  final ShapeBorder? shape;

  @override
  Widget build(BuildContext context) {
    final f = AppleStil.von(context);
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
    final nebeneinander =
        knoepfe.length == 2 && namen.every((n) => n != null && n.characters.length <= 14);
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
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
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
      ? Dialog(backgroundColor: backgroundColor, insetPadding: insetPadding, child: child)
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
      return SimpleDialog(title: title, backgroundColor: backgroundColor, children: children);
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

/// Zeigt ein Blatt von unten. IN "LIQUID GLASS" STEHT ES IN DER MITTE: am Mac kommt
/// nichts vom unteren Rand.
Future<T?> zeigeBlatt<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  bool isScrollControlled = false,
  bool useSafeArea = false,
  ShapeBorder? shape,
}) {
  if (AppleStil.von(context) == null) {
    return showModalBottomSheet<T>(
        context: context,
        backgroundColor: backgroundColor,
        isScrollControlled: isScrollControlled,
        useSafeArea: useSafeArea,
        shape: shape,
        builder: builder);
  }
  return showDialog<T>(
    context: context,
    builder: (ctx) => Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: _Mitte(breite: 460, child: Builder(builder: builder)),
    ),
  );
}

/// Ein Kontextmenue auf Glas. [platz] legt es an den Zeiger.
class GlasMenue extends StatelessWidget {
  const GlasMenue({super.key, required this.platz, required this.breite, required this.child});

  final SingleChildLayoutDelegate platz;
  final double breite;
  final Widget child;

  @override
  Widget build(BuildContext context) => GlasBlatt(
        child: CustomSingleChildLayout(
          delegate: platz,
          child: GlasTafel(rundung: 13, menue: true, child: SizedBox(width: breite, child: child)),
        ),
      );
}

/// Eine Seite ueber dem ganzen Fenster. In "Liquid Glass" reicht es bis unter die
/// Titelleiste: dort oben liegen die drei Knoepfe des Fensters, und einen Klick nimmt
/// sich der Mac. Alles Bedienbare beginnt darunter.
class UnterDemTitel extends StatelessWidget {
  const UnterDemTitel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (AppleStil.von(context) == null) return child;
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
