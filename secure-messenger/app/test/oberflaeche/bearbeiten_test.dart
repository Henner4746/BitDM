// Das Menue "Bearbeiten" am Mac wirkt in den Textfeldern (lib/core/bearbeiten.dart,
// Funktionstest vom 25.12.2026, AP-035). Das Menue selbst zeigt nur ein Mac.

import 'dart:io';

import 'package:bitdm/core/bearbeiten.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? ablage;

  setUp(() {
    ablage = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') ablage = (c.arguments as Map)['text'] as String?;
      if (c.method == 'Clipboard.getData') return {'text': ablage};
      if (c.method == 'Clipboard.hasStrings') return {'value': ablage?.isNotEmpty ?? false};
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, null));

  Future<TextEditingController> feld(WidgetTester tester, String text,
      {bool verdeckt = false, bool nurLesen = false}) async {
    final ctl = TextEditingController(text: text);
    addTearDown(ctl.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: TextField(
                controller: ctl, autofocus: true, obscureText: verdeckt, readOnly: nurLesen))));
    await tester.pump();
    ctl.selection = TextSelection.collapsed(offset: text.length);
    await tester.pump();
    return ctl;
  }

  testWidgets('ALLES AUSWAEHLEN, AUSSCHNEIDEN, EINSETZEN, WIDERRUFEN', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final ctl = await feld(tester, '');
    // Getippt, damit es etwas zu widerrufen gibt.
    await tester.enterText(find.byType(TextField), 'ABC');
    await tester.pump(const Duration(seconds: 1));
    expect(Bearbeiten.geht(), ['undo', 'redo', 'paste', 'selectAll']);
    // Ohne Auswahl tut Loeschen nichts, auch wenn es doch ankaeme.
    Bearbeiten.tu('delete');
    await tester.pump();
    expect(ctl.text, 'ABC');

    Bearbeiten.tu('selectAll');
    await tester.pump();
    expect(ctl.selection, const TextSelection(baseOffset: 0, extentOffset: 3));
    expect(Bearbeiten.geht(),
        ['undo', 'redo', 'paste', 'copy', 'cut', 'delete', 'selectAll']);
    Bearbeiten.tu('cut');
    await tester.pump(const Duration(seconds: 1));
    expect((ctl.text, ablage), ('', 'ABC'));
    Bearbeiten.tu('paste');
    await tester.pump(const Duration(seconds: 1));
    expect(ctl.text, 'ABC');
    Bearbeiten.tu('undo');
    await tester.pump(const Duration(seconds: 1));
    expect(ctl.text, '');
    Bearbeiten.tu('redo');
    await tester.pump(const Duration(seconds: 1));
    expect(ctl.text, 'ABC');
    Bearbeiten.tu('selectAll');
    await tester.pump();
    Bearbeiten.tu('delete');
    await tester.pump();
    expect(ctl.text, '');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('AUS EINEM PASSWORTFELD KOMMT NICHTS HERAUS', (tester) async {
    final ctl = await feld(tester, 'geheim', verdeckt: true);
    ctl.selection = const TextSelection(baseOffset: 0, extentOffset: 6);
    await tester.pump();
    expect(Bearbeiten.geht(), ['undo', 'redo', 'paste', 'delete', 'selectAll']);
    Bearbeiten.tu('copy');
    Bearbeiten.tu('cut');
    await tester.pump();
    expect((ctl.text, ablage), ('geheim', null));
  });

  testWidgets('NUR ZU LESEN: kopieren ja, aendern nein. Ohne Feld nichts', (tester) async {
    final ctl = await feld(tester, 'fest', nurLesen: true);
    ctl.selection = const TextSelection(baseOffset: 0, extentOffset: 4);
    await tester.pump();
    expect(Bearbeiten.geht(), ['copy', 'selectAll']);
    Bearbeiten.tu('copy');
    await tester.pump();
    expect(ablage, 'fest');
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('nichts'))));
    await tester.pump();
    expect(Bearbeiten.geht(), isEmpty);
    Bearbeiten.tu('paste');
  });

  test('jeder Punkt des Menues ist in Swift und in Dart bekannt', () {
    final swift = File('macos/Runner/Bearbeiten.swift').readAsStringSync();
    final dart = File('lib/core/bearbeiten.dart').readAsStringSync();
    final menue = File('macos/Runner/Base.lproj/MainMenu.xib').readAsStringSync();
    for (final p in ['undo', 'redo', 'cut', 'copy', 'paste', 'delete', 'selectAll']) {
      expect(menue, contains('selector="$p:"'));
      expect(swift, contains('"$p:": "$p"'));
      expect(dart, contains("'$p' =>"));
    }
    expect(File('macos/Runner/AppDelegate.swift').readAsStringSync(),
        contains('Bearbeiten.instanz.nimm(NSApp.mainMenu)'));
  });
}
