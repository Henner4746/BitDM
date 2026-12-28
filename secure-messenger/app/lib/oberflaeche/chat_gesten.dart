// chat_gesten.dart — zwei Gesten an einer Nachricht: nach rechts wischen
// zum Antworten (Finger) und der Menueknopf beim Ueberfahren (Maus).
//
// Eigene Datei statt Teil von home.dart, weil beide Bausteine nichts vom
// Zustand der App wissen muessen — sie bekommen, was sie tun sollen, als
// Rueckruf. Und weil nur hier [PointerDeviceKind] gebraucht wird.

import 'dart:async' show unawaited;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../bewegung.dart';

/// Nach rechts wischen antwortet — wie bei Signal und WhatsApp.
///
/// NUR MIT DEM FINGER ODER STIFT. Eine Maus, die eine Blase zur Seite zieht,
/// will meistens etwas anderes (Text markieren, das Fenster bewegen), und am
/// Rechner gibt es fuer dasselbe den Rechtsklick und den Menueknopf.
///
/// Die Blase folgt dem Finger bis [hoechstens] und springt beim Loslassen
/// zurueck. Erst ab [schwelle] gilt es als Antworten — ein verrutschter
/// Daumen beim Scrollen soll keine Antwortleiste aufmachen.
class WischZumAntworten extends StatefulWidget {
  const WischZumAntworten({
    super.key,
    required this.child,
    required this.onAntworten,
    required this.pfeilFarbe,
    this.beiSchwelle,
  });

  final Widget child;

  /// Weit genug: ab jetzt antwortet das Loslassen. Einmal je Wischen, auch wenn der Finger
  /// wieder zurueckgeht.
  final VoidCallback? beiSchwelle;

  /// Null heisst: hier gibt es nichts zu beantworten (widerrufene Nachricht,
  /// Gruppe ohne Mitgliedschaft). Dann bleibt die Blase, wo sie ist.
  final VoidCallback? onAntworten;

  final Color pfeilFarbe;

  /// Ab dieser Strecke loest das Loslassen die Antwort aus.
  static const double schwelle = 56;

  /// Weiter folgt die Blase dem Finger nicht.
  static const double hoechstens = 72;

  @override
  State<WischZumAntworten> createState() => _WischZumAntwortenState();
}

class _WischZumAntwortenState extends State<WischZumAntworten>
    with SingleTickerProviderStateMixin {
  /// Wie weit die Blase gerade verschoben ist.
  double _weg = 0;

  bool _gemeldet = false;

  /// Von wo sie zuletzt zurueckspringt.
  double _abgang = 0;

  /// Erst beim ersten Loslassen angelegt: jede Blase der Unterhaltung hat
  /// diesen Baustein, gewischt wird kaum eine. Und NICHT als `late final` mit
  /// Initialisierer — der entstuende bei einer nie gewischten Blase erst in
  /// dispose() und wollte dort einen Ticker von einem Baum, den es nicht mehr
  /// gibt (im Widget-Test genau so gesehen, dieselbe Falle wie in home.dart).
  AnimationController? _zurueck;

  @override
  void dispose() {
    _zurueck?.dispose();
    super.dispose();
  }

  void _loslassen({required bool zaehlt}) {
    final antworten = zaehlt && _weg >= WischZumAntworten.schwelle;
    _abgang = _weg;
    if (_abgang == 0 || Bewegung.aus(context)) {
      setState(() => _weg = 0);
    } else {
      final zurueck = _zurueck ??=
          AnimationController(vsync: this, duration: Bewegung.klein)
            ..addListener(() {
              if (!mounted) return;
              setState(() => _weg = _abgang * (1 - _zurueck!.value));
            });
      zurueck.forward(from: 0);
    }
    if (antworten) widget.onAntworten?.call();
  }

  @override
  Widget build(BuildContext context) {
    // OHNE ANTWORT KEINE GESTE — aber derselbe Baum. Sonst baute sich die
    // Blase darunter neu auf, sobald sich das aendert (etwa beim Austritt
    // aus einer Gruppe), und verloere, was in ihr gerade laeuft.
    final an = widget.onAntworten != null;
    final anteil = (_weg / WischZumAntworten.schwelle).clamp(0.0, 1.0);
    return GestureDetector(
      // Die Vorlesefunktion boete sonst an jeder Nachricht "blaettern" an und
      // antwortete damit. Antworten steht im Menue am langen Druck.
      excludeFromSemantics: true,
      supportedDevices: const {
        PointerDeviceKind.touch,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      },
      onHorizontalDragStart: an
          ? (_) {
              _gemeldet = false;
              _zurueck?.stop();
            }
          : null,
      onHorizontalDragUpdate: an
          ? (d) {
              setState(() {
                // Nur nach rechts. Nach links gibt es nichts, und eine Blase,
                // die auch dorthin mitgeht, fuehlt sich an, als koennte sie es.
                _weg = (_weg + d.delta.dx)
                    .clamp(0.0, WischZumAntworten.hoechstens);
              });
              if (!_gemeldet && _weg >= WischZumAntworten.schwelle) {
                _gemeldet = true;
                widget.beiSchwelle?.call();
              }
            }
          : null,
      onHorizontalDragEnd: an ? (_) => _loslassen(zaehlt: true) : null,
      onHorizontalDragCancel: an ? () => _loslassen(zaehlt: false) : null,
      child: Stack(clipBehavior: Clip.none, children: [
        // Der Pfeil steht dort, wo die Blase war, und wird sichtbar, waehrend
        // sie zur Seite geht. Voll da ist er genau ab der Schwelle — so sieht
        // man, wann Loslassen etwas tut.
        if (_weg > 0)
          Positioned(
            left: 4,
            top: 0,
            bottom: 0,
            child: Center(
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: anteil,
                  // Ein Symbol der App-eigenen Material-Schrift statt "↩":
                  // das Zeichen fehlt den Ersatzschriften, und im Browser
                  // holte die Engine es sonst bei jedem Layout nach
                  // (test/oberflaeche/schriftzeichen_test.dart).
                  child: Icon(Icons.reply, size: 18, color: widget.pfeilFarbe),
                ),
              ),
            ),
          ),
        // Mit Schluessel: erscheint der Pfeil davor, bleibt die Blase dieselbe
        // (und mit ihr alles, was in ihr gerade laeuft).
        Transform.translate(
            key: const ValueKey('blase'),
            offset: Offset(_weg, 0),
            child: widget.child),
      ]),
    );
  }
}

