// tab_titel_test.dart — die Zahl der Ungelesenen im Namen des Browser-Tabs.

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/oberflaeche/tab_titel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nur die Zahl, ab 100 wie an den Chatzeilen', () {
    expect(tabTitel(0), 'BitDM');
    expect(tabTitel(1), '(1) BitDM');
    expect(tabTitel(99), '(99) BitDM');
    expect(tabTitel(100), '(99+) BitDM');
  });

  testWidgets('zaehlt ueber alle Unterhaltungen, ohne die stummen', (tester) async {
    // Ohne Antwort dieses Kanals (Screenshot-Schutz) bliebe der Start stehen.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => null);
    final kern = FakeMessengerCore()..simulateExistingIdentity = true;
    final st = AppState(kern);
    unawaited(st.boot());
    await tester.pump(const Duration(seconds: 3));
    final ids = [for (final k in st.aktiveKontakte) k.id];
    expect(ids.length, greaterThanOrEqualTo(2));
    st.ungelesen = {ids[0]: 2, ids[1]: 3};
    expect(st.ungelesenGesamt, 5);
    await st.setzeOrdnung(ids[1], stumm: true);
    await tester.pump();
    st.ungelesen = {ids[0]: 2, ids[1]: 3};
    expect(st.ungelesenGesamt, 2);
    st.dispose();
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('zurueck im Tab: die offene Unterhaltung zaehlt sofort nicht mehr',
      (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => null);
    final kern = FakeMessengerCore()..simulateExistingIdentity = true;
    final st = AppState(kern)..verbindungImHintergrund = true;
    unawaited(st.boot());
    await tester.pump(const Duration(seconds: 3));
    final id = st.aktiveKontakte.first.id;
    st.offeneUnterhaltung = id;
    st.vordergrund(false);
    st.ungelesen = {id: 2};
    var titel = tabTitel(st.ungelesenGesamt);
    expect(titel, '(2) BitDM');
    // So haengt main.dart daran.
    st.addListener(() => titel = tabTitel(st.ungelesenGesamt));
    st.vordergrund(true);
    expect(titel, 'BitDM');
    st.dispose();
    await tester.pump(const Duration(seconds: 5));
  });
}
