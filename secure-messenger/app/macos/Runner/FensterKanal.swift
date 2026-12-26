// FensterKanal.swift — Kanal "bitdm/fenster" am Mac (lib/core/fenster.dart).
//
//   nachVorn                 das Fenster holen, auch aus dem Dock
//   setzeScreenshotSperre    das Fenster aus Aufnahmen heraushalten
//   screenshotSperreMoeglich ob darauf hier Verlass ist
//   verdeckt                 ob gerade ein Passwort getippt wird (VerdecktesFeld.swift)
//   feldnamen                wie die Textfelder heissen (Feldname.swift)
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
      case "menueleiste":
        let felder = aufruf.arguments as? [String: Any] ?? [:]
        Menueleiste.instanz.setze(
          an: felder["an"] as? Bool ?? false,
          gesperrt: felder["gesperrt"] as? Bool ?? false,
          hinweis: felder["hinweis"] as? String,
          oeffnen: felder["oeffnen"] as? String ?? "BitDM",
          beenden: felder["beenden"] as? String ?? "Quit", fenster: fenster)
        antwort(nil)
      case "verdeckt":
        VerdecktesFeld.an = (aufruf.arguments as? [String: Any])?["an"] as? Bool ?? false
        antwort(nil)
      case "feldnamen":
        Feldname.setze(aufruf.arguments as? [Any] ?? [])
        antwort(nil)
      case "screenshotSperreMoeglich":
        antwort(Self.verlass)
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
    horche(fenster)
  }

  /// Sagt Dart, ob das Fenster da ist. Warum Flutters eigene Meldung nicht
  /// genuegt, steht bei Fenster.horche.
  private var zuletztDa = true

  /// Ob der Mac selbst gesperrt ist oder gerade jemand anders daran arbeitet
  /// (schneller Benutzerwechsel). Dann sieht das Fenster niemand, auch wenn es
  /// offen ist, und die Sperrfrist laeuft.
  private var macGesperrt = false

  private func horche(_ fenster: NSWindow) {
    // Undokumentiert, aber seit vielen Fassungen der einzige Weg, davon zu
    // erfahren. Bleibt die Meldung aus, gilt das Fenster eben als da.
    let verteilt = DistributedNotificationCenter.default()
    for (name, zu) in [("com.apple.screenIsLocked", true), ("com.apple.screenIsUnlocked", false)] {
      verteilt.addObserver(
        forName: Notification.Name(name), object: nil, queue: .main
      ) { [weak self, weak fenster] _ in
        self?.macGesperrt = zu
        self?.pruefe(fenster)
      }
    }
    let arbeit = NSWorkspace.shared.notificationCenter
    for (name, zu) in [
      (NSWorkspace.sessionDidResignActiveNotification, true),
      (NSWorkspace.sessionDidBecomeActiveNotification, false),
    ] {
      arbeit.addObserver(forName: name, object: nil, queue: .main) { [weak self, weak fenster] _ in
        self?.macGesperrt = zu
        self?.pruefe(fenster)
      }
    }
    let mitte = NotificationCenter.default
    for name in [
      NSWindow.didMiniaturizeNotification, NSWindow.didDeminiaturizeNotification,
    ] {
      mitte.addObserver(forName: name, object: fenster, queue: .main) { [weak self, weak fenster] _ in
        self?.pruefe(fenster)
      }
    }
    for name in [NSApplication.didHideNotification, NSApplication.didUnhideNotification] {
      mitte.addObserver(forName: name, object: nil, queue: .main) { [weak self, weak fenster] _ in
        self?.pruefe(fenster)
      }
    }
  }

  /// Bittet Dart um eine Seite (Fenster.horche).
  func zeige(_ seite: String) { kanal?.invokeMethod("seite", arguments: seite) }

  func pruefe(_ fenster: NSWindow?) {
    guard let f = fenster else { return }
    let da = f.isVisible && !f.isMiniaturized && !NSApp.isHidden && !macGesperrt
    guard da != zuletztDa else { return }
    zuletztDa = da
    kanal?.invokeMethod("sichtbar", arguments: da)
  }

  static func nachVorn(_ fenster: NSWindow?) {
    guard let fenster = fenster else { return }
    // Aus der Menueleiste zurueck: erst wieder eine gewoehnliche App mit Symbol
    // im Dock, sonst bliebe oben das Menue der vorigen App stehen.
    if NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) }
    if fenster.isMiniaturized { fenster.deminiaturize(nil) }
    NSApp.activate(ignoringOtherApps: true)
    fenster.makeKeyAndOrderFront(nil)
    instanz.pruefe(fenster)
  }
}
