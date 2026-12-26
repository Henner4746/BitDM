// DateiKanal.swift — Kanal "bitdm/dateien" am Mac (lib/core/dateien.dart).
//
// Auswaehlen, Speichern und Oeffnen. BitDM laeuft im App-Sandkasten von macOS:
// es sieht nur seinen eigenen Ordner und genau die Dateien, die der Mensch im
// Dialog antippt. Der Zugang zu ihnen gilt, bis BitDM endet; loszulassen gibt
// es hier nichts, der Zettel ist nur fuer Dart da.
//
// GESPEICHERT WIRD HIER und nicht in Dart wie unter Windows und Linux: dort
// entsteht eine Datei, die eine vorhandene ersetzt, erst daneben. Im
// Sandkasten darf BitDM daneben nicht schreiben. macOS gibt dafuer einen
// eigenen Zwischenplatz her (`itemReplacementDirectory`).
//
// WAS VON EINER GEGENSTELLE KAM, ist fuer macOS "aus dem Internet": der
// Sandkasten versieht jede Datei, die BitDM schreibt, mit dem
// Quarantaene-Vermerk. Beim Oeffnen fragt macOS dann nach, und ein Programm
// startet nicht einfach. Das entspricht der Zonenmarke unter Windows.

import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers

final class DateiKanal {
  static let instanz = DateiKanal()

  private var kanal: FlutterMethodChannel?
  private weak var fenster: NSWindow?
  /// Ob gerade ein Dialog offen ist. Zwei gleichzeitig gibt es nicht.
  private var offen = false

