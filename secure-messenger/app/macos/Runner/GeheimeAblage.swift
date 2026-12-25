// GeheimeAblage.swift — Kanal "bitdm/ablage" am Mac (lib/core/geheime_ablage.dart).
//
// Fuer die zwoelf Woerter und die Teilgeheimnisse daraus. Drei Dinge, die eine
// gewoehnliche Kopie nicht hat:
//
//   * NUR AUF DIESEM MAC (`.currentHostOnly`): sonst reicht die gemeinsame
//     Zwischenablage von Apple die Woerter an iPhone und iPad weiter.
//   * ALS GEHEIM MARKIERT ("org.nspasteboard.ConcealedType"): die
//     Zwischenablage-Verlaeufe, die sich daran halten, merken sie sich nicht.
//     Dieselbe Marke setzen die Passwortmanager.
//   * NACH DER FRIST WEG, aber nur, wenn dort noch dasselbe liegt. Verglichen
//     wird der Zaehler der Ablage, nicht ihr Inhalt: zum Nachsehen muesste
//     BitDM lesen, was der Mensch inzwischen kopiert hat.

import Cocoa
import FlutterMacOS

final class GeheimeAblage {
  static let instanz = GeheimeAblage()

  private static let geheim = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")

  private var kanal: FlutterMethodChannel?
  private var stand: Int?
  private var wecker: Timer?

  func melde(_ bote: FlutterBinaryMessenger) {
    let k = FlutterMethodChannel(name: "bitdm/ablage", binaryMessenger: bote)
    k.setMethodCallHandler { [weak self] aufruf, antwort in
      let felder = aufruf.arguments as? [String: Any]
      switch aufruf.method {
      case "kopiere":
        guard let self = self, let text = felder?["text"] as? String else {
          antwort(false)
          return
        }
        antwort(self.kopiere(text, sekunden: felder?["sekunden"] as? Int ?? 60))
      case "raeume", "leere":
        self?.raeume()
        antwort(true)
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
  }

  private func kopiere(_ text: String, sekunden: Int) -> Bool {
    let ablage = NSPasteboard.general
    ablage.prepareForNewContents(with: .currentHostOnly)
    let ging = ablage.setString(text, forType: .string)
    ablage.setString("", forType: Self.geheim)
    wecker?.invalidate()
    stand = ablage.changeCount
    wecker = Timer.scheduledTimer(withTimeInterval: TimeInterval(sekunden), repeats: false) {
      [weak self] _ in self?.raeume()
    }
    return ging
  }

  /// Leert die Ablage, wenn dort noch die letzte geheime Kopie liegt.
  func raeume() {
    wecker?.invalidate()
    wecker = nil
    guard let stand = stand else { return }
    self.stand = nil
    if NSPasteboard.general.changeCount == stand { NSPasteboard.general.clearContents() }
  }
}
