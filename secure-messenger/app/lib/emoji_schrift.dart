// emoji_schrift.dart — Emoji unter Linux bunt, nicht mal so und mal so.
//
// WAS SCHIEFGING (F-002, 25.12.2026). ❤ 😂 😮 standen einfarbig neben buntem
// 👍 🔥, obwohl Noto Color Emoji installiert war. Fehlt einer Schrift ein
// Zeichen, fragt Flutter das System nach irgendeiner, die es hat, und DejaVu,
// die auf fast jedem Linux liegt, hat einen Teil der Emoji in Schwarzweiss.
//
// WARUM NICHT EINFACH ALS ERSATZSCHRIFT FUER ALLES (themen.dart,
// symbolSchriften): Noto Color Emoji hat auch 0 bis 9, #, * und das
// Leerzeichen. Der Nachrichtentext steht in der Schrift des Systems, die fuer
// Flutter hier selbst schon Ersatz ist, also kaeme jede Ziffer aus der
// Emoji-Schrift: "1 2 3" in breiten Kaestchen (nachgemessen). Darum bekommen
// sie nur die Emoji selbst.
//
// Nur unter Linux. Android, Windows und der Browser suchen sich ihre bunten
// Emoji richtig aus; dort kommt genau derselbe Text heraus wie ohne diese
// Datei. Ist Noto Color Emoji nicht installiert, bleibt es, wie es war.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

const _bunt = 'Noto Color Emoji';

// Die Regel kennt \p{…} nicht, Dart schon (test/oberflaeche/emoji_schrift_test).
// ignore: valid_regexps
final _vonSelbstBunt = RegExp(r'^\p{Emoji_Presentation}', unicode: true);

/// Ob [zeichen] (eines, so wie man es sieht) ein buntes Emoji sein soll:
/// entweder ist es das von sich aus, oder U+FE0F verlangt es ("❤️"). Ein
/// blosses "❤" oder "☺" ist nach Unicode Text und bleibt es.
bool _istEmoji(String zeichen) =>
    zeichen.runes.contains(0xFE0F) ||
    (!zeichen.runes.contains(0xFE0E) && _vonSelbstBunt.hasMatch(zeichen));

/// [text] in [stil], die Emoji darin mit bunter Schrift. Null: es ist nichts
/// zu tun, der Text kann bleiben, wie er ist.
List<TextSpan>? bunteEmoji(String text, TextStyle? stil) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.linux) return null;
  final spannen = <TextSpan>[];
  final lauf = StringBuffer();
  bool? emoji;
  void fertig() {
    if (lauf.isEmpty) return;
    spannen.add(TextSpan(
        text: '$lauf',
        style: emoji!
            ? (stil ?? const TextStyle()).copyWith(
                fontFamily: _bunt,
                fontFamilyFallback: [?stil?.fontFamily, ...?stil?.fontFamilyFallback])
            : stil));
    lauf.clear();
  }

  var gefunden = false;
  for (final z in text.characters) {
    final e = _istEmoji(z);
    if (e != emoji) fertig();
    emoji = e;
    gefunden |= e;
    lauf.write(z);
  }
  fertig();
  return gefunden ? spannen : null;
}

/// Wie [Text], nur dass Emoji unter Linux bunt sind.
class EmojiText extends StatelessWidget {
  const EmojiText(this.text, {super.key, this.style, this.maxLines, this.overflow});

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final bunt = bunteEmoji(text, style);
    return bunt == null
        ? Text(text, style: style, maxLines: maxLines, overflow: overflow)
        : Text.rich(TextSpan(children: bunt),
            style: style, maxLines: maxLines, overflow: overflow);
  }
}
