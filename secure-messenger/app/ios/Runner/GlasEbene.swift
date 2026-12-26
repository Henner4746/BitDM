// GlasEbene.swift — Apples Liquid Glass UEBER dem Inhalt von Flutter, auf dem iPhone. Fuer
// das Thema "Liquid Glass" (lib/oberflaeche/glas_ebene.dart). Ab iOS 26.
//
// WIE ES LIEGT. Flutter zeichnet den Inhalt (Nachrichten, Liste) in seine unterste
// Flaeche. Darueber liegt EINE Ansicht dieser Klasse, so gross wie die Seite. Alles, was
// Flutter im Stack danach zeichnet, legt es in eine eigene Flaeche DARUEBER: Schrift und
// Zeichen bleiben scharf. Dazwischen brechen echte `UIGlassEffect` den Inhalt darunter.
//
// WO DIE FORMEN LIEGEN, SAGT DART. Uebernommen wird es erst mit dem Bild, zu dem es
// gehoert: glas_ebene.dart macht die Ansicht in genau diesem Bild 1/64 Punkt flacher oder
// hoeher. Flutter setzt den neuen Rahmen in derselben CATransaction, in der es seine
// Flaechen austauscht, und hier kommt er in `frame` an. (Am Mac setzt Flutter den Rahmen
// bei jedem Bild, auf dem iPhone nur, wenn er sich geaendert hat.)
//
// "TRANSPARENZ REDUZIEREN" UND "KONTRAST ERHOEHEN" macht iOS von selbst: das Glas wird
// deckend, der weiche Rand ein Balken mit Haarlinie. BitDM tut dafuer nichts.

import Flutter
import UIKit

/// Eine Form aus Glas. Lage in Punkten, von oben links, gezaehlt vom Rand der Ebene.
struct GlasForm: Equatable {
  var lage: CGRect
  var rundung: CGFloat
  /// Was weiter hinten liegt, hat die kleinere Zahl.
  var rang = 0
  var ton: UIColor?
  /// Antwortet auf den Finger, wie Apples Glasknoepfe.
  var lebendig = false
  /// Name aus SF Symbols; vom System gezeichnet, im Glas selbst.
  var zeichen: String?
  var zeichenGroesse: CGFloat = 17
  var zeichenGewicht: CGFloat = 0.23
  var zeichenFarbe: UIColor?
  /// Kein Glas, sondern der weiche Rand, in dem der Inhalt unter Kopf und Schreibzeile
  /// verschwindet ("oben" oder "unten"). "grund": alles darunter weich und dunkler, wie hinter
  /// Apples Kontextmenue.
  var kante: String?
  /// Ein Hauch IM Glas, unter Zeichen und Schrift. Laege er in Flutter, bliebe er beim
  /// Druck auf eine lebendige Form als kleinere Scheibe stehen.
  var schleier: UIColor?
  /// Haelt das Glas hell oder dunkel fest: von selbst richtet es sich nach dem, was
  /// darunter liegt, und die Schrift darauf nicht.
  var dunkel = false
  /// Entsteht und vergeht weich, wie Apples Tafeln. DURCHSICHTIG GEMACHTES GLAS (alpha)
  /// kann UIKit nicht: der Inhalt darunter schiene scharf durch.
  var blende = false
  /// Gerade am Vergehen.
  var weg = false

  init?(_ roh: Any) {
    guard let m = roh as? [String: Any], let l = m["lage"] as? [Double], l.count == 5 else {
      return nil
    }
    func farbe(_ n: String) -> UIColor? {
      (m[n] as? NSNumber).map { UIColor(argb: $0.uint32Value) }
    }
    lage = CGRect(x: l[0], y: l[1], width: l[2], height: l[3])
    rundung = l[4]
    rang = m["rang"] as? Int ?? 0
    ton = farbe("ton")
    lebendig = m["lebendig"] as? Bool ?? false
    zeichen = m["zeichen"] as? String
    zeichenGroesse = m["zeichenGroesse"] as? Double ?? 17
    zeichenGewicht = m["zeichenGewicht"] as? Double ?? 0.23
    zeichenFarbe = farbe("zeichenFarbe")
    kante = m["kante"] as? String
    schleier = farbe("schleier")
    dunkel = m["dunkel"] as? Bool ?? false
    blende = m["blende"] as? Bool ?? false
    weg = m["weg"] as? Bool ?? false
  }
}

