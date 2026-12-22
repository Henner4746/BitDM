// woerter_probe_hilfe.dart — durch "I WROTE THEM DOWN" und die Kontrolle
// danach, fuer alle Tests, die nur am Einstieg vorbei wollen.
//
// Seit 20.12.2026 geht "I WROTE THEM DOWN" nicht mehr sofort zu "Secure this
// device": erst fragt die App drei zufaellige Stellen der zwoelf Woerter ab
// (lib/core/woerter_probe.dart), dann steht der freiwillige naechste Schritt
// da. Diese Hilfe beantwortet die Fragen RICHTIG — ueber denselben Weg wie
// ein Mensch, mit den Woertern, die eben auf dem Bildschirm standen — und
// tippt "Continue". Danach steht der Test dort, wo er vorher nach dem einen
// Tipp stand; das Pumpen danach bleibt beim Aufrufer.
//
// NICHT "Later": das merkte sich eine Erinnerung fuer den naechsten Start
// (AppPreferences.woerterPruefen), und Tests mit Neustart saehen dann einen
// Dialog, den sie nicht erwarten.

import 'package:bitdm/oberflaeche/home.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Fragen der Kontrolle: `probe-frage-<k>-<stelle>`.
final Finder probeFragen = find.byWidgetPredicate((w) {
  final k = w.key;
  return k is ValueKey<String> && k.value.startsWith('probe-frage-');
});

/// Beantwortet die offene Kontrolle mit [woerter]: je Frage das Wort an der
/// gefragten Stelle — oder, mit [falsch], ein anderes der vier.
Future<void> beantworteProbe(WidgetTester tester, List<String> woerter,
    {bool falsch = false}) async {
  final fragen = probeFragen.evaluate().map((e) => e.widget.key!).toList();
  expect(fragen, isNotEmpty, reason: 'keine Kontrolle offen');
  for (final schluessel in fragen) {
    final teile = (schluessel as ValueKey<String>).value.split('-');
    final k = teile[2];
    final richtig = woerter[int.parse(teile[3])];
    var wahl = find.byKey(ValueKey('probe-wahl-$k-$richtig'));
    if (falsch) {
      wahl = find.byWidgetPredicate((w) {
        final s = w.key;
        return s is ValueKey<String> &&
            s.value.startsWith('probe-wahl-$k-') &&
            s.value != 'probe-wahl-$k-$richtig';
      }).first;
    }
    await tester.ensureVisible(wahl);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(wahl);
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Tippt "I WROTE THEM DOWN", besteht die Kontrolle und tippt "Continue".
Future<void> woerterNotiert(WidgetTester tester) async {
  final st = tester.widget<Home>(find.byType(Home)).state;
  final woerter = List<String>.of(st.frischePhrase ?? const <String>[]);
  expect(woerter, isNotEmpty, reason: 'wir stehen nicht auf den zwoelf Woertern');

  // Im Fenster steht der Knopf unter den Woertern und rollt mit.
  await tester.ensureVisible(find.text('I WROTE THEM DOWN'));
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(find.text('I WROTE THEM DOWN'));
  await tester.pump(const Duration(milliseconds: 400));
  await beantworteProbe(tester, woerter);

  final pruefen = find.byKey(const ValueKey('probe-pruefen'));
  await tester.ensureVisible(pruefen);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(pruefen);
  await tester.pump(const Duration(milliseconds: 400));

  final weiter = find.byKey(const ValueKey('probe-weiter'));
  expect(weiter, findsOneWidget, reason: 'die Kontrolle ist nicht bestanden');
  await tester.ensureVisible(weiter);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(weiter);
}
