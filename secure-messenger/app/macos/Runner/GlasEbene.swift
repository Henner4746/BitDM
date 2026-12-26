// GlasEbene.swift — Apples Liquid Glass UEBER dem Inhalt von Flutter, fuer das
// Thema "Liquid Glass" (lib/oberflaeche/glas_ebene.dart). Ab macOS 26.
//
// WIE ES LIEGT. Flutter zeichnet den Inhalt (Nachrichten, Einstellungen) in seine
// unterste Zeichenflaeche. Darueber liegt EINE Ansicht dieser Klasse, so gross wie
// das Fenster, eingesetzt als AppKitView. Alles, was Flutter im Stack danach
// zeichnet, legt es in eine eigene Flaeche DARUEBER: Schrift und Zeichen bleiben
// scharf. Dazwischen brechen echte `NSGlassEffectView` den Inhalt darunter.
// Nachgemacht wird nichts. Wie der Inhalt an den Raendern ausblendet, macht Flutter
// (lib/oberflaeche/glas_rand.dart).
//
// EINE FUER ALLE FORMEN, nicht eine je Form: wo sich die Raender zweier
// AppKitViews ueberlappen, steht sonst scharfer Text im Glas (ausprobiert am
// 24.12.2026).
//
// WO DIE FORMEN LIEGEN, SAGT DART, uebernommen wird es erst mit dem Bild, zu dem es
// gehoert: Flutter setzt bei jedem Bild den Rahmen dieser Ansicht neu, in
// derselben CATransaction, in der es seine Flaechen austauscht. Genau dort
// (`frame.didSet`) kommen die Formen mit. Frueher uebernommen, liefe das Glas dem
// Inhalt beim Ziehen am Fensterrand voraus.

import Cocoa
import FlutterMacOS

/// Eine Form aus Glas. Lage in Punkten, von oben links.
struct GlasForm: Equatable {
  var lage: NSRect
  var rundung: CGFloat
  /// Was weiter hinten liegt, hat die kleinere Zahl.
  var rang = 0
  var klar = false
  var ton: NSColor?
  /// Antwortet auf Druck und Zeiger, wie Apples Glasknoepfe (ab macOS 27).
  var lebendig = false
  /// Name aus SF Symbols; vom System gezeichnet, im Glas selbst.
  var zeichen: String?
  var zeichenGroesse: CGFloat = 15
  var zeichenGewicht: CGFloat = 0
  var zeichenFarbe: NSColor?
  /// Liegt in der Titelzone und will geklickt werden (siehe `Griff`).
  var griff = false
  /// Nur der Griff, kein Glas: so steht auch die deckende Fassung in der
  /// Titelzone, ohne dass AppKit die Klicks schluckt.
  var ohneGlas = false
  /// Schliesst buendig an: neben der Form kein Schatten. Nur fuer Rang 0.
  var buendig = false

  init?(_ roh: Any) {
    guard let m = roh as? [String: Any], let l = m["lage"] as? [Double], l.count == 5 else {
      return nil
    }
    lage = NSRect(x: l[0], y: l[1], width: l[2], height: l[3])
    rundung = l[4]
    rang = m["rang"] as? Int ?? 0
    klar = m["klar"] as? Bool ?? false
    ton = (m["ton"] as? NSNumber).map { NSColor(argb: $0.uint32Value) }
    lebendig = m["lebendig"] as? Bool ?? false
    zeichen = m["zeichen"] as? String
    zeichenGroesse = m["zeichenGroesse"] as? Double ?? 15
    zeichenGewicht = m["zeichenGewicht"] as? Double ?? 0
    zeichenFarbe = (m["zeichenFarbe"] as? NSNumber).map { NSColor(argb: $0.uint32Value) }
    griff = m["griff"] as? Bool ?? false
    ohneGlas = m["ohneGlas"] as? Bool ?? false
    buendig = m["buendig"] as? Bool ?? false
  }
}

extension NSColor {
  convenience init(argb: UInt32) {
    self.init(
      srgbRed: CGFloat((argb >> 16) & 0xFF) / 255, green: CGFloat((argb >> 8) & 0xFF) / 255,
      blue: CGFloat(argb & 0xFF) / 255, alpha: CGFloat(argb >> 24) / 255)
  }
  var argb: UInt32 {
    let c = usingColorSpace(.sRGB) ?? .black
    func b(_ v: CGFloat) -> UInt32 { UInt32((min(max(v, 0), 1) * 255).rounded()) }
    return b(c.alphaComponent) << 24 | b(c.redComponent) << 16 | b(c.greenComponent) << 8
      | b(c.blueComponent)
  }
}

