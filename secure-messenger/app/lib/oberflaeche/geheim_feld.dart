// geheim_feld.dart — ein Textfeld fuer Passwoerter, mit Auge zum Anzeigen.
//
// EIN FELD FUER ALLE PASSWOERTER. Bis 22.12.2026 baute jede Stelle ihr eigenes
// (Sperrbildschirm, App-Passwort, Panik-Wort, Codewort), und keines liess sich
// aufdecken: wer ein langes Passwort zweimal blind tippt, vertippt sich, und
// "Die beiden Eingaben sind verschieden" sagt nicht, wo.
//
// Verdeckt ist der Anfang. Aufgedeckt wird nur, solange das Feld steht — beim
// naechsten Oeffnen ist es wieder verdeckt.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/fenster.dart';
import '../masse.dart';
import 'apple_stil.dart';
import 'apple_zeichen.dart';
import 'eingabetaste.dart';
import 'feldname.dart';
import 'm3_stil.dart';
import 'm3_teile.dart';
import 'retro_stil.dart';
import 'retro_zeichen.dart';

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
    this.luftUnten,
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

  /// Wie viel unter dem Feld mit ins Bild rollt, wenn die Tastatur kommt.
  final double? luftUnten;

  /// Eingabetaste. DER FOKUS BLEIBT dabei im Feld: scheitert, was dann
  /// geschieht, soll man gleich weitertippen koennen.
  final VoidCallback? beiFertig;
  final VoidCallback? beiAenderung;

  @override
  State<GeheimFeld> createState() => _GeheimFeldState();
}

class _GeheimFeldState extends State<GeheimFeld> {
  bool _sichtbar = false;

  /// Das Feld, in dem gerade verdeckt getippt wird. Eins fuer alle: springt die
  /// Schreibmarke ins zweite, meldet das erste sein Ende womoeglich danach.
  static _GeheimFeldState? _dran;

  FocusNode? _eigener;
  FocusNode get _fokus => widget.fokus ?? (_eigener ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _fokus.addListener(_melde);
  }

  @override
  void didUpdateWidget(GeheimFeld alt) {
    super.didUpdateWidget(alt);
    if (alt.fokus == widget.fokus) return;
    (alt.fokus ?? _eigener)?.removeListener(_melde);
    _fokus.addListener(_melde);
  }

  @override
  void dispose() {
    _fokus.removeListener(_melde);
    _eigener?.dispose();
    _setze(false);
    super.dispose();
  }

  void _melde() => _setze(_fokus.hasFocus && !_sichtbar);

  /// VERDECKT HEISST AUCH FUER DIE BEDIENUNGSHILFEN VERDECKT. Am Mac gab Flutter ihnen
  /// beim Tippen den Klartext (VerdecktesFeld.swift).
  void _setze(bool an) {
    if (an == identical(_dran, this)) return;
    _dran = an ? this : null;
    unawaited(Fenster.verdeckt(an));
  }

  @override
  Widget build(BuildContext context) {
    // Eine Maus trifft auch, was kleiner ist als ein Finger.
    final apple = AppleStil.von(context) != null;
    final auge = apple ? 34.0 : Masse.antippMass;
    final umschalten = widget.aktiv
        ? () {
            setState(() => _sichtbar = !_sichtbar);
            _melde();
          }
        : null;
    Widget angesagt(Widget? bild, {bool tippen = false}) => Semantics(
          button: true,
          container: true,
          enabled: widget.aktiv,
          label: _sichtbar ? widget.verbergenText : widget.zeigenText,
          onTap: tippen ? umschalten : null,
          child: bild,
        );
    // AM MAC STEHT DAS AUGE FUER VOICEOVER NEBEN DEM FELD: was darin liegt, reicht Flutter dort
    // nicht weiter, und der Knopf war nicht zu finden (AP-032). Zu sehen ist es wie ueberall.
    final daneben = !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;
    final feld = Feldname(widget.hinweis, TextField(
        autofillHints: ausfuellen,
        key: widget.feldKey,
        controller: widget.controller,
        focusNode: _fokus,
        autofocus: widget.autofokus,
        scrollPadding: EdgeInsets.fromLTRB(20, 20, 20, widget.luftUnten ?? 20),
        enabled: widget.aktiv,
        obscureText: !_sichtbar,
        // AUCH AUFGEDECKT: die Tastatur soll ein Passwort weder verbessern
        // noch sich merken.
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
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
          // In "Liquid Glass" neben der Schreibmarke, nicht darunter.
          hint: apple
              ? Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Text(widget.hinweis, maxLines: 1, style: widget.hinweisSchrift))
              : null,
          hintText: apple ? null : widget.hinweis,
          hintStyle: widget.hinweisSchrift,
          hintMaxLines: 1,
          contentPadding: apple && widget.rahmenlos ? const EdgeInsets.symmetric(vertical: 7) : null,
          suffixIconConstraints: BoxConstraints(minWidth: auge, minHeight: auge),
          // KEIN IconButton: der stuende im Tab-Weg zwischen den beiden
          // Passwortfeldern, und Tab nach dem ersten Feld landete im Auge.
          suffixIcon: (daneben ? (Widget? w) => ExcludeSemantics(child: w) : angesagt)(
            GestureDetector(
              key: const ValueKey('passwort-auge'),
              behavior: HitTestBehavior.opaque,
              onTap: umschalten,
              child: SizedBox(
                width: auge,
                height: auge,
                child: RetroStil.von(context) != null
                    ? Center(child: RetroZeichen(_sichtbar ? 'auge.zu' : 'auge', groesse: 24))
                    : M3Stil.von(context) != null
                    ? Center(
                        child: M3Zeichen(_sichtbar ? 'eye.slash' : 'eye', farbe: widget.augeFarbe))
                    : apple
                    ? Center(
                        child: Zeichen(_sichtbar ? 'eye.slash' : 'eye',
                            groesse: 13, farbe: widget.augeFarbe))
                    : Icon(
                    _sichtbar ? Icons.visibility_off : Icons.visibility,
                    size: 18,
                    color: widget.augeFarbe),
              ),
            ),
          ),
        ),
      ));
    if (!daneben) return feld;
    return Stack(fit: StackFit.passthrough, children: [
      feld,
      Positioned(
          right: 0, top: 0, bottom: 0, width: auge, child: angesagt(null, tippen: true)),
    ]);
  }
}
