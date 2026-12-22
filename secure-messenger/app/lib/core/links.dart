// links.dart — Adressen in einer Nachricht finden und ehrlich zeigen, wohin
// sie fuehren.
//
// NUR ERKENNEN. Hier wird nichts geladen und nichts geoeffnet — auch keine
// Vorschau: die verriete dem Absender (oder wem die Adresse gehoert), dass und
// wann die Nachricht gelesen wurde, und die IP-Adresse gleich mit.
//
// WAS SICH TARNEN KANN, und was dagegen hilft:
//
//   "https://sparkasse.de@boese.example"  Alles vor dem @ ist ein Benutzername.
//       Die Seite ist die dahinter ([Linkziel.benutzername]).
//   "https://аpple.com" mit kyrillischem а   Sieht gleich aus, ist eine andere
//       Seite ([Linkziel.fremdeZeichen]). Gezeigt UND geoeffnet wird die
//       Schreibweise, die im Netz wirklich gilt: "xn--pple-43d.com".
//   Unsichtbare Zeichen und solche, die die Leserichtung umdrehen, beenden
//       eine Adresse. Sie koennen also nicht mitten darin stehen.

import 'einladung_eingang.dart' show idAusLink;

/// Eine Adresse in einem Text: Zeichen [von] bis [bis] (ausschliesslich).
typedef Linkstelle = ({int von, int bis});

/// Womit eine Adresse anfaengt.
final _anfang = RegExp(r'https?://|www\.|bitdm://add/', caseSensitive: false);

/// Was in einer Adresse nicht vorkommt und sie beendet: Leeres, Klammern der
/// Art <>, die Zeichen der Formatierung (| und `), Steuerzeichen, Unsichtbares,
/// Richtungsumschalter — und Sinnbilder: "https://bitdm.net👍" meint die Seite.
final _ende = RegExp('[\\s<>"`|\\\\^{}\\u0000-\\u0020\\u007f-\\u00a0\\u00ad\\u061c\\u180e'
    '\\u200b-\\u200f\\u2028-\\u202f\\u2060-\\u206f\\u2190-\\u2bff\\u3000'
    '\\ud800-\\udfff\\ufe00-\\ufe0f\\ufeff\\ufff9-\\uffff]');

final _wortzeichen = RegExp(r'[\p{L}\p{N}]', unicode: true);

const _satzzeichen = '.,;:!?\'"*~«»„“”‚‘’…';
const _klammern = {')': '(', ']': '['};

/// Die Adressen in [text], von vorn nach hinten.
List<Linkstelle> findeLinks(String text) {
  final aus = <Linkstelle>[];
  for (final m in _anfang.allMatches(text)) {
    final von = m.start;
    if (aus.isNotEmpty && von < aus.last.bis) continue;
    // Nur am Wortanfang: "xhttps://" und "a.www.b" sind keine.
    if (von > 0 && _wortzeichen.hasMatch(text[von - 1])) continue;
    // "jemand@www.beispiel.de" ist eine Mailadresse.
    if (von > 0 && '@./-'.contains(text[von - 1])) continue;
    final e = text.indexOf(_ende, m.end);
    final bis = _ohneSchwanz(text, von, e < 0 ? text.length : e);
    if (bis <= m.end) continue;
    if (liesLink(text.substring(von, bis)) == null) continue;
    aus.add((von: von, bis: bis));
  }
  return aus;
}

/// Der Punkt am Satzende gehoert nicht zur Adresse, eine Klammer nur, wenn sie
/// in der Adresse auch aufgeht ("…/Foo_(Bar)").
int _ohneSchwanz(String text, int von, int bis) {
  // "_https://…_" ist kursiv; ohne den Strich davor gehoert er zur Adresse.
  final kursiv = von > 0 && text[von - 1] == '_';
  // Einmal gezaehlt und dann mitgefuehrt: viertausend Klammern in einer
  // Nachricht sollen die Liste nicht zum Ruckeln bringen.
  final zahl = <String, int>{};
  int wieViele(String c) =>
      zahl[c] ??= c.allMatches(text.substring(von, bis)).length;
  while (bis > von) {
    final c = text[bis - 1];
    final auf = _klammern[c];
    if (auf != null) {
      if (wieViele(c) <= wieViele(auf)) return bis;
      zahl[c] = wieViele(c) - 1;
    } else if (!_satzzeichen.contains(c) && !(kursiv && c == '_')) {
      return bis;
    }
    bis--;
  }
  return bis;
}

/// Wohin eine Adresse fuehrt.
class Linkziel {
  const Linkziel({
    required this.uri,
    required this.geschrieben,
    required this.seite,
    this.benutzername = false,
    this.fremdeZeichen = false,
    this.offen = false,
    this.einladung = false,
  });

  /// Was geoeffnet wird.
  final Uri uri;

  /// Die ganze Adresse, wie sie in der Nachricht steht.
  final String geschrieben;

  /// Der Name der Seite, in der Schreibweise, die im Netz gilt.
  final String seite;

  /// Vor dem Namen der Seite steht noch etwas mit @.
  final bool benutzername;

  /// Im Namen der Seite stehen Zeichen, die anderen gleichen koennen.
  final bool fremdeZeichen;

  /// Unverschluesselt (http).
  final bool offen;

