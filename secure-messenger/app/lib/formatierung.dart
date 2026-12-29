// formatierung.dart — *fett*, _kursiv_, ~durchgestrichen~, `fest` und
// ||Spoiler|| in Textnachrichten.
//
// NUR DIE ANZEIGE. Auf der Leitung und in der Datenbank steht der Text mit
// seinen Zeichen, genau wie getippt. Das hat zwei Folgen, beide gewollt:
// eine alte App-Fassung zeigt "*fett*" mit Sternchen statt gar nicht, und es
// gibt kein zweites Format, das neben dem Text herlaufen und von ihm abweichen
// koennte. Signal schickt Bereichsangaben mit; das ist genauer, braucht aber
// ein Feld in der Nutzlast, das eine veraenderte Gegenstelle auf Stellen
// zeigen lassen kann, die es nicht gibt.
//
// Die Regeln sind die von WhatsApp und Signal-Desktop beim Einfuegen: ein
// Zeichen oeffnet nur am Wortanfang und schliesst nur am Wortende, und
// dazwischen muss etwas stehen. So bleibt "2*3*4" eine Rechnung und
// "datei_name_neu" ein Dateiname.

import 'dart:math' as math;

import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show BoxHitTestResult, RenderParagraph, RenderProxyBox;

import 'core/links.dart';
import 'emoji_schrift.dart';

/// Ein Stueck Text mit seinen Auszeichnungen.
class Abschnitt {
  const Abschnitt(this.text,
      {this.fett = false,
      this.kursiv = false,
      this.durch = false,
      this.fest = false,
      this.spoiler = false,
      this.link = false});

  final String text;
  final bool fett;
  final bool kursiv;
  final bool durch;
  final bool fest;
  final bool spoiler;

  /// [text] ist eine Adresse (core/links.dart).
  final bool link;

  bool get schlicht => !fett && !kursiv && !durch && !fest && !spoiler && !link;

  @override
  String toString() => [
        text,
        if (fett) 'fett',
        if (kursiv) 'kursiv',
        if (durch) 'durch',
        if (fest) 'fest',
        if (spoiler) 'spoiler',
        if (link) 'link',
      ].join('|');
}

class Formatierung {
  /// Die Marken, laengste zuerst — sonst fraesse `|` das `||` auf.
  static const _marken = ['||', '*', '_', '~', '`'];

  static bool _wortzeichen(String c) =>
      RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(c);

  /// Steht waehrend des Zerlegens fuer eine Adresse. Ein Steuerzeichen, das
  /// niemand tippt; steht es doch in einem Text, bleibt der ohne Links. Zu
  /// sehen ist es nie.
  static const _platz = '\u0001';

  /// Zerlegt [text] in Abschnitte. Ohne Auszeichnung: genau ein Abschnitt.
  static List<Abschnitt> zerlege(String text) {
    final aus = <Abschnitt>[];
    // ERST DIE ADRESSEN HERAUSNEHMEN, dann die Marken lesen. In
    // "https://bitdm.net/_neu_/" ist "_neu_" Teil der Adresse und nicht
    // kursiv; mit den Strichen daraus genommen fuehrte sie woandershin.
    final links = text.contains(_platz) ? const <Linkstelle>[] : findeLinks(text);
    if (links.isEmpty) {
      _zerlege(text, const Abschnitt(''), aus, 0);
    } else {
      final ohne = StringBuffer();
      var i = 0;
      for (final l in links) {
        ohne..write(text.substring(i, l.von))..write(_platz);
        i = l.bis;
      }
      ohne.write(text.substring(i));
      final teile = <Abschnitt>[];
      _zerlege(ohne.toString(), const Abschnitt(''), teile, 0);
      final rest = links.iterator;
      for (final t in teile) {
        final stuecke = t.text.split(_platz);
        aus.add(_mit(t, stuecke.first));
        for (final s in stuecke.skip(1)) {
          rest.moveNext();
          final l = rest.current;
          aus..add(_mit(t, text.substring(l.von, l.bis), link: true))..add(_mit(t, s));
        }
      }
    }
    // Benachbarte schlichte Stuecke zusammenlegen: "a" "b" → "ab".
    final zusammen = <Abschnitt>[];
    for (final a in aus) {
      if (a.text.isEmpty) continue;
      if (zusammen.isNotEmpty && zusammen.last.schlicht && a.schlicht) {
        zusammen[zusammen.length - 1] =
            Abschnitt(zusammen.last.text + a.text);
      } else {
        zusammen.add(a);
      }
    }
    return zusammen.isEmpty ? [Abschnitt(text)] : zusammen;
  }

