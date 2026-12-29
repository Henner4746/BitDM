// browser_menue_test.dart — das Rechtsklickmenue des Browsers ist genau dort
// aus, wo die App ihr eigenes zeigt, und sonst an.

import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:bitdm/oberflaeche/browser_menue.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('beim Darueberfahren aus, beim Verlassen und Verschwinden wieder an',
      (tester) async {
    final getan = <String>[];
    var da = true;
    late StateSetter setze;
    Widget stelle(String name) => OhneBrowserMenue(
          imBrowser: true,
          aus: () async => getan.add('aus'),
          an: () async => getan.add('an'),
          child: SizedBox(width: 100, height: 50, child: Text(name)),
        );
    await tester.pumpWidget(MaterialApp(
      home: Material(child: StatefulBuilder(builder: (_, s) {
        setze = s;
        return Column(children: [
          if (da) ...[stelle('eins'), stelle('zwei')],
          const SizedBox(height: 50, child: TextField(maxLines: null, expands: true)),
        ]);
      })),
    ));
    final maus = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(maus.removePointer);
    await maus.addPointer(location: const Offset(700, 500));
    expect(getan, isEmpty);

    await maus.moveTo(tester.getCenter(find.text('eins')));
    await tester.pump();
    expect(getan, ['aus']);
    await maus.moveTo(tester.getCenter(find.text('zwei')));
    await tester.pump();
    expect(getan.last, 'aus', reason: 'von einer Stelle zur naechsten bleibt es aus');
    await maus.moveTo(const Offset(700, 500));
    await tester.pump();
    expect(getan.last, 'an');

    await maus.moveTo(tester.getCenter(find.text('eins')));
    await tester.pump();
    expect(getan.last, 'aus');
    setze(() => da = false);
    await tester.pump();
    expect(getan.last, 'an', reason: 'die Stelle ist weg, die Felder sind noch da');
  });

  testWidgets('ausserhalb des Browsers tut es nichts', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: OhneBrowserMenue(
            aus: () => fail('nur im Browser'),
            an: () => fail('nur im Browser'),
            child: const Text('eins'))));
    final maus = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(maus.removePointer);
    await maus.addPointer(location: tester.getCenter(find.text('eins')));
    await tester.pump();
  });

  // Wer eine neue Stelle mit Rechtsklick baut, soll daran denken.
  test('jeder eigene Rechtsklick steht unter OhneBrowserMenue', () {
    for (final f in Directory('lib/oberflaeche').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      // "Liquid Glass" gibt es nur am Mac, nie im Browser.
      if (f.uri.pathSegments.last.startsWith('apple_')) continue;
      // Die Bausteine von "Material" und "Retro" reichen den Rechtsklick nur weiter; darum steht es
      // beim Rufer.
      if (const {'m3_teile.dart', 'retro_teile.dart'}.contains(f.uri.pathSegments.last)) continue;
      final s = f.readAsStringSync();
      final rechts = 'onSecondaryTap'.allMatches(s).length;
      final ohne = f.path.endsWith('browser_menue.dart')
          ? rechts
          : 'OhneBrowserMenue('.allMatches(s).length;
      expect(ohne, greaterThanOrEqualTo(rechts), reason: f.path);
    }
  });
}
