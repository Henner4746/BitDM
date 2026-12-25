import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  /// Haelt App Nap ab, siehe applicationDidFinishLaunching.
  private var wach: NSObjectProtocol?

  override func applicationDidFinishLaunching(_ notification: Notification) {
    // AUCH VERKLEINERT EMPFANGEN. Ein Programm, dessen Fenster niemand sieht,
    // bremst macOS aus ("App Nap"): Zeitgeber laufen dann nur noch selten, und
    // die Verbindung zum Relay stirbt still. Die Einstellungen versprechen aber
    // "solange BitDM offen ist, auch verkleinert". Der Mac selbst darf weiter
    // von allein in den Ruhezustand.
    wach = ProcessInfo.processInfo.beginActivity(
      options: .userInitiatedAllowingIdleSystemSleep,
      reason: "BitDM empfängt Nachrichten")
    Bearbeiten.instanz.nimm(NSApp.mainMenu)
    super.applicationDidFinishLaunching(notification)
  }

  /// Wie unter Windows und Linux: Fenster zu heisst BitDM beendet. So steht es
  /// auch in den Einstellungen.
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    // Auch ein nur verstecktes Fenster gilt macOS hier als geschlossen
    // (gemessen am 24.12.2026: BitDM beendete sich).
    return !Menueleiste.instanz.an
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  /// Ein Einladungslink (`bitdm://add/<ID>`). macOS startet BitDM damit oder
  /// reicht ihn an das laufende BitDM weiter; ein zweites entsteht nicht.
  override func application(_ application: NSApplication, open urls: [URL]) {
    for url in urls { EinladungKanal.instanz.nimm(url) }
  }

  /// "Einstellungen …" (Befehl-Komma) und "BitDM-Hilfe" in der Menueleiste oben. Ob es
  /// gerade geht, weiss Dart: gesperrt oder mitten in der Einrichtung nicht.
  @IBAction func oeffneEinstellungen(_ sender: Any?) { zeige("set") }
  @IBAction func oeffneHilfe(_ sender: Any?) { zeige("hilfe") }

  /// DAS FENSTER ZUERST: mit ihm im Dock wechselte die Seite sonst im Verborgenen.
  private func zeige(_ seite: String) {
    FensterKanal.nachVorn(mainFlutterWindow)
    FensterKanal.instanz.zeige(seite)
  }

  /// Ein Klick auf das Symbol im Dock, waehrend das Fenster verkleinert ist.
  override func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows flag: Bool
  ) -> Bool {
    if !flag { FensterKanal.nachVorn(mainFlutterWindow) }
    return true
  }

  override func applicationWillTerminate(_ notification: Notification) {
    // Die zwoelf Woerter sollen BitDM nicht in der Zwischenablage ueberleben.
    GeheimeAblage.instanz.raeume()
    Oeffnungskopie.raeumeAuf()
    SprachKanal.instanz.raeume()
    super.applicationWillTerminate(notification)
  }
}
