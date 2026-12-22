// adress_wechsel.dart — ein Einladungslink, der in einem schon OFFENEN Tab
// aufgeht (nur Browser).
//
// Steht BitDM schon im Tab und jemand oeffnet dort `/app/#add=<ID>`, laedt der
// Browser nicht neu: es aendert sich nur, was hinter dem # steht. Flutter
// reicht das als Weg an den Navigator weiter — den Weg "add=<ID>" gibt es dort
// nicht, und bis 22.12.2026 endete das in "Null check operator used on a null
// value", waehrend der Link verloren ging.
//
// VOR runApp ANMELDEN: der erste Beobachter, der true sagt, gewinnt, und der
// Navigator von MaterialApp meldet sich beim Aufbau selbst an.

import 'package:flutter/widgets.dart';

import '../einladung_eingang.dart';

class AdressWechsel with WidgetsBindingObserver {
  AdressWechsel(this.beiEinladung);

  /// Bekommt die ID aus dem Link.
  final void Function(String id) beiEinladung;

  /// Immer true: BitDM kennt keine benannten Wege, der Navigator koennte mit
  /// keinem etwas anfangen.
  @override
  Future<bool> didPushRouteInformation(RouteInformation info) async {
    // Was hier ankommt, ist nur der Teil hinter dem #.
    final id = idAusWebAdresse(Uri.parse('https://bitdm.net/app/#${info.uri}'));
    if (id != null) beiEinladung(id);
    return true;
  }
}
