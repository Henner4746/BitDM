// GlasKanal.swift — Kanal "bitdm/glas": Apples Liquid Glass hinter der
// Oberflaeche, nur am Mac und nur, wenn jemand es einschaltet
// (lib/core/glas.dart, lib/oberflaeche/glas_flaeche.dart).
//
// WIE ES LIEGT. Flutter zeichnet das ganze Fenster in eine Ansicht. Die
// bekommt einen durchsichtigen Grund und laesst Fenster frei, wo Glas sein soll;
// dahinter liegen echte `NSGlassEffectView`, in einem gemeinsamen
// `NSGlassEffectContainerView`. Wo sie liegen, sagt Dart bei jeder Aenderung.
// Nachgemacht wird nichts: ohne diese Ansichten (vor macOS 26) meldet
// 'stand' `moeglich: false`, und die Einstellungen zeigen keinen Schalter.
//
// AUS HEISST AUS: dann ist jede Eigenschaft des Fensters wieder wie beim Start,
// und es gibt keine einzige dieser Ansichten.
//
// DIE BEDIENUNGSHILFEN GEHEN VOR. "Transparenz reduzieren" und "Kontrast
// erhoehen" setzen das Glas aus, auch waehrend BitDM laeuft. Darueber
// entscheidet Dart ('stand' traegt `ausgesetzt`), hier wird nur gemeldet.

import Cocoa
import FlutterMacOS

/// Traegt die Flutter-Ansicht, und dahinter das Glas, wenn es eins gibt.
///
/// Von Anfang an dazwischen und nicht erst beim Einschalten: die Ansicht von
/// Flutter im laufenden Betrieb umzuhaengen, nimmt ihr die Zeichenflaeche.
final class Behaelter: NSViewController {
  let flutter: FlutterViewController

  init(_ flutter: FlutterViewController) {
    self.flutter = flutter
    super.init(nibName: nil, bundle: nil)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("nicht aus einer Xib") }

  override func loadView() {
    view = NSView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    addChild(flutter)
    flutter.view.frame = view.bounds
    flutter.view.autoresizingMask = [.width, .height]
    view.addSubview(flutter.view)
  }
}

/// Flutter zaehlt von oben, AppKit von unten.
private final class VonOben: NSView {
  override var isFlipped: Bool { true }
}

final class GlasKanal {
  static let instanz = GlasKanal()

  private var kanal: FlutterMethodChannel?
  private weak var fenster: NSWindow?
  private weak var behaelter: Behaelter?

  private var an = false
  private var halter: NSView?
  private var boden: VonOben?
  private var flaechen: [String: NSView] = [:]

