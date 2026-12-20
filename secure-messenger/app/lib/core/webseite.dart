// webseite.dart — eine Seite von bitdm.net im Browser des Systems oeffnen.
//
// NUR AUF TIPPEN. Die App fragt von sich aus keine Webseite an; erst wenn
// jemand "Mehr erfahren" antippt, geht der Browser auf — als eigene App, nie
// in einer Ansicht in BitDM (dort saehe die Seite aus, als gehoere sie zur
// App, und haette deren Rechte im Ruecken).

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Wohin "Mehr erfahren" beim Hinweis auf die Vorabversion fuehrt: der
/// Abschnitt "Was BitDM nicht kann", gleich unter demselben Hinweis auf der
/// Startseite.
const String vorabSeite = 'https://bitdm.net/#grenzen';

class Webseite {
  Webseite._();

  /// NUR FUER TESTS: statt des Browsers. Liefert, ob die Seite aufging.
  @visibleForTesting
  static Future<bool> Function(Uri ziel)? attrappe;

  /// Oeffnet [ziel] im Browser. False, wenn das nicht ging — kein Browser,
  /// kein Zustaendiger; fuer den Nutzer ist das dasselbe.
  static Future<bool> oeffne(Uri ziel) async {
    final a = attrappe;
    if (a != null) return a(ziel);
    try {
      return await launchUrl(ziel, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}
