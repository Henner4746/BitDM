// fenster.dart — die Screenshot-Sperre, und das Fenster nach vorn holen.
//
// Duenne Dart-Seite zum Kanal in MainActivity.kt, windows/runner/
// flutter_window.cpp und linux/runner/fenster.cc. Die Begruendung steht dort.
// Unter Linux kennt der Kanal nur [Fenster.nachVorn]; auf dem iPhone gibt es
// [Fenster.vorschauSperre] und [FremdeApp.teile].
//
// WARUM DAS NICHT IM KERN LIEGT: der Kern ist reines Dart und laeuft in Tests
// ohne Flutter-Bindung. Ein Plattform-Kanal tut das nicht. Die Einstellung
// gehoert in den Kern (sie ist Teil dessen, was BitDM verspricht), das
// Ausfuehren gehoert hierher.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class Fenster {
  static const _kanal = MethodChannel('bitdm/fenster');

  /// Setzt oder loest die Screenshot-Sperre.
  ///
  /// Wirft nie. Auf einer Plattform ohne diesen Kanal — im Test, auf dem
  /// Rechner — passiert schlicht nichts. Eine Ausnahme hier wuerde die
  /// Oberflaeche stoppen, obwohl es um eine Einstellung geht, die auf einem
  /// Rechner ohnehin bedeutungslos ist.
  ///
  /// Rueckgabe: ob es tatsaechlich gesetzt wurde. Die Oberflaeche kann damit
  /// ehrlich bleiben, statt einen Haken zu zeigen, hinter dem nichts steht.
  static Future<bool> screenshotSperre(bool an) async {
    try {
      final ok = await _kanal
          .invokeMethod<bool>('setzeScreenshotSperre', {'an': an});
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Nur Mac: ob auf die Sperre hier Verlass ist (FensterKanal.swift). Auf
  /// anderen Plattformen steht das fest, dort fragt niemand. Wirft nie.
  static Future<bool> sperreMoeglichAmMac() async {
    try {
      return await _kanal.invokeMethod<bool>('screenshotSperreMoeglich') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Ob die Uebersicht der zuletzt genutzten Apps BitDM ohne Bild zeigen soll
  /// (Android, Fensterschutz.kt; iPhone, SceneDelegate.swift). Verbietet keine Screenshots. Wirft nie.
  static Future<bool> vorschauSperre(bool an) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return false;
    }
    try {
      return await _kanal
              .invokeMethod<bool>('setzeVorschauSperre', {'an': an}) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Nur iPhone: in welcher Sprache iOS seine eigenen Teile in BitDM zeigt. Das Menue am
  /// Schreibfeld ("Einsetzen") zeichnet iOS selbst und blieb sonst in der Sprache des Handys,
  /// wenn man sie in BitDM umstellte (AP-042). GILT AB DEM NAECHSTEN START, frueher nimmt iOS es
  /// nicht. Wirft nie.
  ///
  /// null nimmt die Wahl zurueck: nach dem Loeschen soll nichts mehr sagen, welche es war.
  static Future<void> sprache(String? code) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      await _kanal.invokeMethod<void>('setzeSprache', {'code': code ?? ''});
    } on MissingPluginException {
      // Ein Test.
    } on PlatformException {
      // Dann bleibt es bei der Sprache des Handys.
    }
  }

  /// Ob das System selbst zeigt, was gerade kopiert wurde (ab Android 13).
  /// Dann sagt BitDM es nicht noch einmal. Wirft nie.
  static Future<bool> zeigtKopiertes() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _kanal.invokeMethod<bool>('zeigtKopiertes') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Holt das Fenster am Rechner nach vorn, auch aus der Taskleiste. Wirft
  /// nie; false, wo es das nicht gibt.
  ///
  /// OB ES WIRKLICH NACH VORN KOMMT, entscheidet der Desktop. Unter Wayland
  /// darf kein Programm das von sich aus — GNOME zeigt dann "BitDM ist bereit".
  static Future<bool> nachVorn() async {
    try {
      return await _kanal.invokeMethod<bool>('nachVorn') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static (int?, bool)? _titel;

  /// Faerbt die Titelleiste des Systems wie den Inhalt darunter, oder gibt ihr mit null ihre
  /// eigene Farbe zurueck. Windows ab 11 (flutter_window.cpp) und Linux (fenster.cc), fuer das
  /// Thema "Glas". Die Knoepfe darin bleiben die des Systems. Wirft nie; geschickt wird nur,
  /// was neu ist, und ohne das Thema nie etwas.
  static Future<void> titelfarbe(int? farbe, {required bool dunkel}) async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.windows &&
            defaultTargetPlatform != TargetPlatform.linux) {
      return;
    }
    final jetzt = (farbe, dunkel);
    if (_titel == jetzt || _titel == null && farbe == null) return;
    _titel = jetzt;
    try {
      await _kanal.invokeMethod<void>('titelfarbe', {'farbe': farbe, 'dunkel': dunkel});
    } on MissingPluginException {
      // Ein Test.
    } on PlatformException {
      // Dann bleibt sie, wie sie war.
    }
  }

  /// Nur am Mac: ob die Schreibmarke gerade in einem verdeckten Passwortfeld steht.
  /// Dann antwortet AppKit den Bedienungshilfen mit Punkten (VerdecktesFeld.swift).
  /// Wirft nie.
  static Future<void> verdeckt(bool an) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.macOS) return;
    try {
      await _kanal.invokeMethod<void>('verdeckt', {'an': an});
    } on MissingPluginException {
      // Ein Test.
    } on PlatformException {
      // Dann bleibt es, wie Flutter es macht.
    }
  }

  /// Nur am Mac: [seite] ist ein Wunsch aus der Menueleiste oben ("Einstellungen …",
  /// "BitDM-Hilfe"). [sichtbar] meldet, ob das Fenster da ist oder weg (im Dock, in der
  /// Menueleiste, ausgeblendet mit Befehl-H).
  ///
  /// FLUTTER SAGT ES DORT NICHT ZUVERLAESSIG (gemessen am 24.12.2026): solange
  /// das Zeichen in der Menueleiste steht, gilt die App als sichtbar, und beim
  /// Verkleinern kam nur `inactive` statt `hidden`. Daran haengt aber die
  /// Sperrfrist — BitDM haette sich im Dock nie gesperrt.
  static void horche(
          {required void Function(bool da) sichtbar,
          required void Function(String seite) seite}) =>
      _kanal.setMethodCallHandler((aufruf) async {
        if (aufruf.method == 'sichtbar') sichtbar(aufruf.arguments == true);
        if (aufruf.method == 'seite') seite('${aufruf.arguments}');
        return null;
      });

  static Map<String, Object?>? _leiste;

  /// Nur am Mac: ob BitDM nach dem Schliessen des Fensters in der Menueleiste
  /// weiterlaeuft (FensterKanal.swift). Die Texte kommen von hier, weil die
  /// Sprache in BitDM eingestellt wird und nicht am Mac.
  ///
  /// [an] null: wie es war. Gesperrt ist die Einstellung nicht zu lesen.
  ///
  /// [gesperrt] zeichnet das Zeichen mit einem Schloss, [hinweis] steht grau oben
  /// in seinem Menue. BitDM ohne Fenster hat sonst keinen Platz, um zu sagen,
  /// dass gerade nichts ankommt. Von Nachrichten steht dort nie etwas.
  ///
  /// Darf bei jedem Bauen gerufen werden: geschickt wird nur, was neu ist.
  static Future<void> menueleiste({
    required bool? an,
    required String oeffnen,
    required String beenden,
    bool gesperrt = false,
    String? hinweis,
  }) async {
    final zeigt = an ?? _leiste?['an'] == true;
    final jetzt = {
      'an': zeigt, 'oeffnen': oeffnen, 'beenden': beenden,
      'gesperrt': gesperrt, 'hinweis': hinweis,
    };
    // Nie eingeschaltet: dann erfaehrt der Mac auch nichts davon.
    if (mapEquals(_leiste, jetzt) || (_leiste == null && !zeigt)) return;
    _leiste = jetzt;
    try {
      await _kanal.invokeMethod<void>('menueleiste', jetzt);
    } on MissingPluginException {
      // Kein Mac, oder ein Test.
    } on PlatformException {
      // Dann beendet das Schliessen BitDM wie frueher.
    }
  }

  @visibleForTesting
  static void vergissLeiste() => _leiste = null;
}