/// Eine Nachrichtenzeile, die beim Ueberfahren mit der Maus einen kleinen
/// Menueknopf neben der Blase zeigt.
///
/// DAS MENUE WAR AM RECHNER NUR PER RECHTSKLICK ZU FINDEN. Wer nicht auf die
/// Idee kam, sah keine Reaktionen, kein Antworten, kein Bearbeiten
/// (Erstnutzer-Bewertung vom 20.12.2026). Signal Desktop zeigt die Knoepfe
/// beim Ueberfahren; hier ist es einer, der dasselbe Menue oeffnet.
///
/// Mit dem Finger kommt er nie: Ueberfahren meldet nur eine Maus. Am Telefon
/// bleibt die Zeile also Pixel fuer Pixel, wie sie war.
///
/// Der Knopf steht auf der Innenseite — links von eigenen Blasen, rechts von
/// fremden. Dort ist Platz, und die Blase selbst verrutscht nicht.
class ZeileMitMenueknopf extends StatefulWidget {
  const ZeileMitMenueknopf({
    super.key,
    required this.rechts,
    required this.blase,
    required this.knopf,
  });

  /// Eigene Nachricht: die Blase steht rechts, der Knopf links davon.
  final bool rechts;

  final Widget blase;

  final Widget knopf;

  @override
  State<ZeileMitMenueknopf> createState() => _ZeileMitMenueknopfState();
}

class _ZeileMitMenueknopfState extends State<ZeileMitMenueknopf> {
  bool _ueber = false;

  void _setze(bool ueber) {
    if (ueber != _ueber) setState(() => _ueber = ueber);
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      // Nicht deckend: was darunter auf den Zeiger hoert, hoert weiter.
      opaque: false,
      onEnter: (_) => _setze(true),
      onExit: (_) => _setze(false),
      child: Row(
        mainAxisAlignment:
            widget.rechts ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (widget.rechts && _ueber) widget.knopf,
          // Mit Schluessel, aus demselben Grund wie oben beim Pfeil.
          Flexible(key: const ValueKey('blase'), child: widget.blase),
          if (!widget.rechts && _ueber) widget.knopf,
        ],
      ),
    );
  }
}

/// Der Knoten einer Nachricht. Eine eigene Klasse, damit [NachrichtenReihe] sie unter allem
/// anderen im Verlauf erkennt.
class NachrichtKnoten extends FocusNode {
  NachrichtKnoten() : super(debugLabel: 'Nachricht');

  /// Die Nachricht darueber (-1) oder darunter (1). Null am Ende dessen, was gebaut ist.
  NachrichtKnoten? nachbar(int schritt) {
    final alle = [...?parent?.descendants.whereType<NachrichtKnoten>()]
      ..sort((a, b) => a.rect.top.compareTo(b.rect.top));
    final i = alle.indexOf(this) + schritt;
    return i < 0 ? null : alle.elementAtOrNull(i);
  }
}

