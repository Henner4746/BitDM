// Menueleiste.swift — Fenster zu heisst nicht beendet.
//
// Ist das an (Einstellungen, ab Werk ja), verschwindet beim Schliessen nur das
// Fenster samt Symbol im Dock. BitDM bleibt als Zeichen in der Menueleiste, die
// Leitung steht weiter, und Meldungen kommen an.
//
// DAS ZEICHEN SAGT NICHTS UEBER NACHRICHTEN: keine Zahl, kein Punkt. Die
// Menueleiste sieht jeder, der am Bildschirm vorbeigeht (dieselbe Regel wie
// beim Dock, lib/core/benachrichtigungen.dart).

import Cocoa

final class Menueleiste: NSObject {
  static let instanz = Menueleiste()

  private var zeichen: NSStatusItem?
  private weak var fenster: NSWindow?

  var an: Bool { zeichen != nil }

  func setze(an: Bool, oeffnen: String, beenden: String, fenster: NSWindow?) {
    self.fenster = fenster
    guard an else {
      guard let alt = zeichen else { return }
      NSStatusBar.system.removeStatusItem(alt)
      zeichen = nil
      // Ausgeschaltet, waehrend das Fenster zu ist: dann kaeme niemand mehr
      // an BitDM heran.
      if fenster?.isVisible == false, fenster?.isMiniaturized == false {
        FensterKanal.nachVorn(fenster)
      }
      return
    }
    let z = zeichen ?? NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    z.button?.image = Self.bild
    z.button?.setAccessibilityLabel("BitDM")
    let menue = NSMenu()
    let auf = NSMenuItem(title: oeffnen, action: #selector(oeffne), keyEquivalent: "")
    auf.target = self
    menue.addItem(auf)
    menue.addItem(.separator())
    menue.addItem(
      NSMenuItem(title: beenden, action: #selector(NSApplication.terminate(_:)), keyEquivalent: ""))
    z.menu = menue
    zeichen = z
  }

  @objc private func oeffne() { FensterKanal.nachVorn(fenster) }

  /// Statt zu schliessen. False: dann schliesst das Fenster wirklich.
  func nimmFenster(_ f: NSWindow) -> Bool {
    guard an else { return false }
    if f.styleMask.contains(.fullScreen) {
      // Erst aus dem Vollbild, sonst bleibt ein leerer schwarzer Raum zurueck.
      var merker: NSObjectProtocol?
      merker = NotificationCenter.default.addObserver(
        forName: NSWindow.didExitFullScreenNotification, object: f, queue: .main
      ) { [weak self, weak f] _ in
        if let m = merker { NotificationCenter.default.removeObserver(m) }
        if let f = f { self?.verstecke(f) }
      }
      f.toggleFullScreen(nil)
    } else {
      verstecke(f)
    }
    return true
  }

  private func verstecke(_ f: NSWindow) {
    f.orderOut(nil)
    NSApp.setActivationPolicy(.accessory)
    FensterKanal.instanz.pruefe(f)
  }

  /// Dieselbe Sprechblase aus Kaestchen wie in der Statusleiste von Android
  /// (res/drawable/ic_meldung.xml, Feld 24 x 24). Als Vorlage: macOS faerbt sie
  /// passend zur Leiste.
  private static let bild: NSImage = {
    let blase: [(CGFloat, CGFloat)] = [
      (4, 3), (20, 3), (20, 5), (22, 5), (22, 16), (20, 16), (20, 18), (11, 18), (11, 20),
      (9, 20), (9, 22), (6, 22), (6, 18), (4, 18), (4, 16), (2, 16), (2, 5), (4, 5),
    ]
    let b = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
      let weg = NSBezierPath()
      weg.move(to: NSPoint(x: blase[0].0, y: blase[0].1))
      for (x, y) in blase.dropFirst() { weg.line(to: NSPoint(x: x, y: y)) }
      weg.close()
      for x in [6, 10.5, 15] as [CGFloat] {
        weg.appendRect(NSRect(x: x, y: 9, width: 3, height: 3))
      }
      weg.windingRule = .evenOdd
      weg.transform(using: AffineTransform(scale: 18.0 / 24.0))
      NSColor.black.setFill()
      weg.fill()
      return true
    }
    b.isTemplate = true
    return b
  }()
}
