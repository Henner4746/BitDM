// doppeltipp.dart — der zweite Tipp eines Doppeltipps trifft nichts, was der
// erste gerade erst geoeffnet hat.
//
// WAS PASSIERTE (Testlauf t06, Fund 5 und 6, 22.12.2026): doppelt auf "Fuer
// alle loeschen" oder "Blockieren" — die Rueckfrage ging auf, der zweite Tipp
// traf daneben und schloss sie wieder. Es sah aus, als taete der Knopf nichts.
// Doppelt auf das "+" im Chat — das Menue ging auf, und der zweite Tipp
// waehlte gleich, was unter dem Finger lag: die Kamera, eine Zahlungsanfrage.
//
// EINE STELLE FUER ALLE. [DoppeltippSchutz] liegt um die ganze App (main.dart)
// und erfaehrt vom Navigator, wenn ein Dialog, ein Blatt oder ein Menue
// aufgeht. Einzelne Dialoge muessen nichts wissen, und neue sind von selbst
// geschuetzt.
//
// WAS ES NICHT TUT:
//  * Es macht nichts langsamer. Geschluckt wird nur ein Druck, der HOECHSTENS
//    [dauer] nach dem Oeffnen und AN DERSELBEN STELLE kommt wie der letzte —
//    das ist ein Doppeltipp. Wer gleich woanders hintippt, kommt an.
//  * Es beruehrt nur Finger, Stift und Maus. Tastatur und Vorlesefunktion
//    gehen nicht ueber den Bildpunkt und wirken sofort.
//
// IM BROWSER MIT VORLESEHILFE kommt der erste Klick eines Doppelklicks als
// Ansage "antippen" an und der zweite als Druck der Maus. Wo der erste war, weiss
// hier dann niemand; deshalb gilt in dieser Zeit gar kein Druck. Kommen beide als
// Ansage, faengt das `_gehtSchonAuf` in apple_teile.dart ab (Funktionstest vom
// 25.12.2026, B-021).

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart'
    show MaterialPageRoute, kMinInteractiveDimension;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class DoppeltippSchutz extends StatefulWidget {
  const DoppeltippSchutz({super.key, required this.child});

  final Widget child;

  /// So lange nach dem Oeffnen. Dieselbe Zeit, in der auch Android und Flutter
  /// zwei Tipps als einen Doppeltipp ansehen.
  static const dauer = kDoubleTapTimeout;

  /// So nah am letzten Druck: eine Fingerbreite, so gross wie ein Knopf.
  ///
  /// NICHT [kDoubleTapSlop]. Die 100 dp daraus reichen bis zum uebernaechsten
  /// Knopf: von "Entfernen" zu "Entsperren" im Fenster danach sind es 87, und
  /// das ist ein gewollter Tipp.
  static const naehe = kMinInteractiveDimension;

  /// Meldet: hier ging gerade etwas auf. Fuer Blaetter, die nicht im Navigator
  /// liegen, siehe [GeradeGeoeffnet].
  static void geoeffnet(BuildContext context) =>
      context.findAncestorStateOfType<_DoppeltippSchutzState>()?._geoeffnet();

  @override
  State<DoppeltippSchutz> createState() => _DoppeltippSchutzState();
}

class _DoppeltippSchutzState extends State<DoppeltippSchutz> {
  final _tor = _Tor();
  Timer? _ende;

  @override
  void initState() {
    super.initState();
    SemanticsBinding.instance.addSemanticsActionListener(_angesagt);
  }

  void _angesagt(SemanticsActionEvent e) {
    if (e.type == SemanticsAction.tap || e.type == SemanticsAction.longPress) _tor.angesagt = true;
  }

  void _geoeffnet() {
    _tor
      ..zu = _tor.letzterDruck
      ..ganzZu = _tor.angesagt;
    _ende?.cancel();
    _ende = Timer(DoppeltippSchutz.dauer, () => _tor
      ..zu = null
      ..ganzZu = false);
  }

