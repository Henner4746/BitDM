// GlasKanal.swift — Kanal "bitdm/glas" auf dem iPhone: was das Thema "Liquid Glass" vom
// System braucht (lib/core/glas.dart). Das Glas selbst steht in GlasEbene.swift, die
// Mac-Seite in macos/Runner/GlasKanal.swift.
//
//   stand     was es hier gibt: Farben des Systems in seinem jetzigen Aussehen, hell oder
//             dunkel, die Bedienungshilfen
//   setze     Thema an oder aus: ab dann meldet sich, was sich am System aendert
//   formen    wo Glas liegen soll
//   zeichen   Zeichen aus SF Symbols, vom System gezeichnet
//
// EINE AKZENTFARBE HAT iOS NICHT, der Mac schon. Hier ist es Apples Blau.

import Flutter
import UIKit

final class GlasKanal {
  static let instanz = GlasKanal()

  private var kanal: FlutterMethodChannel?
  /// Ob das Thema gerade gilt. Danach richtet sich auch der Vorhang (SceneDelegate.swift).
  private(set) var an = false
  private var horcher: [NSObjectProtocol] = []
  private var spur: Any?

  /// Schwach: die Ansichten gehoeren Flutter.
  private var ebenen = NSMapTable<NSString, UIView>.strongToWeakObjects()
  /// Was fuer eine Ebene kam, bevor es sie gab.
  private var offen: [String: [String: GlasForm]] = [:]
  /// Die Nummer der juengsten Meldung je Ebene (siehe `formen`).
  private var letzte: [String: Int] = [:]

  /// VOR DEM ERSTEN BILD VON DART: danach fragt Flutter die Fabrik nicht mehr.
  func melde(_ register: FlutterPluginRegistry, _ bote: FlutterBinaryMessenger) {
    if #available(iOS 26.0, *) {
      register.registrar(forPlugin: "GlasEbene")?.register(GlasFabrik(), withId: "bitdm/glasebene")
    }
    let k = FlutterMethodChannel(name: "bitdm/glas", binaryMessenger: bote)
    k.setMethodCallHandler { [weak self] aufruf, antwort in
      let felder = aufruf.arguments as? [String: Any] ?? [:]
      switch aufruf.method {
      case "stand":
        antwort(self?.stand())
      case "setze":
        self?.setze(felder["an"] as? Bool ?? false)
        antwort(self?.stand())
      case "formen":
        self?.formen(felder)
        antwort(nil)
      case "zeichen":
        let wunsch = felder["zeichen"] as? [[String: Any]] ?? []
        antwort(wunsch.map { Self.zeichen($0) as Any? ?? NSNull() })
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
  }

  private func sage() { kanal?.invokeMethod("stand", arguments: stand()) }

  private var fenster: UIWindow? {
    UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first
  }

  // MARK: Stand

  private static let farben: [(String, UIColor)] = [
    ("akzent", .systemBlue), ("text", .label), ("text2", .secondaryLabel),
    ("trenner", .separator), ("fenster", .systemBackground), ("inhalt", .systemBackground),
    ("gruppengrund", .systemGroupedBackground), ("gruppe", .secondarySystemGroupedBackground),
    ("auswahl", .systemBlue), ("auswahlMatt", .systemGray5), ("rot", .systemRed),
    ("gruen", .systemGreen), ("orange", .systemOrange),
    ("textwahl", .systemBlue.withAlphaComponent(0.28)),
    ("fuell1", .systemFill), ("fuell2", .secondarySystemFill), ("fuell3", .tertiarySystemFill),
    ("fuell4", .quaternarySystemFill),
  ]

  private func stand() -> [String: Any] {
    guard #available(iOS 26.0, *) else { return ["moeglich": false] }
    let wie = fenster?.traitCollection ?? .current
    var farben: [String: NSNumber] = [:]
    for (name, farbe) in Self.farben { farben[name] = NSNumber(value: farbe.argb(wie)) }
    return [
      "moeglich": true,
      "dunkel": wie.userInterfaceStyle == .dark,
      "farben": farben,
      "ohneTransparenz": UIAccessibility.isReduceTransparencyEnabled,
      "mehrKontrast": UIAccessibility.isDarkerSystemColorsEnabled,
      // Deckend macht iOS das Glas dann selbst, siehe GlasEbene.swift.
      "systemDeckt": true,
    ]
  }

  private func setze(_ soll: Bool) {
    guard #available(iOS 26.0, *), soll != an else { return }
    an = soll
    let mitte = NotificationCenter.default
    guard soll else {
      horcher.forEach { mitte.removeObserver($0) }
      horcher = []
      offen = [:]
      return
    }
    for name in [
      UIAccessibility.reduceTransparencyStatusDidChangeNotification,
      UIAccessibility.darkerSystemColorsStatusDidChangeNotification,
    ] {
      horcher.append(
        mitte.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.sage() })
    }
    // Hell und dunkel, auch waehrend es laeuft. Bleibt am Fenster haengen; aus heisst: es
    // sagt nichts weiter.
    if spur == nil, let w = fenster {
      spur = MainActor.assumeIsolated {
        w.registerForTraitChanges([
          UITraitUserInterfaceStyle.self, UITraitAccessibilityContrast.self,
        ]) { [weak self] (w: UIWindow, _: UITraitCollection) in
          guard self?.an == true else { return }
          self?.sage()
          Self.faerbeTastatur(w)
        }
      }
    }
  }

