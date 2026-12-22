// tor_hinweis.dart — "Ueber Tor verbinden" ist an, aber niemand antwortet auf
// dem Port: dann sagt die Chatliste das, statt nur "Keine Verbindung".
//
// Der Grund stand vorher nur unter "Verbindung pruefen". Wer Orbot nach einem
// Neustart des Geraets nicht wieder startet, suchte den Fehler beim WLAN
// (Nachttest vom 22.12.2026).
//
// NUR EIN GRUSS AN 127.0.0.1, sonst geht nichts ins Netz. Und nur solange
// diese Stelle in der Liste steht, also Tor an ist und keine Verbindung.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/net/netzweg.dart';
import '../core/verbindungstest.dart';

class TorHinweis extends StatefulWidget {
  const TorHinweis({
    super.key,
    required this.port,
    required this.karte,
    required this.wiederDa,
  });

  final int port;

  /// Was gezeigt wird, solange der Proxy schweigt.
  final WidgetBuilder karte;

  /// Er antwortet wieder: jetzt verbinden, statt die naechste Runde
  /// abzuwarten.
  final VoidCallback wiederDa;

  /// Austauschbar, damit der Test keinen Port braucht.
  @visibleForTesting
  static Future<bool> Function(SocksZiel ziel) antwortet = Verbindungstest.torAntwortet;

  static const takt = Duration(seconds: 10);

  @override
  State<TorHinweis> createState() => _TorHinweisState();
}

class _TorHinweisState extends State<TorHinweis> {
  bool _stumm = false;
  Timer? _naechste;

  @override
  void initState() {
    super.initState();
    unawaited(_frage());
  }

  @override
  void didUpdateWidget(TorHinweis alt) {
    super.didUpdateWidget(alt);
    if (alt.port != widget.port) unawaited(_frage());
  }

  @override
  void dispose() {
    _naechste?.cancel();
    super.dispose();
  }

  Future<void> _frage() async {
    _naechste?.cancel();
    final port = widget.port;
    final da = await TorHinweis.antwortet(SocksZiel('127.0.0.1', port));
    if (!mounted || port != widget.port) return;
    if (_stumm == da) {
      setState(() => _stumm = !da);
      if (da) widget.wiederDa();
    }
    _naechste?.cancel();
    _naechste = Timer(TorHinweis.takt, () => unawaited(_frage()));
  }

  @override
  Widget build(BuildContext context) =>
      _stumm ? widget.karte(context) : const SizedBox.shrink();
}
