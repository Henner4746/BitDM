// eingabetaste.dart — was ein Feld bei der Eingabetaste meldet, das danach
// weiter gebraucht wird (Schreibfeld, Passwortfeld).
import 'package:flutter/services.dart' show TextInputAction, TextInputType;

import '../core/browser/im_browser.dart';

/// [sonst] ueberall ausser im Browser, dort `none`.
///
/// MIT VORLESEHILFE GING IM BROWSER NUR DIE ERSTE NACHRICHT HINAUS (Testlauf
/// vom 22.12.2026). Bei "send", "done" und "next" haelt Flutter das Feld fuer
/// fertig und baut, wenn es den Fokus behaelt, die Verbindung zur Tastatur neu
/// auf (editable_text.dart, `_restartConnectionIfNeeded`). Mit eingeschalteter
/// Vorlesehilfe IST das Feld ein <textarea> im Semantikbaum. Der Neuaufbau
/// nimmt ihm mit einem Bild Verspaetung den Fokus und meldet es nie wieder an:
/// Flutter zeigt weiter die Schreibmarke, aber kein Buchstabe kommt mehr an,
/// und auch ein Klick ins Feld half nicht.
///
/// Bei `none` baut Flutter nichts neu auf. Gemeldet wird die Taste trotzdem.
TextInputAction? eingabeAktion(TextInputAction? sonst) =>
    imBrowser ? TextInputAction.none : sonst;

/// Die Tastatur fuer ein Feld mit mehreren Zeilen.
///
/// AM RECHNER "text", weil die Eingabetaste dort abschickt. IM BROWSER NICHT: aus
/// "text" wird ein <input>, und das wirft jeden Umbruch weg — Umschalt+Eingabe tat
/// nichts, und aus eingefuegten Zeilen wurde eine (Funktionstest vom 25.12.2026,
/// B-009). Dass die Eingabetaste trotzdem keine Zeile macht, sagt [eingabeAktion].
TextInputType mehrzeilig({required bool amRechner}) =>
    amRechner && !imBrowser ? TextInputType.text : TextInputType.multiline;

/// Fuer [TextField.autofillHints], in JEDEM Textfeld (test/oberflaeche/ausfuellen_test.dart).
///
/// IM BROWSER GAR NICHT ANBIETEN (null). Flutter legt ein Feld, das der Browser
/// ausfuellen darf, in ein eigenes Formular und haelt das fest, bis die Seite neu laedt.
/// BitDM hat dort nichts zum Ausfuellen, also geht das Feld, sobald man fertig ist.
/// Sonst Flutters Vorgabe.
List<String>? get ausfuellen => imBrowser ? null : const <String>[];
