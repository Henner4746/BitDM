// sende_stelle.dart — wo ein Test auf Senden oder Aufnahme tippt.
//
// Seit 22.12.2026 ist der Platz am Ende der Eingabezeile 48 mal 48 Punkte
// gross. Der Sprungknopf der Entwicklerfassung (kDebugMode, home.dart) liegt
// darueber und laesst nur den untersten Streifen frei.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Von der linken oberen Ecke des Knopfs aus.
const amSendeRand = Offset(8, 46);

/// Tippt auf die Aufnahme ('mikro-bereit') oder das Senden daran
/// ('mikro-laeuft').
Future<void> tippeMikro(WidgetTester tester, [String schluessel = 'mikro-bereit']) =>
    tester.tapAt(tester.getTopLeft(find.byKey(ValueKey(schluessel))) + amSendeRand);