  /// Ein Einladungslink von BitDM: gehoert in "Kontakt hinzufuegen", nicht in
  /// den Browser.
  final bool einladung;
}

/// Liest eine einzelne Adresse — oder null, wenn sie zu nichts fuehrt.
Linkziel? liesLink(String text) {
  final klein = text.toLowerCase();
  final ohneSchema = klein.startsWith('www.');
  final voll = ohneSchema ? 'https://$text' : text;
  final einladung = idAusLink(voll) != null;
  if (klein.startsWith('bitdm:')) {
    if (!einladung) return null;
    return Linkziel(
        uri: Uri.parse('bitdm://add/'), geschrieben: text, seite: '', einladung: true);
  }
  final m = RegExp(r'^(https?)://([^/?#]*)(.*)$', caseSensitive: false).firstMatch(voll);
  if (m == null) return null;
  final schema = m[1]!.toLowerCase();
  final at = m[2]!.lastIndexOf('@');
  final davor = m[2]!.substring(0, at + 1);
  final teile = RegExp(r'^(\[[0-9a-fA-F:.]+\]|[^:\[\]]+)(:\d{1,5})?$')
      .firstMatch(m[2]!.substring(at + 1));
  if (teile == null) return null;
  final seite = _echterName(teile[1]!);
  if (seite == null) return null;
  // "www.haus" ist noch keine Adresse, "www.haus.de" schon.
  if (ohneSchema && !RegExp(r'^www\.[^.]+\.[^.]{2}').hasMatch(seite)) return null;
  final uri = Uri.tryParse('$schema://$davor$seite${teile[2] ?? ''}${m[3]}');
  if (uri == null || uri.host.isEmpty) return null;
  return Linkziel(
    uri: uri,
    geschrieben: voll,
    seite: '$seite${teile[2] ?? ''}',
    benutzername: at >= 0,
    fremdeZeichen: seite.split('.').any((l) => l.startsWith('xn--')),
    offen: schema == 'http',
    einladung: einladung,
  );
}

/// Der Name einer Seite, wie er im Netz gilt: klein, und jedes Stueck mit
/// anderen als lateinischen Grundbuchstaben als "xn--…" (Punycode).
///
/// Null fuer alles, was kein Name ist. Auch fuer "%61pple.com": ein Browser
/// machte daraus stillschweigend "apple.com".
String? _echterName(String name) {
  if (name.startsWith('[')) return name.toLowerCase();
  final aus = <String>[];
  final stuecke = name.toLowerCase().split('.');
  // Ein Punkt am Ende ist erlaubt ("bitdm.net.") und bedeutet nichts.
  if (stuecke.length > 1 && stuecke.last.isEmpty) stuecke.removeLast();
  for (final s in stuecke) {
    // Laenger darf ein Stueck im Netz nicht sein.
    if (s.isEmpty || s.length > 63) return null;
    if (RegExp(r'^[a-z0-9_-]+$').hasMatch(s)) {
      aus.add(s);
    } else if (RegExp(r'^[\p{L}\p{M}\p{N}_-]+$', unicode: true).hasMatch(s)) {
      aus.add('xn--${punycode(s)}');
    } else {
      return null;
    }
  }
  return aus.join('.');
}

/// Punycode nach RFC 3492: die Form, in der Namen mit anderen als lateinischen
/// Grundbuchstaben im Netz stehen. Ohne das "xn--" davor.
///
/// SELBST GERECHNET statt mit einem Paket: es sind dreissig Zeilen nach einer
/// festen Vorschrift, und die Pruefwerte des RFC stehen im Test.
String punycode(String text) {
  const basis = 36, tMin = 1, tMax = 26, schraeg = 38, daempfung = 700;
  String ziffer(int d) => String.fromCharCode(d < 26 ? 97 + d : 22 + d);
  final zeichen = text.runes.toList();
  final aus = StringBuffer();
  for (final c in zeichen) {
    if (c < 128) aus.writeCharCode(c);
  }
  final grund = aus.length;
  var fertig = grund;
  if (grund > 0) aus.write('-');
  var n = 128, delta = 0, neigung = 72;
  while (fertig < zeichen.length) {
    final naechstes = zeichen.where((c) => c >= n).reduce((a, b) => a < b ? a : b);
    delta += (naechstes - n) * (fertig + 1);
    n = naechstes;
    for (final c in zeichen) {
      if (c < n) delta++;
      if (c != n) continue;
      var q = delta;
      for (var k = basis;; k += basis) {
        final t = k <= neigung ? tMin : (k >= neigung + tMax ? tMax : k - neigung);
        if (q < t) break;
        aus.write(ziffer(t + (q - t) % (basis - t)));
        q = (q - t) ~/ (basis - t);
      }
      aus.write(ziffer(q));
      // Die Neigung anpassen, damit die naechste Zahl kurz bleibt.
      var d = fertig == grund ? delta ~/ daempfung : delta ~/ 2;
      d += d ~/ (fertig + 1);
      var k = 0;
      while (d > (basis - tMin) * tMax ~/ 2) {
        d ~/= basis - tMin;
        k += basis;
      }
      neigung = k + (basis - tMin + 1) * d ~/ (d + schraeg);
      delta = 0;
      fertig++;
    }
    delta++;
    n++;
  }
  return aus.toString();
}
