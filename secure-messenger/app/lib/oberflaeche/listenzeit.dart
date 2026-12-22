// listenzeit.dart — die Zeit rechts in einer Zeile der Chatliste.
//
// WARUM NICHT DIE VOLLE ANGABE wie in der Blase: seit die Liste nach der
// neuesten Nachricht sortiert ist, liest man die Spalte von oben nach unten.
// "Gestern" und "Mo" sagen dort mehr als "20.12. 18:03", und die Spalte bleibt
// schmal, damit der Name daneben Platz hat.

/// [zeit] so kurz wie moeglich: heute die Uhrzeit, gestern "Gestern", bis zu
/// sechs Tage zurueck der Wochentag, sonst das Datum — mit Jahr, wenn es nicht
/// das laufende ist. [t] holt die Texte (lib/texte/n_liste.dart).
String listenZeit(DateTime zeit,
    {required DateTime jetzt, required String Function(String) t}) {
  final l = zeit.toLocal();
  final j = jetzt.toLocal();
  // Ueber UTC-Mitternacht gerechnet, nicht ueber Stunden: am Tag der
  // Zeitumstellung hat "gestern" 23 oder 25 davon.
  final tage = DateTime.utc(j.year, j.month, j.day)
      .difference(DateTime.utc(l.year, l.month, l.day))
      .inDays;
  String zwei(int n) => n.toString().padLeft(2, '0');
  // Auch, was angeblich aus der Zukunft kommt (die Uhr wurde verstellt): die
  // Uhrzeit ist dort das Einzige, was nicht verwirrt.
  if (tage <= 0) return '${zwei(l.hour)}:${zwei(l.minute)}';
  if (tage == 1) return t('n_liste.gestern');
  if (tage < 7) return t('n_liste.wochentage').split(' ')[l.weekday - 1];
  return t(l.year == j.year ? 'n_liste.datum' : 'n_liste.datumMitJahr')
      .replaceFirst('{tag}', '${l.day}')
      .replaceFirst('{tag2}', zwei(l.day))
      .replaceFirst('{monat2}', zwei(l.month))
      .replaceFirst('{monat}', t('n_liste.monate').split(' ')[l.month - 1])
      .replaceFirst('{jahr}', '${l.year}')
      .replaceFirst('{jahr2}', zwei(l.year % 100));
}
