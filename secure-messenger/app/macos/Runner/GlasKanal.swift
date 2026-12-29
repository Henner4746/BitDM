// GlasKanal.swift — Kanal "bitdm/glas": was das Thema "Liquid Glass" vom Mac braucht
// (lib/core/glas.dart). Das Glas selbst steht in GlasEbene.swift.
//
//   stand     was es hier gibt: Farben des Systems in seinem jetzigen Aussehen, hell
//             oder dunkel, die Bedienungshilfen, die Titelzone
//   setze     Thema an oder aus: baut das Fenster um und zurueck
//   formen    wo Glas liegen soll
//   zeichen   Zeichen aus SF Symbols, vom System gezeichnet
//   haptik    beim Ziehen rastet etwas ein: das Trackpad tickt, wenn der Finger darauf liegt
//
// AUS HEISST AUS. Solange das Thema nicht gewaehlt ist, ist jede Eigenschaft des
// Fensters wie beim Start, es gibt keine Glasansicht, und auf Farben und Aussehen
// des Systems hoert niemand.

import Cocoa
import FlutterMacOS

final class GlasKanal {
  static let instanz = GlasKanal()

  private var kanal: FlutterMethodChannel?
  private weak var fenster: NSWindow?

  private var an = false
  private var horcher: [(NotificationCenter, NSObjectProtocol)] = []
  private var aussehen: NSKeyValueObservation?

  /// Schwach: die Ansichten gehoeren Flutter.
  private var ebenen = NSMapTable<NSString, NSView>.strongToWeakObjects()
  /// Was fuer eine Ebene kam, bevor es sie gab.
  private var offen: [String: [String: GlasForm]] = [:]
  /// Die Nummer der juengsten Meldung je Ebene (siehe `formen`).
  private var letzte: [String: Int] = [:]

