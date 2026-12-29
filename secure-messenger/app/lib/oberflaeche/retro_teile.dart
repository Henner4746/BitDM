// retro_teile.dart: die Teile des Themas "Retro". Knoepfe, die sich eindruecken, Kaestchen,
// Karteikarten, Gruppenrahmen, Fenster mit Titelleiste, Balken und Rollbalken.
//
// NICHTS BEWEGT SICH VON ALLEIN, und unter der Maus aendert sich nur der Zeiger. Ein Knopf drueckt
// sich ein, solange der Finger daraufliegt, und einen Augenblick danach.

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';

import '../masse.dart';
import 'retro_stil.dart';
import 'retro_zeichen.dart';

/// Etwas zum Druecken: Finger, Maus und Tastatur. [bau] zeichnet es, gedrueckt oder nicht, und mit
/// [fokus], wenn die Tastatur gerade hier steht.
///
/// Sagt der Vorlesefunktion nur, dass man es antippen kann. Rolle und Namen setzt der Rufer.
class RetroTaste extends StatefulWidget {
  const RetroTaste({
    super.key,
    required this.bau,
    this.onTap,
    this.onLongPress,
    this.onSecondaryTap,
    this.onSecondaryTapUp,
    this.mindestens = Masse.antippMass,
    this.imTabweg = true,
  });

  final VoidCallback? onTap, onLongPress, onSecondaryTap;
  final void Function(TapUpDetails)? onSecondaryTapUp;
  final Widget Function(bool druck, bool fokus) bau;

  /// So gross ist die Flaeche zum Treffen mindestens, auch wenn das Bild kleiner ist.
  final double mindestens;

  /// Falsch: nur mit Finger und Maus, weil es mit der Tastatur schon einen Weg gibt.
  final bool imTabweg;

  @override
  State<RetroTaste> createState() => _RetroTasteState();
}

class _RetroTasteState extends State<RetroTaste> with SingleTickerProviderStateMixin {
  bool _haelt = false, _fokus = false;

  /// EIN SCHNELLER TIPP IST KUERZER ALS EIN BILD: ohne das hier saehe man nie, dass sich etwas
  /// eingedrueckt hat.
  late final AnimationController _nach;

  // HIER UND NICHT AM FELD: ein gesperrter Knopf fragt sie nie, und dann entstuende sie erst beim
  // Wegraeumen.
  @override
  void initState() {
    super.initState();
    _nach = AnimationController(vsync: this, duration: const Duration(milliseconds: 90))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) setState(() {});
      });
  }

  @override
  void dispose() {
    _nach.dispose();
    super.dispose();
  }

  void _setze(bool an) {
    if (_haelt == an) return;
    setState(() => _haelt = an);
  }

  void _los() {
    setState(() => _haelt = false);
    _nach.forward(from: 0);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final an = widget.onTap != null;
    Object? tun(Intent _) {
      _los();
      return null;
    }

    return FocusableActionDetector(
      enabled: an,
      descendantsAreFocusable: true,
      focusNode: null,
      mouseCursor: an ? SystemMouseCursors.click : MouseCursor.defer,
      onShowFocusHighlight: (v) => setState(() => _fokus = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: tun),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: tun),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: an ? (_) => _setze(true) : null,
        onTapCancel: an ? () => _setze(false) : null,
        onTap: an ? _los : null,
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                _setze(false);
                widget.onLongPress!();
              },
        onSecondaryTap: widget.onSecondaryTap,
        onSecondaryTapUp: widget.onSecondaryTapUp,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: widget.mindestens, minHeight: widget.mindestens),
          child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: widget.bau(an && (_haelt || _nach.isAnimating), _fokus && an)),
        ),
      ),
    );
  }
}

/// Der gepunktete Rahmen um das, worauf die Tastatur gerade steht.
class RetroFokus extends StatelessWidget {
  const RetroFokus({super.key, required this.an, this.innen = 4, this.farbe, required this.child});

  final bool an;
  final double innen;
  final Color? farbe;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
      foregroundPainter: an ? _Punktrahmen(farbe ?? RetroStil.fest(context).tinte, innen) : null,
      child: child);
}

