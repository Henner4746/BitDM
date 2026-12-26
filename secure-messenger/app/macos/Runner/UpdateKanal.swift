// UpdateKanal.swift — Kanal "bitdm/update" am Mac (lib/core/update/update_einrichter.dart).
//
// ER OEFFNET DAS GELADENE PAKET, mehr nicht. BitDM laeuft im Sandkasten und darf sich nicht selbst
// ersetzen; ein Helfer ausserhalb davon waere ohne Entwicklerkonto von Apple nicht abzusichern
// (docs/APPLE.md). Das Hinueberziehen macht der Mensch, wie beim ersten Mal.
//
// GEPRUEFT WIRD DIREKT DAVOR NOCH EINMAL. Das Paket liegt im Ordner des Sandkastens, dorthin
// schreibt sonst niemand. Den Quarantaene-Vermerk setzt macOS selbst, und Gatekeeper sieht das
// Programm darin an wie bei einem Download im Browser.

import Cocoa
import CryptoKit
import FlutterMacOS

final class UpdateKanal {
  static let instanz = UpdateKanal()

  private var kanal: FlutterMethodChannel?

  func melde(_ bote: FlutterBinaryMessenger) {
    let k = FlutterMethodChannel(name: "bitdm/update", binaryMessenger: bote)
    k.setMethodCallHandler { aufruf, antwort in
      guard aufruf.method == "oeffnePaket" else { return antwort(FlutterMethodNotImplemented) }
      let felder = aufruf.arguments as? [String: Any] ?? [:]
      guard let pfad = felder["pfad"] as? String, let groesse = felder["groesse"] as? Int,
        let sha256 = felder["sha256"] as? String
      else { return antwort("aufruf") }
      let paket = URL(fileURLWithPath: pfad)
      // 34 MB rechnen: nicht auf dem Hauptfaden.
      DispatchQueue.global(qos: .userInitiated).async {
        let stimmt = Self.istDatei(paket, groesse: groesse, sha256: sha256)
        DispatchQueue.main.async {
          guard stimmt else { return antwort("falscheDatei") }
          let wie = NSWorkspace.OpenConfiguration()
          wie.addsToRecentItems = false
          NSWorkspace.shared.open(paket, configuration: wie) { app, fehler in
            DispatchQueue.main.async {
              antwort(app != nil && fehler == nil ? "offen" : "gehtNichtAuf")
            }
          }
        }
      }
    }
    kanal = k
  }

  static func istDatei(_ url: URL, groesse: Int, sha256: String) -> Bool {
    guard let griff = try? FileHandle(forReadingFrom: url) else { return false }
    defer { try? griff.close() }
    var summe = SHA256()
    var da = 0
    do {
      // AM ENDE DER DATEI KOMMT nil, kein leeres Stueck. Mit "try?" sah das aus wie ein Fehler, und
      // jedes richtige Paket galt als falsch (gesehen am 26.12.2026 am Mac).
      while let stueck = try griff.read(upToCount: 1 << 18), !stueck.isEmpty {
        da += stueck.count
        if da > groesse { return false }
        summe.update(data: stueck)
      }
    } catch {
      return false
    }
    return da == groesse
      && summe.finalize().map { String(format: "%02x", $0) }.joined() == sha256
  }
}
