// FensterKanal.swift — Kanal "bitdm/fenster" auf dem iPhone
// (lib/core/fenster.dart).
//
//   setzeVorschauSperre  ob BitDM schon beim Ueberlagern verdeckt wird
//                        (SceneDelegate.swift, "Vorhang")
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

  static func zeigeTeilen(_ was: [Any], danach: @escaping () -> Void) -> Bool {
    guard let von = oberster else { return false }
    let blatt = UIActivityViewController(activityItems: was, applicationActivities: nil)
    blatt.completionWithItemsHandler = { _, _, _, _ in danach() }
    // Das iPad braucht einen Ort, an dem das Menue haengt, sonst stuerzt es ab.
    if let popover = blatt.popoverPresentationController {
      popover.sourceView = von.view
      popover.sourceRect = CGRect(x: von.view.bounds.midX, y: von.view.bounds.midY, width: 0, height: 0)
      popover.permittedArrowDirections = []
    }
    von.present(blatt, animated: true)
    return true
  }
}
