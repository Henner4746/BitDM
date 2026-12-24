// FensterKanal.swift — Kanal "bitdm/fenster" am Mac (lib/core/fenster.dart).
//
//   nachVorn                 das Fenster holen, auch aus dem Dock
//   setzeScreenshotSperre    das Fenster aus Aufnahmen heraushalten
//   screenshotSperreMoeglich ob darauf hier Verlass ist
//
// VERSPROCHEN ERST AB macOS 27.3, denn nur dort ist es gemessen (27.3.1,
// 24.12.2026, aus einem fremden Prozess): mit `sharingType = .none` lehnt
// `screencapture` das Fenster ab, und in ScreenCaptureKit bleibt es leer, als
// Bild, als Video und im Ausschnitt des Schirms. NICHT gemessen: die Aufnahme
// des ganzen Schirms, der Mac war dabei gesperrt. Fuer aeltere Fassungen
// berichten andere, dass ScreenCaptureKit das Fenster trotzdem zeigt. Gesetzt
// wird die Sperre ueberall, BitDM verspricht sie dort nur nicht.

import Cocoa
import FlutterMacOS

final class FensterKanal {
  static let instanz = FensterKanal()

  private var kanal: FlutterMethodChannel?

  private static var verlass: Bool {
    if #available(macOS 27.3, *) { return true }
    return false
  }

  func melde(_ bote: FlutterBinaryMessenger, fenster: NSWindow) {
    let k = FlutterMethodChannel(name: "bitdm/fenster", binaryMessenger: bote)
    k.setMethodCallHandler { [weak fenster] aufruf, antwort in
      switch aufruf.method {
      case "nachVorn":
        FensterKanal.nachVorn(fenster)
        antwort(fenster != nil)
      case "setzeScreenshotSperre":
        let an = (aufruf.arguments as? [String: Any])?["an"] as? Bool ?? false
        fenster?.sharingType = an ? .none : .readOnly
        antwort(an && fenster != nil && Self.verlass)
      case "screenshotSperreMoeglich":
        antwort(Self.verlass)
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
  }

  static func nachVorn(_ fenster: NSWindow?) {
    guard let fenster = fenster else { return }
    if fenster.isMiniaturized { fenster.deminiaturize(nil) }
    NSApp.activate(ignoringOtherApps: true)
    fenster.makeKeyAndOrderFront(nil)
  }
}