class _Punktrahmen extends CustomPainter {
  const _Punktrahmen(this.farbe, this.innen);
  final Color farbe;
  final double innen;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(innen);
    if (r.width < 4 || r.height < 4) return;
    final pinsel = Paint()..color = farbe..isAntiAlias = false;
    // ZWEI PUNKTE DICK: einer ist auf einem dichten Schirm nicht zu sehen.
    const d = 2.0, schritt = 4.0;
    for (var x = r.left; x < r.right - d; x += schritt) {
      canvas
        ..drawRect(Rect.fromLTWH(x, r.top, d, d), pinsel)
        ..drawRect(Rect.fromLTWH(x, r.bottom - d, d, d), pinsel);
    }
    for (var y = r.top; y < r.bottom - d; y += schritt) {
      canvas
        ..drawRect(Rect.fromLTWH(r.left, y, d, d), pinsel)
        ..drawRect(Rect.fromLTWH(r.right - d, y, d, d), pinsel);
    }
  }

  @override
  bool shouldRepaint(_Punktrahmen alt) => alt.farbe != farbe || alt.innen != innen;
}

/// Sagt dem Pfeil am Ende einer Zeile, dass sie gerade gedrueckt wird.
class RetroGedrueckt extends InheritedWidget {
  const RetroGedrueckt({super.key, required this.an, required super.child});
  final bool an;

  static bool von(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RetroGedrueckt>()?.an ?? false;

  @override
  bool updateShouldNotify(RetroGedrueckt alt) => alt.an != an;
}

/// Was in einem Knopf steht, rutscht mit, wenn er sich eindrueckt.
Widget _rutsch(bool druck, Widget kind) =>
    Padding(padding: druck ? const EdgeInsets.only(left: 2, top: 2) : const EdgeInsets.only(right: 2, bottom: 2), child: kind);

/// Der Knopf.
class RetroKnopf extends StatelessWidget {
  const RetroKnopf(this.text, this.onTap,
      {super.key, this.haupt = false, this.klein = false, this.breit = false, this.warnend = false, this.zeichen, this.ansage});

  final String text;
  final VoidCallback? onTap;