extension UIColor {
  convenience init(argb: UInt32) {
    self.init(
      red: CGFloat((argb >> 16) & 0xFF) / 255, green: CGFloat((argb >> 8) & 0xFF) / 255,
      blue: CGFloat(argb & 0xFF) / 255, alpha: CGFloat(argb >> 24) / 255)
  }

  /// In sRGB, wie Flutter zaehlt.
  func argb(_ wie: UITraitCollection) -> UInt32 {
    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    resolvedColor(with: wie).getRed(&r, green: &g, blue: &b, alpha: &a)
    func z(_ v: CGFloat) -> UInt32 { UInt32((min(max(v, 0), 1) * 255).rounded()) }
    return z(a) << 24 | z(r) << 16 | z(g) << 8 | z(b)
  }
}

extension UIImage.SymbolWeight {
  /// Aus Apples Zahl (UIFont.Weight).
  init(_ g: CGFloat) {
    self =
      switch g {
      case ..<0.1: .regular
      case ..<0.27: .medium
      case ..<0.35: .semibold
      default: .bold
      }
  }
}

/// APPLES EIGENER WEICHER RAND (`UIScrollEdgeEffect`): der Inhalt verschwimmt nach aussen
/// immer staerker. iOS gibt ihn nur an eine Liste, und eine, die Flutter zeichnet, kennt es
/// nicht. Also liegt hier eine leere, durchsichtige Liste ueber dem Inhalt, und iOS
/// verwischt, was unter ihr zu sehen ist. (Am Mac geht das nicht, dort macht es
/// lib/oberflaeche/glas_rand.dart.)
@available(iOS 26.0, *)
private final class Kante: UIView {
  private final class Rolle: UIScrollView {
    // Sonst zieht der harte Rand (Transparenz reduziert) eine zweite Linie unter der Uhr.
    override var safeAreaInsets: UIEdgeInsets { .zero }
  }

  private let rolle: UIScrollView = Rolle()
  /// Wie hoch der Rand wird, bestimmt, was in diesem Behaelter liegt. EINE LEERE ANSICHT
  /// ZAEHLT NICHT, ein Schild mit einem Leerzeichen schon.
  private let traeger = UIView()
  private let marke = UILabel()
  private let oben: Bool

  init(oben: Bool) {
    self.oben = oben
    super.init(frame: .zero)
    isUserInteractionEnabled = false
    rolle.contentInsetAdjustmentBehavior = .never
    rolle.showsVerticalScrollIndicator = false
    rolle.scrollsToTop = false
    addSubview(rolle)
    marke.text = "\u{2003}"
    traeger.addSubview(marke)
    addSubview(traeger)
    (oben ? rolle.topEdgeEffect : rolle.bottomEdgeEffect).style = .soft
    (oben ? rolle.bottomEdgeEffect : rolle.topEdgeEffect).isHidden = true
    let i = UIScrollEdgeElementContainerInteraction()
    i.scrollView = rolle
    i.edge = oben ? .top : .bottom
    traeger.addInteraction(i)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("nicht aus einer Xib") }

  /// Die Liste reicht von der Aussenkante der Form bis zum anderen Ende der Ebene. Bei
  /// offener Tastatur endet sie also an deren Oberkante, und dort sitzt der Rand.
  func setze(_ f: GlasForm, _ ganz: CGRect) {
    let l = f.lage
    overrideUserInterfaceStyle = f.dunkel ? .dark : .light
    frame =
      oben
      ? CGRect(x: l.minX, y: l.minY, width: l.width, height: ganz.maxY - l.minY)
      : CGRect(x: l.minX, y: ganz.minY, width: l.width, height: l.maxY - ganz.minY)
    rolle.frame = bounds
    // Mitten im Inhalt: am Ende einer Liste blendet iOS den Rand aus.
    rolle.contentSize = CGSize(width: bounds.width, height: bounds.height * 3)
    rolle.contentOffset.y = bounds.height
    traeger.frame = CGRect(
      x: 0, y: oben ? 0 : bounds.height - l.height, width: l.width, height: l.height)
    marke.frame = traeger.bounds.insetBy(dx: 16, dy: 10)
  }
}