  func melde(_ bote: FlutterBinaryMessenger, fenster: NSWindow, behaelter: Behaelter) {
    self.fenster = fenster
    self.behaelter = behaelter
    let k = FlutterMethodChannel(name: "bitdm/glas", binaryMessenger: bote)
    k.setMethodCallHandler { [weak self] aufruf, antwort in
      switch aufruf.method {
      case "stand":
        antwort(self?.stand())
      case "setze":
        self?.setze(aufruf.arguments as? [String: Any] ?? [:])
        antwort(nil)
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
    NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
      object: nil, queue: .main
    ) { [weak self] _ in self?.sage() }
    // Im Vollbild gibt es keine Titelleiste, unter der etwas durchlaufen muss.
    for name in [NSWindow.didEnterFullScreenNotification, NSWindow.didExitFullScreenNotification] {
      NotificationCenter.default.addObserver(forName: name, object: fenster, queue: .main) {
        [weak self] _ in if self?.an == true { self?.sage() }
      }
    }
  }

  private func sage() { kanal?.invokeMethod("stand", arguments: stand()) }

  private func stand() -> [String: Any] {
    var moeglich = false
    if #available(macOS 26.0, *) { moeglich = true }
    let system = NSWorkspace.shared
    // So hoch ist die Titelleiste. Mit Glas reicht der Inhalt darunter durch,
    // und Dart rueckt um so viel ein.
    let oben = fenster.map { $0.frame.height - $0.contentLayoutRect.maxY }
    return [
      "moeglich": moeglich,
      "ausgesetzt": system.accessibilityDisplayShouldReduceTransparency
        || system.accessibilityDisplayShouldIncreaseContrast,
      "oben": Double(max(0, oben ?? 0)),
    ]
  }

  private func setze(_ felder: [String: Any]) {
    guard #available(macOS 26.0, *), let fenster = fenster, let behaelter = behaelter else { return }
    let soll = felder["an"] as? Bool ?? false
    let dunkel = felder["dunkel"] as? Bool ?? true
    if soll != an {
      an = soll
      // Die Titelleiste umzubauen, nimmt dem Eingabefeld die Tastatur weg.
      // Flutter merkt davon nichts, und wer gerade schreibt, schriebe ins Leere.
      let dran = fenster.firstResponder
      soll ? einschalten(fenster, behaelter) : ausschalten(fenster, behaelter)
      if let dran = dran, fenster.firstResponder !== dran { fenster.makeFirstResponder(dran) }
      sage()
    }
    guard an, let boden = boden else { return }

    // Das Glas richtet sich nach BitDMs Thema, nicht nach dem des Macs: heller
    // Text braucht dunkles Glas, auch wenn der Mac hell gestellt ist.
    fenster.appearance = NSAppearance(named: dunkel ? .darkAqua : .aqua)

    let lagen = felder["flaechen"] as? [String: [Double]] ?? [:]
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    for (id, glas) in flaechen where lagen[id] == nil {
      glas.removeFromSuperview()
      flaechen[id] = nil
    }
    for (id, l) in lagen where l.count == 5 {
      let glas: NSGlassEffectView
      if let da = flaechen[id] as? NSGlassEffectView {
        glas = da
      } else {
        glas = NSGlassEffectView()
        glas.style = .regular
        flaechen[id] = glas
        boden.addSubview(glas)
      }
      glas.frame = NSRect(x: l[0], y: l[1], width: l[2], height: l[3])
      glas.cornerRadius = l[4]
    }
    CATransaction.commit()
  }

  @available(macOS 26.0, *)
  private func einschalten(_ fenster: NSWindow, _ behaelter: Behaelter) {
    let halter = NSGlassEffectContainerView(frame: behaelter.view.bounds)
    halter.autoresizingMask = [.width, .height]
    // Null: die Flaechen sollen nicht zu einer verschmelzen.
    halter.spacing = 0
    let boden = VonOben(frame: halter.bounds)
    boden.autoresizingMask = [.width, .height]
    halter.contentView = boden
    behaelter.view.addSubview(halter, positioned: .below, relativeTo: behaelter.flutter.view)
    self.halter = halter
    self.boden = boden

    fenster.isOpaque = false
    fenster.backgroundColor = .clear
    behaelter.flutter.backgroundColor = .clear
    fenster.styleMask.insert(.fullSizeContentView)
    fenster.titlebarAppearsTransparent = true
    fenster.titleVisibility = .hidden
    // EINE LEERE LEISTE, nur ihretwegen: mit ihr rueckt macOS die drei Knoepfe
    // oben links so weit ein, dass sie auf der Seitenleiste sitzen und nicht
    // auf deren runder Ecke. So machen es auch Apples eigene Programme.
    let leiste = NSToolbar(identifier: "bitdm")
    leiste.allowsUserCustomization = false
    fenster.toolbar = leiste
    fenster.toolbarStyle = .unifiedCompact
  }

  private func ausschalten(_ fenster: NSWindow, _ behaelter: Behaelter) {
    halter?.removeFromSuperview()
    halter = nil
    boden = nil
    flaechen = [:]

    fenster.toolbar = nil
    fenster.titleVisibility = .visible
    fenster.titlebarAppearsTransparent = false
    fenster.styleMask.remove(.fullSizeContentView)
    behaelter.flutter.backgroundColor = .black
    fenster.backgroundColor = .windowBackgroundColor
    fenster.isOpaque = true
    fenster.appearance = nil
  }
}