  /// Der eine, auf den es ankommt: mit dunklem Umriss und fetter Schrift.
  final bool haupt;
  final bool klein, breit, warnend;
  final String? zeichen, ansage;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    final farbe = warnend ? f.warn : f.tinte;
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: ansage ?? text,
      child: RetroTaste(
        onTap: onTap,
        bau: (druck, fokus) => ExcludeSemantics(
          child: RetroFokus(
            an: fokus,
            innen: 5,
            child: Container(
              // SO BREIT, WIE PLATZ IST, und ohne Grenze (in einer Reihe) so breit wie das Wort.
              alignment: breit ? Alignment.center : null,
              constraints: BoxConstraints(minHeight: klein ? 36 : 48, minWidth: klein ? 48 : 72),
              padding: EdgeInsets.symmetric(horizontal: klein ? 12 : 16, vertical: klein ? 5 : 8),
              decoration: RetroKasten(
                  f, druck ? RetroArt.versenkt : haupt && onTap != null ? RetroArt.haupt : RetroArt.erhaben,
                  color: f.flaeche),
              child: _rutsch(
                druck,
                Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (zeichen case final z?) ...[
                      Opacity(opacity: onTap == null ? .4 : 1, child: RetroZeichen(z, groesse: 20)),
                      const SizedBox(width: 10),
                    ],
                    Flexible(
                      child: _Beschriftung(text,
                          an: onTap != null,
                          stil: RetroSchrift.genau(klein ? 14 : 15.5, fett: haupt, farbe: farbe, hoehe: 1.25)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Die Schrift auf einem Knopf. GESPERRT IST SIE EINGERITZT: grau mit einem hellen Schatten.
class _Beschriftung extends StatelessWidget {
  const _Beschriftung(this.text, {required this.stil, required this.an});
  final String text;
  final TextStyle stil;
  final bool an;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    return Text(text,
        textAlign: TextAlign.center,
        style: an
            ? stil
            : stil.copyWith(
                color: f.dunkel ? f.blass.withValues(alpha: .7) : const Color(0xFF77726A),
                shadows: f.dunkel ? null : [Shadow(color: f.licht, offset: const Offset(1, 1))]));
  }
}

/// Ein Knopf, auf dem nur ein Zeichen steht. Zu sehen sind [groesse] Punkte, zu treffen 48.
class RetroBildknopf extends StatelessWidget {
  const RetroBildknopf(this.zeichen, this.name, this.onTap,
      {super.key,
      this.groesse = 34,
      this.kasten = 48,
      this.wort,
      this.an = false,
      this.imTabweg = true});

  final String zeichen, name;
  final VoidCallback? onTap;
  final double groesse, kasten;

  /// Steht neben dem Zeichen, etwa die Frist.
  final String? wort;

  /// Bleibt eingedrueckt.
  final bool an;
  final bool imTabweg;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    final taste = RetroTaste(
      onTap: onTap,
      mindestens: kasten,
      bau: (druck, fokus) => ExcludeSemantics(
        child: RetroFokus(
          an: fokus,
          innen: 3,
          child: Container(
            height: groesse,
            constraints: BoxConstraints(minWidth: groesse),
            padding: EdgeInsets.symmetric(horizontal: wort == null ? 0 : 7),
            alignment: wort == null ? Alignment.center : null,
            width: wort == null ? groesse : null,
            decoration: RetroKasten(f, druck || an ? RetroArt.versenkt : RetroArt.erhaben, color: f.flaeche),
            child: _rutsch(
              druck,
              Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                RetroZeichen(zeichen, groesse: groesse >= 44 ? 24 : 16),
                if (wort case final w?) ...[
                  const SizedBox(width: 5),
                  MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.3,
                      child: Text(w, style: RetroSchrift.genau(13, fett: true, farbe: f.tinte, hoehe: 1.1))),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
    return Semantics(
        container: true,
        button: true,
        enabled: onTap != null,
        label: name,
        child: imTabweg ? taste : ExcludeFocus(child: taste));
  }
}

/// Kaestchen mit Haken, oder mit [rund] der Punkt einer Auswahl. NUR DAS BILD: antippen laesst sich
/// die ganze Zeile.
class RetroKaestchen extends StatelessWidget {
  const RetroKaestchen({super.key, required this.an, this.rund = false, this.groesse = 20});
  final bool an, rund;
  final double groesse;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    return ExcludeSemantics(
      child: rund
          ? CustomPaint(size: Size.square(groesse), painter: _Rundfeld(f, an))
          : Container(
              width: groesse,
              height: groesse,
              alignment: Alignment.center,
              decoration: RetroKasten(f, RetroArt.versenkt, color: f.feld),
              child: an ? RetroZeichen('checkmark', groesse: groesse * .8, farbe: f.tinte) : null),
    );
  }
}

class _Rundfeld extends CustomPainter {
  const _Rundfeld(this.f, this.an);
  final RetroFarben f;
  final bool an;

  @override
  void paint(Canvas canvas, Size size) {
    final m = size.center(Offset.zero), r = size.width / 2;
    final strich = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5;
    canvas.drawCircle(m, r - 1, Paint()..color = f.feld);
    // Oben links dunkel, unten rechts hell, wie jede eingedrueckte Kante.
    const ab = 3 * 3.14159265 / 4, halb = 3.14159265;
    canvas
      ..drawArc(Rect.fromCircle(center: m, radius: r - .8), ab, halb, false, strich..color = f.schatten)
      ..drawArc(Rect.fromCircle(center: m, radius: r - .8), ab + halb, halb, false, strich..color = f.licht)
      ..drawArc(Rect.fromCircle(center: m, radius: r - 2.2), ab, halb, false, strich..color = f.kante)
      ..drawArc(Rect.fromCircle(center: m, radius: r - 2.2), ab + halb, halb, false, strich..color = f.schatten);
    if (an) canvas.drawCircle(m, r * .38, Paint()..color = f.tinte);
  }

  @override
  bool shouldRepaint(_Rundfeld alt) => alt.an != an || alt.f != f;
}

/// Ein Dreieck am Ende einer Zeile, die weiterfuehrt: ein kleiner Knopf, der sich mit ihr
/// eindrueckt.
class RetroWeiter extends StatelessWidget {
  const RetroWeiter({super.key});

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context), druck = RetroGedrueckt.von(context);
    final ltr = Directionality.of(context) == TextDirection.ltr;
    return ExcludeSemantics(
      child: Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: RetroKasten(f, druck ? RetroArt.versenkt : RetroArt.erhaben, color: f.flaeche),
        child: _rutsch(druck, RetroZeichen(ltr ? 'chevron.right' : 'chevron.left')),
      ),
    );
  }
}

/// Eine eingeritzte Linie.
class RetroRille extends StatelessWidget {
  const RetroRille({super.key, this.rand = EdgeInsets.zero});
  final EdgeInsets rand;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    return Padding(
      padding: rand,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(height: 1, color: f.schatten),
        Container(height: 1, color: f.licht),
      ]),
    );
  }
}

/// Der Gruppenrahmen. Die Beschriftung steht auf der Linie und unterbricht sie.
class RetroGruppe extends StatelessWidget {
  const RetroGruppe({super.key, this.titel, this.ansage, required this.child});

  final String? titel, ansage;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    final hoch = titel == null ? 0.0 : MediaQuery.textScalerOf(context).scale(14) * 1.25;
    return Stack(children: [
      Positioned.fill(
          top: hoch / 2,
          child: DecoratedBox(decoration: RetroKasten(f, RetroArt.rille))),
      Padding(padding: EdgeInsets.fromLTRB(4, hoch == 0 ? 4 : hoch + 2, 4, 4), child: child),
      if (titel case final s?)
        Positioned(
          left: 10,
          right: 10,
          top: 0,
          height: hoch,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: ColoredBox(
              color: f.flaeche,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Semantics(
                  container: true,
                  header: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(s,
                        semanticsLabel: ansage,
                        maxLines: 1,
                        style: RetroSchrift.genau(14, fett: true, farbe: f.tinte, hoehe: 1.25)),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// Karteikarten in einer Reihe, darunter gehoert eine Tafel ([maleRetroTafel]).
class RetroReiterreihe extends StatelessWidget {
  const RetroReiterreihe({super.key, required this.reiter, this.hinten});

  final List<RetroReiter> reiter;

  /// Was rechts daneben Platz hat.
  final Widget? hinten;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    return DecoratedBox(
      // DIE OBERE KANTE DER TAFEL laeuft durch; die gewaehlte Karte deckt sie zu.
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: f.licht))),
      child: IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(width: 3),
        for (final r in reiter) Flexible(flex: r.zeichen != null ? 8 : r.name.length + 4, child: r),
        if (hinten case final h?) Expanded(flex: 60, child: h),
      ])),
    );
  }
}

class RetroReiter extends StatelessWidget {
  const RetroReiter(this.name, {super.key, required this.an, required this.onTap, this.ansage, this.zeichen, this.wert});

  final String name;
  final bool an;
  final VoidCallback onTap;
  final String? ansage, zeichen, wert;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    return Semantics(
      container: true,
      button: true,
      enabled: true,
      selected: an,
      value: wert,
      label: ansage ?? name,
      child: RetroTaste(
        onTap: onTap,
        bau: (druck, fokus) => ExcludeSemantics(
          child: RetroFokus(
            an: fokus,
            innen: 6,
            child: CustomPaint(
              painter: _Karteikarte(f, an),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(11, an ? 6 : 10, 11, 6),
                  child: Center(
                    widthFactor: 1,
                    // Der Stern ist ein Bild, sonst steht hier ein Wort. NOTFALLS KLEINER, nie
                    // abgeschnitten.
                    child: zeichen != null
                        ? RetroZeichen(zeichen!, groesse: 16)
                        : MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.4,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(name,
                                  maxLines: 1,
                                  style: RetroSchrift.genau(14, fett: an, farbe: f.tinte, hoehe: 1.2)),
                            )),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Karteikarte extends CustomPainter {
  const _Karteikarte(this.f, this.an);
  final RetroFarben f;
  final bool an;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..isAntiAlias = false;
    // DIE GEWAEHLTE STEHT HOEHER und hat unten keine Linie: sie gehoert zur Tafel darunter.
    final o = an ? 4.0 : 8.0, b = size.width, h = size.height;
    canvas
      ..drawRect(Rect.fromLTRB(2, o, b - 2, h), p..color = an ? f.flaeche : Color.lerp(f.flaeche, f.schatten, .18)!)
      ..drawRect(Rect.fromLTRB(2, o, b - 2, o + 1), p..color = f.licht)
      ..drawRect(Rect.fromLTRB(1, o + 1, 2, o + 2), p)
      ..drawRect(Rect.fromLTRB(0, o + 2, 1, h), p)
      ..drawRect(Rect.fromLTRB(1, o + 2, 2, h), p..color = f.flaecheHell)
      ..drawRect(Rect.fromLTRB(b - 2, o + 2, b - 1, h), p..color = f.schatten)
      ..drawRect(Rect.fromLTRB(b - 2, o + 1, b - 1, o + 2), p..color = f.kante)
      ..drawRect(Rect.fromLTRB(b - 1, o + 2, b, h), p);
    if (!an) canvas.drawRect(Rect.fromLTRB(0, h - 1, b, h), p..color = f.licht);
  }

  @override
  bool shouldRepaint(_Karteikarte alt) => alt.an != an || alt.f != f;
}

/// Die Flaeche unter den Karteikarten. Ihre obere Kante zeichnen die Karten selbst.
void maleRetroTafel(Canvas canvas, Size size, RetroFarben f) {
  final p = Paint()..isAntiAlias = false;
  final b = size.width, h = size.height;
  canvas
    ..drawRect(Offset.zero & size, p..color = f.flaeche)
    ..drawRect(Rect.fromLTRB(0, 0, 1, h), p..color = f.licht)
    ..drawRect(Rect.fromLTRB(1, h - 2, b - 1, h - 1), p..color = f.schatten)
    ..drawRect(Rect.fromLTRB(b - 2, 0, b - 1, h - 1), p)
    ..drawRect(Rect.fromLTRB(0, h - 1, b, h), p..color = f.kante)
    ..drawRect(Rect.fromLTRB(b - 1, 0, b, h), p);
}

/// Die Titelleiste. [links] und [rechts] sind ihre kleinen Knoepfe.
class RetroTitelleiste extends StatelessWidget {
  const RetroTitelleiste(
      {super.key,
      required this.titel,
      this.ansage,
      this.zeichen,
      this.links,
      this.rechts = const [],
      this.aktiv = true,
      this.hoehe = 48,
      this.zeilen = 1,
      this.mitte});

  final String titel;

  /// Was vorgelesen wird, wenn der Titel in Grossbuchstaben dasteht.
  final String? ansage;
  final String? zeichen;
  final Widget? links;
  final List<Widget> rechts;

  /// Falsch: das Fenster daneben ist dran.
  final bool aktiv;
  final double hoehe;

  /// So viele Zeilen darf der Titel brauchen. Nur Rueckfragen brauchen mehr als eine.
  final int zeilen;

  /// Statt des Titels.
  final Widget? mitte;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    final text = Semantics(
      container: true,
      header: true,
      child: Text(titel,
          semanticsLabel: ansage,
          maxLines: zeilen,
          overflow: TextOverflow.ellipsis,
          style: RetroSchrift.genau(15.5, fett: true, farbe: f.aufTitel, hoehe: 1.25)),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
          color: aktiv ? null : f.titelStill,
          gradient: aktiv ? LinearGradient(colors: [f.titelA, f.titelB]) : null),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: hoehe),
        child: Row(children: [
          if (links case final l?) l else const SizedBox(width: 10),
          if (zeichen case final z?) ...[RetroZeichen(z, groesse: 24), const SizedBox(width: 9)],
          Expanded(
            child: mitte ??
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: zeilen > 1
                      ? text
                      // In der Leiste waechst die Schrift nur begrenzt mit, sonst passt neben die
                      // Knoepfe kein Wort mehr.
                      : MediaQuery.withClampedTextScaling(maxScaleFactor: 1.5, child: text),
                ),
          ),
          ...rechts,
          if (rechts.isEmpty) const SizedBox(width: 8),
        ]),
      ),
    );
  }
}

/// Ein Fenster: erhabener Rahmen, Titelleiste, Inhalt.
class RetroFenster extends StatelessWidget {
  const RetroFenster({super.key, this.leiste, required this.child, this.fuellt = true});

  final Widget? leiste;
  final Widget child;

  /// Falsch: nur so hoch wie der Inhalt.
  final bool fuellt;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    return DecoratedBox(
      decoration: RetroKasten(f, RetroArt.erhaben, color: f.flaeche),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Column(
            mainAxisSize: fuellt ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?leiste,
              if (fuellt) Expanded(child: child) else Flexible(child: child),
            ]),
      ),
    );
  }
}