/// Alles darunter weich und dunkler. ES LIEGT UEBER ALLEN FLAECHEN VON FLUTTER, auch ueber der
/// Schrift im Kopf: die steht in einer eigenen, und ein Filter von Flutter erreichte sie nicht.
@available(iOS 26.0, *)
private final class Grund: UIVisualEffectView {
  private var weg = true

  init() {
    super.init(effect: nil)
    isUserInteractionEnabled = false
    contentView.alpha = 0
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("nicht aus einer Xib") }

  func setze(_ f: GlasForm) {
    frame = f.lage
    overrideUserInterfaceStyle = f.dunkel ? .dark : .light
    contentView.backgroundColor = UIColor.black.withAlphaComponent(f.dunkel ? 0.28 : 0.1)
    guard weg != f.weg else { return }
    weg = f.weg
    DispatchQueue.main.async { [weak self] in
      UIView.animate(withDuration: f.weg ? 0.2 : 0.28, delay: 0, options: [.beginFromCurrentState]) {
        self?.effect = f.weg ? nil : UIBlurEffect(style: .systemUltraThinMaterial)
        self?.contentView.alpha = f.weg ? 0 : 1
      }
    }
  }
}

@available(iOS 26.0, *)
final class GlasEbene: UIView {
  private let halter: UIVisualEffectView
  private var boden: UIView { halter.contentView }
  private var da: [String: UIVisualEffectView] = [:]
  private var kanten: [String: Kante] = [:]
  private var gruende: [String: Grund] = [:]
  private var jetzt: [String: GlasForm] = [:]
  private var gleich: [String: GlasForm]?
  private var nummer = 0

  override init(frame: CGRect) {
    let e = UIGlassContainerEffect()
    // Null: gemeinsam gezeichnet, aber keine Form laeuft in eine andere.
    e.spacing = 0
    halter = UIVisualEffectView(effect: e)
    super.init(frame: frame)
    halter.frame = bounds
    halter.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    addSubview(halter)
    backgroundColor = .clear
    isAccessibilityElement = false
    accessibilityElementsHidden = true
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("nicht aus einer Xib") }

  // MARK: Finger
  //
  // DER FINGER GEHOERT FLUTTER. Um jede fremde Ansicht legt Flutter eine eigene
  // (FlutterTouchInterceptingView), die alles abfaengt und weiterreicht. Nimmt man ihr die
  // Bedienbarkeit, trifft der Finger gleich die Flaeche von Flutter darunter, als waere
  // hier nichts. Nur fuer lebendige Formen bleibt sie an: die muessen den Druck selbst
  // sehen, und Flutter bekommt ihn von ihr weitergereicht.

  override func didMoveToSuperview() {
    super.didMoveToSuperview()
    fingerweg()
  }

  private func fingerweg() {
    guard let huelle = superview else { return }
    huelle.isUserInteractionEnabled = jetzt.values.contains { $0.lebendig }
    // Diese Erkennung haelt jeden Druck zurueck, bis Dart sagt, wem er gehoert. Dart weiss
    // von der Ansicht nichts, sagte also nie etwas, und das Glas bliebe tot.
    for g in huelle.gestureRecognizers ?? []
    where String(describing: type(of: g)).contains("Delaying") {
      g.isEnabled = false
    }
  }

  override func hitTest(_ punkt: CGPoint, with event: UIEvent?) -> UIView? {
    let hier = convert(punkt, to: boden)
    for (id, f) in jetzt where f.lebendig && f.lage.contains(hier) {
      guard let g = da[id] else { continue }
      return g.hitTest(boden.convert(hier, to: g), with: event) ?? g
    }
    return nil
  }

  // MARK: Formen

