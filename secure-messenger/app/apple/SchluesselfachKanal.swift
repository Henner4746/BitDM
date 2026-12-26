// SchluesselfachKanal.swift — Touch ID am Mac, Face ID und Touch ID auf dem iPhone,
// ueber den gesicherten Bereich (Secure Enclave). Dieselben Befehle wie in
// SchluesselfachKanal.kt, die Dart-Seite ist lib/core/lock/geraete_fach.dart.
//
// EINE DATEI FUER BEIDE: CryptoKit und LocalAuthentication sind hier wie dort
// dieselben. Anders ist nur, was fehlen kann: auf dem iPhone fragt iOS einmal, ob
// BitDM Face ID benutzen darf, und wer nein sagt, muss es in den Einstellungen
// wieder erlauben.
//
// GEHT OHNE ENTWICKLERKONTO (am 24.12.2026 gemessen, macOS 27.3.1, im
// Sandkasten, ad hoc signiert): Schluesselbund-Eintraege hinter Touch ID gibt
// Apple nur mit einem Recht aus dem Bezahlkonto her, Schluessel im gesicherten
// Bereich ueber CryptoKit dagegen nicht. Ohne Finger antwortet er mit "User
// interaction is required" — die Sperre sitzt im Chip, nicht in BitDM.
//
// WIE: Je Fach entsteht dort ein eigener Schluessel, gebunden an die Finger, die
// JETZT eingetragen sind (biometryCurrentSet). Mit seinem oeffentlichen Teil
// wird der Fachschluessel verschlossen, oeffnen kann ihn nur der Chip nach dem
// Finger. Kommt am Mac ein Finger dazu, ist das Fach tot; dann bleibt das
// App-Passwort. Das ist gewollt: sonst genuegte das Mac-Passwort, um den eigenen
// Finger einzutragen und BitDM zu oeffnen. Auf dem iPhone dasselbe mit dem Gesicht
// und dem Code.
//
// WAS IN DER DATEI STEHT (gibt Dart zurueck, liegt neben der Datenbank):
//   1 Byte Fassung (1) · 2 Byte Laenge · Schluessel, wie ihn der Chip selbst
//   verschlossen herausgibt · 65 Byte oeffentlicher Einmalschluessel ·
//   32 Byte Pruefsumme ueber alles davor · AES-GCM
//
// DIE PRUEFSUMME IST GEGEN KAPUTTE DATEIEN, nicht gegen Angreifer: CryptoKit
// stuerzt bei einem beschaedigten Chip-Schluessel ab, statt einen Fehler zu
// melden (gemessen am 24.12.2026), und mit ihm BitDM.
//
// Auf einem anderen Geraet ist davon nichts zu oeffnen.

import CryptoKit
import LocalAuthentication

#if os(iOS)
  import Flutter
#else
  import FlutterMacOS
#endif

final class SchluesselfachKanal {
  static let instanz = SchluesselfachKanal()

  private var kanal: FlutterMethodChannel?

  /// Solange der Dialog des Systems offen ist. BitDM gilt dabei als verdeckt; auf dem
  /// iPhone fiele sonst der Vorhang hinter die eigene Frage (SceneDelegate.swift).
  private(set) static var fragt = false
  static var nachFrage: (() -> Void)?

  private static let fassung: UInt8 = 1
  #if os(iOS)
    private static let zweck = Data("BitDM Schluesselfach iPhone v1".utf8)
    private static let fehlt = "n_apple.bioHandFehlt", gesperrt = "n_apple.bioHandGesperrt"
  #else
    private static let zweck = Data("BitDM Schluesselfach Mac v1".utf8)
    private static let fehlt = "n_apple.fingerFehlt", gesperrt = "n_apple.fingerGesperrt"
  #endif