/// Nimmt auch den ersten Klick in ein inaktives Fenster an, wie die Ansicht von Flutter.
@available(macOS 26.0, *)
private final class Glas: NSGlassEffectView {
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Traegt ein Zeichen in einer lebendigen Form. DER TREFFER MUSS IM GLAS LIEGEN, nicht
/// auf dem Glas selbst: erst dann antwortet es auf den Druck. Weiter geht er von
/// selbst, die Kette der Antworter fuehrt zu Flutter.
private final class Traeger: NSView {
  weak var flutter: NSView?
  init(_ kind: NSView, _ flutter: NSView?) {
    self.flutter = flutter
    super.init(frame: kind.frame)
    kind.frame = bounds
    kind.autoresizingMask = [.width, .height]
    addSubview(kind)
    setAccessibilityElement(false)
  }
  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("nicht aus einer Xib") }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func hitTest(_ p: NSPoint) -> NSView? { super.hitTest(p) == nil ? nil : self }
  // Wer sich vorlesen laesst, was unter dem Zeiger liegt, soll den Knopf von Flutter
  // hoeren.
  override func accessibilityHitTest(_ p: NSPoint) -> Any? { flutter?.accessibilityHitTest(p) }
  // Sonst stuende das Bild im Zeichen ein zweites Mal da, als "AXImage add", und
  // Flutter haengte seinen eigenen Baum nicht mehr ein.
  override func accessibilityChildren() -> [Any]? { [] }
}

/// Haelt AppKit in der Titelzone davon ab, das Fenster zu ziehen, statt zu klicken.
///
/// EIN `NSControl` MUSS ES SEIN: nur unter so einem laesst AppKit den Druck in der
/// Hoehe der Titelleiste durch. Eine einfache `NSView` mit `mouseDownCanMoveWindow =
/// false` reicht nicht (ausprobiert auf macOS 27.3.1). Daneben zieht AppKit das Fenster
/// weiter selbst; den Doppelklick macht MainFlutterWindow.
private final class Griff: NSControl {
  weak var flutter: NSView?
  override var mouseDownCanMoveWindow: Bool { false }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func hitTest(_ p: NSPoint) -> NSView? { super.hitTest(p) == nil ? nil : flutter }
  override func accessibilityHitTest(_ p: NSPoint) -> Any? { flutter?.accessibilityHitTest(p) }
}

/// Flutter zaehlt von oben, AppKit von unten.
private class VonOben: NSView {
  override var isFlipped: Bool { true }
}

@available(macOS 26.0, *)
final class GlasEbene: NSView {
  override var isFlipped: Bool { true }

  /// ZWEI BEHAELTER, einer ueber dem anderen: in ein und demselben geht Glas, das auf Glas
  /// liegt, in dem unteren auf und ist nicht mehr zu sehen. Unten die Seitenleiste
  /// (Rang 0), oben alles andere, auch was auf ihr liegt.
  private let halter = [NSGlassEffectContainerView(), NSGlassEffectContainerView()]
  private let boden = [VonOben(), VonOben()]
  /// Um den unteren Behaelter. Die Seitenleiste wirft auch buendig den breiten Schatten einer
  /// schwebenden; [schneide] nimmt ihn an ihrer Kante weg.
  private let rahmen = VonOben()
  private var da: [String: NSGlassEffectView] = [:]
  private var griffe: [String: Griff] = [:]
  private var jetzt: [String: GlasForm] = [:]
  private var gleich: [String: GlasForm]?

  override init(frame: NSRect) {
    super.init(frame: frame)
    rahmen.frame = bounds
    addSubview(rahmen)
    for (i, (h, b)) in zip(halter, boden).enumerated() {
      h.frame = bounds
      h.autoresizingMask = i == 0 ? [] : [.width, .height]
      b.frame = bounds
      b.autoresizingMask = [.width, .height]
      h.contentView = b
      // Null: gemeinsam gezeichnet, aber keine Form laeuft in eine andere.
      h.spacing = 0
      (i == 0 ? rahmen : self).addSubview(h)
    }
    setAccessibilityElement(false)
  }

  /// Der Behaelter bleibt so gross wie das Fenster, nur sein Ausschnitt endet an der Kante.
  private func schneide() {
    let kante = jetzt.values.first { $0.buendig && !$0.ohneGlas }?.lage.maxX
    let breit = kante.map { min($0, bounds.width) } ?? bounds.width
    let platz = NSRect(x: 0, y: 0, width: breit, height: bounds.height)
    if rahmen.frame != platz { rahmen.frame = platz }
    if halter[0].frame != bounds { halter[0].frame = bounds }
    if rahmen.clipsToBounds != (kante != nil) { rahmen.clipsToBounds = kante != nil }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("nicht aus einer Xib") }