  /// Tiefe begrenzt: `*_~*_~...` in tausend Schichten soll kein Stapel-
  /// ueberlauf werden. Fuenf Arten, also hoechstens fuenf sinnvolle Ebenen.
  static void _zerlege(String s, Abschnitt art, List<Abschnitt> aus, int tiefe) {
    var i = 0;
    var start = 0;
    while (i < s.length) {
      String? marke;
      for (final m in _marken) {
        if (s.startsWith(m, i)) {
          marke = m;
          break;
        }
      }
      // Oeffnen nur am Wortanfang: davor kein Wortzeichen, danach kein
      // Leerzeichen. Hinter einem "\" auch nicht: sonst verliert ¯\_(ツ)_/¯
      // (der Befehl /shrug) seine Arme.
      final davorOk = i == 0 || (!_wortzeichen(s[i - 1]) && s[i - 1] != r'\');
      if (marke != null && davorOk && tiefe < 5 && !art.fest) {
        final innenStart = i + marke.length;
        final ende = _schliessend(s, marke, innenStart);
        if (ende != null) {
          aus.add(_mit(art, s.substring(start, i)));
          final innen = s.substring(innenStart, ende);
          final neu = _setze(art, marke);
          if (marke == '`') {
            // Fest gesetzter Text wird nicht weiter ausgewertet — sonst waere
            // `a*b*c` kein Code mehr.
            aus.add(_mit(neu, innen));
          } else {
            _zerlege(innen, neu, aus, tiefe + 1);
          }
          i = ende + marke.length;
          start = i;
          continue;
        }
      }
      i++;
    }
    aus.add(_mit(art, s.substring(start)));
  }

  /// Wo die schliessende Marke steht, oder null. Innen nicht leer, nicht mit
  /// Leerzeichen am Rand, und danach kein Wortzeichen.
  static int? _schliessend(String s, String marke, int von) {
    if (von >= s.length || s[von].trim().isEmpty) return null;
    var j = s.indexOf(marke, von + 1);
    while (j != -1) {
      final innenOk = s[j - 1].trim().isNotEmpty;
      final danach = j + marke.length;
      final danachOk = danach >= s.length || !_wortzeichen(s[danach]);
      if (innenOk && danachOk && j > von) return j;
      j = s.indexOf(marke, j + 1);
    }
    return null;
  }

  /// Der Text ohne Auszeichnungszeichen, jeder Spoiler durch [spoiler]
  /// ersetzt — fuer alles, was eine Nachricht EINZEILIG wiedergibt: die
  /// Vorschau in der Chatliste, das Zitat einer Antwort, die Leiste der
  /// angehefteten Nachricht, die Vorleseschrift.
  ///
  /// OHNE DAS stand der Spoiler dort im Klartext, mit "||" drumherum
  /// (Emulatorlauf 25.09.2026): verdeckt war er nur in der Blase selbst.
  static String schlicht(String text, {String spoiler = '▒▒▒'}) {
    final teile = zerlege(text);
    final aus = StringBuffer();
    var imSpoiler = false;
    for (final a in teile) {
      if (a.spoiler) {
        // Ein Spoiler aus mehreren Stuecken ("||a *b* c||") ist EINE Luecke.
        if (!imSpoiler) aus.write(spoiler);
        imSpoiler = true;
      } else {
        aus.write(a.text);
        imSpoiler = false;
      }
    }
    return aus.toString();
  }

  static Abschnitt _setze(Abschnitt a, String marke) => Abschnitt('',
      fett: a.fett || marke == '*',
      kursiv: a.kursiv || marke == '_',
      durch: a.durch || marke == '~',
      fest: a.fest || marke == '`',
      spoiler: a.spoiler || marke == '||');

  static Abschnitt _mit(Abschnitt art, String text, {bool link = false}) => Abschnitt(text,
      link: link,
      fett: art.fett,
      kursiv: art.kursiv,
      durch: art.durch,
      fest: art.fest,
      spoiler: art.spoiler);
}

/// Zeigt eine Textnachricht mit ihren Auszeichnungen. Ein Spoiler ist
/// verdeckt, bis man ihn antippt — und bleibt es fuer diese Blase dann nicht
/// mehr.
class FormatierterText extends StatefulWidget {
  const FormatierterText(this.text,
      {super.key,
      required this.stil,
      required this.festStil,
      required this.verdeckt,
      this.linkFarbe,
      this.onLink});

  final String text;
  final TextStyle stil;

  /// Fuer `fest` gesetzten Text — die Schrift der App fuer Adressen.
  final TextStyle festStil;

  /// Die Farbe, mit der ein Spoiler zugedeckt wird.
  final Color verdeckt;

  final Color? linkFarbe;

  /// Eine Adresse wurde angetippt. Null: Adressen bleiben gewoehnlicher Text.
  final void Function(String link)? onLink;

  @override
  State<FormatierterText> createState() => _FormatierterTextState();
}

class _FormatierterTextState extends State<FormatierterText> {
  bool _aufgedeckt = false;

  /// Je Adresse einer, und erst am Ende weggeraeumt: beim Neubauen kann gerade
  /// ein Finger darauf liegen.
  final Map<String, TapGestureRecognizer> _tipper = {};

