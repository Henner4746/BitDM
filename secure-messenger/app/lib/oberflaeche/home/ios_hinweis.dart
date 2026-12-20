// ios_hinweis.dart — der einmalige, schliessbare Hinweis "Zum Home-Bildschirm
// hinzufuegen" fuer Safari auf dem iPhone (nur Browser-Fassung).
//
// Eigenes Widget mit eigenem Zustand, damit home.dart nichts davon wissen
// muss. Ob er noetig ist und das Merken des Schliessens kommen von aussen
// (Vorgabe: browser_zugang), so laesst er sich ohne Browser pruefen.

import 'package:flutter/material.dart';

import '../../core/browser/browser_zugang.dart';

class IosHinweis extends StatefulWidget {
  const IosHinweis({
    super.key,
    required this.text,
    required this.schliessenText,
    required this.fuellung,
    required this.rand,
    required this.schrift,
    this.noetig = browserHomeHinweisNoetig,
    this.merken = browserHomeHinweisMerken,
  });

  final String text;
  final String schliessenText;
  final Color fuellung, rand, schrift;
  final bool Function() noetig;
  final VoidCallback merken;

  @override
  State<IosHinweis> createState() => _IosHinweisState();
}

class _IosHinweisState extends State<IosHinweis> {
  late bool _offen = widget.noetig();

  void _schliessen() {
    widget.merken();
    setState(() => _offen = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_offen) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        key: const ValueKey('ios-home-hinweis'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(11, 11, 4, 11),
        decoration: BoxDecoration(
            color: widget.fuellung,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: widget.rand)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(widget.text,
                style: TextStyle(
                    fontSize: 11.5, height: 1.45, color: widget.schrift)),
          ),
          Semantics(
            button: true,
            label: widget.schliessenText,
            child: IconButton(
              key: const ValueKey('ios-home-hinweis-zu'),
              tooltip: widget.schliessenText,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: Icon(Icons.close, size: 18, color: widget.schrift),
              onPressed: _schliessen,
            ),
          ),
        ]),
      ),
    );
  }
}
