// meldung.dart — eine kurze Rueckmeldung am unteren Rand, die man auch sieht,
// wenn gerade ein Fenster oder ein Blatt offen ist.
//
// WARUM NICHT IMMER EINE SnackBar: die zeichnet das Scaffold von Home, und das
// liegt unter allem, was der Navigator darueberlegt. "Noch keine Kontakte" beim
// Verteilen der Teile stand so hinter dem Blatt, der Knopf wirkte tot; und wer
// ohne Netz ein gestohlenes Geraet abmeldete, erfuhr nicht, dass es nicht ging
// (Funktionstest vom 25.12.2026). Vorleseprogramme bekamen beides gar nicht,
// denn ein offenes Fenster nimmt ihnen alles dahinter weg.
//
// Deshalb: liegt nichts darueber, eine SnackBar wie immer. Sonst dieselbe
// Meldung ganz obenauf, ueber dem Fenster.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Merkt sich, wo gemeldet wird. VOR DEM WARTEN HOLEN, wenn das Fenster danach
/// zu sein kann.
class Melder {
  Melder.von(BuildContext context)
      : _streifen = ScaffoldMessenger.maybeOf(context),
        _navigator = Navigator.maybeOf(context, rootNavigator: true),
        _thema = Theme.of(context);

  final ScaffoldMessengerState? _streifen;
  final NavigatorState? _navigator;
  final ThemeData _thema;

  static OverlayEntry? _obenauf;

  /// EINE MELDUNG ERSETZT DIE VORIGE, sonst stuende noch der alte Satz da.
  ///
  /// [bleibt]: sie geht nicht von selbst weg, sondern erst mit [aktion].
  void melde(String text,
      {Duration dauer = const Duration(seconds: 4),
      SnackBarAction? aktion,
      bool bleibt = false}) {
    assert(!bleibt || aktion != null, 'ohne Knopf ginge sie nie wieder weg');
    raeume();
    if (_streifen?.mounted ?? false) _streifen!.clearSnackBars();
    final n = _navigator;
    if (n != null && n.mounted && n.canPop()) {
      final e = OverlayEntry(
          builder: (_) => _Obenauf(
              text: text,
              dauer: bleibt ? null : dauer,
              aktion: aktion,
              thema: _thema,
              fertig: raeume));
      _obenauf = e;
      n.overlay?.insert(e);
      return;
    }
    if (!(_streifen?.mounted ?? false)) return;
    _streifen!.showSnackBar(aktion == null
        ? StilleMeldung(text, dauer: dauer)
        : SnackBar(
            content: Text(text),
            duration: dauer,
            action: aktion,
            // Sonst bliebe sie stehen, bis jemand sie wegwischt.
            persist: bleibt));
  }

  /// Nimmt weg, was ueber einem Fenster steht: beim Sperren und Loeschen.
  static void raeume() {
    final e = _obenauf;
    _obenauf = null;
    if (e != null && e.mounted) e.remove();
  }
}

/// Eine SnackBar ohne Knopf. WAS DARUNTER LIEGT, BLEIBT ZU BEDIENEN.
///
/// Bis 27.12.2026 fing sie jeden Tipp ab. "In der Zwischenablage ist keine Einladung" lag dann
/// auf dem Knopf, den man gleich noch einmal braucht, "Gespeichert: …" auf "Panik-Modus", und
/// ein Tipp dort tat vier Sekunden lang nichts (Funktionstest, AP-029).
class StilleMeldung extends SnackBar {
  StilleMeldung(String text, {Key? key, Duration dauer = const Duration(seconds: 4)})
      : this._(key: key, content: Text(text), duration: dauer);

  const StilleMeldung._({super.key, required super.content, super.duration, super.animation});

  @override
  SnackBar withAnimation(Animation<double> newAnimation, {Key? fallbackKey}) => StilleMeldung._(
      key: key ?? fallbackKey, content: content, duration: duration, animation: newAnimation);

  @override
  State<SnackBar> createState() => _StilleMeldungState();
}

class _StilleMeldungState extends State<SnackBar> {
  @override
  Widget build(BuildContext context) => IgnorePointer(
      child: SnackBar(
          content: widget.content, duration: widget.duration, animation: widget.animation));
}

class _Obenauf extends StatefulWidget {
  const _Obenauf({
    required this.text,
    required this.dauer,
    required this.aktion,
    required this.thema,
    required this.fertig,
  });

  final String text;
  /// Null: bis jemand den Knopf drueckt.
  final Duration? dauer;
  final SnackBarAction? aktion;
  final ThemeData thema;
  final VoidCallback fertig;

  @override
  State<_Obenauf> createState() => _ObenaufState();
}

class _ObenaufState extends State<_Obenauf> {
  Timer? _ende;

  @override
  void initState() {
    super.initState();
    if (widget.dauer case final d?) _ende = Timer(d, widget.fertig);
  }

  @override
  void dispose() {
    _ende?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final s = widget.thema.snackBarTheme;
    final aktion = widget.aktion;
    return Theme(
      data: widget.thema,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          // UEBER DER TASTATUR, und nie im Balken unten.
          padding: EdgeInsets.fromLTRB(15, 5, 15,
              math.max(mq.viewInsets.bottom, mq.viewPadding.bottom) + 10),
          child: IgnorePointer(
            // Was darunterliegt, bleibt zu bedienen.
            ignoring: aktion == null,
            child: Semantics(
              container: true,
              liveRegion: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Material(
                  key: const ValueKey('meldung-obenauf'),
                  color: s.backgroundColor,
                  shape: s.shape,
                  elevation: 6,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Flexible(child: Text(widget.text, style: s.contentTextStyle)),
                      if (aktion != null)
                        TextButton(
                          onPressed: () {
                            widget.fertig();
                            aktion.onPressed();
                          },
                          child: Text(aktion.label,
                              style: s.contentTextStyle?.copyWith(color: s.actionTextColor)),
                        ),
                    ]),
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
