// umlaute_test.dart — die deutschen Texte schreiben echte Umlaute und ß.
//
// Geprueft werden strings['de'] in data.dart, alle deutschen Paket-Texte in
// lib/texte/ (zusatzTexte) und die deutschen Ersetzungen fuer den Rechner
// (geraetErsetzungen). Gesucht wird nach typischen Umschreibungen wie
// "Woerter", "Geraet", "zurueck", "fuer", "Groesse" oder "Schliessen".
//
// Bewusst keine allgemeine Regel wie "ue ist verboten": "neue", "zuerst",
// "Vertrauen", "Quelle", "aktuell", "dauerhaft" und "Bluetooth" sind richtig
// geschrieben. Darum eine Liste von Wortstaemmen. Kurze Staemme, die in
// echten Woertern stecken koennten, stehen mit Wortgrenze (\b) da.
// Platzhalter wie {groesse} werden vorher entfernt, sie sieht niemand.
import 'package:bitdm/data.dart';
import 'package:bitdm/texte/alle.dart';
import 'package:flutter_test/flutter_test.dart';

/// Umschreibungen, die in einem deutschen Text nicht vorkommen duerfen.
/// Gross- und Kleinschreibung zaehlt nicht.
const List<String> umschreibungen = [
  // ae statt ä
  'aender', r'\baehnl', r'\baelter', 'aeusser', 'bestaet', 'erklaer', 'faehig',
  'faell', 'gaeng', 'gebuehr', 'gefaehr', 'geraet', 'haeng', 'haett', 'itaet',
  'laeng', 'laess', 'laeuf', 'naechst', r'\bnaeh', 'schwaech', 'spaet',
  'staerk', 'taegl', 'taeusch', 'traeg', 'waehl', 'waehr', r'\bwaere', 'zaehl',
  // oe statt ö
  'groess', 'hoechst', 'hoer', 'koenn', 'loes', 'moecht', 'moegl', 'noetig',
  'oeff', 'oeft', 'schoen', 'stoer', 'voell', 'woert',
  // ue statt ü
  'drueck', 'duerf', 'fueg', 'fuehl', 'fuehr', 'fuell', 'fuenf', r'\bfuer',
  r'\bfrueh', 'glueck', 'gruen', 'guelt', 'huell', 'kuend', 'kuerz', 'muenz',
  'muess', 'natuerl', 'nuetz', 'pruef', 'rueck', 'schluess', 'schuetz',
  'spuer', 'stueck', 'stuetz', 'ueber', r'\buebl', 'wuensch', 'wuerd',
  // ss statt ß
  r'\bausser', r'\baussen\b', r'\bgross(e|en|er|es|em)?\b', r'\bgruss',
  r'\bheiss', 'maess', 'schliess', r'\bspass\b', 'strasse', r'\bweiss\b',
];

/// Alle deutschen Texte mit einer Herkunft fuer die Fehlermeldung.
Map<String, String> deutscheTexte() {
  final alle = <String, String>{};
  for (final MapEntry(key: k, value: text) in strings['de']!.entries) {
    alle['data.dart/$k'] = text;
  }
  for (final tabelle in zusatzTexte) {
    for (final MapEntry(key: k, value: text) in tabelle['de']!.entries) {
      alle['texte/$k'] = text;
    }
  }
  for (final MapEntry(key: k, value: paare) in geraetErsetzungen['de']!.entries) {
    for (final (i, (_, neu)) in paare.indexed) {
      alle['geraetErsetzungen/$k#$i'] = neu;
    }
  }
  return alle;
}

void main() {
  final muster = [
    for (final m in umschreibungen) RegExp(m, caseSensitive: false),
  ];
  final platzhalter = RegExp(r'\{[A-Za-z_]+\}');

  test('keine Umschreibungen wie "Woerter", "fuer" oder "Groesse" in deutschen Texten', () {
    final funde = <String>[];
    for (final MapEntry(key: wo, value: text) in deutscheTexte().entries) {
      final sichtbar = text.replaceAll(platzhalter, '');
      for (final m in muster) {
        final treffer = m.firstMatch(sichtbar);
        if (treffer != null) {
          funde.add('$wo: "${treffer.group(0)}" in: $text');
        }
      }
    }
    expect(funde, isEmpty, reason: funde.join('\n'));
  });

  test('die Liste erkennt Umschreibungen und laesst echte Woerter in Ruhe', () {
    bool trifft(String text) =>
        muster.any((m) => m.hasMatch(text.replaceAll(platzhalter, '')));
    for (final falsch in [
      'Woerter', 'Identitaet', 'zurueck', 'geloescht', 'hinzufuegen', 'gueltig',
      'Pruefnummer', 'Geraet', 'Sicherheitsschluessel', 'Bestaetigung',
      'verfuegbar', 'laesst', 'traegt', 'koennen', 'koennte', 'muessen',
      'waehle', 'oeffne', 'fuer', 'ueber', 'gegenueber', 'Groesse',
      'Schliessen', 'gross', 'heisst', 'weiss',
    ]) {
      expect(trifft(falsch), isTrue, reason: falsch);
    }
    for (final richtig in [
      'neue', 'Neuer', 'zuerst', 'Vertrauenskontakt', 'Quelle', 'quelloffen',
      'aktuelle', 'dauerhaft', 'Bluetooth', 'Steuer', 'Fluss', 'muss', 'dass',
      'lässt', 'Schlüssel', 'Größe', 'schließen', 'für', 'über', 'aussenden',
      'Bis {groesse} je Datei',
    ]) {
      expect(trifft(richtig), isFalse, reason: richtig);
    }
  });
}
