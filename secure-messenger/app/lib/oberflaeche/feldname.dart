// feldname.dart — ein Textfeld behaelt fuer die Vorlesehilfe seinen Namen.
//
// Der Hinweis im leeren Feld ("Nachricht", "Passwort") ist zugleich sein Name.
// Sobald etwas darin steht, verschwindet er, und wer zurueckspringt, hoerte nur
// noch den Inhalt (Funktionstest vom 25.12.2026, B-004).

import 'package:flutter/material.dart';

/// [feld] mit [name], solange der Hinweis darin nicht zu sehen ist. Vorher nicht,
/// sonst kaeme derselbe Name zweimal.
class Feldname extends StatelessWidget {
  const Feldname(this.name, this.feld, {super.key});

  final String name;
  final TextField feld;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: feld.controller!,
        child: feld,
        // EIN EIGENER HALT: sonst ginge das Feld in dem der ganzen Seite auf.
        builder: (_, kind) => Semantics(
            container: true,
            label: feld.controller!.text.isEmpty ? null : name,
            child: kind),
      );
}
