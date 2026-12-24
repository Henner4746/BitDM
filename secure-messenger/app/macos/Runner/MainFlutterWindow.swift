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
    let behaelter = Behaelter(flutterViewController)
    self.contentViewController = behaelter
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
    SprachKanal.instanz.melde(bote)
    QrKamera.instanz.melde(bote, fenster: self)
    SchluesselfachKanal.instanz.melde(bote)
    GlasKanal.instanz.melde(bote, fenster: self, behaelter: behaelter)

    super.awakeFromNib()
    // Der Behaelter nimmt keine Tasten an; ohne das gingen die ersten ins Leere.
    initialFirstResponder = flutterViewController.view
    makeFirstResponder(flutterViewController.view)
  }

  /// Der rote Knopf und Cmd+W. Beim Beenden ruft macOS das nicht.
  override func close() {
    if !Menueleiste.instanz.nimmFenster(self) { super.close() }
  }
}