  /// VOR DEM ERSTEN BILD VON DART: danach fragt Flutter die Fabrik nicht mehr.
  func melde(_ flutter: FlutterViewController, fenster: NSWindow) {
    self.fenster = fenster
    if #available(macOS 26.0, *) {
      flutter.registrar(forPlugin: "GlasEbene").register(GlasFabrik(), withId: "bitdm/glasebene")
    }
    let k = FlutterMethodChannel(name: "bitdm/glas", binaryMessenger: flutter.engine.binaryMessenger)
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
      case "haptik":
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
        antwort(nil)
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
  }

  private func sage() { kanal?.invokeMethod("stand", arguments: stand()) }

  // MARK: Stand

  private static let farben: [(String, NSColor)] = {
    var f: [(String, NSColor)] = [
      ("akzent", .controlAccentColor), ("text", .labelColor), ("text2", .secondaryLabelColor),
      ("trenner", .separatorColor), ("fenster", .windowBackgroundColor),
      ("inhalt", .textBackgroundColor), ("auswahl", .selectedContentBackgroundColor),
      ("auswahlMatt", .unemphasizedSelectedContentBackgroundColor), ("rot", .systemRed),
      ("gruen", .systemGreen), ("orange", .systemOrange), ("textwahl", .selectedTextBackgroundColor),
    ]
    if #available(macOS 14.0, *) {
      f += [
        ("fuell1", .systemFill), ("fuell2", .secondarySystemFill),
        ("fuell3", .tertiarySystemFill), ("fuell4", .quaternarySystemFill),
        ("fuell5", .quinarySystemFill),
      ]
    }
    return f
  }()

  private func stand() -> [String: Any] {
    guard #available(macOS 26.0, *), let fenster = fenster else { return ["moeglich": false] }
    // Nicht das Aussehen des Fensters: das folgt der App, und die dem System.
    let wie = NSApp.effectiveAppearance
    var farben: [String: NSNumber] = [:]
    wie.performAsCurrentDrawingAppearance {
      for (name, farbe) in Self.farben { farben[name] = NSNumber(value: farbe.argb) }
    }
    let system = NSWorkspace.shared
    return [
      "moeglich": true,
      "dunkel": wie.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua,
      "farben": farben,
      "ohneTransparenz": system.accessibilityDisplayShouldReduceTransparency,
      "mehrKontrast": system.accessibilityDisplayShouldIncreaseContrast,
      "aktiv": fenster.isKeyWindow,
      // So hoch ist die Titelzone; der Inhalt reicht darunter durch.
      "oben": Double(max(0, fenster.frame.height - fenster.contentLayoutRect.maxY)),
      "ecke": Double(ecke(fenster)),
      "buendig": Self.buendig,
    ]
  }

  /// Ab macOS 27 reichen Seitenleisten bis an den Rand des Fensters, auf 26 schweben sie.
  private static var buendig: Bool {
    if #available(macOS 27.0, *) { return true }
    return false
  }

  /// Wie rund das Fenster ist. macOS 27 sagt es selbst; auf 26 haben Fenster mit
  /// Werkzeugleiste 26 Punkt.
  @available(macOS 26.0, *)
  private func ecke(_ fenster: NSWindow) -> CGFloat {
    guard #available(macOS 27.0, *), let inhalt = fenster.contentView, inhalt.bounds.width > 40 else {
      return 26
    }
    if fenster.styleMask.contains(.fullScreen) { return 0 }
    let f = Eckenfrager(frame: inhalt.bounds.insetBy(dx: 4, dy: 4))
    inhalt.addSubview(f)
    inhalt.layoutSubtreeIfNeeded()
    let r = f.effectiveCornerRadii?.bottomLeft ?? 0
    f.removeFromSuperview()
    return r > 0 ? r + 4 : 16
  }

  // MARK: An und aus

  private func setze(_ soll: Bool) {
    guard #available(macOS 26.0, *), let fenster = fenster, soll != an else { return }
    an = soll
    // Die Titelleiste umzubauen, nimmt dem Eingabefeld die Tastatur weg.
    // Flutter merkt davon nichts, und wer gerade schreibt, schriebe ins Leere.
    let dran = fenster.firstResponder
    // UND DAS FENSTER BLEIBT SO GROSS, WIE ES WAR: AppKit haelt dabei den Inhalt gleich
    // gross und nimmt dem Fenster eine Titelleiste ab, bei jedem Start eine mehr.
    let rahmen = fenster.frame
    soll ? einschalten(fenster) : ausschalten(fenster)
    if !fenster.styleMask.contains(.fullScreen) { fenster.setFrame(rahmen, display: true) }
    if let dran = dran, fenster.firstResponder !== dran { fenster.makeFirstResponder(dran) }
  }

  private func einschalten(_ fenster: NSWindow) {
    fenster.styleMask.insert(.fullSizeContentView)
    fenster.titlebarAppearsTransparent = true
    fenster.titleVisibility = .hidden
    fenster.titlebarSeparatorStyle = .none
    if !fenster.styleMask.contains(.fullScreen) { leisteAn(fenster) }

    let mitte = NotificationCenter.default, raum = NSWorkspace.shared.notificationCenter
    func hoere(_ wo: NotificationCenter, _ name: NSNotification.Name, _ was: Any? = nil) {
      horcher.append(
        (wo, wo.addObserver(forName: name, object: was, queue: .main) { [weak self] _ in self?.sage() }))
    }
    hoere(raum, NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
    hoere(mitte, NSColor.systemColorsDidChangeNotification)
    // IM VOLLBILD OHNE DIE LEERE LEISTE: macOS legt sie dort als eigenes Fenster ueber
    // den ganzen Kopf, und kein Knopf darunter war mehr zu sehen oder zu treffen.
    horcher.append(
      (
        mitte,
        mitte.addObserver(
          forName: NSWindow.willEnterFullScreenNotification, object: fenster, queue: .main
        ) { [weak fenster] _ in fenster?.toolbar = nil }
      ))
    horcher.append(
      (
        mitte,
        mitte.addObserver(
          forName: NSWindow.didExitFullScreenNotification, object: fenster, queue: .main
        ) { [weak self, weak fenster] _ in
          guard let self = self, let fenster = fenster else { return }
          let rahmen = fenster.frame
          self.leisteAn(fenster)
          fenster.setFrame(rahmen, display: true)
          self.sage()
        }
      ))
    // Und das Fenster hat dort keine Ecken.
    hoere(mitte, NSWindow.didEnterFullScreenNotification, fenster)
    // In einem Fenster, das hinten liegt, ist die Auswahl grau.
    hoere(mitte, NSWindow.didBecomeKeyNotification, fenster)
    hoere(mitte, NSWindow.didResignKeyNotification, fenster)
    // Hell und dunkel, auch waehrend es laeuft. Nacheinander: im selben Moment
    // stehen die Farben noch auf dem alten Stand.
    aussehen = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
      DispatchQueue.main.async { self?.sage() }
    }
  }

  /// EINE LEERE LEISTE, nur ihretwegen: mit ihr sitzen die drei Knoepfe oben links so
  /// weit eingerueckt wie in Apples eigenen Programmen. NUR ZEICHEN: mit Platz fuer
  /// Beschriftungen waere die Titelzone 66 statt 52 Punkt hoch, und AppKit naehme sich
  /// auch darunter noch die Klicks.
  private func leisteAn(_ fenster: NSWindow) {
    let leiste = NSToolbar(identifier: "bitdm")
    leiste.allowsUserCustomization = false
    leiste.displayMode = .iconOnly
    fenster.toolbar = leiste
    fenster.toolbarStyle = .unified
  }

  private func ausschalten(_ fenster: NSWindow) {
    horcher.forEach { $0.0.removeObserver($0.1) }
    horcher = []
    aussehen = nil
    offen = [:]
    fenster.toolbar = nil
    fenster.titleVisibility = .visible
    fenster.titlebarAppearsTransparent = false
    fenster.titlebarSeparatorStyle = .automatic
    fenster.styleMask.remove(.fullSizeContentView)
  }

  // MARK: Formen

  private func formen(_ felder: [String: Any]) {
    guard #available(macOS 26.0, *) else { return }
    let id = felder["ebene"] as? String ?? "haupt"
    // UEBERHOLTE MELDUNGEN WEG. Waehrend sich das Fenster umbaut, wartet Flutter in einer
    // Schleife in der Schleife auf das Bild in der neuen Groesse; was davor losgeschickt
    // war, kommt erst DANACH an. So blieb nach dem zweiten Wechsel zu diesem Thema das
    // Glas der Seitenleiste 32 Punkt zu kurz (nachgemessen am 24.12.2026).
    let nr = felder["nr"] as? Int ?? 0
    if nr < letzte[id] ?? 0 { return }
    letzte[id] = nr
    let f = (felder["formen"] as? [String: Any] ?? [:]).compactMapValues { GlasForm($0) }
    if let e = ebenen.object(forKey: id as NSString) as? GlasEbene {
      e.setze(f)
    } else if !f.isEmpty {
      offen[id] = f
    }
  }

  @available(macOS 26.0, *)
  func neu(_ id: String, _ e: GlasEbene) {
    ebenen.setObject(e, forKey: id as NSString)
    if let f = offen.removeValue(forKey: id) { e.setze(f) }
  }

  /// Ob an dieser Stelle des Fensters etwas zum Anklicken liegt.
  func griff(bei p: NSPoint) -> Bool {
    guard #available(macOS 26.0, *), an else { return false }
    return (ebenen.objectEnumerator()?.allObjects ?? []).contains {
      ($0 as? GlasEbene)?.griff(bei: p) ?? false
    }
  }

  // MARK: Zeichen

  /// Ein Zeichen als Bild in Schirmaufloesung, weiss auf durchsichtig. Die Farbe
  /// gibt ihm Flutter. "bitdm.app" ist das Zeichen von BitDM selbst, wie im Dock.
  private static func zeichen(_ m: [String: Any]) -> [String: Any]? {
    let massstab = m["massstab"] as? Double ?? 2
    let name = m["name"] as? String ?? "", punkt = m["groesse"] as? Double ?? 15
    let app = name == "bitdm.app"
    guard
      let bild = app
        ? NSApp.applicationIconImage
        : NSImage(systemSymbolName: name, accessibilityDescription: nil)?
          .withSymbolConfiguration(
            .init(
              pointSize: punkt, weight: NSFont.Weight(m["gewicht"] as? Double ?? 0), scale: .medium))
    else { return nil }
    let g = app ? NSSize(width: punkt, height: punkt) : bild.size
    let w = Int((g.width * massstab).rounded(.up)), h = Int((g.height * massstab).rounded(.up))
    guard
      let k = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    k.scaleBy(x: massstab, y: massstab)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: k, flipped: false)
    bild.draw(in: NSRect(origin: .zero, size: g))
    NSGraphicsContext.restoreGraphicsState()
    guard let daten = k.data else { return nil }
    return [
      "b": w, "h": h,
      "punkte": FlutterStandardTypedData(bytes: Data(bytes: daten, count: w * h * 4)),
    ]
  }
}

@available(macOS 27.0, *)
private final class Eckenfrager: NSView {
  override var cornerConfiguration: NSViewCornerConfiguration? { .corners(radius: .containerConcentric) }
}
