// Feldname.swift — gibt den Textfeldern von Flutter fuer die Bedienungshilfen ihren Namen.
// Warum das noetig ist und woher er kommt: lib/core/feldnamen.dart.
//
// Wie in VerdecktesFeld.swift ueber die Laufzeit von Objective-C, denn Flutters Klassen haben
// keinen oeffentlichen Kopf. Gibt es sie einmal nicht mehr, geschieht hier nichts; nachsehen
// laesst es sich mit tools/apple_felder.swift.

import Cocoa

enum Feldname {
  /// Mitte jedes Felds in Punkten des Fensters, gezaehlt von oben links, und sein Name.
  private static var felder: [(CGPoint, String)] = []

  static func setze(_ roh: [Any]) {
    _ = einmal
    felder = stride(from: 0, to: roh.count - roh.count % 3, by: 3).compactMap { i in
      guard let x = roh[i] as? Double, let y = roh[i + 1] as? Double, let n = roh[i + 2] as? String
      else { return nil }
      return (CGPoint(x: x, y: y), n)
    }
  }

  private static func name(_ feld: NSView) -> String? {
    guard let hoch = feld.window?.contentView?.bounds.height else { return nil }
    // Der Rahmen kommt von Flutter, in Punkten des Fensters von UNTEN links.
    let r = feld.frame, mitte = CGPoint(x: r.midX, y: hoch - r.midY)
    let treffer = felder.min { abstand($0.0, mitte) < abstand($1.0, mitte) }
    guard let t = treffer, abstand(t.0, mitte) < 12, !t.1.isEmpty else { return nil }
    return t.1
  }

  private static func abstand(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

  private static let einmal: Void = {
    typealias Art = @convention(c) (AnyObject, Selector) -> AnyObject?
    let s = #selector(NSView.accessibilityLabel)
    // Das Feld selbst, seine Zelle (sie antwortet, solange niemand darin schreibt) und der
    // Schreiber, sobald die Marke darin steht.
    for klasse in ["FlutterTextField", "FlutterTextFieldCell", "FlutterTextInputPlugin"] {
      guard let k = NSClassFromString(klasse), let m = class_getInstanceMethod(k, s) else { continue }
      let sonst = unsafeBitCast(method_getImplementation(m), to: Art.self)
      let neu: @convention(block) (AnyObject) -> AnyObject? = { o in
        let feld: NSView?
        if klasse == "FlutterTextField" {
          feld = o as? NSView
        } else if klasse == "FlutterTextFieldCell" {
          feld = (o as? NSCell)?.controlView
        } else {
          let c = NSSelectorFromString("client")
          feld = o.responds(to: c) ? o.perform(c)?.takeUnretainedValue() as? NSView : nil
        }
        return feld.flatMap(name) as NSString? ?? sonst(o, s)
      }
      class_replaceMethod(k, s, imp_implementationWithBlock(neu), method_getTypeEncoding(m))
    }
  }()
}
