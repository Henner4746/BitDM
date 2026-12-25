// Nach rechts wischen antwortet (chat_gesten.dart), mit dem Finger, auch im
// Browser eines Handys (Funktionstest vom 25.12.2026, B-014).

import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/oberflaeche/browser_menue.dart';
import 'package:bitdm/oberflaeche/chat_gesten.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';

void main() {
  tearDown(() => imBrowserFuerTests = null);

  for (final (browser, plattform) in [
    (false, TargetPlatform.android),
    (true, TargetPlatform.android),
    (true, TargetPlatform.iOS),
    (true, TargetPlatform.linux),
  ]) {
    aufPlattform('WISCHEN ANTWORTET: ${browser ? 'Browser' : 'App'} auf ${plattform.name}',
        (tester) async {
      imBrowserFuerTests = browser;
      final st = await starteApp(tester, groesse: const Size(390, 844));
      await oeffneDemoChat(tester);
      final blase = find.text('Did you get the file?').last;
      final vorher = tester.getTopLeft(blase).dx;
      final finger = await tester.startGesture(tester.getCenter(blase));
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(const Offset(12, 0));
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(tester.getTopLeft(blase).dx, greaterThan(vorher + 40));
      await finger.up();
      await warte(tester);
      expect(find.text('Did you get the file?'), findsNWidgets(2),
          reason: 'die Nachricht steht noch einmal ueber der Eingabe');
      expect(st.offeneUnterhaltung, isNotNull);
    }, plattform: plattform);
  }

  // DER TEIL, DEN DER TEST OBEN NICHT SIEHT: im echten Browser liegt noch etwas um
  // die Blase (browser_menue.dart), und das liess die Beruehrung nicht hinaus.
  testWidgets('MIT DEM BROWSERMENUE DAZWISCHEN geht beides: wischen und ueberfahren',
      (tester) async {
    var antworten = 0;
    await tester.pumpWidget(MaterialApp(
        home: Center(
            child: ZeileMitMenueknopf(
      rechts: false,
      knopf: const Text('Menue'),
      blase: WischZumAntworten(
        onAntworten: () => antworten++,
        pfeilFarbe: Colors.black,
        child: OhneBrowserMenue(
          imBrowser: true,
          an: () async {},
          aus: () async {},
          child: GestureDetector(
              onLongPress: () {}, child: const SizedBox(width: 200, height: 50, child: Text('Blase'))),
        ),
      ),
    ))));
    await tester.drag(find.text('Blase'), const Offset(90, 0));
    await tester.pumpAndSettle();
    expect(antworten, 1);

    final maus = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await maus.addPointer(location: Offset.zero);
    addTearDown(maus.removePointer);
    await maus.moveTo(tester.getCenter(find.text('Blase')));
    await tester.pump();
    expect(find.text('Menue'), findsOneWidget);
  });
}
