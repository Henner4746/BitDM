// im_browser.dart — laeuft BitDM gerade im Browser?
//
// WARUM NICHT UEBERALL kIsWeb: das ist eine Konstante, und in `flutter test`
// ist sie immer false. Was nur im Browser zu sehen ist (die Startseite nach
// einem Verlust, der Passwort-Schritt), liesse sich dort nie pruefen. Diese
// Weiche sagt im Betrieb genau dasselbe wie kIsWeb und laesst sich im Test
// umstellen.
//
// NUR FUER ANZEIGE UND ABLAUF. Wer danach eine Funktion aus browser_zugang.dart
// ruft, nimmt weiter kIsWeb: die gibt es ausserhalb des Browsers nicht.

import 'package:flutter/foundation.dart' show ValueNotifier, kIsWeb;

/// Nur fuer Tests: true tut so, als liefe die App im Browser.
bool? imBrowserFuerTests;

/// Ob BitDM im Browser laeuft.
bool get imBrowser => imBrowserFuerTests ?? kIsWeb;

/// Ob der Browser zugesagt hat, die Daten von BitDM nicht von selbst
/// wegzuraeumen (`browserSpeicherBehalten`). null: noch nicht gefragt.
final ValueNotifier<bool?> speicherZusage = ValueNotifier<bool?>(null);
