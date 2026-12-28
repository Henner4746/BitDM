// FensterKanal.swift — Kanal "bitdm/fenster" auf dem iPhone
// (lib/core/fenster.dart).
//
//   setzeVorschauSperre  ob BitDM schon beim Ueberlagern verdeckt wird
//                        (SceneDelegate.swift, "Vorhang")
//   setzeSprache         die Sprache, in der iOS seine eigenen Menues zeigt
//   teile                einen Text ueber das Teilen-Menue weitergeben
//
// 'setzeScreenshotSperre' FEHLT ABSICHTLICH: iOS gibt keiner App ein Mittel
// gegen Screenshots. Dart bekommt dann false, und die Einstellungen sagen es.

import Flutter
import UIKit

final class FensterKanal {
  static let instanz = FensterKanal()

  /// Bis Dart etwas anderes sagt: verdecken.
  private(set) var vorschauVerbergen = true
  private var kanal: FlutterMethodChannel?

  func melde(_ bote: FlutterBinaryMessenger) {
    let k = FlutterMethodChannel(name: "bitdm/fenster", binaryMessenger: bote)
    k.setMethodCallHandler { [weak self] aufruf, antwort in
      let felder = aufruf.arguments as? [String: Any]
      switch aufruf.method {
      case "setzeVorschauSperre":
        self?.vorschauVerbergen = felder?["an"] as? Bool ?? true
        antwort(true)
      case "setzeSprache":
        if felder?["code"] as? String == "" {
          UserDefaults.standard.removeObject(forKey: "AppleLanguages")
          return antwort(true)
        }
        guard let code = felder?["code"] as? String, ["de", "en"].contains(code) else {
          return antwort(false)
        }
        // Dieselbe Stelle, die "Bevorzugte Sprache" in den iOS-Einstellungen setzt. Steht die
        // Sprache dort mit ihrem Land ("de-AT"), bleibt es dabei. Wirkt ab dem naechsten Start.
        let bisher = Locale.preferredLanguages
        let gewollt = bisher.first { $0 == code || $0.hasPrefix(code + "-") } ?? code
        UserDefaults.standard.set([gewollt] + bisher.filter { $0 != gewollt }, forKey: "AppleLanguages")
        antwort(true)
      case "teile":
        guard let text = felder?["text"] as? String else { return antwort(false) }
        antwort(Self.zeigeTeilen([text], danach: {}))
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
  }

  /// Was gerade zuoberst steht. Nur von dort laesst sich etwas oeffnen.
  static var oberster: UIViewController? {
    let szenen = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let fenster = szenen.flatMap { $0.windows }
    var v = (fenster.first { $0.isKeyWindow } ?? fenster.first)?.rootViewController
    while let naechster = v?.presentedViewController, !naechster.isBeingDismissed { v = naechster }
    return v
  }

  // MARK: Was Entschluesseltes zeigt
  //
  // EINE VORSCHAU, "TEILEN" UND "SPEICHERN UNTER" LIEGEN UEBER DER OBERFLAECHE, und Flutter weiss
  // nichts davon. Sperrt sich BitDM, stand die entschluesselte Datei deshalb weiter da, zum
  // Lesen, Kopieren und Weitergeben (gefunden am 25.12.2026). [schliesse] nimmt sie samt allem
  // weg, was sie selbst noch geoeffnet haben; gerufen wird es von AppState.sperreWieder.

  private struct Offen {
    weak var seite: UIViewController?
    let danach: () -> Void
  }
  private static var offen: Offen?

  /// Ob gerade etwas davon zu sehen ist.
  static var zeigtEtwas: Bool { offen?.seite?.presentingViewController != nil }

  /// Zeigt [seite] und merkt sie sich. [danach] raeumt auf und laeuft genau einmal: beim
  /// Sperren, oder wenn der Aufrufer [fertig] sagt.
  static func zeige(_ seite: UIViewController, von: UIViewController, danach: @escaping () -> Void) {
    fertig()
    offen = Offen(seite: seite, danach: danach)
    von.present(seite, animated: true)
  }

  static func fertig() {
    let o = offen
    offen = nil
    o?.danach()
  }

  static func schliesse() {
    offen?.seite?.presentingViewController?.dismiss(animated: false)
    fertig()
  }

  static func zeigeTeilen(_ was: [Any], danach: @escaping () -> Void) -> Bool {
    guard let von = oberster else { return false }
    let blatt = UIActivityViewController(activityItems: was, applicationActivities: nil)
    blatt.completionWithItemsHandler = { _, _, _, _ in fertig() }
    // Das iPad braucht einen Ort, an dem das Menue haengt, sonst stuerzt es ab.
    if let popover = blatt.popoverPresentationController {
      popover.sourceView = von.view
      popover.sourceRect = CGRect(x: von.view.bounds.midX, y: von.view.bounds.midY, width: 0, height: 0)
      popover.permittedArrowDirections = []
    }
    zeige(blatt, von: von, danach: danach)
    return true
  }
}