/// Andere Apps oeffnen — fuer die Anleitung zum Anstoss-Verteiler.
///
/// "ntfy oeffnen" als Knopf statt als Satz. Ein Link in den App-Laden hilft
/// nicht, wenn die App schon installiert ist, und genau dann braucht man sie.
class FremdeApp {
  static const _kanal = MethodChannel('bitdm/fenster');

  /// Das Paket der ntfy-App.
  static const String ntfy = 'io.heckel.ntfy';

  /// Reicht Text an den Teilen-Dialog des Systems weiter.
  static Future<bool> teile(String text, {String? titel}) async {
    try {
      return await _kanal.invokeMethod<bool>(
              'teile', {'text': text, 'titel': titel}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Wie die App [paket] auf dem Startbildschirm heisst, oder null.
  static Future<String?> name(String paket) async {
    try {
      return await _kanal.invokeMethod<String>('appName', {'paket': paket});
    } catch (_) {
      return null;
    }
  }

  /// Oeffnet eine App. Gibt false zurueck, wenn sie nicht da ist — dass eine
  /// fremde App fehlt, ist kein Fehler, sondern eine Antwort.
  static Future<bool> oeffne(String paket) async {
    try {
      return await _kanal.invokeMethod<bool>('oeffneApp', {'paket': paket}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Oeffnet die Akku-Einstellungen des Systems fuer BitDM (Android). Wo das
  /// nicht geht, false — der Hinweistext bleibt dann ohne Knopf-Wirkung.
  static Future<bool> oeffneAkkuEinstellungen() async {
    try {
      return await _kanal.invokeMethod<bool>('oeffneAkkuEinstellungen') ?? false;
    } catch (_) {
      return false;
    }
  }
}
