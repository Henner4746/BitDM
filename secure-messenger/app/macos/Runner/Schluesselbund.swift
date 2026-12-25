// Schluesselbund.swift — Kanal "bitdm/schluesselbund" am Mac (lib/core/geraetespeicher.dart).
//
//   loesche {name, konto}   entfernt den Eintrag, Antwort ist der OSStatus (0: weg).
//                           Ohne konto alle unter diesem Namen
//
// WOZU, wo doch das Paket loeschen kann: `SecItemDelete` nimmt nur dem Programm
// den Eintrag ab, das ihn angelegt hat, und ohne Entwicklerkonto ist das nach
// jedem Update ein anderes, auch mit demselben Zertifikat. Es meldet dann
// -25244 (errSecInvalidOwnerEdit), fragt niemanden, und der Eintrag bleibt.
// Lesen und Ueberschreiben gehen weiter. Mit dem Eintrag selbst in der Hand
// (`SecKeychainItemDelete`) geht auch das Loeschen, ohne Rueckfrage und bei
// gesperrtem Schluesselbund. Gemessen am 25.12.2026 unter macOS 27.3.1.
//
// `SecKeychainItemDelete` gilt seit macOS 10.10 als veraltet, wie der ganze
// Anmelde-Schluesselbund. Den neueren gibt es nur mit Entwicklerkonto.

import FlutterMacOS
import Security

final class Schluesselbund {
  static let instanz = Schluesselbund()

  private var kanal: FlutterMethodChannel?

  /// Nicht im Hauptfaden: antwortet der Schluesselbund nicht, stuende sonst BitDM.
  private let schlange = DispatchQueue(label: "bitdm.schluesselbund")

  func melde(_ bote: FlutterBinaryMessenger) {
    let k = FlutterMethodChannel(name: "bitdm/schluesselbund", binaryMessenger: bote)
    k.setMethodCallHandler { [schlange] aufruf, antwort in
      guard aufruf.method == "loesche" else { return antwort(FlutterMethodNotImplemented) }
      let felder = aufruf.arguments as? [String: Any] ?? [:]
      guard let name = felder["name"] as? String, !name.isEmpty else {
        return antwort(Int(errSecParam))
      }
      let konto = felder["konto"] as? String
      schlange.async {
        let status = Self.loesche(name: name, konto: konto)
        DispatchQueue.main.async { antwort(Int(status)) }
      }
    }
    kanal = k
  }

  /// Bis keiner mehr da ist: in jedem Schluesselbund der Suchliste kann einer liegen.
  private static func loesche(name: String, konto: String?) -> OSStatus {
    var suche: [CFString: Any] = [
      kSecClass: kSecClassGenericPassword,
      kSecAttrService: name,
      kSecReturnRef: true,
    ]
    if let konto { suche[kSecAttrAccount] = konto }
    for _ in 0..<8 {
      var fund: CFTypeRef?
      let status = SecItemCopyMatching(suche as CFDictionary, &fund)
      if status == errSecItemNotFound { return errSecSuccess }
      guard status == errSecSuccess, let eintrag = fund,
        CFGetTypeID(eintrag) == SecKeychainItemGetTypeID()
      else { return status == errSecSuccess ? errSecInvalidItemRef : status }
      let weg = SecKeychainItemDelete(eintrag as! SecKeychainItem)
      if weg != errSecSuccess { return weg }
    }
    return errSecDuplicateItem
  }
}
