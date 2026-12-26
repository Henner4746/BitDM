// DateiKanal.swift — Kanal "bitdm/dateien" auf dem iPhone (lib/core/dateien.dart).
//
// KEINE BERECHTIGUNG NOETIG, wie unter Android: Dateien-Dialog und
// Foto-Auswahl gehoeren iOS, und BitDM bekommt nur, was der Mensch antippt.
//
// EINE DATEI WIRD NICHT KOPIERT: iOS gibt einen Zugang auf das Original, und
// der bleibt offen, bis Dart ihn mit 'gibFrei' zurueckgibt. EIN FOTO SCHON: aus
// der Fotomediathek gibt iOS nur Kopien heraus. Sie liegen in "bitdm-wahl" im
// Zwischenspeicher und gehen mit 'gibFrei' wieder weg, spaetestens beim
// naechsten Start.

import Flutter
import Network
import PhotosUI
import QuickLook
import UIKit
import UniformTypeIdentifiers

final class DateiKanal: NSObject {
  static let instanz = DateiKanal()

  private var kanal: FlutterMethodChannel?

  /// Was gerade offen ist. Zwei Dialoge gleichzeitig gibt es nicht, und ohne
  /// Sperre bliebe der erste Aufruf fuer immer ohne Antwort.
  private var auftrag: Auftrag?

  private enum Auftrag {
    case eine(FlutterResult)
    case mehrere(FlutterResult, hoechstens: Int)
    case speichern(FlutterResult, quelle: URL, kopie: URL)
  }

  /// Offene Zugaenge auf Originaldateien, je Zettel.
  private var zugaenge: [String: URL] = [:]

  private let netz = NWPathMonitor()
  private var netzStand: NWPath?

  /// QuickLook haelt seine Quelle nicht selbst fest.
  private var vorschau: Vorschau?