/// Eine Nachricht, die die Tastatur erreicht: Eingabe- oder Leertaste oeffnet ihr Menue,
/// Pfeil hoch und runter gehen zur naechsten.
///
/// BIS 25.12.2026 KAM MAN OHNE MAUS NICHT HIN: der Menueknopf neben der Blase steht nur da,
/// solange die Maus darueber ist, und Antworten, Loeschen und Anheften gibt es nur dort
/// (Funktionstest, B-022).
class NachrichtFokus extends StatefulWidget {
  const NachrichtFokus(
      {super.key,
      required this.an,
      required this.farbe,
      required this.rundung,
      required this.onMenue,
      required this.child});

  /// Nur am Rechner. Am Telefon bleibt der Baum, wie er war.
  final bool an;
  final Color farbe;
  final double rundung;

  /// Mit der Stelle, an der das Menue aufgehen soll.
  final void Function(Offset stelle) onMenue;
  final Widget child;

  @override
  State<NachrichtFokus> createState() => _NachrichtFokusState();
}

class _NachrichtFokusState extends State<NachrichtFokus> {
  final _knoten = NachrichtKnoten();

  @override
  void dispose() {
    _knoten.dispose();
    super.dispose();
  }

  KeyEventResult _taste(FocusNode _, KeyEvent e) {
    // Was IN der Nachricht den Fokus hat (ein Link, "Öffnen"), nimmt seine Tasten selbst.
    if (e is KeyUpEvent || !_knoten.hasPrimaryFocus) return KeyEventResult.ignored;
    final tasten = HardwareKeyboard.instance;
    if (tasten.isAltPressed || tasten.isControlPressed || tasten.isMetaPressed || tasten.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    switch (e.logicalKey) {
      case LogicalKeyboardKey.arrowUp:
        _zu(-1);
      case LogicalKeyboardKey.arrowDown:
        _zu(1);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter || LogicalKeyboardKey.space:
        if (e is KeyDownEvent) widget.onMenue(_knoten.rect.center);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _zu(int schritt) {
    final ziel = _knoten.nachbar(schritt);
    final ort = ziel?.context;
    if (ziel == null || ort == null) return;
    ziel.requestFocus();
    unawaited(Scrollable.ensureVisible(ort,
        alignmentPolicy: schritt < 0
            ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
            : ScrollPositionAlignmentPolicy.keepVisibleAtEnd));
  }

  @override
  Widget build(BuildContext context) => !widget.an
      ? widget.child
      : Focus(
          focusNode: _knoten,
          onKeyEvent: _taste,
          child: ListenableBuilder(
            listenable: _knoten,
            builder: (_, kind) => DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.rundung),
                  border: _knoten.hasPrimaryFocus ? Border.all(color: widget.farbe, width: 2) : null),
              child: kind,
            ),
            child: widget.child,
          ),
        );
}

/// Um den Verlauf: TAB HAELT DORT EINMAL, an der untersten Nachricht im Bild, nicht an
/// jeder. Sonst laegen zwischen dem Kopf und der Schreibzeile fuenfzig Drucke. Von dort
/// geht es mit den Pfeiltasten weiter ([NachrichtFokus]) und mit Tab in die Links und
/// Knoepfe dieser einen Nachricht.
class NachrichtenReihe extends StatelessWidget {
  const NachrichtenReihe({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      FocusTraversalGroup(policy: _EineNachricht(), child: child);
}

class _EineNachricht extends ReadingOrderTraversalPolicy {
  @override
  Iterable<FocusNode> sortDescendants(Iterable<FocusNode> descendants, FocusNode currentNode) {
    final alle = super.sortDescendants(descendants, currentNode).toList();
    final zeilen = alle.whereType<NachrichtKnoten>().toList();
    if (zeilen.isEmpty) return alle;
    NachrichtKnoten? zeileVon(FocusNode n) => n is NachrichtKnoten
        ? n
        : n.ancestors.whereType<NachrichtKnoten>().firstOrNull;
    final hier = zeileVon(currentNode) ?? _untersteImBild(zeilen);
    return [
      for (final n in alle)
        if (zeileVon(n) case final z when z == null || z == hier) n,
    ];
  }

  static NachrichtKnoten _untersteImBild(List<NachrichtKnoten> zeilen) {
    zeilen.sort((a, b) => a.rect.top.compareTo(b.rect.top));
    final ort = zeilen.last.context;
    final flaeche = ort == null ? null : Scrollable.maybeOf(ort)?.context.findRenderObject();
    if (flaeche is! RenderBox) return zeilen.last;
    final bild = flaeche.localToGlobal(Offset.zero) & flaeche.size;
    return zeilen.lastWhere((z) => z.rect.overlaps(bild), orElse: () => zeilen.last);
  }
}
