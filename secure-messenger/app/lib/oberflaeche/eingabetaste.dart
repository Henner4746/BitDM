// eingabetaste.dart — was ein Feld bei der Eingabetaste meldet, das danach
// weiter gebraucht wird (Schreibfeld, Passwortfeld).
import 'package:flutter/services.dart' show TextInputAction;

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
