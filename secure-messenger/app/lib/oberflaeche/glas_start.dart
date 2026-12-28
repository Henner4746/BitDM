// glas_start.dart — was das Thema "Glas" vor seinem ersten Bild braucht: Schrift, Zeichen und die
// Brechung. Zusammen gut ein halbes Megabyte, und nur, wenn jemand hinsieht.

import 'package:flutter/widgets.dart';

import '../core/glas.dart';
import 'app_thema.dart';
import 'glas_eigen.dart';
import 'glas_schrift.dart';
import 'retro_stil.dart';

/// Null: nichts zu holen, ein anderes Thema oder Apples Glas. Wirft nie.
/// "Retro" nimmt dieselbe Schrift, aber nicht die Brechung.
Future<void>? glasVorDemBild() => anzeigeThema.value.retro != null
    ? RetroSchrift.vorDemBild()
    : eigenesGlas && anzeigeThema.value.apple != null
    ? Future.wait([GlasSchriften.lade(), EigeneGlasEbene.lade()])
    : null;

/// Zeigt [child], sobald [glasVorDemBild] fertig ist, und bis dahin den Grund des Themas.
///
/// FUER ANDROID, WO DART STUNDEN VOR DEM FENSTER LAUFEN KANN: ein Start nur zum Nachsehen nach
/// Nachrichten holt nichts davon (main.dart), also erst beim Oeffnen.
class GlasZuerst extends StatefulWidget {
  const GlasZuerst({super.key, required this.child});
  final Widget child;

  @override
  State<GlasZuerst> createState() => _GlasZuerstState();
}

class _GlasZuerstState extends State<GlasZuerst> {
  bool _da = false;

  @override
  void initState() {
    super.initState();
    final holt = GlasSchriften.geladen ? null : glasVorDemBild();
    if (holt == null) {
      _da = true;
    } else {
      holt.whenComplete(() => mounted ? setState(() => _da = true) : null);
    }
  }

  @override
  Widget build(BuildContext context) =>
      _da ? widget.child : ColoredBox(color: anzeigeThema.value.pal.bg);
}
