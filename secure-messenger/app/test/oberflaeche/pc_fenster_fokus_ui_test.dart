// pc_fenster_fokus_ui_test.dart — was Home aus `inactive` macht, je Plattform.
//
// Am PC heisst `inactive`: das Fenster ist offen, hat aber den Fokus verloren.
// Home reicht das als `fensterFokus(false)` an den Zustand weiter, damit eine
// neue Nachricht sich meldet (test/core/pc_fenster_fokus_test.dart). Auf dem
// Telefon heisst `inactive` dagegen "ein Systemdialog liegt darueber" — dort
// bleibt alles, wie es war (home_lebenszyklus_test.dart, C1).

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeMessengerCore kern;
  late AppState st;

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    bote().setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = FakeMessengerCore();
    st = AppState(kern);
  });

  tearDown(() {
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> starte(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    // Der Lebenszyklus haengt am Binding und ueberdauert den einzelnen Test.
    addTearDown(() =>
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
  }

  Future<void> zustand(WidgetTester tester, AppLifecycleState z) async {
    tester.binding.handleAppLifecycleStateChanged(z);
    await warte(tester);
  }

  for (final plattform in [TargetPlatform.windows, TargetPlatform.linux]) {
    testWidgets('${plattform.name}: Fokus weg heisst melden, nicht sperren',
        (tester) async {
      // MUTATION: in home.dart den `inactive`-Zweig wieder auf `break` setzen.
      debugDefaultTargetPlatformOverride = plattform;
      try {
        await starte(tester);
        expect(st.fensterImFokus, isTrue);

        await zustand(tester, AppLifecycleState.inactive);
        expect(st.fensterImFokus, isFalse,
            reason: 'das Fenster hinter dem Browser zaehlte weiter als angesehen');
        expect(st.gesperrt, isFalse);

        await zustand(tester, AppLifecycleState.resumed);
        expect(st.fensterImFokus, isTrue,
            reason: 'zurueck im Fenster, aber der Zustand weiss es nicht');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('Android: inactive (Systemdialog) laesst den Fokus, wie er war',
      (tester) async {
    // Im Widget-Test meldet Flutter android.
    await starte(tester);
    await zustand(tester, AppLifecycleState.inactive);
    expect(st.fensterImFokus, isTrue,
        reason: 'auf dem Telefon ist inactive kein Fokusverlust');
    await zustand(tester, AppLifecycleState.resumed);
    expect(st.fensterImFokus, isTrue);
  });
}
