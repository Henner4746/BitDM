// hilfe_suche.dart — findet die passende Antwort der Hilfe, auf dem Geraet und ohne KI.
//
// Gesucht wird in der Frage, in den Woertern, die Leute sonst dafuer nehmen
// (hilfe_worte.dart), zuletzt in der Antwort. Was getippt wurde, bleibt hier: nichts wird gemerkt oder verschickt.
import 'dart:math' as math;

import '../data.dart' show textFuer;
import 'hilfe.dart';
import 'hilfe_worte.dart';
import 'notlage.dart';

/// So vergleicht jede Suche der Einstellungen: klein, Umlaute wie getippt oder ausgeschrieben,
/// ohne Satzzeichen.
String einstSuchform(String s) => s
    .toLowerCase()
    .replaceAll('ä', 'ae')
    .replaceAll('ö', 'oe')
    .replaceAll('ü', 'ue')
    .replaceAll('ß', 'ss')
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .trim();

/// Woerter ohne eigene Bedeutung: "wie kann ich mein handy ..." meint "handy".
const _fuell = {
  'wie', 'was', 'wer', 'wo', 'wann', 'warum', 'wieso', 'weshalb', 'wofuer', 'welche', 'ist', 'sind', 'war', 'wurde',
  'kann', 'koennen', 'muss', 'soll', 'darf', 'will', 'moechte', 'geht', 'gibt', 'es', 'ich', 'du', 'man', 'mein', 'meine',
  'meinen', 'meinem', 'dein', 'deine', 'der', 'die', 'das', 'den', 'dem', 'ein', 'eine', 'einen', 'einem', 'und', 'oder',
  'mit', 'auf', 'in', 'ins', 'im', 'an', 'da', 'so', 'mal', 'jetzt', 'nun', 'immer', 'mehr', 'einfach', 'werden', 'wird', 'am', 'zu', 'zum', 'von', 'vom', 'fuer', 'bei', 'nach', 'mache', 'machen', 'tun', 'habe',
  'hat', 'wenn', 'dass', 'mir', 'mich', 'jemand', 'auch', 'hier', 'lassen', 'laesst', 'sich', 'dafuer', 'damit', 'brauche', 'bitte', 'bitdm', 'app',
  'how', 'what', 'who', 'where', 'when', 'why', 'which', 'is', 'are', 'can', 'could', 'do', 'does', 'did', 'i', 'my',
  'you', 'your', 'the', 'a', 'to', 'of', 'on', 'for', 'and', 'or', 'with', 'it', 'if', 'should', 'be', 'have', 'please', 'that', 'this', 'me', 'also', 'there', 'need',
};

/// Die Woerter einer Frage, auf die es ankommt. Bleibt keines uebrig, alle.
List<String> suchwoerter(String frage) {
  final alle = einstSuchform(frage).split(' ').where((w) => w.isNotEmpty).toList();
  final gut = alle.where((w) => !_fuell.contains(w)).toList();
  return gut.isEmpty ? alle : gut;
}

/// Hoechstens ein Buchstabe falsch, zu viel, zu wenig oder mit dem Nachbarn vertauscht?
bool _fastGleich(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0;
  while (i < math.min(a.length, b.length) && a[i] == b[i]) {
    i++;
  }
  if (a.length == b.length) {
    return a.substring(math.min(i + 1, a.length)) == b.substring(math.min(i + 1, b.length)) ||
        i + 1 < a.length &&
            a[i] == b[i + 1] &&
            a[i + 1] == b[i] &&
            a.substring(i + 2) == b.substring(i + 2);
  }
  final (lang, kurz) = a.length > b.length ? (a, b) : (b, a);
  return lang.substring(i + 1) == kurz.substring(i);
}

/// Die Fragen, die zu [frage] passen, die beste zuerst, hoechstens [hoechstens].
List<String> hilfeSuche(String frage, String sprache, {int hoechstens = 5, Iterable<String> dazu = const []}) {
  final woerter = suchwoerter(frage);
  // Dann gehoert keine Antwort ueber BitDM hierher.
  if (woerter.isEmpty || notlage(frage) != Notlage.nein) return const [];
  final namen = [...hilfeFragen, ...hilfeVersteckt, ...hilfeNurSuche, ...dazu];

  // SELTENE WOERTER ZAEHLEN MEHR: "Handy" passt fast ueberall, "Klo" nur an einer Stelle.
  List<String> suche({required bool tippfehler}) {
    final punkte = {for (final n in namen) n: 0.0};
    final sicher = <String>{};
    for (final w in woerter) {
      // Beim Tippen steht oft erst der Anfang da: "scre" findet "screenshot". Und andersherum
      // findet "nachrichten" auch "nachricht".
      bool passt(String x) =>
          x.startsWith(w) ||
          x.length >= 5 && w.length - x.length <= 2 && w.startsWith(x) ||
          w.length >= 4 && x.contains(w);
      final je = <String, int>{};
      for (final n in namen) {
        final titel = einstSuchform(textFuer(sprache, 'hilfe.$n.frage')).split(' ');
        final worte = einstSuchform(hilfeWorte[sprache]?[n] ?? '').split(' ');
        final punkt = titel.any(passt)
            ? 4
            : worte.any(passt)
                ? 3
                : tippfehler && w.length >= 5 && [...titel, ...worte].any((x) => _fastGleich(w, x))
                    ? 2
                    : w.length >= 4 &&
                            einstSuchform(textFuer(sprache, 'hilfe.$n.antwort')).split(' ').any((x) => x.startsWith(w))
                        ? 1
                        : 0;
        if (punkt > 0) je[n] = punkt;
        if (punkt > 1) sicher.add(n);
      }
      final haeufig = je.values.where((x) => x > 1).length;
      je.forEach((n, x) => punkte[n] = punkte[n]! + x / math.max(1, haeufig));
    }
    // Nur in der Antwort zu stehen, genuegt allein, wenn es sonst nirgends steht.
    final gut = [for (final n in namen) if (sicher.isEmpty ? punkte[n]! > 0 : sicher.contains(n)) n];
    if (gut.isEmpty) return const [];
    final beste = gut.map((n) => punkte[n]!).reduce(math.max);
    gut
      ..removeWhere((n) => punkte[n]! * 2 < beste)
      // Gleichstand: die Reihenfolge der Hilfeseite.
      ..sort((a, b) => punkte[a] != punkte[b] ? punkte[b]!.compareTo(punkte[a]!) : namen.indexOf(a) - namen.indexOf(b));
    return gut.take(hoechstens).toList();
  }

  final genau = suche(tippfehler: false);
  return genau.isNotEmpty ? genau : suche(tippfehler: true);
}
