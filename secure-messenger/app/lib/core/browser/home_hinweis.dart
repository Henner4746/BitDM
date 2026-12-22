// home_hinweis.dart — wann die Web-App Safari-Nutzern sagt: erst zum
// Home-Bildschirm (am Mac: zum Dock) hinzufuegen, dann einrichten.
//
// Ohne Web-Bibliothek, damit es sich auf jedem Rechner pruefen laesst. Die
// Weiche zum Browser steht in browser_zugang_web.dart.
//
// Warum der Hinweis: Safari loescht, was eine Seite gespeichert hat, wenn man
// sie 7 Tage lang nicht oeffnet (webkit.org/tracking-prevention). Bei BitDM
// waeren das Identitaet und Verlauf. Eine hinzugefuegte Web-App ist davon
// ausgenommen. ZUERST hinzufuegen: sie hat ihren eigenen Speicher, und was
// vorher in Safari eingerichtet wurde, ist dort nicht da.

/// Safari selbst am Mac: dort heisst es "Zum Dock hinzufuegen", der Hinweis
/// braucht also einen eigenen Text. Chrome und Edge nennen in ihrer Kennung
/// ebenfalls "Safari/", aber kein "Version/".
bool safariAmMac({required String userAgent, required int beruehrpunkte}) =>
    userAgent.contains('Macintosh') &&
    beruehrpunkte <= 1 &&
    userAgent.contains('Version/') &&
    userAgent.contains('Safari/') &&
    !userAgent.contains('Chrome/');

/// True, wenn der Hinweis erscheinen soll: iPhone, iPad oder Mac, Safari selbst
/// (nicht Chrome/Firefox/Edge/Opera in ihrer iOS-Huelle, die im Teilen-Menue
/// anders heissen), noch nicht als App geoeffnet und nicht schon geschlossen.
bool homeHinweisNoetig({
  required String userAgent,
  required int beruehrpunkte,
  required bool alsApp,
  required bool geschlossen,
}) {
  if (alsApp || geschlossen) return false;
  if (safariAmMac(userAgent: userAgent, beruehrpunkte: beruehrpunkte)) return true;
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
