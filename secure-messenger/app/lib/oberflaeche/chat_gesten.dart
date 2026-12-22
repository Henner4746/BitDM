// chat_gesten.dart — zwei Gesten an einer Nachricht: nach rechts wischen
// zum Antworten (Finger) und der Menueknopf beim Ueberfahren (Maus).
//
// Eigene Datei statt Teil von home.dart, weil beide Bausteine nichts vom
// Zustand der App wissen muessen — sie bekommen, was sie tun sollen, als
// Rueckruf. Und weil nur hier [PointerDeviceKind] gebraucht wird.

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';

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
  });

  final Widget child;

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
      onHorizontalDragStart: an ? (_) => _zurueck?.stop() : null,
      onHorizontalDragUpdate: an
          ? (d) => setState(() {
                // Nur nach rechts. Nach links gibt es nichts, und eine Blase,
                // die auch dorthin mitgeht, fuehlt sich an, als koennte sie es.
                _weg = (_weg + d.delta.dx)
                    .clamp(0.0, WischZumAntworten.hoechstens);
              })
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
