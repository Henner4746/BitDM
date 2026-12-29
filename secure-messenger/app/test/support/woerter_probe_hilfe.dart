// woerter_probe_hilfe.dart — durch den Einstieg, fuer alle Tests, die nur an
// ihm vorbei wollen, und die Antworten fuer die Wortabfrage.
//
// Seit 27.12.2026 sind es drei Schritte (lib/oberflaeche/home/einstieg.dart):
// "GET STARTED" tippt der Test selbst, [bisInDieChats] geht von den zwoelf
// Woertern bis in die Chatliste.
//
// "I WROTE THEM DOWN" UND NICHT "LATER": sonst steht ueber den Chats die Karte
// "Save your twelve words", und nach der ersten Antwort kommt eine Frage, die
// diese Tests nicht erwarten. Was "Later" tut, prueft einstieg_test.dart.
//
// Die Wortabfrage gibt es nur noch in den Einstellungen; [beantworteProbe]
// beantwortet sie ueber denselben Weg wie ein Mensch.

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

/// Tippt auf den Knopf mit dem Schluessel [k], auch wenn er noch unter dem
/// Rand liegt.
Future<void> _tippe(WidgetTester tester, String k) async {
  final f = find.byKey(ValueKey(k));
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(f);
}

/// Schritt 2: tippt "I WROTE THEM DOWN" ([spaeter]: "LATER"). Danach steht
/// Schritt 3 da; das Pumpen bleibt beim Aufrufer.
Future<void> woerterNotiert(WidgetTester tester, {bool spaeter = false}) async {
  final st = tester.widget<Home>(find.byType(Home)).state;
  expect(st.frischePhrase, isNotEmpty,
      reason: 'wir stehen nicht auf den zwoelf Woertern');
  // Die Sperre gegen den Doppeltipp auf "Get started" ist eine Zeit und keine
  // Zahl von Bildern (doppeltipp.dart).
  await tester.pump(const Duration(milliseconds: 350));
  await _tippe(tester, spaeter ? 'woerter-spaeter' : 'woerter-aufgeschrieben');
}

/// Schritt 2 und 3: die Woerter bestaetigt, den ersten Kontakt uebersprungen.
/// Danach steht die Chatliste da.
Future<void> bisInDieChats(WidgetTester tester, {bool spaeter = false}) async {
  await woerterNotiert(tester, spaeter: spaeter);
  await tester.pump(const Duration(milliseconds: 600));
  await _tippe(tester, 'erstkontakt-weiter');
  await tester.pump(const Duration(milliseconds: 600));
}