  func melde(_ bote: FlutterBinaryMessenger, fenster: NSWindow) {
    self.fenster = fenster
    // Beim Start, und immer wenn BitDM wieder vorn ist: dann hat das andere
    // Programm gelesen. Im selben Augenblick loescht Dart seine Klartextkopien
    // (AppState._gibExterneFrei).
    Oeffnungskopie.raeumeAuf()
    NotificationCenter.default.addObserver(
      forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
    ) { _ in Oeffnungskopie.raeumeAuf() }
    let k = FlutterMethodChannel(name: "bitdm/dateien", binaryMessenger: bote)
    k.setMethodCallHandler { [weak self] aufruf, antwort in
      guard let self = self else { return antwort(nil) }
      let felder = aufruf.arguments as? [String: Any] ?? [:]
      switch aufruf.method {
      case "waehlen":
        self.waehlen(nurBilder: false, mehrere: false) { urls in
          antwort(urls?.first.flatMap(Self.beschreibe))
        } laeuft: { antwort(Self.laeuftSchon) }
      case "waehlenMehrere":
        let hoechstens = felder["hoechstens"] as? Int ?? 30
        self.waehlen(nurBilder: felder["nurBilder"] as? Bool ?? false, mehrere: true) { urls in
          guard let urls = urls else { return antwort(nil) }
          let genommen = urls.prefix(hoechstens)
          let dateien = genommen.compactMap(Self.beschreibe)
          antwort([
            "dateien": dateien,
            "ausgelassen": genommen.count - dateien.count,
            "zuViele": urls.count - genommen.count,
          ])
        } laeuft: { antwort(Self.laeuftSchon) }
      case "gibFrei":
        antwort(nil)
      case "speichern":
        guard let pfad = felder["pfad"] as? String, let name = felder["name"] as? String else {
          return antwort(FlutterError(code: "angaben", message: "pfad und name fehlen", details: nil))
        }
        self.speichern(URL(fileURLWithPath: pfad), name: name, antwort: antwort)
      case "oeffne":
        guard let pfad = felder["pfad"] as? String else { return antwort(false) }
        self.oeffne(
          URL(fileURLWithPath: pfad), name: felder["name"] as? String,
          alsText: felder["alsText"] as? Bool ?? false, antwort: antwort)
      case "schliesse":
        // Beim Sperren und Loeschen. Ein anderes Programm, das die Datei schon
        // offen hat, behaelt sein Fenster; hier liegt danach nichts mehr davon.
        Oeffnungskopie.raeumeAuf()
        antwort(nil)
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
  }

  private static let laeuftSchon = FlutterError(
    code: "laeuft", message: "es ist schon ein Dialog offen", details: nil)

  // MARK: Auswaehlen

  private func waehlen(
    nurBilder: Bool, mehrere: Bool, fertig: @escaping ([URL]?) -> Void, laeuft: () -> Void
  ) {
    guard !offen else { return laeuft() }
    offen = true
    let dialog = NSOpenPanel()
    dialog.canChooseFiles = true
    dialog.canChooseDirectories = false
    dialog.allowsMultipleSelection = mehrere
    if nurBilder { dialog.allowedContentTypes = [.image] }
    zeige(dialog) { [weak self] antwort in
      self?.offen = false
      fertig(antwort == .OK ? dialog.urls : nil)
    }
  }

  private static func beschreibe(_ url: URL) -> [String: Any]? {
    guard
      let werte = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
      werte.isRegularFile == true, let groesse = werte.fileSize,
      FileManager.default.isReadableFile(atPath: url.path)
    else { return nil }
    return [
      "pfad": url.path, "name": url.lastPathComponent, "groesse": groesse,
      "zettel": "mac", "kopiert": false,
    ]
  }

  // MARK: Speichern

  private func speichern(_ quelle: URL, name: String, antwort: @escaping FlutterResult) {
    guard !offen else { return antwort(Self.laeuftSchon) }
    offen = true
    let dialog = NSSavePanel()
    dialog.nameFieldStringValue = name
    dialog.canCreateDirectories = true
    zeige(dialog) { [weak self] ergebnis in
      self?.offen = false
      guard ergebnis == .OK, let ziel = dialog.url else { return antwort(nil) }
      DispatchQueue.global(qos: .userInitiated).async {
        let rueckgabe: Any
        do {
          try Self.kopiereGeprueft(quelle, nach: ziel)
          rueckgabe = ["name": ziel.path]
        } catch {
          rueckgabe = FlutterError(
            code: "speichern", message: error.localizedDescription, details: nil)
        }
        DispatchQueue.main.async { antwort(rueckgabe) }
      }
    }
  }

  /// Kopiert auf einen Zwischenplatz desselben Datentraegers, liest nach und
  /// tauscht erst dann. Bei vollem Datentraeger bleibt eine alte Sicherung so,
  /// wie sie war.
  private static func kopiereGeprueft(_ quelle: URL, nach ziel: URL) throws {
    let fm = FileManager.default
    let platz = try fm.url(
      for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: ziel, create: true)
    defer { try? fm.removeItem(at: platz) }
    let neu = platz.appendingPathComponent(ziel.lastPathComponent)
    try fm.copyItem(at: quelle, to: neu)
    let griff = try FileHandle(forWritingTo: neu)
    try griff.synchronize()
    try griff.close()
    guard fm.contentsEqual(atPath: quelle.path, andPath: neu.path) else {
      throw CocoaError(.fileWriteUnknown)
    }
    if fm.fileExists(atPath: ziel.path) {
      _ = try fm.replaceItemAt(ziel, withItemAt: neu)
    } else {
      try fm.moveItem(at: neu, to: ziel)
    }
  }

  // MARK: Oeffnen

  private func oeffne(_ url: URL, name: String?, alsText: Bool, antwort: @escaping FlutterResult) {
    // Dart hat den Namen schon an den Pfad gehaengt, die Endung stimmt. Nur
    // aktive Inhalte brauchen einen zweiten Namen (Oeffnungskopie.swift).
    var ziel = url
    if alsText {
      guard let kopie = Oeffnungskopie.lege(url, name: name, alsText: true) else {
        return antwort(false)
      }
      ziel = kopie
    }
    // Der Sandkasten setzt den Vermerk schon; hier steht zusaetzlich, WOHER.
    var werte = URLResourceValues()
    werte.quarantineProperties = [
      kLSQuarantineTypeKey as String: kLSQuarantineTypeInstantMessageAttachment as String,
      kLSQuarantineAgentNameKey as String: "BitDM",
    ]
    try? ziel.setResourceValues(werte)
    // OHNE VERMERK WIRD NICHTS AUSFUEHRBARES GEOEFFNET. Dazu kommt es nur, wenn
    // jemand BitDM ohne Sandkasten baut.
    let vermerk = (try? ziel.resourceValues(forKeys: [.quarantinePropertiesKey]))?
      .quarantineProperties
    if vermerk == nil, FileManager.default.isExecutableFile(atPath: ziel.path) {
      return antwort(false)
    }
    // NICHT UNTER "BENUTZTE OBJEKTE" im Apple-Menue: dort stuende der Name der Datei
    // noch, wenn sie in BitDM laengst geloescht ist. Das fremde Programm traegt ihn
    // womoeglich selbst ein; das steht in der Hilfe unter "Was BitDM nicht kann".
    let wie = NSWorkspace.OpenConfiguration()
    wie.addsToRecentItems = false
    NSWorkspace.shared.open(ziel, configuration: wie) { app, fehler in
      DispatchQueue.main.async { antwort(app != nil && fehler == nil) }
    }
  }

  private func zeige(_ dialog: NSSavePanel, _ fertig: @escaping (NSApplication.ModalResponse) -> Void)
  {
    if let fenster = fenster, fenster.isVisible {
      dialog.beginSheetModal(for: fenster, completionHandler: fertig)
    } else {
      dialog.begin(completionHandler: fertig)
    }
  }
}
