import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    nichtInsBackup()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let bote = engineBridge.applicationRegistrar.messenger()
    DateiKanal.instanz.melde(bote)
    GeheimeAblage.instanz.melde(bote)
    EinladungKanal.instanz.melde(bote)
    FensterKanal.instanz.melde(bote)
    SprachKanal.instanz.melde(bote)
    SchluesselfachKanal.instanz.melde(bote)
    GlasKanal.instanz.melde(engineBridge.pluginRegistry, bote)
  }

  /// DATENBANK UND ANHAENGE GEHEN NICHT IN DIE ICLOUD-SICHERUNG.
  ///
  /// Wie `allowBackup="false"` unter Android. Verschluesselt waeren sie auch
  /// dort, aber ein zurueckgespielter alter Stand braechte die Sitzungen mit
  /// den Kontakten durcheinander. Dafuer gibt es die Sicherung in BitDM und
  /// die zwoelf Woerter.
  private func nichtInsBackup() {
    let fm = FileManager.default
    guard
      var ordner = try? fm.url(
        for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    else { return }
    var werte = URLResourceValues()
    werte.isExcludedFromBackup = true
    try? ordner.setResourceValues(werte)
  }
}
