// DAS SCHREIBFELD BLEIBT UEBER DER TASTATUR, auch quer, mit Antwort, geplanter Nachricht und
// grosser Schrift (Funktionstest vom 25.12.2026, AP-038). In Glas prueft das glas_hand_test.dart.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/masse.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/verlauf_hilfe.dart';
import '../support/zeit_kern.dart';

void main() {
  late ZeitKern kern;
  late AppState st;

  setUpAll(ladeEchteSchriften);
  setUp(() {
    meldeFensterkanal();
    kern = ZeitKern();
    st = AppState(kern)..funk = FunkAttrappe();
  });
  tearDown(() {
    raeumeFensterkanal();
    st.dispose();
  });

  Finder mit(String k) => find.byKey(ValueKey(k));

  // iPhone SE und ein schmales Android, dazu je die Tastatur.
  for (final (groesse, tastatur) in const [(Size(667, 375), 209.0), (Size(800, 360), 200.0)]) {
    for (final schrift in const [1.0, 1.35, 2.0, 3.1]) {
      testWidgets(
          'QUER MIT TASTATUR, ANTWORT UND GEPLANTER NACHRICHT: das Feld ist ganz zu sehen, '
          '${groesse.width.toInt()}x${groesse.height.toInt()}, Schrift $schrift', (tester) async {
        stelleGroesse(tester, const Size(411, 891));
        await bisZumPartner(tester, st, kern);
        await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'de'));
        final um = DateTime.now().add(const Duration(hours: 3)).toUtc();
        kern.verlauf
          ..add(kern.baue('Hallo du', id: 'frage'))
          ..add(Message(
              id: 'plan', chatId: kern.partner!, senderId: 'ich', text: 'Plan',
              isMine: true, timestamp: um, geplantFuer: um, status: MessageStatus.sending));
        await oeffnePartner(tester);
        expect(mit('geplant-leiste'), findsOneWidget);
        await tester.longPress(zeileMit('Hallo du').last);
        await warte(tester, 600);
        await tester.tap(find.text('Antworten'));
        await warte(tester, 600);

        stelleGroesse(tester, groesse);
        tester.platformDispatcher.textScaleFactorTestValue = schrift;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.showKeyboard(mit('schreibfeld'));
        tester.view.viewInsets = FakeViewPadding(bottom: tastatur);
        await warte(tester, 600);
        expect(tester.takeException(), isNull);

        final frei = groesse.height - tastatur;
        for (final f in [mit('schreibfeld'), mit('plus-knopf')]) {
          final r = tester.getRect(f);
          expect(r.top, greaterThanOrEqualTo(0), reason: '$f');
          expect(r.bottom, lessThanOrEqualTo(frei + .5), reason: '$f liegt hinter der Tastatur');
        }
        expect(tester.getSize(mit('eingabezeile')).height,
            greaterThanOrEqualTo(Masse.eingabeHoehe + 8));
        // Worauf man antwortet, steht dabei noch da.
        expect(find.textContaining('Hallo du').hitTestable(), findsWidgets);
        // Der Plan weicht hier. Er steht auch im Verlauf.
        expect(mit('geplant-leiste'), findsNothing);
        expect(tester.testTextInput.isVisible, isTrue);

        // Hochkant wieder alles, und das Feld behielt, was darin stand.
        await tester.enterText(mit('schreibfeld'), 'mitten im Satz');
        tester.platformDispatcher.clearTextScaleFactorTestValue();
        tester.view.resetViewInsets();
        stelleGroesse(tester, const Size(411, 891));
        await warte(tester, 600);
        expect(tester.takeException(), isNull);
        expect(mit('geplant-leiste').hitTestable(), findsOneWidget);
        expect(find.text('mitten im Satz'), findsOneWidget);
        expect(mit('info-knopf').hitTestable(), findsOneWidget);
        await warte(tester, 2400);
      });
    }
  }
}
