// webseite.dart — eine Seite von bitdm.net im Browser des Systems oeffnen.
//
// NUR AUF TIPPEN. Die App fragt von sich aus keine Webseite an; erst wenn
// jemand "Mehr erfahren" antippt, geht der Browser auf — als eigene App, nie
// in einer Ansicht in BitDM (dort saehe die Seite aus, als gehoere sie zur
// App, und haette deren Rechte im Ruecken).

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Wohin "Mehr erfahren" unter "Ueber BitDM" fuehrt.
const String webseiteUrl = 'https://bitdm.net/';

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
      // UNTER LINUX SAGT launchUrl NICHT DIE WAHRHEIT: GTK meldet auch ohne
      // Browser Erfolg, und der Klick tat dann stumm nichts (F-003,
      // 25.12.2026). canLaunchUrl fragt dort dasselbe Verzeichnis, aus dem GTK
      // den Browser naehme. Auf Android braeuchte es dafuer eine Freigabe im
      // Manifest, und dort stimmt die Antwort von launchUrl.
      if (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.linux &&
          !await canLaunchUrl(ziel)) {
        return false;
      }
      return await launchUrl(ziel, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}