/// Der Fortschrittsbalken aus Kloetzchen.
class RetroBalken extends StatelessWidget {
  const RetroBalken(this.anteil, {super.key, this.hoehe = 18});
  final double anteil, hoehe;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    return Container(
      width: double.infinity,
      height: hoehe,
      decoration: RetroKasten(f, RetroArt.fach, color: f.feld),
      child: CustomPaint(painter: _Kloetze(anteil.clamp(0, 1), f.dunkel ? f.titelB : f.titelA)),
    );
  }
}

class _Kloetze extends CustomPainter {
  const _Kloetze(this.anteil, this.farbe);
  final double anteil;
  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(3);
    final breit = r.height * .7, schritt = breit + 2;
    final ende = r.left + r.width * anteil;
    final pinsel = Paint()..color = farbe..isAntiAlias = false;
    for (var x = r.left; x < ende; x += schritt) {
      canvas.drawRect(Rect.fromLTRB(x, r.top, (x + breit).clamp(x, r.right), r.bottom), pinsel);
    }
  }

  @override
  bool shouldRepaint(_Kloetze alt) => alt.anteil != anteil || alt.farbe != farbe;
}

/// Eine Zeile in einem Menue.
class RetroMenueZeile extends StatelessWidget {
  const RetroMenueZeile(this.text, this.onTap, {super.key, this.zeichen, this.warnend = false, this.grund});

