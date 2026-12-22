// buehne.dart — die Oberflaeche auf- und abbauen, waehrend BitDM weiterlaeuft.
//
// SEIT 22.12.2026 UEBERLEBT DART DAS SCHLIESSEN DER APP (BitdmMaschine.kt):
// "Zurueck" auf der Chatliste oder Wegwischen beendet nur noch das Fenster,
// der Empfang geht weiter. Damit bliebe aber auch die Oberflaeche liegen, wie
// sie war — mit einem halb offenen Dialog, einem laufenden Mikrofonknopf und
// Horchern, die Geteiltes und Einladungslinks entgegennehmen, obwohl sie
// niemand mehr sieht.
//
// Deshalb: geht das Fenster (`detached`), geht die Oberflaeche. Kommt es
// wieder, faengt sie von vorn an, wie nach jedem Start. Der Zustand (AppState)
// bleibt derselbe.
//
// NUR ANDROID. Am Rechner und im Browser enden Fenster und Programm zusammen.

import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../core/benachrichtigungen.dart';

class Buehne extends StatefulWidget {
  const Buehne({super.key, required this.state, required this.oberflaeche, this.offen = true});

  final AppState state;

  /// Baut die Oberflaeche. Bei jedem Oeffnen neu.
  final WidgetBuilder oberflaeche;

  /// false, wenn Android BitDM ohne Fenster gestartet hat (nachsehen, Anstoss,
  /// Neustart des Handys). Dann bleibt die Buehne leer, bis eines kommt.
  final bool offen;

  @override
  State<Buehne> createState() => _BuehneState();
}

class _BuehneState extends State<Buehne> with WidgetsBindingObserver {
  late bool _offen = widget.offen;

  /// Zaehlt die Auftritte: ein neuer Schluessel ist ein neuer Baum.
  int _auftritt = 0;

  @override
  void initState() {
    super.initState();
    final b = WidgetsBinding.instance..addObserver(this);
    // DAS FENSTER KANN SCHNELLER SEIN ALS main(): Android startet BitDM ohne
    // Bildschirm (etwa gleich nach einem Update), und in derselben Sekunde
    // tippt jemand auf "Oeffnen". Die Meldung "Fenster da" kam dann an, bevor
    // hier jemand horchte. Ohne diese Frage bliebe die App ganz leer, bis man
    // sie verlaesst und wiederkommt.
    if (!_offen &&
        (b.lifecycleState == AppLifecycleState.resumed ||
            b.lifecycleState == AppLifecycleState.inactive)) {
      _offen = true;
      _meldeFenster();
    }
    if (_offen) _begruesse();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState zustand) {
    switch (zustand) {
      case AppLifecycleState.detached:
        // DANACH, nicht hier: dieselbe Meldung geht gleich noch an die
        // Oberflaeche selbst, und die soll dabei noch stehen.
        if (_offen) scheduleMicrotask(_baueAb);
      case AppLifecycleState.resumed:
      case AppLifecycleState.inactive:
        if (!_offen) _oeffne();
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        break;
    }
  }

  void _baueAb() {
    if (!mounted || !_offen) return;
    setState(() => _offen = false);
    // SOFORT ABBAUEN und nicht mit dem naechsten Bild: ohne Fenster kommt
    // keins, und das naechste kaeme erst beim Wiederkommen. Bis dahin haetten
    // die alten Horcher den Einladungslink oder das geteilte Bild schon
    // entgegengenommen — fuer eine Oberflaeche, die gleich weggeworfen wird.
    final b = WidgetsBinding.instance;
    final wurzel = b.rootElement;
    if (wurzel == null) return;
    b.buildOwner!
      ..buildScope(wurzel)
      ..finalizeTree();
  }

  /// Das Fenster ist da: hier und nicht in Home, das gibt es noch nicht. Und
  /// davor, damit eine ueberfaellige Sperre zu ist, bevor etwas gezeichnet
  /// wird.
  void _meldeFenster() => widget.state
    ..fensterFokus(true)
    ..vordergrund(true);

  void _oeffne() {
    _meldeFenster();
    setState(() {
      _offen = true;
      _auftritt++;
    });
    _begruesse();
  }

  /// Die App geht auf: was noch an Meldungen steht, ist erledigt, und wer auf
  /// eine getippt hat, soll dort landen.
  void _begruesse() {
    unawaited(() async {
      final marke = await Benachrichtigungen.instanz.startMarke();
      await Benachrichtigungen.instanz.raeumeAuf(auchFremde: true);
      if (mounted) widget.state.nimmAntippen(marke);
    }());
  }

  @override
  Widget build(BuildContext context) => _offen
      ? KeyedSubtree(
          key: ValueKey(_auftritt), child: Builder(builder: widget.oberflaeche))
      : const SizedBox.shrink();
}
