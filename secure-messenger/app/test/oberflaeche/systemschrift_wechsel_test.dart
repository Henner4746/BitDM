// systemschrift_wechsel_test.dart — wer im System groesseren Text waehlt, waehrend BitDM
// offen ist, sieht ihn sofort und nicht erst nach einem Neustart.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final plattform in const [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('GROESSERE SYSTEMSCHRIFT IM LAUF [${plattform.name}]', (tester) async {
      debugDefaultTargetPlatformOverride = plattform;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
      final st = AppState(FakeMessengerCore());
      try {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(402, 2400);
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.runAsync(st.boot);
        await tester.pumpWidget(BitApp(state: st));
        await tester.pump(const Duration(milliseconds: 400));
        final wort = find.text('CREATE IDENTITY');
        final vorher = tester.getSize(wort).height;
        tester.platformDispatcher.textScaleFactorTestValue = 1.8;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.getSize(wort).height, greaterThan(vorher * 1.4),
            reason: 'die alte Groesse blieb stehen');
        tester.platformDispatcher.textScaleFactorTestValue = 1.0;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.getSize(wort).height, vorher);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        st.dispose();
      }
    });
  }
}
