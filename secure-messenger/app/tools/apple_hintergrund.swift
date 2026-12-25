// apple_hintergrund.swift bunt|weiss|schwarz — ein Fenster ueber dem ganzen
// Schreibtisch, hinter allen anderen. Fuer tools/apple_glas.sh: so steht auf den
// Bildern kein Schreibtisch eines Menschen, und jeder Lauf sieht dasselbe.
import Cocoa

final class Grund: NSView {
  let art: String
  init(_ rahmen: NSRect, _ art: String) {
    self.art = art
    super.init(frame: rahmen)
  }
  required init?(coder: NSCoder) { nil }

  override func draw(_ dirtyRect: NSRect) {
    switch art {
    case "weiss": NSColor.white.setFill()
      bounds.fill()
    case "schwarz": NSColor.black.setFill()
      bounds.fill()
    default:
      // Unruhig mit Absicht: harte Kanten, Hell neben Dunkel, viele Farben.
      let farben: [NSColor] = [
        .systemRed, .systemYellow, .white, .systemBlue, .black, .systemGreen, .systemPink,
        .systemOrange, .systemTeal, .systemPurple,
      ]
      let b: CGFloat = 90
      var i = 0
      var x: CGFloat = -bounds.height
      while x < bounds.width {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: x, y: 0))
        p.line(to: NSPoint(x: x + b, y: 0))
        p.line(to: NSPoint(x: x + b + bounds.height, y: bounds.height))
        p.line(to: NSPoint(x: x + bounds.height, y: bounds.height))
        p.close()
        farben[i % farben.count].setFill()
        p.fill()
        i += 1
        x += b
      }
    }
  }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let schirm = NSScreen.main!.frame
let f = NSWindow(contentRect: schirm, styleMask: .borderless, backing: .buffered, defer: false)
f.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
f.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
f.contentView = Grund(NSRect(origin: .zero, size: schirm.size), CommandLine.arguments.last ?? "bunt")
f.orderFrontRegardless()
app.run()
