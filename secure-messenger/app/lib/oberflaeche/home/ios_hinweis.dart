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
    this.knopf,
    this.knopfDanach,
    this.beiKnopf,
  });

  final String text;
  final String schliessenText;
  final Color fuellung, rand, schrift;
  final bool Function() noetig;
  final VoidCallback merken;

  /// Ein Knopf unter dem Text ("Einladung kopieren"), und was nach dem Tippen
  /// darauf steht. Ohne [beiKnopf] gibt es ihn nicht.
  final String? knopf, knopfDanach;
  final VoidCallback? beiKnopf;

  @override
  State<IosHinweis> createState() => _IosHinweisState();
}

class _IosHinweisState extends State<IosHinweis> {
  late bool _offen = widget.noetig();
  bool _getippt = false;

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
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.text,
                  style: TextStyle(
                      fontSize: 11.5, height: 1.45, color: widget.schrift)),
              if (widget.beiKnopf != null && widget.knopf != null)
                TextButton(
                  key: const ValueKey('ios-home-hinweis-knopf'),
                  style: TextButton.styleFrom(
                      foregroundColor: widget.schrift,
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.centerLeft),
                  onPressed: () {
                    widget.beiKnopf!();
                    setState(() => _getippt = true);
                  },
                  child: Text(
                      _getippt
                          ? widget.knopfDanach ?? widget.knopf!
                          : widget.knopf!,
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline)),
                ),
            ]),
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
