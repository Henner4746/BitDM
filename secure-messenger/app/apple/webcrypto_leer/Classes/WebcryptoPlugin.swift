#if os(macOS)
import FlutterMacOS
#else
import Flutter
#endif
import Foundation

/// Leer, siehe webcrypto.podspec.
@objc(WebcryptoPlugin)
public class WebcryptoPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {}
}
