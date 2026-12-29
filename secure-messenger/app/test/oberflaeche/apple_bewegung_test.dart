// apple_bewegung_test.dart — das Thema "Glas": Menues wachsen aus ihrem Knopf, Listen geben am
// Ende nach.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart' show liquidGlassId;
import 'package:bitdm/oberflaeche/glas_bewegung.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/glas_buehne.dart';
import '../support/uebungsverlauf.dart';

void main() {
  testWidgets('WAS WAECHST, BLEIBT AN SEINEM KNOPF und nimmt dort Tipps an', (tester) async {
    final weite = AnimationController(vsync: const TestVSync(), value: .5);
    addTearDown(weite.dispose);
    Offset? getippt;
    Widget baue(Offset? punkt) => Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 100, top: 100),
              child: WaechstAus(
                punkt: punkt,
                weite: weite,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => getippt = d.localPosition,
                  child: const SizedBox(key: ValueKey('menue'), width: 200, height: 300),
                ),
              ),
            ),
          ),
        );
    Rect lage() => tester.getRect(find.byKey(const ValueKey('menue')));

    // Knopf unter der linken unteren Ecke: die bleibt stehen.
    await tester.pumpWidget(baue(const Offset(110, 450)));
    expect(lage().bottom, 400);
    expect(lage().left, closeTo(105, .01));
    expect(lage().size, const Size(100, 150));
    await tester.tapAt(lage().center);
    expect(getippt, const Offset(100, 150));

    // Ohne Knopf aus der Mitte.
    await tester.pumpWidget(baue(null));
    expect(lage().center, const Offset(200, 250));

    weite.value = 1;
    await tester.pump();
    expect(lage(), const Rect.fromLTWH(100, 100, 200, 300));
  });

  for (final (thema, gibtNach) in [(liquidGlassId, true), ('nocturne', false)]) {
    testWidgets('AM ENDE EINER LISTE GIBT DER INHALT NACH, und abgewaehlt nicht mehr ($thema)',
        (tester) async {
      final kern = FakeMessengerCore()..simulateExistingIdentity = true;
      final st = AppState(kern);
      await aufDerBuehne(tester, st, () async {
        await tester.runAsync(() => Uebungsverlauf(st, kern).fuelle());
        await tester.runAsync(
            () => st.setzeEinstellungen(st.einstellungen.copyWith(thema: thema)));
        await warteKurz(tester);
        await warteKurz(tester);
        final liste = find
            .byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down)
            .hitTestable()
            .first;
        final stelle = tester.state<ScrollableState>(liste).position;
        final finger = await tester.startGesture(tester.getCenter(liste));
        await finger.moveBy(const Offset(0, 30));
        await finger.moveBy(const Offset(0, 90));
        expect(stelle.pixels, gibtNach ? lessThan(-10) : 0);
        await finger.up();
        await warteKurz(tester);
        await warteKurz(tester);
        expect(stelle.pixels, 0);
      });
      st.dispose();
    });
  }
}
