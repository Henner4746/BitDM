// QrKamera.swift — einen QR-Code mit der Kamera des Macs lesen.
//
// WARUM NICHT DER SCANNER VOM HANDY (lib/qr_scan_screen.dart): das Kamera-Paket
// kennt den Mac nicht. Hier liest Apples Vision die Bilder; sie bleiben im
// Arbeitsspeicher, gespeichert wird keins.
//
// OB EIN CODE PASST, ENTSCHEIDET DART ("gelesen" zurueck ueber den Kanal): dort
// steht die Pruefung fuer IDs, Einladungen und Pruefnummern schon. Passt er
// nicht, steht das im Fenster, und gesucht wird weiter.

import AVFoundation
import Cocoa
import FlutterMacOS
import Vision

final class QrKamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
  static let instanz = QrKamera()

  private var kanal: FlutterMethodChannel?
  private weak var fenster: NSWindow?
  private var blatt: NSWindow?
  private var sitzung: AVCaptureSession?
  private var hinweis: NSTextField?
  private var fremd = ""
  private var fertig: FlutterResult?
  private let faden = DispatchQueue(label: "bitdm.qr")
  /// Nur auf [faden]: solange Dart ueberlegt, kein neues Bild.
  private var wartet = false
  private var zuletzt = Date.distantPast

  func melde(_ bote: FlutterBinaryMessenger, fenster: NSWindow) {
    self.fenster = fenster
    let k = FlutterMethodChannel(name: "bitdm/qr", binaryMessenger: bote)
    k.setMethodCallHandler { [weak self] aufruf, antwort in
      guard let self = self else { return antwort(nil) }
      switch aufruf.method {
      case "scanne": self.scanne(aufruf.arguments as? [String: String] ?? [:], antwort)
      case "schliesse":
        self.schliesse(nil)
        antwort(nil)
      default: antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
  }

  private func scanne(_ texte: [String: String], _ antwort: @escaping FlutterResult) {
    guard fertig == nil else {
      return antwort(FlutterError(code: "laeuft", message: nil, details: nil))
    }
    guard AVCaptureDevice.default(for: .video) != nil else {
      return antwort(FlutterError(code: "KEINE_KAMERA", message: nil, details: nil))
    }
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized: zeige(texte, antwort)
    case .notDetermined:
      AVCaptureDevice.requestAccess(for: .video) { ja in
        DispatchQueue.main.async {
          ja
            ? self.zeige(texte, antwort)
            : antwort(FlutterError(code: "RECHTE", message: nil, details: nil))
        }
      }
    default: antwort(FlutterError(code: "RECHTE", message: nil, details: nil))
    }
  }

  private func zeige(_ texte: [String: String], _ antwort: @escaping FlutterResult) {
    let s = AVCaptureSession()
    let aus = AVCaptureVideoDataOutput()
    guard let fenster = fenster, let kamera = AVCaptureDevice.default(for: .video),
      let ein = try? AVCaptureDeviceInput(device: kamera), s.canAddInput(ein), s.canAddOutput(aus)
    else { return antwort(FlutterError(code: "KEINE_KAMERA", message: nil, details: nil)) }
    s.addInput(ein)
    aus.alwaysDiscardsLateVideoFrames = true
    aus.setSampleBufferDelegate(self, queue: faden)
    s.addOutput(aus)

    let groesse = NSSize(width: 520, height: 420)
    let b = NSWindow(
      contentRect: NSRect(origin: .zero, size: groesse), styleMask: [.titled], backing: .buffered,
      defer: false)
    // Was fuer BitDM gilt, gilt auch hier: gesperrt gegen Bildschirmaufnahmen.
    b.sharingType = fenster.sharingType
    let flaeche = NSView(frame: NSRect(origin: .zero, size: groesse))
    let titel = NSTextField(labelWithString: texte["titel"] ?? "")
    titel.font = .boldSystemFont(ofSize: 14)
    titel.frame = NSRect(x: 20, y: groesse.height - 38, width: groesse.width - 40, height: 20)
    let sucher = NSView(frame: NSRect(x: 20, y: 96, width: groesse.width - 40, height: 276))
    sucher.wantsLayer = true
    let bild = AVCaptureVideoPreviewLayer(session: s)
    bild.videoGravity = .resizeAspectFill
    bild.frame = sucher.bounds
    bild.cornerRadius = 8
    bild.masksToBounds = true
    bild.backgroundColor = NSColor.black.cgColor
    // Wie im Spiegel: sonst haelt man den Code in die falsche Richtung.
    if let v = bild.connection, v.isVideoMirroringSupported {
      v.automaticallyAdjustsVideoMirroring = false
      v.isVideoMirrored = true
    }
    sucher.layer?.addSublayer(bild)
    let text = NSTextField(wrappingLabelWithString: texte["hinweis"] ?? "")
    text.frame = NSRect(x: 20, y: 52, width: groesse.width - 40, height: 36)
    text.textColor = .secondaryLabelColor
    let ab = NSButton(
      title: texte["abbrechen"] ?? "OK", target: self, action: #selector(abbrechen))
    ab.keyEquivalent = "\u{1b}"
    ab.sizeToFit()
    ab.frame.origin = NSPoint(x: groesse.width - ab.frame.width - 20, y: 14)
    [titel, sucher, text, ab].forEach(flaeche.addSubview)
    b.contentView = flaeche

    hinweis = text
    fremd = texte["fremderCode"] ?? ""
    sitzung = s
    blatt = b
    fertig = antwort
    faden.async {
      self.wartet = false
      s.startRunning()
    }
    fenster.beginSheet(b)
  }

  @objc private func abbrechen() { schliesse(nil) }

  private func schliesse(_ code: String?) {
    guard let antwort = fertig else { return }
    fertig = nil
    let s = sitzung
    sitzung = nil
    faden.async { s?.stopRunning() }
    if let b = blatt { fenster?.endSheet(b) }
    blatt = nil
    hinweis = nil
    antwort(code)
  }

  func captureOutput(
    _ output: AVCaptureOutput, didOutput probe: CMSampleBuffer, from connection: AVCaptureConnection
  ) {
    // Sechs Bilder in der Sekunde genuegen, mehr kostet nur Strom.
    guard !wartet, Date().timeIntervalSince(zuletzt) > 0.16,
      let bild = CMSampleBufferGetImageBuffer(probe)
    else { return }
    zuletzt = Date()
    guard let code = Self.lies(VNImageRequestHandler(cvPixelBuffer: bild)) else { return }
    wartet = true
    DispatchQueue.main.async {
      guard self.fertig != nil else { return }
      self.kanal?.invokeMethod("gelesen", arguments: code) { passt in
        if passt as? Bool == true { return self.schliesse(code) }
        self.hinweis?.stringValue = self.fremd
        self.hinweis?.textColor = .labelColor
        self.faden.async { self.wartet = false }
      }
    }
  }

  static func lies(_ leser: VNImageRequestHandler) -> String? {
    let frage = VNDetectBarcodesRequest()
    frage.symbologies = [.qr]
    try? leser.perform([frage])
    return frage.results?.compactMap { $0.payloadStringValue }.first
  }
}