  @override
  void dispose() {
    SemanticsBinding.instance.removeSemanticsActionListener(_angesagt);
    _ende?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _TorWidget(tor: _tor, child: widget.child);
}

/// Sagt [DoppeltippSchutz], wenn der Navigator einen Dialog, ein Blatt oder ein
/// Menue oeffnet oder schliesst. Ganze Seiten gehoeren nicht dazu.
class DoppeltippBeobachter extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final hier = navigator?.context;
    if (route is PopupRoute && hier != null) DoppeltippSchutz.geoeffnet(hier);
  }

  /// AUCH BEIM SCHLIESSEN. Ein Doppelklick auf "Senden" schloss das Fenster,
  /// und der zweite Klick traf, was darunter lag, oder noch einmal denselben
  /// Knopf: dann ging die App dahinter mit zu, und der Bildschirm blieb schwarz
  /// (Nachpruefung am Browser, 22.12.2026).
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final hier = navigator?.context;
    if (route is PopupRoute && hier != null) DoppeltippSchutz.geoeffnet(hier);
  }
}

/// Die unterste Seite. SIE LAESST SICH NICHT SCHLIESSEN.
///
/// Mit Vorlesehilfe gehen Klicks am [DoppeltippSchutz] vorbei. Ein Doppelklick
/// auf "Abbrechen" schloss deshalb im Browser erst das Fenster und dann die
/// ganze App: der Bildschirm war schwarz, und ohne App-Passwort war die
/// Identitaet weg (22.12.2026). `Navigator.pop` steht an ueber 160 Stellen;
/// das hier faengt alle.
///
/// ZURUECK AM TELEFON geht weiter: das fragt vorher und verlaesst die App
/// ueber Android, nicht ueber diese Seite.
class Grundseite extends MaterialPageRoute<void> {
  Grundseite({required super.builder, super.settings});

  @override
  // Der Aufruf von super schloesse die Seite, genau das soll nicht sein.
  // ignore: must_call_super
  bool didPop(void result) =>
      // Was in der Seite selbst aufging, darf zugehen.
      willHandlePopInternally && super.didPop(result);
}

/// Um ein Blatt, das nur per `setState` ueber den Bildschirm gelegt wird: es
/// kommt im Navigator nicht vor und meldet sich deshalb selbst.
class GeradeGeoeffnet extends StatefulWidget {
  const GeradeGeoeffnet({super.key, required this.child});

  final Widget child;

  @override
  State<GeradeGeoeffnet> createState() => _GeradeGeoeffnetState();
}

class _GeradeGeoeffnetState extends State<GeradeGeoeffnet> {
  @override
  void initState() {
    super.initState();
    DoppeltippSchutz.geoeffnet(context);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Was sich Zustand und Zeichenobjekt teilen.
class _Tor {
  /// Wo zuletzt gedrueckt wurde. Null nach der rechten Maustaste: auf die folgt
  /// kein Doppeltipp, sondern oft sofort der Klick ins Menue daneben.
  Offset? letzterDruck;

  /// Um diese Stelle herum wird gerade nichts angenommen.
  Offset? zu;

  /// Zuletzt kam eine Ansage und kein Druck.
  bool angesagt = false;

  /// Gerade wird nirgends etwas angenommen.
  bool ganzZu = false;
}

class _TorWidget extends SingleChildRenderObjectWidget {
  const _TorWidget({required this.tor, required super.child});

  final _Tor tor;

  @override
  RenderObject createRenderObject(BuildContext context) => _TorZeichner(tor);

  @override
  void updateRenderObject(BuildContext context, _TorZeichner zeichner) =>
      zeichner.tor = tor;
}

class _TorZeichner extends RenderProxyBox {
  _TorZeichner(this.tor);

  _Tor tor;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (tor.ganzZu) return false;
    final zu = tor.zu;
    if (zu != null && (position - zu).distance <= DoppeltippSchutz.naehe) return false;
    return super.hitTest(result, position: position);
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerDownEvent) {
      tor
        ..angesagt = false
        ..letzterDruck = event.buttons == kPrimaryButton ? entry.localPosition : null;
    }
  }
}
