// Oeffnungskopie.swift — ein Anhang unter einem zweiten Namen, fuer andere
// Programme. Dieselbe Datei fuer Mac und iPhone; bei einer Aenderung beide
// nachziehen.
//
// WOZU: aktive Inhalte (HTML, SVG, Skripte) sollen als Text aufgehen und nicht
// im Browser. Die Datei heisst dann zusaetzlich ".txt". Welche Endungen das
// sind, steht in lib/core/dateien.dart. Und beim Teilen auf dem iPhone soll der
// Name dastehen, unter dem sie verschickt wurde, statt des Namens auf der
// Platte.
//
// EIN ZWEITER NAME, KEINE KOPIE (harter Link): drei Gigabyte werden nicht noch
// einmal geschrieben. Es bleibt eine lesbare Datei, deshalb raeumt der
// Aufrufer sie weg, sobald sie ausgedient hat, und beim Start noch einmal.

import Foundation

enum Oeffnungskopie {
  private static var ordner: URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("bitdm-offen", isDirectory: true)
  }

  static func raeumeAuf() {
    try? FileManager.default.removeItem(at: ordner)
  }

  /// Nimmt eine Datei aus [lege] wieder weg, samt ihrem eigenen Ordner.
  static func weg(_ url: URL) {
    try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
  }

  static func lege(_ quelle: URL, name: String?, alsText: Bool) -> URL? {
    let fm = FileManager.default
    var kurz = ((name ?? quelle.lastPathComponent) as NSString).lastPathComponent
    if kurz.isEmpty || kurz == "/" || kurz.hasPrefix(".") { kurz = "Anhang" + kurz }
    if alsText { kurz += ".txt" }
    let platz = ordner.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let ziel = platz.appendingPathComponent(kurz)
    do {
      try fm.createDirectory(at: platz, withIntermediateDirectories: true)
      do {
        try fm.linkItem(at: quelle, to: ziel)
      } catch {
        try fm.copyItem(at: quelle, to: ziel)
      }
      return ziel
    } catch {
      return nil
    }
  }
}