  override var frame: CGRect { didSet { uebernimm() } }
  override var bounds: CGRect { didSet { uebernimm() } }

  func setze(_ formen: [String: GlasForm]) {
    gleich = formen
    nummer += 1
    // Kommt kein Bild mehr hinterher, dann eben so. NUR FUER DIESE FORMEN: waehrend einer
    // Bewegung griffe die Frist sonst den naechsten vor.
    let n = nummer
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
      guard let self = self, self.nummer == n else { return }
      self.uebernimm()
    }
  }

  private func uebernimm() {
    guard let neu = gleich else { return }
    gleich = nil
    guard neu != jetzt else { return }
    let warLebendig = jetzt.values.contains { $0.lebendig }
    UIView.performWithoutAnimation { lege(neu) }
    jetzt = neu
    if warLebendig != neu.values.contains(where: { $0.lebendig }) { fingerweg() }
  }

  private func lege(_ neu: [String: GlasForm]) {
    for (id, g) in da where neu[id] == nil || neu[id]!.kante != nil {
      g.removeFromSuperview()
      da[id] = nil
    }
    for (id, k) in kanten where neu[id]?.kante == nil {
      k.removeFromSuperview()
      kanten[id] = nil
    }
    for (id, g) in gruende where neu[id]?.kante != "grund" {
      g.removeFromSuperview()
      gruende[id] = nil
    }
    var umsortieren = false
    for (id, f) in neu {
      if f.kante == "grund" {
        let g = gruende[id] ?? Grund()
        if gruende[id] == nil {
          gruende[id] = g
          insertSubview(g, belowSubview: halter)
        }
        g.setze(f)
        continue
      }
      if let wo = f.kante {
        let k = kanten[id] ?? Kante(oben: wo == "oben")
        k.setze(f, bounds)
        if kanten[id] == nil {
          kanten[id] = k
          // UNTER das Glas: die Formen brechen, was der Rand schon geglaettet hat.
          insertSubview(k, belowSubview: halter)
        }
        continue
      }
      let alt = da[id] == nil ? nil : jetzt[id]
      let g = da[id] ?? UIVisualEffectView(effect: nil)
      da[id] = g
      if alt?.dunkel != f.dunkel { g.overrideUserInterfaceStyle = f.dunkel ? .dark : .light }
      // LAGE VOR WIRKUNG: sonst faehrt das Glas aus der Ecke herein.
      if alt?.lage != f.lage { g.frame = f.lage }
      if alt?.rundung != f.rundung { g.cornerConfiguration = .corners(radius: .fixed(f.rundung)) }
      if alt == nil || alt!.zeichen != f.zeichen || alt!.zeichenGroesse != f.zeichenGroesse
        || alt!.zeichenFarbe != f.zeichenFarbe || alt!.zeichenGewicht != f.zeichenGewicht
        || alt!.schleier != f.schleier || alt!.rundung != f.rundung
      {
        fuelle(g, f)
      }
      if alt == nil || alt!.ton != f.ton || alt!.lebendig != f.lebendig || alt!.weg != f.weg {
        if f.blende && (alt == nil || alt!.weg != f.weg) {
          blende(g, f)
        } else {
          g.effect = Self.wirkung(f)
        }
      }
      if alt?.rang != f.rang { umsortieren = true }
    }
    if umsortieren {
      for (id, _) in neu.filter({ $0.value.kante == nil })
        .sorted(by: { ($0.value.rang, $0.key) < ($1.value.rang, $1.key) })
      {
        if let g = da[id] { boden.addSubview(g) }
      }
    }
  }

  /// Apples Weg, Glas kommen und gehen zu lassen: die Wirkung selbst wird bewegt. Der
  /// Schleier darin geht mit.
  ///
  /// EIN ZEICHEN KOMMT NACH DEM GLAS UND GEHT VOR IHM: allein, ohne seinen Kreis, saehe es aus wie
  /// ein Rest.
  private func blende(_ g: UIVisualEffectView, _ f: GlasForm) {
    let zeichen = f.zeichen != nil
    if !f.weg {
      g.effect = nil
      g.contentView.alpha = 0
    }
    DispatchQueue.main.async {
      UIView.animate(
        withDuration: f.weg ? 0.12 : 0.24, delay: f.weg && zeichen ? 0.05 : 0,
        options: [.beginFromCurrentState]
      ) { g.effect = f.weg ? nil : Self.wirkung(f) }
      UIView.animate(
        withDuration: f.weg ? 0.09 : 0.18, delay: !f.weg && zeichen ? 0.1 : 0,
        options: [.beginFromCurrentState]
      ) { g.contentView.alpha = f.weg ? 0 : 1 }
    }
  }

  /// Was IM Glas liegt: der Schleier und darauf das Zeichen.
  private func fuelle(_ g: UIVisualEffectView, _ f: GlasForm) {
    g.contentView.subviews.forEach { $0.removeFromSuperview() }
    if let s = f.schleier {
      let v = UIView(frame: g.bounds)
      v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      v.backgroundColor = s
      v.cornerConfiguration = .corners(radius: .fixed(f.rundung))
      g.contentView.addSubview(v)
    }
    guard let name = f.zeichen else { return }
    let v = UIImageView(
      image: UIImage(
        systemName: name,
        withConfiguration: UIImage.SymbolConfiguration(
          pointSize: f.zeichenGroesse, weight: .init(f.zeichenGewicht), scale: .medium)))
    v.contentMode = .center
    v.tintColor = f.zeichenFarbe ?? .label
    v.isAccessibilityElement = false
    v.frame = g.bounds
    v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    g.contentView.addSubview(v)
  }

  /// DIE WIRKUNG WIRD KOPIERT: nachtraeglich geaendert, gilt sie nicht.
  private static func wirkung(_ f: GlasForm) -> UIVisualEffect {
    let e = UIGlassEffect(style: .regular)
    e.tintColor = f.ton
    e.isInteractive = f.lebendig
    return e
  }
}

