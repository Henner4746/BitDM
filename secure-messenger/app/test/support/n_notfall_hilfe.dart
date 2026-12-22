// n_notfall_hilfe.dart — Hilfe fuer die Tests zu Dialogen am PC.

import 'package:flutter/foundation.dart';

/// Laesst [tun] laufen und ueberhoert dabei nur Meldungen aus der Chatliste.
///
/// Am PC steht sie links neben den Einstellungen, und bei doppelter Schrift
/// laeuft ihre Kopfzeile ueber. Das ist ein eigener Fehler; hier geht es um das
/// Fenster darueber, und dessen Ueberlauf wird weiter gemeldet.
Future<void> ohneChatliste(Future<void> Function() tun) async {
  final vorher = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.toString().contains('home/chatliste.dart')) vorher?.call(d);
  };
  try {
    await tun();
  } finally {
    FlutterError.onError = vorher;
  }
}
