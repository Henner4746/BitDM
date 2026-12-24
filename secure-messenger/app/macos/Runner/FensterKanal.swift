// FensterKanal.swift — Kanal "bitdm/fenster" am Mac (lib/core/fenster.dart).
//
// Nur 'nachVorn'. EINE SCREENSHOT-SPERRE GIBT ES HIER ABSICHTLICH NICHT:
// `NSWindow.sharingType = .none` haelt seit macOS 15 die Aufnahme ueber
// ScreenCaptureKit nicht mehr ab. Ein Schalter, der "an" sagt und nichts
// verhindert, waere schlimmer als keiner. Die Einstellungen sagen es
// (lib/oberflaeche/home/einstellungen.dart).

import Cocoa
import FlutterMacOS

final class FensterKanal {
  static let instanz = FensterKanal()

  private var kanal: FlutterMethodChannel?

  func melde(_ bote: FlutterBinaryMessenger, fenster: NSWindow) {
    let k = FlutterMethodChannel(name: "bitdm/fenster", binaryMessenger: bote)
    k.setMethodCallHandler { [weak fenster] aufruf, antwort in
      switch aufruf.method {
      case "nachVorn":
        FensterKanal.nachVorn(fenster)
        antwort(fenster != nil)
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
