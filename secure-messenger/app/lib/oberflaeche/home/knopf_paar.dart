// knopf_paar.dart — zwei Knoepfe nebeneinander, bei grosser Schrift
// untereinander; und kleine Knoepfe, die man trotzdem trifft.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

extension _KnopfPaar on _HomeState {
  /// Ob die Schrift so gross ist, dass zwei Knoepfe nicht mehr nebeneinander
  /// passen. An der SCHRIFT gemessen und nicht an der Breite: ein
  /// LayoutBuilder vertraegt sich nicht mit IntrinsicHeight, und am Rechner
  /// ist die Spalte auch nicht breiter.
  bool get _grosseSchrift => MediaQuery.textScalerOf(context).scale(10) >= 13;

  /// Zwei gleich breite Knoepfe.
  ///
  /// Bei doppelter Schrift standen sonst "EINSPIELE / N" und "LOESCHE / N" da:
  /// die halbe Breite reicht fuer das Wort nicht (Nachttest t12-6).
  Widget _knopfPaar(Widget links, Widget rechts) => _m3 != null && links is M3Knopf && !links.breit ||
          _retro != null && links is RetroKnopf && !links.breit
      // GOOGLES KNOEPFE sind so breit wie ihr Wort und stehen links; bei grosser Schrift bricht die
      // Reihe von selbst um.
      ? Wrap(spacing: 8, children: [links, rechts])
      : _grosseSchrift
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [links, const SizedBox(height: Masse.nah), rechts])
      : Row(children: [
          Expanded(child: links),
          const SizedBox(width: Masse.nah),
          Expanded(child: rechts),
        ]);

  /// Name und Wert in einer Zeile ([kvRow]), bei grosser Schrift der Wert
  /// darunter: daneben brach "Protokoll" mitten im Wort um.
  Widget _wertZeile(String name, String wert) => _grosseSchrift
      ? Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
            container: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: mono(size: 12, color: p.muted)),
              Text(wert, style: TextStyle(fontSize: _pt(12), color: p.ink)),
            ]),
          ),
        )
      : kvRow(name, wert);

  /// Ein kleiner Knopf in einer Reihe, die umbricht (Wrap): sichtbar wie
  /// immer, treffbar auf [Masse.antippMass].
  ///
  /// NICHT [Masse.trefferflaeche]: die nimmt sich in einem Wrap die ganze
  /// Zeile. Den Abstand nach oben und unten bringt die Flaeche mit, der Wrap
  /// braucht keinen eigenen mehr.
  Widget _tippflaeche(
          {Key? key, required VoidCallback onTap, required Widget child}) =>
      GestureDetector(
        key: key,
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
              minWidth: Masse.antippMass, minHeight: Masse.antippMass),
          child: Align(widthFactor: 1, heightFactor: 1, child: child),
        ),
      );

  /// Etwas Kleines zum Antippen, das am Rechner auch die Tastatur erreicht.
  Widget _druckbar(
          {Key? key, required VoidCallback tun, required Widget Function(bool fokus) bau}) =>
      _Bedienbar(
        imFenster: _imFenster,
        onTap: tun,
        bau: (_, fokus) => GestureDetector(key: key, onTap: tun, child: bau(fokus)),
      );

  /// Eine Zeile zum Antippen in der Chatliste ("+ Neue Gruppe"). So hoch wie
  /// das Antippmass; bis 22.12.2026 waren es 29 bis 37 Punkte.
  Widget _listenZeile(Widget inhalt, VoidCallback onTap, {Key? key}) => _alsKnopf(InkWell(
        key: key,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Masse.antippMass),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Masse.rand),
            child: Align(
                alignment: Alignment.centerLeft, heightFactor: 1, child: inhalt),
          ),
        ),
      ));

  /// Was sich antippen laesst und seinen Text schon mitbringt: ein [InkWell] allein ist fuer
  /// VoiceOver und TalkBack nur Text (AP-044).
  Widget _alsKnopf(Widget zeile) => Semantics(container: true, button: true, child: zeile);
}

/// Rollt [child] ins Bild, sobald es erscheint. Fuer eine Meldung, die in einem
/// rollenden Text aufgeht und bei grosser Schrift sonst niemand saehe.
class _RolltInsBild extends StatefulWidget {
  const _RolltInsBild({super.key, required this.child});

  final Widget child;

  @override
  State<_RolltInsBild> createState() => _RolltInsBildState();
}

class _RolltInsBildState extends State<_RolltInsBild> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(context,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Merkt sich, wie weit etwas gerollt war, und faengt dort wieder an.
///
/// Fuer die Einstellungen: "Verbindung pruefen" steht weit unten, und nach dem
/// Zurueck stand man wieder ganz oben — 8 bis 22 Bildschirme entfernt
/// (Nachttest t12-11).
class _MerktStelle extends StatefulWidget {
  const _MerktStelle(
      {super.key, required this.stelle, required this.merke, required this.child, this.padding});

  final double stelle;
  final void Function(double) merke;
  final EdgeInsets? padding;
  final Widget child;

  @override
  State<_MerktStelle> createState() => _MerktStelleState();
}

class _MerktStelleState extends State<_MerktStelle> {
  late final _lauf = ScrollController(initialScrollOffset: widget.stelle);

  @override
  void initState() {
    super.initState();
    _lauf.addListener(() => widget.merke(_lauf.offset));
  }

  @override
  void dispose() {
    _lauf.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
      controller: _lauf, padding: widget.padding, child: widget.child);
}
