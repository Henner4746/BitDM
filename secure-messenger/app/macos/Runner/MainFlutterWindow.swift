import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  // Dieselben Masse wie unter Linux (linux/runner/fenster.cc): so gross beim
  // ersten Start, wenn der Bildschirm so viel hergibt, und nie kleiner als ein
  // kleines Telefon.
  private static let wunsch = NSSize(width: 1280, height: 720)
  private static let mindestens = NSSize(width: 360, height: 480)
  private static let merkname = "BitDM"

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    title = "BitDM"

    // KEIN MERKBILD AUF DER PLATTE: fuer "Fenster beim Neustart wieder oeffnen"
    // legt macOS sonst ein Bild des Fensters ab, samt offener Unterhaltung.
    isRestorable = false

    contentMinSize = Self.mindestens
    if !setFrameUsingName(Self.merkname) {
      let frei = (screen ?? NSScreen.main)?.visibleFrame.size ?? Self.wunsch
      setContentSize(NSSize(
        width: min(Self.wunsch.width, frei.width * 0.92),
        height: min(Self.wunsch.height, frei.height * 0.92)))
      center()
    }
    setFrameAutosaveName(Self.merkname)

    RegisterGeneratedPlugins(registry: flutterViewController)

    let bote = flutterViewController.engine.binaryMessenger
    DateiKanal.instanz.melde(bote, fenster: self)
    GeheimeAblage.instanz.melde(bote)
    EinladungKanal.instanz.melde(bote)
    FensterKanal.instanz.melde(bote, fenster: self)
    Bearbeiten.instanz.melde(bote, fenster: self)
    SprachKanal.instanz.melde(bote)
    QrKamera.instanz.melde(bote, fenster: self)
    SchluesselfachKanal.instanz.melde(bote)
    Schluesselbund.instanz.melde(bote)
    UpdateKanal.instanz.melde(bote)
    GlasKanal.instanz.melde(flutterViewController, fenster: self)

    super.awakeFromNib()
  }

  /// Der rote Knopf und Cmd+W. Beim Beenden ruft macOS das nicht.
  override func close() {
    if !Menueleiste.instanz.nimmFenster(self) { super.close() }
  }

  /// DOPPELKLICK IN DER TITELZONE, nur im Thema "Liquid Glass". Reicht der Inhalt
  /// unter die Titelleiste, nimmt AppKit den Druck dort nur noch zum Ziehen, und
  /// vergroessert wuerde nichts mehr.
  override func sendEvent(_ e: NSEvent) {
    guard e.type == .leftMouseDown, e.clickCount == 2, styleMask.contains(.fullSizeContentView),
      !styleMask.contains(.fullScreen), attachedSheet == nil,
      e.locationInWindow.y > contentLayoutRect.maxY,
      !GlasKanal.instanz.griff(bei: e.locationInWindow),
      ![.closeButton, .miniaturizeButton, .zoomButton].contains(where: { art in
        standardWindowButton(art).map {
          $0.convert($0.bounds, to: nil).contains(e.locationInWindow)
        } ?? false
      })
    else { return super.sendEvent(e) }
    // Was er tun soll, steht in den Systemeinstellungen.
    switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") {
    case "None": break
    case "Minimize": performMiniaturize(nil)
    default: performZoom(nil)
    }
  }
}
