// VerdecktesFeld.swift — ein verdecktes Passwort bleibt auch fuer die Bedienungshilfen
// verdeckt (lib/oberflaeche/geheim_feld.dart).
//
// WAS SONST GESCHAH (nachgemessen am 24.12.2026): Flutter zeigt Punkte und gibt den
// Bedienungshilfen auch Punkte. Sobald man aber tippt, legt es ein Textfeld von AppKit
// darunter, und dem gibt es den Text, wie er ist. VoiceOver und jedes Programm mit dem
// Recht "Bedienungshilfen" konnten das Passwort mitlesen.
//
// SOLANGE die Schreibmarke in so einem Feld steht (`an`), antworten die beiden Klassen
// von Flutter deshalb wie Apples eigenes Passwortfeld: Punkte statt Text, keine
// Ausschnitte, Rolle "secure". Sonst geht jede Frage weiter wie bisher.
//
// Die Klassen haben keinen oeffentlichen Kopf, also ueber die Laufzeit von Objective-C.
// Gibt es sie in einer spaeteren Fassung von Flutter nicht mehr, geschieht hier nichts;
// dann zeigt `tools/apple_felder.swift`, was die Bedienungshilfen sehen.

import Cocoa

enum VerdecktesFeld {
  static var an = false { didSet { if an { _ = einmal } } }

  private static func punkte(_ o: AnyObject) -> String {
    let n = (o as? NSTextView)?.string.count ?? (o as? NSTextField)?.stringValue.count ?? 0
    return String(repeating: "•", count: n)
  }

  private static let einmal: Void = {
    for name in ["FlutterTextField", "FlutterTextInputPlugin"] {
      guard let klasse = NSClassFromString(name) else { continue }
      objekt(klasse, "accessibilityValue") { punkte($0) as NSString }
      objekt(klasse, "accessibilitySelectedText") { _ in "" as NSString }
      objekt(klasse, "accessibilitySubrole") { _ in
        NSAccessibility.Subrole.secureTextField.rawValue as NSString
      }
      bereich(klasse, "accessibilityStringForRange:") {
        String(repeating: "•", count: $0.length) as NSString
      }
      bereich(klasse, "accessibilityAttributedStringForRange:") {
        NSAttributedString(string: String(repeating: "•", count: $0.length))
      }
      bereich(klasse, "accessibilityRTFForRange:") { _ in nil }
    }
  }()

  private static func tausche(_ k: AnyClass, _ s: Selector, _ bau: (IMP) -> IMP) {
    guard let m = class_getInstanceMethod(k, s) else { return }
    // Geerbt: dann bekommt nur diese Klasse eine eigene, nicht jedes Textfeld im Programm.
    class_replaceMethod(k, s, bau(method_getImplementation(m)), method_getTypeEncoding(m))
  }

  private static func objekt(
    _ k: AnyClass, _ name: String, _ statt: @escaping (AnyObject) -> AnyObject?
  ) {
    typealias Art = @convention(c) (AnyObject, Selector) -> AnyObject?
    let s = NSSelectorFromString(name)
    tausche(k, s) { alt in
      let sonst = unsafeBitCast(alt, to: Art.self)
      let neu: @convention(block) (AnyObject) -> AnyObject? = { an ? statt($0) : sonst($0, s) }
      return imp_implementationWithBlock(neu)
    }
  }

  private static func bereich(
    _ k: AnyClass, _ name: String, _ statt: @escaping (NSRange) -> AnyObject?
  ) {
    typealias Art = @convention(c) (AnyObject, Selector, NSRange) -> AnyObject?
    let s = NSSelectorFromString(name)
    tausche(k, s) { alt in
      let sonst = unsafeBitCast(alt, to: Art.self)
      let neu: @convention(block) (AnyObject, NSRange) -> AnyObject? = {
        an ? statt($1) : sonst($0, s, $1)
      }
      return imp_implementationWithBlock(neu)
    }
  }
}
