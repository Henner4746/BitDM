// SprachKanal.swift — Sprachnachrichten aufnehmen und abspielen, fuer Mac und
// iPhone. Dieselben Befehle wie in SprachKanal.kt, die Dart-Seite ist
// lib/core/sprache.dart.
//
// EINE DATEI FUER BEIDE: AVAudioRecorder und AVAudioPlayer sind hier wie dort
// dieselben. Nur das iPhone hat eine Tonsitzung, die man anfordern und wieder
// hergeben muss, sonst bleibt fremde Musik stumm.
//
// WAS AUFGENOMMEN WIRD, LIEGT KURZ OFFEN DA: im eigenen Ordner der App
// (Application Support/sprache), fuer andere Programme im Sandkasten nicht zu
// lesen. BitDM loescht es nach dem Senden oder Verwerfen; was ein Absturz
// liegen laesst, raeumt der naechste Start weg.

import AVFoundation

#if os(iOS)
  import Flutter
#else
  import FlutterMacOS
#endif

final class SprachKanal: NSObject, AVAudioPlayerDelegate {
  static let instanz = SprachKanal()

  private var kanal: FlutterMethodChannel?
  private var rekorder: AVAudioRecorder?
  private var beginn: TimeInterval = 0
  private var angehalten: (URL, Int)?
  private var spieler: AVAudioPlayer?
  private var tempo: Float = 1
  /// Zwischen dem Druck auf Aufnehmen und dem laufenden Mikrofon.
  private var startet = false
  private var verworfen = false

  /// Darunter ist oft gar nichts in der Datei. Ab wann eine Aufnahme lang genug
  /// zum Senden ist, sagt lib/core/sprache.dart fuer alle Systeme.
  private static let mindestensMs = 300

  private static var ordner: URL {
    let basis = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    return basis.appendingPathComponent("sprache", isDirectory: true)
  }

  func melde(_ bote: FlutterBinaryMessenger) {
    try? FileManager.default.removeItem(at: Self.ordner)
    let k = FlutterMethodChannel(name: "bitdm/sprache", binaryMessenger: bote)
    k.setMethodCallHandler { [weak self] aufruf, antwort in
      guard let self = self else { return antwort(nil) }
      let felder = aufruf.arguments as? [String: Any] ?? [:]
      switch aufruf.method {
      case "verfuegbar": antwort(true)
      case "rechte": self.rechte(antwort)
      case "starte": self.starte(antwort)
      case "stoppe":
        self.haltAn()
        let fertig = self.angehalten
        self.angehalten = nil
        antwort(fertig.map { ["pfad": $0.0.path, "ms": $0.1] })
      case "verwirf":
        self.verwirf()
        antwort(nil)
      case "spiele": antwort(self.spiele(felder["pfad"] as? String))
      case "halt":
        self.halt()
        antwort(nil)
      case "pause":
        self.spieler?.pause()
        antwort(nil)
      case "weiter":
        self.spieler?.play()
        self.spieler?.rate = self.tempo
        antwort(nil)
      case "tempo":
        self.tempo = Float(felder["wert"] as? Double ?? 1)
        if self.spieler?.isPlaying == true { self.spieler?.rate = self.tempo }
        antwort(nil)
      case "stand":
        antwort(
          self.spieler.map {
            ["ms": Int($0.currentTime * 1000), "dauer": Int($0.duration * 1000)]
          })
      default: antwort(FlutterMethodNotImplemented)
      }
    }
    kanal = k
  }

  /// "dauerhaft" heisst: das System fragt nicht noch einmal, es hilft nur die
  /// Einstellung dort. So ist es auf Apple-Geraeten nach jedem Nein.
  private func rechte(_ antwort: @escaping FlutterResult) {
    switch AVCaptureDevice.authorizationStatus(for: .audio) {
    case .authorized: antwort("ja")
    case .notDetermined:
      AVCaptureDevice.requestAccess(for: .audio) { ja in
        DispatchQueue.main.async { antwort(ja ? "ja" : "dauerhaft") }
      }
    default: antwort("dauerhaft")
    }
  }

