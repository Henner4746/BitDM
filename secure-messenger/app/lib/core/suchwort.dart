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
      final z = s[i];
      final c = s.codeUnitAt(i);
      // DIE ZWEITE SCHREIBWEISE EINES UMLAUTS: Buchstabe plus schwebende
      // Punkte (U+0308). So kommt Text von Apple-Geraeten. Andere schwebende
      // Zeichen (Akzente) fallen einfach weg.
      if (c >= 0x0300 && c <= 0x036F) {
        if (c == 0x0308 && ausgeschrieben && i > 0 && 'aou'.contains(s[i - 1])) {
          aus.write('e');
        }
        continue;
      }
      aus.write((ausgeschrieben ? _umlaute[z] : null) ?? _einfach[z] ?? z);
    }
    return aus.toString();
  }

  static const _umlaute = {'ä': 'ae', 'ö': 'oe', 'ü': 'ue'};

  static final Map<String, String> _einfach = {
    'ß': 'ss', 'æ': 'ae', 'œ': 'oe',
    for (final (von, nach) in const [
      ('äàáâãåāăą', 'a'),
      ('çćč', 'c'),
      ('ďđ', 'd'),
      ('èéêëēėęě', 'e'),
      ('ğ', 'g'),
      ('ìíîïīįı', 'i'),
      ('ł', 'l'),
      ('ñńň', 'n'),
      ('öòóôõøōő', 'o'),
      ('ř', 'r'),
      ('śšşș', 's'),
      ('ťțţ', 't'),
      ('üùúûūůű', 'u'),
      ('ýÿ', 'y'),
      ('źżž', 'z'),
    ])
      for (final z in von.split('')) z: nach,
  };
}
