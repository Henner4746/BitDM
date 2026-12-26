// Im Browser bietet BitDM keinem Feld das Ausfuellen an (oberflaeche/eingabetaste.dart,
// `ausfuellen`). Was das im echten Browser heisst, prueft tools/web_zwei_browser.py.

import 'dart:io';

import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/oberflaeche/eingabetaste.dart';
import 'package:bitdm/oberflaeche/geheim_feld.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => imBrowserFuerTests = null);

  test('JEDES TEXTFELD SAGT ES', () {
    final ohne = <String>[];
    var felder = 0;
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final s = f.readAsStringSync();
      expect(s, isNot(matches(RegExp(r'^(?!\s*//).*\b(TextFormField|EditableText|CupertinoTextField)\(',
          multiLine: true))),
          reason: '${f.path}: das Feld braucht dieselbe Angabe, und dieser Test muss es kennen');
      for (final m in RegExp(r'^(?!\s*//).*\bTextField\(', multiLine: true).allMatches(s)) {
        felder++;
        if (!s.substring(m.end).trimLeft().startsWith('autofillHints: ausfuellen,')) {
          ohne.add('${f.path}:${'\n'.allMatches(s.substring(0, m.end)).length + 1}');
        }
      }
    }
    expect(ohne, isEmpty);
    expect(felder, greaterThan(20), reason: 'sonst sucht der Test am falschen Ort');
  });

  Future<Object?> angebot(WidgetTester tester, Widget feld) async {
    await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: Scaffold(body: feld)));
    await tester.showKeyboard(find.byType(EditableText));
    return tester.testTextInput.setClientArgs!['autofill'];
  }

  Widget passwort() => GeheimFeld(
        controller: TextEditingController(),
        hinweis: 'Passwort',
        schrift: const TextStyle(),
        hinweisSchrift: const TextStyle(),
        augeFarbe: Colors.black,
        zeigenText: 'zeigen',
        verbergenText: 'verbergen',
      );

  testWidgets('IM BROWSER NICHTS, auf dem Geraet wie bisher', (tester) async {
    imBrowserFuerTests = true;
    expect(await angebot(tester, passwort()), isNull);
    expect(await angebot(tester, TextField(autofillHints: ausfuellen)), isNull);

    imBrowserFuerTests = false;
    expect(await angebot(tester, passwort()), isNotNull);
    expect(await angebot(tester, TextField(autofillHints: ausfuellen)), isNotNull);
    await tester.pumpWidget(const SizedBox());
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  });
}