  final String text;
  final VoidCallback? onTap;
  final String? zeichen, grund;
  final bool warnend;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      child: RetroTaste(
        onTap: onTap,
        bau: (druck, fokus) {
          final an = druck || fokus;
          final farbe = an ? f.aufWahl : onTap == null ? f.blass : warnend ? f.warn : f.tinte;
          return RetroFokus(
            an: fokus,
            innen: 2,
            farbe: f.aufWahl,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              color: an ? f.wahl : null,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(children: [
                SizedBox(
                    width: 24,
                    child: zeichen == null
                        ? null
                        : Opacity(
                            opacity: onTap == null ? .45 : 1,
                            child: Center(child: RetroZeichen(zeichen!, groesse: 20)))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(text, style: RetroSchrift.genau(15.5, farbe: farbe, hoehe: 1.3)),
                    if (grund case final g?)
                      Text(g, style: RetroSchrift.genau(13, farbe: an ? f.aufWahl : f.blass, hoehe: 1.3)),
                  ]),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// Eine Rueckfrage: ein kleines Fenster mit der Frage in der Titelleiste.
class RetroRueckfrage extends StatelessWidget {
  const RetroRueckfrage(
      {super.key,
      this.title,
      this.content,
      this.actions,
      this.scrollable = false,
      this.insetPadding,
      this.warnend = false});

  final Widget? title, content;
  final List<Widget>? actions;
  final bool scrollable, warnend;
  final EdgeInsets? insetPadding;

  static bool _reinerText(Widget? w) => switch (w) {
        Text() => true,
        SingleChildScrollView(child: final k?) => _reinerText(k),
        _ => false,
      };

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    final nurText = _reinerText(content);
    final knoepfe = [...?actions];
    // DER LETZTE IST DER, AUF DEN ES ANKOMMT. Nimmt er etwas weg, ist er rot statt umrandet.
    if (knoepfe.length > 1) {
      final grund = Theme.of(context).textButtonTheme.style!;
      knoepfe.last = TextButtonTheme(
        data: TextButtonThemeData(
          style: warnend
              ? grund.copyWith(foregroundColor: WidgetStateProperty.resolveWith((z) =>
                  z.contains(WidgetState.disabled) ? f.blass.withValues(alpha: .6) : f.warn))
              : grund.copyWith(
                  shape: WidgetStateProperty.resolveWith((z) => RetroForm(
                      f,
                      z.contains(WidgetState.pressed)
                          ? RetroArt.versenkt
                          : z.contains(WidgetState.disabled)
                              ? RetroArt.erhaben
                              : RetroArt.haupt))),
        ),
        child: knoepfe.last,
      );
    }
    final titel = switch (title) { Text(data: final s?) => s, _ => null };
    return AlertDialog(
      insetPadding: insetPadding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      titlePadding: const EdgeInsets.all(3),
      title: title == null
          ? null
          : titel != null
              ? RetroTitelleiste(titel: titel, zeilen: 4, rechts: [RetroSchliessen(f: f)])
              : RetroTitelleiste(
                  titel: '',
                  mitte: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: DefaultTextStyle.merge(
                          style: RetroSchrift.genau(15.5, fett: true, farbe: f.aufTitel), child: title!)),
                  rechts: [RetroSchliessen(f: f)]),
      // DER ABSTAND STEHT INNEN: den aeusseren nimmt Flutter bei grosser Schrift fast ganz weg.
      contentPadding: EdgeInsets.zero,
      content: content == null ? null : Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), child: !nurText
          ? content
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RetroZeichen(warnend ? 'exclamationmark.triangle.fill' : 'questionmark', groesse: 32),
              const SizedBox(width: 14),
              Expanded(child: content!),
            ])),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      actionsOverflowButtonSpacing: 6,
      buttonPadding: const EdgeInsets.symmetric(horizontal: 8),
      actions: knoepfe,
      // Eine lange Frage rollt mit ihrer Erklaerung, die Knoepfe bleiben stehen.
      scrollable: scrollable || nurText,
    );
  }
}

