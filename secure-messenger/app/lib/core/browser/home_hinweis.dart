// home_hinweis.dart — wann die Web-App Safari-Nutzern auf dem iPhone sagt:
// "Zum Home-Bildschirm hinzufuegen".
//
// Ohne Web-Bibliothek, damit es sich auf jedem Rechner pruefen laesst. Die
// Weiche zum Browser steht in browser_zugang_web.dart.
//
// Warum der Hinweis: auf dem iPhone hat nur die zum Home-Bildschirm
// hinzugefuegte Web-App ein eigenes Symbol, ein eigenes Fenster ohne
// Adressleiste und (ab iOS 16.4) ueberhaupt die Moeglichkeit, Mitteilungen zu
// bekommen. Im normalen Safari-Tab ist BitDM nur eine Seite unter vielen.

/// True, wenn der Hinweis erscheinen soll: iPhone oder iPad, Safari selbst
/// (nicht Chrome/Firefox/Edge/Opera in ihrer iOS-Huelle, die im Teilen-Menue
/// anders heissen), noch nicht als App geoeffnet und nicht schon geschlossen.
bool homeHinweisNoetig({
  required String userAgent,
  required int beruehrpunkte,
  required bool alsApp,
  required bool geschlossen,
}) {
  if (alsApp || geschlossen) return false;
  // Ein iPad im Desktop-Modus meldet sich als Mac, hat aber Beruehrung.
  final apple = RegExp(r'iPhone|iPad|iPod').hasMatch(userAgent) ||
      (userAgent.contains('Macintosh') && beruehrpunkte > 1);
  if (!apple) return false;
  if (RegExp(r'CriOS|FxiOS|EdgiOS|OPiOS|OPT/|DuckDuckGo|GSA/')
      .hasMatch(userAgent)) {
    return false;
  }
  return userAgent.contains('Safari/');
}