  /// KLICKS GEHEN DURCH, zu Flutter darunter. Ausnahme sind lebendige Formen: die
  /// sehen den Druck selbst und reichen ihn weiter (siehe `Traeger`).
  override func hitTest(_ punkt: NSPoint) -> NSView? {
    guard let hier = superview?.convert(punkt, to: self) else { return nil }
    for (id, f) in jetzt where f.lebendig && !f.ohneGlas && f.lage.contains(hier) {
      return da[id].map { $0.hitTest(convert(hier, to: $0.superview)) ?? $0 }
    }
    return flutter
  }

  /// Die Ansicht von Flutter, in der diese hier liegt. NICHT nil als Treffer:
  /// dann faende AppKit den Behaelter von Flutter um diese Ansicht, und der nimmt
  /// den ersten Klick in ein inaktives Fenster nicht an.
  private weak var flutter: NSView?
  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    var v = superview
    while let w = v, !String(describing: type(of: w)).hasSuffix("FlutterView") { v = w.superview }
    flutter = v
    for g in griffe.values { g.flutter = v }
  }

  override func accessibilityChildren() -> [Any]? { [] }

  override var frame: NSRect {
    didSet {
      uebernimm()
      schneide()
    }
  }

  /// Ob an dieser Stelle des Fensters ein Griff liegt.
  func griff(bei p: NSPoint) -> Bool {
    guard window != nil else { return false }
    let hier = convert(p, from: nil)
    return griffe.values.contains { $0.frame.contains(hier) }
  }

  func setze(_ formen: [String: GlasForm]) {
    gleich = formen
    // Kommt kein Bild mehr hinterher, dann eben so.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.uebernimm() }
  }

  private func uebernimm() {
    guard let neu = gleich else { return }
    gleich = nil
    guard neu != jetzt else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    for (id, glas) in da where neu[id]?.ohneGlas ?? true {
      glas.removeFromSuperview()
      da[id] = nil
    }
    for (id, g) in griffe where !(neu[id]?.griff ?? false) {
      g.removeFromSuperview()
      griffe[id] = nil
    }
    for (id, f) in neu {
      if f.griff {
        let g = griffe[id] ?? Griff()
        g.flutter = flutter
        g.frame = f.lage
        if griffe[id] == nil {
          griffe[id] = g
          g.setAccessibilityElement(false)
          addSubview(g)
        }
      }
    }
    var umsortieren = false
    for (id, f) in neu where !f.ohneGlas {
      // Was es schon gab, aber ohne Glas, hat hier noch keine Ansicht.
      let alt = da[id] == nil ? nil : jetzt[id]
      let glas = da[id] ?? Glas()
      if alt == nil {
        da[id] = glas
        glas.setAccessibilityElement(false)
      }
      if alt?.lage != f.lage { glas.frame = f.lage }
      if alt?.rundung != f.rundung { glas.cornerRadius = f.rundung }
      if alt?.klar != f.klar { glas.style = f.klar ? .clear : .regular }
      if alt == nil || alt!.ton != f.ton { glas.tintColor = f.ton }
      if #available(macOS 27.0, *), alt?.lebendig != f.lebendig {
        glas.effectIsInteractive = f.lebendig
      }
      if alt == nil || alt!.zeichen != f.zeichen || alt!.zeichenGroesse != f.zeichenGroesse
        || alt!.zeichenFarbe != f.zeichenFarbe || alt!.zeichenGewicht != f.zeichenGewicht
      {
        glas.contentView = f.zeichen.flatMap { bild($0, f) }.map { Traeger($0, flutter) }
      }
      if alt?.rang != f.rang { umsortieren = true }
      let platz = boden[min(max(f.rang, 0), 1)]
      if glas.superview !== platz { platz.addSubview(glas) }
    }
    jetzt = neu
    if umsortieren {
      for (id, _) in neu.filter({ !$0.value.ohneGlas })
        .sorted(by: { ($0.value.rang, $0.key) < ($1.value.rang, $1.key) })
      {
        if let g = da[id] { g.superview?.addSubview(g) }
      }
    }
    schneide()
    CATransaction.commit()
  }

  private func bild(_ name: String, _ f: GlasForm) -> NSView? {
    guard let b = NSImage(systemSymbolName: name, accessibilityDescription: nil) else { return nil }
    let v = NSImageView(image: b)
    v.symbolConfiguration = .init(
      pointSize: f.zeichenGroesse, weight: NSFont.Weight(f.zeichenGewicht), scale: .medium)
    v.imageScaling = .scaleNone
    v.contentTintColor = f.zeichenFarbe ?? .labelColor
    v.setAccessibilityElement(false)
    return v
  }
}

@available(macOS 26.0, *)
final class GlasFabrik: NSObject, FlutterPlatformViewFactory {
  func createArgsCodec() -> (FlutterMessageCodec & NSObjectProtocol)? {
    FlutterStandardMessageCodec.sharedInstance()
  }
  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    let e = GlasEbene(frame: .zero)
    GlasKanal.instanz.neu((args as? [String: Any])?["ebene"] as? String ?? "haupt", e)
    return e
  }
}
