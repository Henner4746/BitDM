// EinladungKanal.swift — Kanal "bitdm/einladung" (lib/core/einladung_eingang.dart).
//
// Dieselbe Datei fuer Mac und iPhone (macos/Runner und ios/Runner); bei einer
// Aenderung beide nachziehen.
//
// ABHOLEN STATT SCHIEBEN, wie unter Android, Windows und Linux: der Link wartet
// hier, Dart holt ihn mit 'holeLink' und nimmt ihn damit mit. Kommt spaeter
// einer dazu, stoesst 'neu' Dart an. Geprueft wird der Inhalt in Dart; hier
// zaehlen nur Schema und Laenge.

#if os(macOS)
import FlutterMacOS
#else
import Flutter
#endif
import Foundation

final class EinladungKanal {
  static let instanz = EinladungKanal()

  /// Dieselbe Zahl wie einladungHoechstLaenge in Dart.
  private static let hoechstens = 2048

  private var kanal: FlutterMethodChannel?
  private var wartend: String?

  func melde(_ bote: FlutterBinaryMessenger) {
    let k = FlutterMethodChannel(name: "bitdm/einladung", binaryMessenger: bote)
    k.setMethodCallHandler { [weak self] aufruf, antwort in
      guard aufruf.method == "holeLink" else {
        antwort(FlutterMethodNotImplemented)
        return
      }
      antwort(self?.wartend)
      self?.wartend = nil
    }
    kanal = k
  }

  func nimm(_ url: URL) {
    guard url.scheme?.lowercased() == "bitdm" else { return }
    let link = url.absoluteString
    guard link.utf8.count <= Self.hoechstens else { return }
    wartend = link
    kanal?.invokeMethod("neu", arguments: nil)
  }
}