  /// WECHSELT DAS iPHONE BEIM TIPPEN AUF DUNKEL, blieb die offene Tastatur hell: Flutter sagt
  /// ihr das Aussehen nur beim Oeffnen. Hier bekommt es das Feld, in dem gerade geschrieben wird.
  private static func faerbeTastatur(_ w: UIWindow) {
    func finde(_ v: UIView) -> UIView? {
      if v.isFirstResponder { return v }
      for u in v.subviews { if let f = finde(u) { return f } }
      return nil
    }
    let kann = #selector(setter: UITextInputTraits.keyboardAppearance)
    guard let feld = finde(w), feld.responds(to: kann) else { return }
    let wie: UIKeyboardAppearance = w.traitCollection.userInterfaceStyle == .dark ? .dark : .light
    feld.setValue(wie.rawValue, forKey: "keyboardAppearance")
    feld.reloadInputViews()
  }

  // MARK: Formen

  private func formen(_ felder: [String: Any]) {
    guard #available(iOS 26.0, *) else { return }
    let id = felder["ebene"] as? String ?? "haupt"
    // Ueberholte Meldungen weg, wie am Mac.
    let nr = felder["nr"] as? Int ?? 0
    if nr < letzte[id] ?? 0 { return }
    letzte[id] = nr
    let f = (felder["formen"] as? [String: Any] ?? [:]).compactMapValues { GlasForm($0) }
    if let e = ebenen.object(forKey: id as NSString) as? GlasEbene {
      e.setze(f)
    } else {
      offen[id] = f.isEmpty ? nil : f
    }
  }

  @available(iOS 26.0, *)
  func neu(_ id: String, _ e: GlasEbene) {
    ebenen.setObject(e, forKey: id as NSString)
    if let f = offen.removeValue(forKey: id) { e.setze(f) }
  }

  // MARK: Zeichen

  /// Ein Zeichen als Bild in Schirmaufloesung, weiss auf durchsichtig. Die Farbe gibt ihm
  /// Flutter. "bitdm.app" ist das Zeichen von BitDM selbst, rund wie auf dem Startbildschirm.
  private static func zeichen(_ m: [String: Any]) -> [String: Any]? {
    let massstab = m["massstab"] as? Double ?? 3
    let name = m["name"] as? String ?? "", punkt = m["groesse"] as? Double ?? 17
    let app = name == "bitdm.app"
    guard
      let bild = app
        ? UIImage(named: "AppIcon60x60") ?? UIImage(named: "AppIcon")
        : UIImage(
          systemName: name,
          withConfiguration: UIImage.SymbolConfiguration(
            pointSize: punkt, weight: .init(m["gewicht"] as? Double ?? 0), scale: .medium))?
          .withTintColor(.white, renderingMode: .alwaysOriginal)
    else { return nil }
    let g = app ? CGSize(width: punkt, height: punkt) : bild.size
    let w = Int((g.width * massstab).rounded(.up)), h = Int((g.height * massstab).rounded(.up))
    guard
      let k = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    k.translateBy(x: 0, y: CGFloat(h))
    k.scaleBy(x: massstab, y: -massstab)
    UIGraphicsPushContext(k)
    let ganz = CGRect(origin: .zero, size: g)
    if app { UIBezierPath(roundedRect: ganz, cornerRadius: punkt * 0.2237).addClip() }
    bild.draw(in: ganz)
    UIGraphicsPopContext()
    guard let daten = k.data else { return nil }
    return [
      "b": w, "h": h,
      "punkte": FlutterStandardTypedData(bytes: Data(bytes: daten, count: w * h * 4)),
    ]
  }
}
