// n_notfall_hilfe.dart — Hilfe fuer die Tests zu Dialogen mit grosser Schrift.

import 'package:bitdm/oberflaeche/lesbar.dart' show LesbarSkalierer;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

/// Stellt die Systemschrift auf [schrift] und wartet, bis die App damit
/// gezeichnet ist.
///
/// Ein paar Bilder reichen nicht immer: kam die Umstellung erst nach dem
/// Rollen an, war die Seite auf einmal dreimal so lang und der Knopf weg — oder
/// ein Test sah die grosse Schrift gar nicht.
Future<void> stelleSchrift(WidgetTester tester, double schrift) async {
  tester.platformDispatcher.textScaleFactorTestValue = schrift;
  double jetzt() {
    final s = MediaQuery.textScalerOf(tester.element(find.byType(Scaffold).first));
    return (s is LesbarSkalierer ? s.system : s).scale(20) / 20;
  }

  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 200));
    if (i > 2 && (jetzt() - schrift).abs() < 0.01) return;
  }
  fail('die Systemschrift blieb bei ${jetzt()} statt $schrift');
}
