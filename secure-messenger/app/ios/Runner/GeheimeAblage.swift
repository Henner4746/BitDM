// GeheimeAblage.swift — Kanal "bitdm/ablage" auf dem iPhone
// (lib/core/geheime_ablage.dart).
//
// Fuer die zwoelf Woerter und die Teilgeheimnisse daraus.
//
//   * NUR AUF DIESEM GERAET (`localOnly`): sonst reicht die gemeinsame
//     Zwischenablage von Apple die Woerter an Mac und iPad weiter.
//   * MIT ABLAUFZEIT (`expirationDate`): iOS leert sie selbst. Ein Zeitgeber in
//     BitDM taugt dafuer nicht, denn im Hintergrund steht die App still, und
//     genau dorthin geht man, um die Woerter in den Passwortmanager zu setzen.

import Flutter
import UIKit
import UniformTypeIdentifiers

final class GeheimeAblage {
  static let instanz = GeheimeAblage()

  private var kanal: FlutterMethodChannel?
  private var stand: Int?

  func melde(_ bote: FlutterBinaryMessenger) {
    let k = FlutterMethodChannel(name: "bitdm/ablage", binaryMessenger: bote)
    k.setMethodCallHandler { [weak self] aufruf, antwort in
      let felder = aufruf.arguments as? [String: Any]
      switch aufruf.method {
      case "kopiere":
        guard let self = self, let text = felder?["text"] as? String else {
          return antwort(false)
        }
        let sekunden = felder?["sekunden"] as? Int ?? 60
        UIPasteboard.general.setItems(
          [[UTType.utf8PlainText.identifier: text]],
          options: [
            .localOnly: true,
            .expirationDate: Date().addingTimeInterval(TimeInterval(sekunden)),
          ])
        self.stand = UIPasteboard.general.changeCount
        antwort(true)
      case "raeume", "leere":
        self?.raeume()
        antwort(true)
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
  }

  /// Leert die Ablage, wenn dort noch die letzte geheime Kopie liegt. Verglichen
  /// wird der Zaehler, nicht der Inhalt: Lesen meldet iOS dem Menschen.
  private func raeume() {
    guard let stand = stand else { return }
    self.stand = nil
    if UIPasteboard.general.changeCount == stand { UIPasteboard.general.items = [] }
  }
}