/// MIT DER VORLESEFUNKTION (und im Simulator immer) legt Flutter eigene, unsichtbare Listen
/// ueber seinen Inhalt, `FlutterSemanticsScrollView`. iOS haelt die oberste davon fuer die
/// Liste der App und haengt ihr von sich aus einen weichen Rand unter die Uhr. Der laege
/// dann doppelt. Flutter legt diese Listen jederzeit neu an, deshalb wird es ihnen einmal
/// fuer alle beigebracht, statt sie zu suchen.
@available(iOS 26.0, *)
private enum FremdeRaender {
  static let aus: Void = {
    guard let k = NSClassFromString("FlutterSemanticsScrollView"),
      let oben = class_getSuperclass(k)
    else { return }
    let wann = #selector(UIView.didMoveToSuperview)
    guard let vorher = class_getMethodImplementation(oben, wann) else { return }
    typealias Ruf = @convention(c) (UIScrollView, Selector) -> Void
    let nachher: @convention(block) (UIScrollView) -> Void = { l in
      unsafeBitCast(vorher, to: Ruf.self)(l, wann)
      l.topEdgeEffect.isHidden = true
      l.bottomEdgeEffect.isHidden = true
    }
    // Schlaegt fehl, falls Flutter die Methode einmal selbst hat: dann bleibt alles, wie es war.
    class_addMethod(k, wann, imp_implementationWithBlock(nachher), "v@:")
  }()
}

/// Flutter haelt dieses Ding fest, und das Ding die Ansicht.
@available(iOS 26.0, *)
private final class Huelle: NSObject, FlutterPlatformView {
  let ebene: GlasEbene
  init(_ e: GlasEbene) { ebene = e }
  func view() -> UIView { ebene }
}

@available(iOS 26.0, *)
final class GlasFabrik: NSObject, FlutterPlatformViewFactory {
  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(
    withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?
  ) -> FlutterPlatformView {
    _ = FremdeRaender.aus
    let e = GlasEbene(frame: frame)
    GlasKanal.instanz.neu((args as? [String: Any])?["ebene"] as? String ?? "haupt", e)
    return Huelle(e)
  }
}