  private static var wahlOrdner: URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("bitdm-wahl", isDirectory: true)
  }

  func melde(_ bote: FlutterBinaryMessenger) {
    Oeffnungskopie.raeumeAuf()
    try? FileManager.default.removeItem(at: Self.wahlOrdner)
    netz.pathUpdateHandler = { [weak self] pfad in
      DispatchQueue.main.async { self?.netzStand = pfad }
    }
    netz.start(queue: DispatchQueue(label: "bitdm.netz"))

    let k = FlutterMethodChannel(name: "bitdm/dateien", binaryMessenger: bote)
    k.setMethodCallHandler { [weak self] aufruf, antwort in
      guard let self = self else { return antwort(nil) }
      let felder = aufruf.arguments as? [String: Any] ?? [:]
      switch aufruf.method {
      case "waehlen":
        self.zeigeDateien(.eine(antwort), mehrere: false)
      case "waehlenMehrere":
        let auftrag = Auftrag.mehrere(antwort, hoechstens: felder["hoechstens"] as? Int ?? 30)
        if felder["nurBilder"] as? Bool ?? false {
          self.zeigeFotos(auftrag)
        } else {
          self.zeigeDateien(auftrag, mehrere: true)
        }
      case "gibFrei":
        if let zettel = felder["zettel"] as? String { self.gibFrei(zettel) }
        antwort(nil)
      case "speichern":
        guard let pfad = felder["pfad"] as? String, let name = felder["name"] as? String else {
          return antwort(FlutterError(code: "angaben", message: "pfad und name fehlen", details: nil))
        }
        self.zeigeSpeichern(URL(fileURLWithPath: pfad), name: name, antwort: antwort)
      case "oeffne":
        guard let pfad = felder["pfad"] as? String else { return antwort(false) }
        antwort(
          self.oeffne(
            URL(fileURLWithPath: pfad), name: felder["name"] as? String,
            alsText: felder["alsText"] as? Bool ?? false))
      case "teile":
        guard let pfad = felder["pfad"] as? String else { return antwort(false) }
        antwort(self.teile(URL(fileURLWithPath: pfad), name: felder["name"] as? String))
      case "schliesse":
        FensterKanal.schliesse()
        antwort(nil)
      case "ohneDatenlimit":
        // Mobilfunk und ein fremder Hotspot sind "teuer", der
        // Datensparmodus "eingeschraenkt". Im Zweifel nein.
        let n = self.netzStand
        antwort(n?.status == .satisfied && n?.isExpensive == false && n?.isConstrained == false)
      default:
        antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
  }

  private static let laeuftSchon = FlutterError(
    code: "laeuft", message: "es ist schon ein Dialog offen", details: nil)

  private func beginne(_ neu: Auftrag, _ dialog: UIViewController) {
    let antwort: FlutterResult
    switch neu {
    case .eine(let a), .mehrere(let a, _), .speichern(let a, _, _): antwort = a
    }
    guard auftrag == nil else { return antwort(Self.laeuftSchon) }
    guard let von = FensterKanal.oberster else { return antwort(nil) }
    auftrag = neu
    von.present(dialog, animated: true)
  }

  // MARK: Dateien

  private func zeigeDateien(_ neu: Auftrag, mehrere: Bool) {
    let dialog = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: false)
    dialog.allowsMultipleSelection = mehrere
    dialog.delegate = self
    beginne(neu, dialog)
  }

  /// Oeffnet den Zugang und sorgt dafuer, dass die Datei wirklich da ist: liegt
  /// sie nur in der iCloud, laedt iOS sie beim koordinierten Lesen erst herunter.
  private func nimm(_ url: URL) -> [String: Any]? {
    guard url.startAccessingSecurityScopedResource() || FileManager.default.isReadableFile(atPath: url.path)
    else { return nil }
    var fehler: NSError?
    var groesse: Int?
    NSFileCoordinator().coordinate(readingItemAt: url, options: .withoutChanges, error: &fehler) {
      da in
      let werte = try? da.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
      if werte?.isRegularFile == true { groesse = werte?.fileSize }
    }
    guard let g = groesse else {
      url.stopAccessingSecurityScopedResource()
      return nil
    }
    let zettel = UUID().uuidString
    DispatchQueue.main.sync { zugaenge[zettel] = url }
    return [
      "pfad": url.path, "name": url.lastPathComponent, "groesse": g, "zettel": zettel,
      "kopiert": false,
    ]
  }

  private func gibFrei(_ zettel: String) {
    if let url = zugaenge.removeValue(forKey: zettel) {
      url.stopAccessingSecurityScopedResource()
      return
    }
    // Ein Foto: der Zettel ist der Name seines Ordners. Nur eine UUID, damit
    // niemand hier einen Pfad unterschiebt.
    guard UUID(uuidString: zettel) != nil else { return }
    try? FileManager.default.removeItem(at: Self.wahlOrdner.appendingPathComponent(zettel))
  }

  // MARK: Fotos

  private func zeigeFotos(_ neu: Auftrag) {
    guard case .mehrere(_, let hoechstens) = neu else { return }
    var wahl = PHPickerConfiguration()
    wahl.filter = .images
    wahl.selectionLimit = hoechstens
    // HEIC kaeme bei den meisten Gegenstellen nicht auf. iOS macht daraus JPEG.
    wahl.preferredAssetRepresentationMode = .compatible
    let dialog = PHPickerViewController(configuration: wahl)
    dialog.delegate = self
    dialog.presentationController?.delegate = self
    beginne(neu, dialog)
  }

  private static func nimmFoto(_ quelle: NSItemProvider, _ fertig: @escaping ([String: Any]?) -> Void) {
    quelle.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, _ in
      // Nur in diesem Block gibt es die Datei, danach raeumt iOS sie weg.
      guard let url = url else { return fertig(nil) }
      let zettel = UUID().uuidString
      let ordner = wahlOrdner.appendingPathComponent(zettel, isDirectory: true)
      let ziel = ordner.appendingPathComponent(url.lastPathComponent)
      let fm = FileManager.default
      do {
        try fm.createDirectory(at: ordner, withIntermediateDirectories: true)
        try fm.copyItem(at: url, to: ziel)
        let groesse = try ziel.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        fertig([
          "pfad": ziel.path, "name": ziel.lastPathComponent, "groesse": groesse,
          "zettel": zettel, "kopiert": true,
        ])
      } catch {
        try? fm.removeItem(at: ordner)
        fertig(nil)
      }
    }
  }

  // MARK: Speichern

  private func zeigeSpeichern(_ quelle: URL, name: String, antwort: @escaping FlutterResult) {
    // iOS nimmt den Vorschlag fuer den Namen vom Dateinamen.
    guard let kopie = Oeffnungskopie.lege(quelle, name: name, alsText: false) else {
      return antwort(FlutterError(code: "speichern", message: "kein Platz", details: nil))
    }
    let dialog = UIDocumentPickerViewController(forExporting: [kopie], asCopy: true)
    dialog.delegate = self
    guard auftrag == nil, let von = FensterKanal.oberster else {
      Oeffnungskopie.weg(kopie)
      return antwort(auftrag == nil ? nil : Self.laeuftSchon)
    }
    auftrag = .speichern(antwort, quelle: quelle, kopie: kopie)
    FensterKanal.zeige(dialog, von: von) { [weak self] in
      // Gesperrt, bevor ein Ort gewaehlt war.
      if case .speichern? = self?.auftrag { self?.abgebrochen() }
    }
  }

  /// Liest nach, ob alles angekommen ist. Manche Cloud-Ordner lassen das nicht
  /// zu; dann heisst es "ungeprueft" und nicht "gespeichert".
  private static func pruefe(_ quelle: URL, _ ziel: URL) -> Any {
    let zugang = ziel.startAccessingSecurityScopedResource()
    defer { if zugang { ziel.stopAccessingSecurityScopedResource() } }
    let name = ziel.lastPathComponent
    guard FileManager.default.isReadableFile(atPath: ziel.path) else {
      return ["name": name, "ungeprueft": true] as [String: Any]
    }
    guard FileManager.default.contentsEqual(atPath: quelle.path, andPath: ziel.path) else {
      return FlutterError(code: "speichern", message: "unvollstaendig gespeichert", details: nil)
    }
    return ["name": name]
  }

  // MARK: Oeffnen und Teilen

  /// Zeigt die Datei IN BitDM (Vorschau von iOS). Von dort laesst sie sich mit
  /// dem Teilen-Knopf an eine andere App geben. Skripte fuehrt sie nicht aus;
  /// HTML und SVG kommen trotzdem als Text, wie ueberall.
  ///
  /// IMMER UNTER EINEM ZWEITEN NAMEN: beim Teilen aus der Vorschau stand sonst der Name auf
  /// der Platte da, ein Zufallswort.
  private func oeffne(_ url: URL, name: String?, alsText: Bool) -> Bool {
    guard let von = FensterKanal.oberster,
      let kopie = Oeffnungskopie.lege(url, name: name, alsText: alsText)
    else { return false }
    let stueck = Vorschaustueck(kopie, titel: name)
    guard QLPreviewController.canPreview(stueck) else {
      Oeffnungskopie.weg(kopie)
      return teile(url, name: name)
    }
    let v = Vorschau(stueck)
    vorschau = v
    let seite = QLPreviewController()
    seite.dataSource = v
    seite.delegate = v
    // UEBER BitDM STATT AN SEINER STELLE. Nimmt die Vorschau die Oberflaeche aus dem Fenster,
    // meldet Flutter "weggelegt", und BitDM sperrte sich bei jedem Ansehen (25.12.2026).
    seite.modalPresentationStyle = .overFullScreen
    FensterKanal.zeige(seite, von: von) { [weak self] in
      Oeffnungskopie.weg(kopie)
      self?.vorschau = nil
    }
    return true
  }

  private func teile(_ url: URL, name: String?) -> Bool {
    guard let kopie = Oeffnungskopie.lege(url, name: name, alsText: false) else { return false }
    let ging = FensterKanal.zeigeTeilen([kopie]) { Oeffnungskopie.weg(kopie) }
    if !ging { Oeffnungskopie.weg(kopie) }
    return ging
  }
}

