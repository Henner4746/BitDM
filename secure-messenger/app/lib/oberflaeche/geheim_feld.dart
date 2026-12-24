// geheim_feld.dart — ein Textfeld fuer Passwoerter, mit Auge zum Anzeigen.
//
// EIN FELD FUER ALLE PASSWOERTER. Bis 22.12.2026 baute jede Stelle ihr eigenes
// (Sperrbildschirm, App-Passwort, Panik-Wort, Codewort), und keines liess sich
// aufdecken: wer ein langes Passwort zweimal blind tippt, vertippt sich, und
// "Die beiden Eingaben sind verschieden" sagt nicht, wo.
//
// Verdeckt ist der Anfang. Aufgedeckt wird nur, solange das Feld steht — beim
// naechsten Oeffnen ist es wieder verdeckt.
import 'package:flutter/material.dart';

import '../masse.dart';
import 'eingabetaste.dart';

class GeheimFeld extends StatefulWidget {
  const GeheimFeld({
    super.key,
    this.feldKey,
    required this.controller,
    required this.hinweis,
    required this.schrift,
    required this.hinweisSchrift,
    required this.augeFarbe,
    required this.zeigenText,
    required this.verbergenText,
    this.fokus,
    this.autofokus = false,
    this.aktiv = true,
    this.nurZahlen = false,
    this.rahmenlos = false,
    this.weiter,
    this.beiFertig,
    this.beiAenderung,
  });

  /// Kommt an das [TextField] selbst.
  final Key? feldKey;
  final TextEditingController controller;
  final String hinweis;
  final TextStyle schrift;
  final TextStyle hinweisSchrift;
  final Color augeFarbe;

  /// Was die Vorlesefunktion zum Auge sagt.
  final String zeigenText;
  final String verbergenText;

  final FocusNode? fokus;
  final bool autofokus;
  final bool aktiv;
  final bool nurZahlen;

  /// Ohne Unterstrich — fuer Stellen, die selbst einen Kasten zeichnen.
  final bool rahmenlos;

  /// Was die Eingabetaste der Bildschirmtastatur zeigt.
  final TextInputAction? weiter;

  /// Eingabetaste. DER FOKUS BLEIBT dabei im Feld: scheitert, was dann
  /// geschieht, soll man gleich weitertippen koennen.
  final VoidCallback? beiFertig;
  final VoidCallback? beiAenderung;

  @override
  State<GeheimFeld> createState() => _GeheimFeldState();
}

class _GeheimFeldState extends State<GeheimFeld> {
  bool _sichtbar = false;

  @override
  Widget build(BuildContext context) => TextField(
        key: widget.feldKey,
        controller: widget.controller,
        focusNode: widget.fokus,
        autofocus: widget.autofokus,
        enabled: widget.aktiv,
        obscureText: !_sichtbar,
        // AUCH AUFGEDECKT: die Tastatur soll ein Passwort weder verbessern
        // noch sich merken.
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: widget.nurZahlen
            ? TextInputType.number
            : (_sichtbar ? TextInputType.visiblePassword : null),
        textInputAction:
            widget.beiFertig == null ? widget.weiter : eingabeAktion(widget.weiter),
        onEditingComplete: widget.beiFertig == null ? null : () {},
        onSubmitted: widget.beiFertig == null ? null : (_) => widget.beiFertig!(),
        onChanged: widget.beiAenderung == null ? null : (_) => widget.beiAenderung!(),
        style: widget.schrift,
        // Das Auge macht das Feld hoeher als eine Zeile; ohne das hier sass
        // der Text oben am Rand.
        textAlignVertical: TextAlignVertical.center,
        decoration: InputDecoration(
          border: widget.rahmenlos ? InputBorder.none : null,
          filled: widget.rahmenlos ? false : null,
          hintText: widget.hinweis,
          hintStyle: widget.hinweisSchrift,
          hintMaxLines: 1,
          suffixIconConstraints: const BoxConstraints(
              minWidth: Masse.antippMass, minHeight: Masse.antippMass),
          // KEIN IconButton: der stuende im Tab-Weg zwischen den beiden
          // Passwortfeldern, und Tab nach dem ersten Feld landete im Auge.
          suffixIcon: Semantics(
            button: true,
            container: true,
            enabled: widget.aktiv,
            label: _sichtbar ? widget.verbergenText : widget.zeigenText,
            child: GestureDetector(
              key: const ValueKey('passwort-auge'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.aktiv ? () => setState(() => _sichtbar = !_sichtbar) : null,
              child: SizedBox(
                width: Masse.antippMass,
                height: Masse.antippMass,
                child: Icon(
                    _sichtbar ? Icons.visibility_off : Icons.visibility,
                    size: 18,
                    color: widget.augeFarbe),
              ),
            ),
          ),
        ),
      );
}