  TapGestureRecognizer _tipperFuer(String link) => _tipper.putIfAbsent(
      link, () => TapGestureRecognizer()..onTap = () => widget.onLink?.call(link));

  @override
  void dispose() {
    for (final t in _tipper.values) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final teile = Formatierung.zerlege(widget.text);
    if (teile.length == 1 && teile.single.schlicht) {
      return EmojiText(widget.text, style: widget.stil);
    }
    final hatSpoiler = teile.any((a) => a.spoiler);
    final gesetzt = Text.rich(
        // Die Vorleseschrift liest sonst den verdeckten Text einfach vor.
        semanticsLabel: hatSpoiler && !_aufgedeckt
            ? Formatierung.schlicht(widget.text, spoiler: ' ▒▒▒ ')
            : null,
        TextSpan(children: [
      for (final a in teile) _stueck(a),
    ]));
    final text = widget.onLink != null && teile.any((a) => a.link)
        ? LinkZeilen(child: gesetzt)
        : gesetzt;
    if (!hatSpoiler || _aufgedeckt) return text;
    return GestureDetector(
      onTap: () => setState(() => _aufgedeckt = true),
      child: text,
    );
  }

  TextSpan _stueck(Abschnitt a) {
    final zu = a.spoiler && !_aufgedeckt;
    // UNTER EINEM SPOILER IST NICHTS ANTIPPBAR: der erste Tipp deckt auf und
    // darf nicht schon irgendwohin fuehren. Auch die Farbe verriete es sonst.
    final link = a.link && !zu && widget.onLink != null;
    final stil = (a.fest ? widget.festStil : widget.stil).copyWith(
      fontWeight: a.fett ? FontWeight.w700 : null,
      fontStyle: a.kursiv ? FontStyle.italic : null,
      decoration: a.durch
          ? TextDecoration.lineThrough
          : link
              ? TextDecoration.underline
              : null,
      decorationColor: link ? widget.linkFarbe : null,
      color: zu ? widget.verdeckt : (link ? widget.linkFarbe : null),
      backgroundColor: zu ? widget.verdeckt : null,
    );
    // Unter einem Spoiler nicht: bunte Emoji scheinen durch jede Farbe.
    final bunt = link || zu ? null : bunteEmoji(a.text, stil);
    if (bunt != null) return TextSpan(children: bunt);
    return TextSpan(
      text: a.text,
      recognizer: link ? _tipperFuer(a.text) : null,
      style: stil,
    );
  }
}

/// Laesst einen Link auch zwischen seinen Zeilen antippen.
///
/// Flutter prueft nur die Zeichen selbst: von 19 Punkt Zeilenhoehe reagierten 14, und wer mitten
/// auf einen vierzeiligen Einladungslink tippte, traf gern die Luecke (Funktionstest, AP-037).
class LinkZeilen extends SingleChildRenderObjectWidget {
  const LinkZeilen({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLinkZeilen();
}

class _RenderLinkZeilen extends RenderProxyBox {
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      super.hitTestChildren(result, position: _aufsZeichen(position));

  /// [wo], oder die naechste Stelle auf der Zeile eines Links, wenn es dicht darueber oder
  /// darunter liegt.
  Offset _aufsZeichen(Offset wo) {
    RenderParagraph? absatz;
    void suche(RenderObject o) {
      if (o is RenderParagraph) absatz ??= o;
      if (absatz == null) o.visitChildren(suche);
    }

    suche(this);
    final a = absatz;
    if (a == null) return wo;
    final hier = MatrixUtils.transformPoint(a.getTransformTo(this)..invert(), wo);
    var stelle = 0;
    ({double weg, Rect zeile})? beste;
    a.text.visitChildren((s) {
      final laenge = s is TextSpan ? (s.text?.length ?? 0) : 1;
      if (s is TextSpan && s.recognizer != null && laenge > 0) {
        for (final k in a.getBoxesForSelection(
            TextSelection(baseOffset: stelle, extentOffset: stelle + laenge))) {
          final r = k.toRect();
          if (hier.dx < r.left || hier.dx > r.right) continue;
          final weg = math.max(r.top - hier.dy, hier.dy - r.bottom);
          // Hoechstens der halbe Durchschuss, sonst griffe der Link nach dem Text darueber.
          final zeile = a.getFullHeightForCaret(TextPosition(offset: stelle));
          if (weg > math.max(0, zeile - r.height) / 2 + 1) continue;
          if (beste == null || weg < beste!.weg) beste = (weg: weg, zeile: r);
        }
      }
      stelle += laenge;
      return true;
    });
    final b = beste;
    if (b == null || b.weg <= 0) return wo;
    return MatrixUtils.transformPoint(
        a.getTransformTo(this), Offset(hier.dx, b.zeile.center.dy));
  }
}
