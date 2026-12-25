// Menueleiste.swift — Fenster zu heisst nicht beendet.
//
// Ist das an (Einstellungen, ab Werk ja), verschwindet beim Schliessen nur das
// Fenster samt Symbol im Dock. BitDM bleibt als Zeichen in der Menueleiste, die
// Leitung steht weiter, und Meldungen kommen an.
//
// DAS ZEICHEN SAGT NICHTS UEBER NACHRICHTEN: keine Zahl, kein Punkt. Die
// Menueleiste sieht jeder, der am Bildschirm vorbeigeht (dieselbe Regel wie
// beim Dock, lib/core/benachrichtigungen.dart).
//
// ES SAGT ABER, WENN NICHTS ANKOMMT: gesperrt traegt es ein Schloss statt der
// Punkte, und oben im Menue steht warum, auch bei "keine Verbindung". Ohne
// Fenster gibt es dafuer keinen anderen Platz.

import Cocoa

final class Menueleiste: NSObject {
  static let instanz = Menueleiste()

  private var zeichen: NSStatusItem?
  private weak var fenster: NSWindow?

  var an: Bool { zeichen != nil }

  func setze(
    an: Bool, gesperrt: Bool, hinweis: String?, oeffnen: String, beenden: String,
    fenster: NSWindow?
  ) {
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
    z.button?.image = gesperrt ? Self.bildGesperrt : Self.bild
    z.button?.setAccessibilityLabel(["BitDM", hinweis].compactMap { $0 }.joined(separator: ". "))
    let menue = NSMenu()
    if let hinweis = hinweis {
      // Ohne Ziel und Aktion zeichnet AppKit die Zeile grau.
      menue.addItem(NSMenuItem(title: hinweis, action: nil, keyEquivalent: ""))
      menue.addItem(.separator())
    }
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
  private static let bild = zeichne([
    [(6, 9), (9, 9), (9, 12), (6, 12)], [(10.5, 9), (13.5, 9), (13.5, 12), (10.5, 12)],
    [(15, 9), (18, 9), (18, 12), (15, 12)],
  ])

  /// Dieselbe Blase mit einem Schloss darin: Buegel und Kasten.
  private static let bildGesperrt = zeichne([
    [(8.5, 9), (8.5, 5), (15.5, 5), (15.5, 9), (13.5, 9), (13.5, 7), (10.5, 7), (10.5, 9)],
    [(7, 9), (17, 9), (17, 15.5), (7, 15.5)],
  ])

  /// Die Blase, aus der [loecher] ausgeschnitten sind.
  private static func zeichne(_ loecher: [[(CGFloat, CGFloat)]]) -> NSImage {
    let blase: [(CGFloat, CGFloat)] = [
      (4, 3), (20, 3), (20, 5), (22, 5), (22, 16), (20, 16), (20, 18), (11, 18), (11, 20),
      (9, 20), (9, 22), (6, 22), (6, 18), (4, 18), (4, 16), (2, 16), (2, 5), (4, 5),
    ]
    let b = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
      let weg = NSBezierPath()
      for zug in [blase] + loecher {
        weg.move(to: NSPoint(x: zug[0].0, y: zug[0].1))
        for (x, y) in zug.dropFirst() { weg.line(to: NSPoint(x: x, y: y)) }
        weg.close()
      }
      weg.windingRule = .evenOdd
      weg.transform(using: AffineTransform(scale: 18.0 / 24.0))
      NSColor.black.setFill()
      weg.fill()
      return true
    }
    b.isTemplate = true
    return b
  }
}
