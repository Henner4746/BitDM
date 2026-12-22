// markierbar.dart — Text zum Markieren, den auch ein Vorleseprogramm liest.
//
// Im Browser macht Flutter aus einem SelectableText ein Eingabefeld ohne
// Namen und ohne Inhalt: der Code fuer ein neues Geraet und die ganze ID
// waren dort fuer ein Vorleseprogramm leer (Nachpruefung vom 22.12.2026).
// Auf Android und am PC liest es den Text von selbst.

import 'package:flutter/material.dart';

import '../core/browser/im_browser.dart';

Widget markierbar(String text, {Key? key, TextStyle? style, TextAlign? textAlign}) {
  final feld = SelectableText(text, key: key, style: style, textAlign: textAlign);
  if (!imBrowser) return feld;
  return Semantics(
      container: true, label: text, child: ExcludeSemantics(child: feld));
}