  func melde(_ bote: FlutterBinaryMessenger) {
    let k = FlutterMethodChannel(name: "bitdm/schluesselfach", binaryMessenger: bote)
    k.setMethodCallHandler { aufruf, antwort in
      let felder = aufruf.arguments as? [String: Any] ?? [:]
      // NUR FINGER ODER GESICHT. "geraetesperre" waere hier das Passwort des Macs, und das
      // kennt, wer den Mac verwaltet; auf dem iPhone der Code, den man oft in der
      // Oeffentlichkeit tippt.
      let art = felder["art"] as? String
      switch aufruf.method {
      case "verfuegbar":
        let grund = art == "biometrie" ? Self.hindernis() : "n_sperre.geraet.gehtNicht"
        antwort(["ok": grund == nil, "grund": grund as Any, "sorte": Self.sorte()])
      case "schreibe", "lies":
        guard art == "biometrie", let wert = (felder["wert"] as? FlutterStandardTypedData)?.data
        else { return antwort(FlutterError(code: "ARG", message: "wert fehlt", details: nil)) }
        if let grund = Self.hindernis() {
          return antwort(FlutterError(code: "NICHT_VERFUEGBAR", message: grund, details: nil))
        }
        let k = LAContext()
        // Kein Knopf "Passwort verwenden": hier zaehlt nur der Finger.
        k.localizedFallbackTitle = ""
        if let ab = felder["abbrechen"] as? String { k.localizedCancelTitle = ab }
        let warum = felder["untertitel"] as? String ?? "BitDM"
        Self.fragt = true
        // EIGENER FADEN: der Chip rechnet, solange der Finger fehlt, nicht.
        DispatchQueue.global(qos: .userInitiated).async {
          let ergebnis: Any
          do {
            try Self.frageFinger(k, warum)
            let daten =
              aufruf.method == "schreibe"
              ? try Self.verschliesse(wert) : try Self.oeffne(wert, k)
            ergebnis = FlutterStandardTypedData(bytes: daten)
          } catch {
            ergebnis = Self.fehler(error)
          }
          DispatchQueue.main.async {
            Self.fragt = false
            Self.nachFrage?()
            antwort(ergebnis)
          }
        }
      case "loesche":
        // Der Schluessel des Chips steht nur in der Datei, und die loescht Dart.
        antwort(true)
      default: antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
  }

  /// "gesicht", "finger" oder "". Bekannt erst nach einer Anfrage an den Kontext.
  private static func sorte() -> String {
    let k = LAContext()
    _ = k.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
    switch k.biometryType {
    case .faceID: return "gesicht"
    case .touchID: return "finger"
    default: return ""
    }
  }

  /// Warum es hier nicht geht, als Textschluessel, oder null.
  private static func hindernis() -> String? {
    guard SecureEnclave.isAvailable else { return "n_sperre.geraet.gehtNicht" }
    var f: NSError?
    if LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &f) {
      return nil
    }
    switch f.map({ LAError.Code(rawValue: $0.code) }) ?? nil {
    case .biometryNotEnrolled: return fehlt
    case .biometryLockout: return gesperrt
    default:
      #if os(iOS)
        // DER SENSOR IST DA, UND ES GEHT TROTZDEM NICHT: dann hat jemand BitDM Face ID in den
        // Einstellungen verboten, oder das iPhone hat keinen Code.
        if !sorte().isEmpty { return "n_apple.bioHandAus" }
      #endif
      return "n_sperre.geraet.gehtNicht"
    }
  }

  private static func zugang() throws -> SecAccessControl {
    var f: Unmanaged<CFError>?
    #if targetEnvironment(simulator)
      // Siehe [frageFinger]: im Simulator haengt der Schluessel an keinem Gesicht.
      let wer: SecAccessControlCreateFlags = [.privateKeyUsage]
    #else
      let wer: SecAccessControlCreateFlags = [.privateKeyUsage, .biometryCurrentSet]
    #endif
    guard
      let z = SecAccessControlCreateWithFlags(
        nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, wer, &f)
    else { throw f!.takeRetainedValue() as Error }
    return z
  }

  /// Wartet auf den Finger. AUCH BEIM EINRICHTEN, obwohl der Chip dafuer keinen
  /// braucht: wer das einschaltet, soll einmal gesehen haben, dass es geht.
  private static func frageFinger(_ k: LAContext, _ warum: String) throws {
    let warte = DispatchSemaphore(value: 0)
    var fehler: Error?
    let fertig: (Bool, Error?) -> Void = { ja, f in
      if !ja { fehler = f ?? LAError(.authenticationFailed) }
      warte.signal()
    }
    #if targetEnvironment(simulator)
      // DER SIMULATOR KANN DIE FRAGE NACH DEM SCHLUESSEL NICHT ("This call is not supported
      // on iOS Simulator", iOS 27.3), nur die einfache nach dem Gesicht. Das hier steht in
      // keiner Fassung fuer ein Geraet.
      k.evaluatePolicy(
        .deviceOwnerAuthenticationWithBiometrics, localizedReason: warum, reply: fertig)
    #else
      k.evaluateAccessControl(
        try zugang(), operation: .useKeyKeyExchange, localizedReason: warum, reply: fertig)
    #endif
    warte.wait()
    if let f = fehler { throw f }
  }

  private static func inneres(_ g: SharedSecret, _ einmal: Data) -> SymmetricKey {
    g.hkdfDerivedSymmetricKey(
      using: SHA256.self, salt: einmal, sharedInfo: zweck, outputByteCount: 32)
  }

  private static func verschliesse(_ klar: Data) throws -> Data {
    let chip = try SecureEnclave.P256.KeyAgreement.PrivateKey(accessControl: try zugang())
    let blob = chip.dataRepresentation
    let einmal = P256.KeyAgreement.PrivateKey()
    let offen = einmal.publicKey.x963Representation
    let davor = Data([fassung, UInt8(blob.count >> 8), UInt8(blob.count & 0xff)]) + blob + offen
    let kopf = davor + Data(SHA256.hash(data: davor))
    let g = try einmal.sharedSecretFromKeyAgreement(with: chip.publicKey)
    let zu = try AES.GCM.seal(klar, using: inneres(g, offen), authenticating: kopf)
    return kopf + zu.combined!
  }

  private struct Ungueltig: Error {}

  private static func oeffne(_ alles: Data, _ k: LAContext) throws -> Data {
    let b = Data(alles)
    guard b.count > 3, b[0] == fassung else { throw Ungueltig() }
    let n = Int(b[1]) << 8 | Int(b[2])
    let summe = 3 + n + 65
    let kopfende = summe + 32
    guard b.count > kopfende + 28,
      Data(SHA256.hash(data: b.subdata(in: 0..<summe))) == b.subdata(in: summe..<kopfende)
    else { throw Ungueltig() }
    // AB HIER IST DER FINGER DA. Scheitert es jetzt noch, gehoert das Fach zu
    // anderen Fingern oder einem anderen Mac.
    do {
      let chip = try SecureEnclave.P256.KeyAgreement.PrivateKey(
        dataRepresentation: b.subdata(in: 3..<(3 + n)), authenticationContext: k)
      let offen = b.subdata(in: (3 + n)..<summe)
      let g = try chip.sharedSecretFromKeyAgreement(
        with: try P256.KeyAgreement.PublicKey(x963Representation: offen))
      return try AES.GCM.open(
        try AES.GCM.SealedBox(combined: b.subdata(in: kopfende..<b.count)),
        using: inneres(g, offen), authenticating: b.subdata(in: 0..<kopfende))
    } catch { throw Ungueltig() }
  }

  private static func fehler(_ e: Error) -> FlutterError {
    if e is Ungueltig {
      return FlutterError(code: "SCHLUESSEL_UNGUELTIG", message: nil, details: nil)
    }
    let n = e as NSError
    guard n.domain == LAError.errorDomain, let c = LAError.Code(rawValue: n.code) else {
      return FlutterError(code: "RECHNEN", message: n.localizedDescription, details: nil)
    }
    switch c {
    case .userCancel, .appCancel, .systemCancel, .userFallback:
      return FlutterError(code: "ABGEBROCHEN", message: n.localizedDescription, details: nil)
    case .biometryLockout:
      return FlutterError(code: "ANMELDUNG", message: gesperrt, details: nil)
    case .biometryNotEnrolled:
      return FlutterError(code: "NICHT_VERFUEGBAR", message: fehlt, details: nil)
    default:
      return FlutterError(code: "ANMELDUNG", message: n.localizedDescription, details: nil)
    }
  }
}