/// Ein Blatt von unten: ein Fenster ohne Namen, mit drei Rillen zum Anfassen und dem Kreuz. Nach
/// unten ziehen schliesst es wie in jedem Thema.
class RetroBlatt extends StatelessWidget {
  const RetroBlatt({super.key, required this.builder});
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final f = RetroStil.fest(context);
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RetroTitelleiste(
          titel: '',
          hoehe: 36,
          mitte: ExcludeSemantics(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 3; i++)
                Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    color: f.aufTitel.withValues(alpha: .35)),
            ]),
          ),
          rechts: [
            RetroBildknopf('xmark', MaterialLocalizations.of(context).closeButtonTooltip,
                () => Navigator.maybePop(context),
                groesse: 28, imTabweg: false),
          ],
        ),
        Flexible(child: Builder(builder: builder)),
      ]),
    );
  }
}

/// Das Kreuz in der Titelleiste eines Fensters im Navigator. NUR, WO MAN AUCH DANEBENTIPPEN DARF:
/// eine Frage, die eine Antwort braucht, hat keins. Mit der Tastatur geht es ueber Escape.
class RetroSchliessen extends StatelessWidget {
  const RetroSchliessen({super.key, required this.f});
  final RetroFarben f;

  @override
  Widget build(BuildContext context) => ModalRoute.of(context)?.barrierDismissible ?? false
      ? RetroBildknopf('xmark', MaterialLocalizations.of(context).closeButtonTooltip,
          () => Navigator.maybePop(context),
          groesse: 28, imTabweg: false)
      : const SizedBox(width: 8);
}

