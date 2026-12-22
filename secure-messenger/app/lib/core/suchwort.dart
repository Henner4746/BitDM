// suchwort.dart — was jemand ins Suchfeld tippt, und ob ein Text dazu passt.
//
// UMLAUTE UND GROSS/KLEIN SIND EGAL. Wer "muller", "mueller" oder "MÜLLER"
// tippt, meint denselben Menschen, und am PC mit fremder Tastatur gibt es das
// Ü gar nicht. Deshalb wird jeder Text in zwei Schreibweisen verglichen: einmal
// ohne Punkte (ü → u), einmal ausgeschrieben (ü → ue).

import 'crypto/address.dart';

class Suchwort {
  Suchwort(String roh)
      : _kurz = _falte(roh.trim(), ausgeschrieben: false),
        _lang = _falte(roh.trim(), ausgeschrieben: true),
        _id = BitdmAddress.normalize(roh);

  final String _kurz;
  final String _lang;
  final String _id;

  bool get leer => _kurz.isEmpty;

  /// Wie [stecktIn], aber nur ab einem Wortanfang ("ann" findet "Anna Meier",
  /// "nna" nicht) — fuer Vorschlaege, die beim Tippen aufgehen.
  bool beginntWortIn(String text) {
    if (leer) return false;
    final klein = text.toLowerCase();
    return ' ${_falte(klein, ausgeschrieben: false)}'.contains(' $_kurz') ||
        ' ${_falte(klein, ausgeschrieben: true)}'.contains(' $_lang');
  }

  /// Ob das Suchwort in [text] vorkommt.
  bool stecktIn(String text) {
    if (leer) return false;
    final klein = text.toLowerCase();
    if (!_hatBesonderes(klein)) {
      return klein.contains(_kurz) || (_lang != _kurz && klein.contains(_lang));
    }
    return _falte(klein, ausgeschrieben: false).contains(_kurz) ||
        _falte(klein, ausgeschrieben: true).contains(_lang);
  }

  /// Ob [adresse] so anfaengt, wie getippt wurde — mit oder ohne Striche.
  ///
  /// AUCH DAS ENDE UND DIE KURZFORM "UBLF…5DR5": genau das steht in der Liste
  /// und auf dem Zettel. Erst ab drei Zeichen (am Ende vier), sonst faende
  /// jedes kurze Wort zufaellig fremde IDs.
  bool passtZurId(String adresse) {
    final a = BitdmAddress.normalize(adresse);
    final teile = _id.split(RegExp(r'…|\.{2,}'));
    if (teile.length == 2 && teile.first.length >= 3 && teile.last.length >= 3) {
      return a.startsWith(teile.first) && a.endsWith(teile.last);
    }
    return (_id.length >= 3 && a.startsWith(_id)) ||
        (_id.length >= 4 && a.endsWith(_id));
  }

  static bool _hatBesonderes(String s) {
    for (var i = 0; i < s.length; i++) {
      if (s.codeUnitAt(i) > 0x7F) return true;
    }
    return false;
  }

  /// Kleinbuchstaben ohne Zeichen darueber oder darunter.
  static String _falte(String roh, {required bool ausgeschrieben}) {
    final s = roh.toLowerCase();
    if (!_hatBesonderes(s)) return s;
    final aus = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final c = s.codeUnitAt(i);
      // Fast alles ist ein gewoehnlicher Buchstabe, und die Suche geht bei
      // jedem Tastendruck durch alle Nachrichten.
      if (c < 0x80) {
        aus.writeCharCode(c);
        continue;
      }
      final z = s[i];
      // DIE ZWEITE SCHREIBWEISE EINES UMLAUTS: Buchstabe plus schwebende
      // Punkte (U+0308). So kommt Text von Apple-Geraeten. Andere schwebende
      // Zeichen (Akzente) fallen einfach weg.
      if (c >= 0x0300 && c <= 0x036F) {
        if (c == 0x0308 && ausgeschrieben && i > 0 && 'aou'.contains(s[i - 1])) {
          aus.write('e');
        }
        continue;
      }
      aus.write((ausgeschrieben ? _umlaute[z] : null) ?? _doppelt[z] ?? _grund(c) ?? z);
    }
    return aus.toString();
  }

  static const _umlaute = {'ä': 'ae', 'ö': 'oe', 'ü': 'ue'};

  static const _doppelt = {'ß': 'ss', 'æ': 'ae', 'œ': 'oe'};

  /// Der Grundbuchstabe zu einem mit Akzent, Haken oder Strich; null, wenn
  /// [c] keiner ist.
  ///
  /// NACH NUMMER UND NICHT ALS LISTE VON ZEICHEN: fuer jedes Zeichen, das im
  /// Quelltext steht, braucht die Web-Fassung eine Schrift
  /// (schriftzeichen_test). Diese hier zeigt die App nie an.
  static String? _grund(int c) {
    final g = switch (c) {
      >= 0xE0 && <= 0xFF => 'aaaaaa?ceeeeiiiidnooooo?ouuuuy?y'[c - 0xE0],
      >= 0x100 && <= 0x17F => _erweitert[c - 0x100],
      0x219 => 's', // rumaenisch, mit Komma darunter
      0x21B => 't',
      _ => '?',
    };
    return g == '?' ? null : g;
  }

  /// U+0100 bis U+017F der Reihe nach, "?" ohne Grundbuchstaben.
  static const _erweitert = 'aaaaaaccccccccddddeeeeeeeeeegggggggghhhh'
      'iiiiiiiiii??jjkkkllllllllllnnnnnnnnnoooooo??rrrrrrsssssssstttttt'
      'uuuuuuuuuuuuwwyyyzzzzzzs';
}
