// randwisch_test.dart — am iPhone fuehrt Wischen vom linken Rand zurueck, auch in den Themen
// ohne Glas (AP-041). In "Liquid Glass" prueft es glas_hand_test.dart.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/glas_buehne.dart';

void main() {
  late AppState st;

  setUp(() => st = AppState(FakeMessengerCore()..simulateExistingIdentity = true));
  tearDown(() => st.dispose());

  Future<void> auf(WidgetTester tester, Future<void> Function() pruefe,
          {TargetPlatform art = TargetPlatform.iOS}) =>
      aufDerBuehne(tester, st, pruefe,
          art: art, groesse: const Size(393, 852), thema: 'nocturne');

  Future<void> wische(WidgetTester tester, double weit, {double von = 6}) async {
    final g = await tester.startGesture(Offset(von, 440));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(Offset(weit / 10, 0));
      await tester.pump(const Duration(milliseconds: 30));
    }
    // Der Finger steht: kein Schwung.
    await g.moveBy(const Offset(.01, 0), timeStamp: const Duration(seconds: 5));
    await g.up(timeStamp: const Duration(seconds: 6));
    await warteKurz(tester);
  }

  final feld = find.byKey(const ValueKey('schreibfeld'));

  Future<void> inDenChat(WidgetTester tester) async {
    await tester.tap(find.byKey(ValueKey('chat-${st.aktiveKontakte.first.id}')));
    await warteKurz(tester);
    expect(feld, findsOneWidget);
  }

  testWidgets('AUS DEM CHAT: kurz gewischt bleibt er offen, weit fuehrt zur Liste', (tester) async {
    await auf(tester, () async {
      await inDenChat(tester);
      await wische(tester, 40);
      expect(feld, findsOneWidget);
      await wische(tester, 200);
      expect(feld, findsNothing);
      expect(find.byKey(ValueKey('chat-${st.aktiveKontakte.first.id}')), findsOneWidget);
    });
  });

  testWidgets('AUS DER HILFE: erst zu den Einstellungen, dort bleibt es', (tester) async {
    await auf(tester, () async {
      await tester.tap(find.text('EINSTELLUNGEN'));
      await warteKurz(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('hilfe-zeile')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(const ValueKey('hilfe-zeile')));
      await warteKurz(tester);
      expect(find.byKey(const ValueKey('hilfe-lupe')), findsOneWidget);
      await wische(tester, 200);
      expect(find.byKey(const ValueKey('hilfe-lupe')), findsNothing);
      expect(find.byKey(const ValueKey('einst-uebersicht')), findsOneWidget);
    });
  });

  testWidgets('NICHT AUS DER MITTE, und der Streifen nimmt keinen Tipp weg', (tester) async {
    await auf(tester, () async {
      await inDenChat(tester);
      await wische(tester, 200, von: 120);
      expect(feld, findsOneWidget);
      // Das ‹ liegt zum Teil unter dem Streifen.
      await tester.tapAt(Offset(18, tester.getCenter(find.text('‹')).dy));
      await warteKurz(tester);
      expect(feld, findsNothing);
    });
  });

  testWidgets('UNTER ANDROID nichts davon: dort hat das System die Geste', (tester) async {
    await auf(tester, art: TargetPlatform.android, () async {
      await inDenChat(tester);
      await wische(tester, 200);
      expect(feld, findsOneWidget);
    });
  });
}