  /// NEBEN DEM HAUPTFADEN: haengt der Ton des Systems (gemessen am 24.12.2026 im
  /// Simulator, waehrend der Mac auf die Mikrofon-Erlaubnis wartete), stand sonst
  /// ganz BitDM still. So kommt hoechstens keine Aufnahme.
  private func starte(_ antwort: @escaping FlutterResult) {
    guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
      return antwort(
        FlutterError(code: "RECHTE", message: "keine Erlaubnis fuer das Mikrofon", details: nil))
    }
    guard rekorder == nil, !startet else {
      return antwort(
        FlutterError(code: "BESETZT", message: "es laeuft schon eine Aufnahme", details: nil))
    }
    verwirfAngehaltene()
    halt()
    startet = true
    verworfen = false
    let ziel = Self.ordner.appendingPathComponent(
      "aufnahme-\(Int(Date().timeIntervalSince1970 * 1000)).m4a")
    DispatchQueue.global(qos: .userInitiated).async {
      let ergebnis = Result { try Self.nimmAuf(ziel) }
      DispatchQueue.main.async {
        self.startet = false
        switch ergebnis {
        case .success(let r):
          self.rekorder = r
          self.beginn = ProcessInfo.processInfo.systemUptime
          // Inzwischen gesperrt oder weggegangen: das Mikrofon geht wieder zu.
          if self.verworfen { self.verwirf() }
          antwort(!self.verworfen)
        case .failure(let fehler):
          try? FileManager.default.removeItem(at: ziel)
          try? Self.sitzung(an: false)
          antwort(
            FlutterError(code: "AUFNAHME", message: fehler.localizedDescription, details: nil))
        }
      }
    }
  }

  private static func nimmAuf(_ ziel: URL) throws -> AVAudioRecorder {
    try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
    try sitzung(an: true, nimmtAuf: true)
    // Dieselben Werte wie auf Android: mono, 44,1 kHz, 32 kbit/s.
    let r = try AVAudioRecorder(
      url: ziel,
      settings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVNumberOfChannelsKey: 1,
        AVSampleRateKey: 44100,
        AVEncoderBitRateKey: 32000,
      ])
    guard r.record() else { throw CocoaError(.fileWriteUnknown) }
    return r
  }

  /// Beendet die Aufnahme und hebt sie auf. Auch, wenn die App in den
  /// Hintergrund geht (iPhone): dann wartet sie, bis Dart sie abholt.
  func haltAn() {
    if startet { verworfen = true }
    guard let r = rekorder else { return }
    let ms = Int((ProcessInfo.processInfo.systemUptime - beginn) * 1000)
    rekorder = nil
    r.stop()
    try? Self.sitzung(an: false)
    if ms < Self.mindestensMs {
      r.deleteRecording()
    } else {
      angehalten = (r.url, ms)
    }
  }

  private func verwirfAngehaltene() {
    if let (alt, _) = angehalten { try? FileManager.default.removeItem(at: alt) }
    angehalten = nil
  }

  private func verwirf() {
    if startet { verworfen = true }
    verwirfAngehaltene()
    guard let r = rekorder else { return }
    rekorder = nil
    r.stop()
    r.deleteRecording()
    try? Self.sitzung(an: false)
  }

  private func spiele(_ pfad: String?) -> Bool {
    halt()
    guard let pfad = pfad, let s = try? AVAudioPlayer(contentsOf: URL(fileURLWithPath: pfad))
    else { return false }
    try? Self.sitzung(an: true)
    s.enableRate = true
    s.delegate = self
    guard s.prepareToPlay(), s.play() else {
      try? Self.sitzung(an: false)
      return false
    }
    s.rate = tempo
    spieler = s
    return true
  }

  private func halt() {
    guard let s = spieler else { return }
    spieler = nil
    s.stop()
    try? Self.sitzung(an: false)
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    if player === spieler { halt() }
  }

  /// Beim Beenden: nichts Aufgenommenes bleibt liegen.
  func raeume() {
    verwirf()
    halt()
    try? FileManager.default.removeItem(at: Self.ordner)
  }

  /// ZUM ABSPIELEN OHNE MIKROFON: mit `.playAndRecord` oeffnet iOS auch den
  /// Eingang, zeigt den orangen Punkt, und im Simulator stand die App still.
  private static func sitzung(an: Bool, nimmtAuf: Bool = false) throws {
    #if os(iOS)
      let s = AVAudioSession.sharedInstance()
      if an {
        if nimmtAuf {
          try s.setCategory(
            .playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
        } else {
          try s.setCategory(.playback, mode: .spokenAudio)
        }
        try s.setActive(true)
      } else {
        try s.setActive(false, options: .notifyOthersOnDeactivation)
      }
    #endif
  }
}