// MARK: - Antworten der Dialoge

extension DateiKanal: UIDocumentPickerDelegate {
  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let a = auftrag else { return }
    auftrag = nil
    if case .speichern = a { FensterKanal.fertig() }
    DispatchQueue.global(qos: .userInitiated).async {
      switch a {
      case .eine(let antwort):
        let d = urls.first.flatMap(self.nimm)
        DispatchQueue.main.async { antwort(d) }
      case .mehrere(let antwort, let hoechstens):
        let genommen = urls.prefix(hoechstens)
        let dateien = genommen.compactMap(self.nimm)
        DispatchQueue.main.async {
          antwort([
            "dateien": dateien, "ausgelassen": genommen.count - dateien.count,
            "zuViele": urls.count - genommen.count,
          ])
        }
      case .speichern(let antwort, let quelle, let kopie):
        let ergebnis = urls.first.map { Self.pruefe(quelle, $0) }
        Oeffnungskopie.weg(kopie)
        DispatchQueue.main.async { antwort(ergebnis) }
      }
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { abgebrochen() }

  private func abgebrochen() {
    guard let a = auftrag else { return }
    auftrag = nil
    switch a {
    case .eine(let antwort), .mehrere(let antwort, _): antwort(nil)
    case .speichern(let antwort, _, let kopie):
      Oeffnungskopie.weg(kopie)
      antwort(nil)
      FensterKanal.fertig()
    }
  }
}

extension DateiKanal: UIAdaptivePresentationControllerDelegate {
  /// Weggewischt statt "Abbrechen".
  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    abgebrochen()
  }
}

extension DateiKanal: PHPickerViewControllerDelegate {
  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard case .mehrere(let antwort, _)? = auftrag else { return }
    auftrag = nil
    guard !results.isEmpty else { return antwort(nil) }
    var dateien = [[String: Any]?](repeating: nil, count: results.count)
    let alle = DispatchGroup()
    for (i, r) in results.enumerated() {
      alle.enter()
      Self.nimmFoto(r.itemProvider) { d in
        DispatchQueue.main.async {
          dateien[i] = d
          alle.leave()
        }
      }
    }
    alle.notify(queue: .main) {
      let da = dateien.compactMap { $0 }
      antwort(["dateien": da, "ausgelassen": results.count - da.count, "zuViele": 0])
    }
  }
}

// MARK: - Vorschau

private final class Vorschaustueck: NSObject, QLPreviewItem {
  init(_ url: URL, titel: String?) {
    previewItemURL = url
    previewItemTitle = titel
  }
  let previewItemURL: URL?
  let previewItemTitle: String?
}

private final class Vorschau: NSObject, QLPreviewControllerDataSource, QLPreviewControllerDelegate {
  init(_ stueck: Vorschaustueck) { self.stueck = stueck }
  private let stueck: Vorschaustueck

  func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
  func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
    stueck
  }
  func previewControllerDidDismiss(_ controller: QLPreviewController) { FensterKanal.fertig() }
}
