// woerter_probe.dart — die kurze Kontrolle der zwoelf Woerter. SIE STEHT IN DEN
// EINSTELLUNGEN (Identität & Geräte › 12 Wörter prüfen), seit 27.12.2026 nicht
// mehr im Einstieg.
//
// Wer sich dabei verschrieben oder ein Wort ausgelassen
// hatte, merkte es erst, wenn er die Woerter brauchte — also genau dann, wenn
// das alte Geraet weg ist. Hier fragt die App deshalb drei zufaellige Stellen
// ab, je mit vier Woertern zur Wahl.
//
// WAEHLEN STATT TIPPEN, mit Absicht: getippte Woerter gingen durch die
// Tastatur, und manche Tastaturen lernen mit oder gleichen ab. Ein Antippen
// verlaesst die App nicht. Die vier Woerter zur Wahl sind dieselben, die eben
// auf dem Bildschirm standen (wo es genug davon gibt), aufgefuellt aus der
// BIP39-Liste — so prueft die Frage die REIHENFOLGE, auf die es beim
// Wiederherstellen ankommt, und zeigt nichts, was nicht schon zu sehen war.
//
// KEIN SICHERHEITSMERKMAL. Raten trifft bei drei Fragen mit je vier Woertern
// in einem von 64 Faellen. Die Kontrolle soll niemanden aussperren, sondern
// einen Schreibfehler finden, solange er sich noch beheben laesst.

import 'dart:math';

import 'crypto/wordlist_english.dart';

/// Eine Kontrolle: welche Stellen gefragt sind, was zur Wahl steht, was der
/// Nutzer bisher angetippt hat.
class WoerterProbe {
  WoerterProbe._(this.stellen, this.auswahl, this._richtig)
      : _gewaehlt = List<String?>.filled(stellen.length, null);

  /// Wie viele Stellen abgefragt werden.
  static const int standardFragen = 3;

  /// Wie viele Woerter je Stelle zur Wahl stehen (eines davon richtig).
  static const int standardWahl = 4;

  /// Legt eine neue Kontrolle fuer [woerter] an.
  ///
  /// [zufall] nur fuer Tests; sonst [Random.secure] — nicht weil die Wahl
  /// geheim waere, sondern damit sich niemand Gedanken machen muss, ob sie es
  /// sein muesste.
  factory WoerterProbe.neu(
    List<String> woerter, {
    Random? zufall,
    int fragen = standardFragen,
    int wahl = standardWahl,
  }) {
    if (woerter.isEmpty) {
      throw ArgumentError.value(woerter, 'woerter', 'keine Woerter');
    }
    final z = zufall ?? Random.secure();
    final anzahl = min(fragen, woerter.length);

    // DIE STELLEN: verschieden und aufsteigend — man sucht auf dem Zettel
    // von oben nach unten, nicht kreuz und quer.
    final alle = List<int>.generate(woerter.length, (i) => i)..shuffle(z);
    final stellen = alle.take(anzahl).toList()..sort();

    final auswahl = <List<String>>[];
    final richtig = <String>[];
    for (final stelle in stellen) {
      final wort = woerter[stelle];
      richtig.add(wort);
      auswahl.add(_auswahlFuer(wort, woerter, wahl, z));
    }
    return WoerterProbe._(
      List<int>.unmodifiable(stellen),
      List<List<String>>.unmodifiable(
          [for (final a in auswahl) List<String>.unmodifiable(a)]),
      richtig,
    );
  }

  /// Die abgefragten Stellen, ab 0 gezaehlt und aufsteigend. Angezeigt wird
  /// `stelle + 1`.
  final List<int> stellen;

  /// Je Frage die Woerter zur Wahl, gemischt. Genau eines ist richtig, keines
  /// steht doppelt da.
  final List<List<String>> auswahl;

  /// Die richtigen Woerter, je Frage. Nur diese wenigen, nicht alle zwoelf.
  final List<String> _richtig;

  final List<String?> _gewaehlt;

  /// Was bei Frage [frage] gewaehlt ist, oder null.
  String? gewaehlt(int frage) => _gewaehlt[frage];

  /// Merkt sich die Wahl fuer Frage [frage]. Ein Wort, das dort gar nicht
  /// zur Wahl steht, wird nicht angenommen.
  void waehle(int frage, String wort) {
    if (!auswahl[frage].contains(wort)) return;
    _gewaehlt[frage] = wort;
  }

  /// Ob jede Frage eine Wahl hat — erst dann laesst sich pruefen.
  bool get vollstaendig => _gewaehlt.every((w) => w != null);

  /// Ob ALLE Antworten stimmen. Eine fehlende zaehlt als falsch.
  bool get stimmt {
    if (_richtig.isEmpty) return false;
    for (var i = 0; i < _richtig.length; i++) {
      if (_gewaehlt[i] != _richtig[i]) return false;
    }
    return true;
  }

  /// Die Nummern (ab 1, wie auf dem Bildschirm), bei denen die Wahl nicht
  /// stimmt. VOR [vergiss] zu lesen; danach ist nichts mehr zu vergleichen.
  List<int> get falscheNummern => List<int>.unmodifiable([
        for (var i = 0; i < _richtig.length; i++)
          if (_gewaehlt[i] != _richtig[i]) stellen[i] + 1,
      ]);

  /// Vergisst die richtigen Woerter und die Wahl. Danach stimmt nichts mehr.
  ///
  /// Ein Dart-String laesst sich nicht ueberschreiben; es geht darum, dass
  /// keine Referenz mehr darauf zeigt, sobald die Kontrolle vorbei ist.
  void vergiss() {
    _richtig.clear();
    for (var i = 0; i < _gewaehlt.length; i++) {
      _gewaehlt[i] = null;
    }
  }

  /// Das richtige Wort und [wahl] - 1 andere, gemischt.
  ///
  /// Die anderen kommen zuerst aus den uebrigen Woertern der Phrase, dann aus
  /// der BIP39-Liste. Doppelte Woerter in der Phrase (das kommt vor) zaehlen
  /// einmal, und das richtige Wort steht nie zweimal da.
  static List<String> _auswahlFuer(
      String wort, List<String> woerter, int wahl, Random z) {
    final andere = <String>{...woerter}..remove(wort);
    final liste = andere.toList()..shuffle(z);
    final gewaehlt = <String>{wort, ...liste.take(wahl - 1)};
    // Zu wenig verschiedene Woerter in der Phrase: aus der Liste auffuellen.
    // Begrenzt, damit eine kaputte Liste nie in eine Endlosschleife fuehrt.
    for (var versuch = 0;
        gewaehlt.length < wahl && versuch < 1000;
        versuch++) {
      gewaehlt.add(
          bip39EnglishWordlist[z.nextInt(bip39EnglishWordlist.length)]);
    }
    return gewaehlt.toList()..shuffle(z);
  }
}
