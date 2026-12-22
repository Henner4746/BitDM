// spitzname.dart — ein Name fuer einen Kontakt, den nur man selbst sieht.
//
// WAS ER IST: ein Wort fuer die EIGENEN Geraete. Er steht in der Spalte
// `contacts.display_name` der verschluesselten Datenbank (seit Stufe 1 da,
// bis Dezember 2026 nie beschrieben) und damit unter demselben Schluessel wie
// Nachrichten und Sitzungen.
//
// WAS ER NICHT IST: etwas, das irgendwer sonst erfaehrt. Er geht nicht an die
// Gegenstelle, und der Relay sieht nur Verschluesseltes. Seit 22.12.2026
// bekommen ihn die EIGENEN anderen Geraete (eigene_geraete.dart): bis dahin
// standen dort nach dem Koppeln nur 56 Zeichen. Mit kommt er ausserdem in die
// verschluesselte Sicherung, die der Mensch selbst anlegt, und in einen
// Chat-Export, den er selbst macht (Klartext, auch im Dateinamen;
// AppState.exportTitel). Der Hinweis spitznamen.hinweis sagt alles drei.
//
// DESHALB GEHT ER AUCH NIE IN EINE ERWAEHNUNG. `@...` steht im Text einer
// Nachricht und wandert damit zu allen in der Gruppe; dort bleibt es bei der
// Kurz-ID (AppState.erwaehnungVon).

/// Prueft und glaettet Spitznamen, bevor sie gespeichert werden.
class Spitzname {
  Spitzname._();

  /// Hoechstens so viele Zeichen (Unicode-Codepunkte). Reicht fuer
  /// "Oma Erna (Nachbarin)" und ist kurz genug fuer eine Zeile der Liste.
  static const int maxLaenge = 40;

  /// Steuerzeichen und Richtungszeichen: Zeilenumbruch, Tabulator, und die
  /// unsichtbaren Zeichen, die die Leserichtung umdrehen (U+202A–U+202E,
  /// U+2066–U+2069, U+200E/U+200F, U+061C). Sie haetten die Zeile darunter —
  /// die Kurz-ID — optisch mitdrehen koennen.
  static final RegExp _unsichtbar = RegExp(
      r'[\u0000-\u001F\u007F-\u009F\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069]');

  /// Der gespeicherte Spitzname zu [roh], oder null fuer "kein Name".
  ///
  /// Null, leer und nur Leerzeichen heissen dasselbe: den Namen loeschen. Was
  /// kein Text ist (aus einer veraenderten Sicherungsdatei), ebenso.
  /// Steuer- und Richtungszeichen werden zu Leerzeichen, mehrere Leerzeichen
  /// zu einem, und was ueber [maxLaenge] hinausgeht, faellt weg.
  static String? bereinigt(Object? roh) {
    if (roh is! String) return null;
    final glatt =
        roh.replaceAll(_unsichtbar, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (glatt.isEmpty) return null;
    final zeichen = glatt.runes.toList();
    if (zeichen.length <= maxLaenge) return glatt;
    return String.fromCharCodes(zeichen.take(maxLaenge)).trimRight();
  }
}
