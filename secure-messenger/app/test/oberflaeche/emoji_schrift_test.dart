// emoji_schrift_test.dart — Emoji unter Linux aus der bunten Schrift, und nur
// die Emoji (F-002, 25.12.2026).

import 'package:bitdm/emoji_schrift.dart';
import 'package:bitdm/formatierung.dart';
import 'package:bitdm/oberflaeche/home.dart' show schnellReaktionen, weitereReaktionen;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _bunt = 'Noto Color Emoji';
const _stil = TextStyle(fontFamily: 'Eigene', fontFamilyFallback: ['Ersatz'], fontSize: 13);

void main() {
  /// Text -> Schrift, unter [system].
  List<(String, String?)>? stuecke(String text, [TargetPlatform system = TargetPlatform.linux]) {
    debugDefaultTargetPlatformOverride = system;
    try {
      return bunteEmoji(text, _stil)
          ?.map((s) => (s.text!, s.style?.fontFamily))
          .toList();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  test('ALLE REAKTIONEN kommen unter Linux aus der bunten Schrift', () {
    for (final r in [...schnellReaktionen, ...weitereReaktionen]) {
      expect(stuecke(r), [(r, _bunt)]);
    }
  });

  test('ZIFFERN, #, * UND LEERZEICHEN NICHT: die Emoji-Schrift hat sie breit', () {
    expect(stuecke('Um 12 #1 * 😂👍🏽 ok 3'), [
      ('Um 12 #1 * ', 'Eigene'),
      ('😂👍🏽', _bunt),
      (' ok 3', 'Eigene'),
    ]);
    expect(stuecke('Nur Text 123 #* © ™ ✓ ツ ä'), isNull);
  });

  test('zusammengesetzte bleiben ganz, Textzeichen bleiben Text', () {
    expect(stuecke('👩‍👩‍👧🇩🇪1️⃣❤️'), [('👩‍👩‍👧🇩🇪1️⃣❤️', _bunt)]);
    expect(stuecke('❤ ☺ 😀\uFE0E'), isNull);
  });

  test('ohne Noto Color Emoji bleibt alles wie vorher', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    final s = bunteEmoji('😂', _stil)!.single.style!;
    debugDefaultTargetPlatformOverride = null;
    expect(s.fontFamilyFallback, ['Eigene', 'Ersatz']);
    expect(s.fontSize, 13);
  });

  test('Android, Windows und die anderen sind unberuehrt', () {
    for (final system in TargetPlatform.values) {
      if (system != TargetPlatform.linux) expect(stuecke('😂', system), isNull);
    }
  });

  testWidgets('in einer Nachricht, schlicht und fett, mit demselben Wortlaut', (tester) async {
    for (final (text, gezeigt) in [('Ja 😂 1', 'Ja 😂 1'), ('*Ja 😂* 1', 'Ja 😂 1')]) {
      await tester.pumpWidget(MaterialApp(
          home: FormatierterText(text, stil: _stil, festStil: _stil, verdeckt: Colors.black)));
      final satz = tester.widget<RichText>(find.byType(RichText)).text;
      expect(satz.toPlainText(), gezeigt);
      final schriften = <String?>[];
      satz.visitChildren((s) {
        if (s is TextSpan && (s.text ?? '').contains('😂')) schriften.add(s.style?.fontFamily);
        return true;
      });
      expect(schriften, [_bunt]);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