/// Am Rechner ein eckiger Rollbalken, der immer dasteht. Unter dem Finger keiner, und am Ende einer
/// Liste gibt nichts nach.
class RetroRollen extends MaterialScrollBehavior {
  const RetroRollen();

  static const breite = 14.0;

  /// So viel Platz braucht der Balken neben dem Inhalt: am Handy keinen.
  static double get rand => switch (defaultTargetPlatform) {
        TargetPlatform.linux || TargetPlatform.macOS || TargetPlatform.windows => breite,
        _ => 0,
      };

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const ClampingScrollPhysics();

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) {
    if (axisDirectionToAxis(details.direction) == Axis.horizontal || details.controller == null) return child;
    switch (getPlatform(context)) {
      case TargetPlatform.linux || TargetPlatform.macOS || TargetPlatform.windows:
        final f = RetroStil.fest(context);
        return RawScrollbar(
          controller: details.controller,
          thumbVisibility: true,
          trackVisibility: true,
          interactive: true,
          thickness: breite,
          minThumbLength: 32,
          fadeDuration: Duration.zero,
          timeToFade: Duration.zero,
          pressDuration: Duration.zero,
          thumbColor: f.flaeche,
          trackColor: Color.lerp(f.flaeche, f.dunkel ? f.schatten : f.licht, .55),
          trackBorderColor: Colors.transparent,
          shape: RetroForm(f),
          child: child,
        );
      case _:
        return child;
    }
  }
}
