import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  /// Liegt ueber allem, solange BitDM nicht vorn ist.
  private var vorhang: UIView?

  // MARK: Einladungslinks (bitdm://add/<ID>)

  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    // BitDM wurde mit dem Link gestartet: Dart holt ihn ab, sobald es laeuft.
    for k in connectionOptions.urlContexts { EinladungKanal.instanz.nimm(k.url) }
    schriftgroesse = window?.rootViewController?.traitCollection.preferredContentSizeCategory
    NotificationCenter.default.addObserver(
      self, selector: #selector(schriftGeaendert), name: UIContentSizeCategory.didChangeNotification,
      object: nil)
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    for k in URLContexts { EinladungKanal.instanz.nimm(k.url) }
  }

  // MARK: Groessere Schrift in den Einstellungen des iPhones

  /// Die Schriftgroesse, die Flutter kennt.
  private var schriftgroesse: UIContentSizeCategory?

  /// Auch, waehrend BitDM offen ist: im Kontrollzentrum. DIE MELDUNG KOMMT, BEVOR iOS den neuen
  /// Wert ueberall nennt, deshalb spaeter noch einmal nachsehen.
  @objc private func schriftGeaendert() {
    for warten in [0.1, 0.5, 1.5] {
      DispatchQueue.main.asyncAfter(deadline: .now() + warten) { [weak self] in self?.sagSchrift() }
    }
  }

  /// FLUTTER BEKOMMT ES HIER NICHT VON SELBST MIT: wer in den Einstellungen groesseren Text
  /// waehlte und zurueckkam, sah bis zum naechsten Start von BitDM die alte Groesse
  /// (Funktionstest vom 25.12.2026, Flutter 3.44.8, iOS 27.3). Dieser Aufruf laesst es alle
  /// Werte des Systems noch einmal lesen und an Dart geben.
  private func sagSchrift() {
    guard let seite = window?.rootViewController else { return }
    let jetzt = seite.traitCollection.preferredContentSizeCategory
    guard jetzt != schriftgroesse else { return }
    schriftgroesse = jetzt
    seite.traitCollectionDidChange(seite.traitCollection)
  }

  // MARK: Vorhang
  //
  // iOS FOTOGRAFIERT DIE APP BEIM WEGLEGEN und legt das Bild fuer die
  // App-Uebersicht auf die Platte. Deshalb liegt im Hintergrund IMMER ein
  // Vorhang davor, anders als unter Android, wo es dieses Bild nur im Speicher
  // gibt. Schon beim blossen Ueberlagern (Kontrollzentrum, Uebersicht) kommt er
  // nur, wenn BitDM danach ohnehin sperrt (AppState.vorschauVerbergen).
  //
  // SCREENSHOTS VERHINDERT DAS NICHT. Das laesst iOS keiner App.

  override func sceneWillResignActive(_ scene: UIScene) {
    super.sceneWillResignActive(scene)
    guard FensterKanal.instanz.vorschauVerbergen else { return }
    // NICHT HINTER DER EIGENEN FRAGE NACH DEM GESICHT: sie verdeckt BitDM auch, und statt
    // der App stand dahinter eine leere Flaeche. Wer dabei in die Uebersicht geht, beendet
    // die Frage; ist BitDM danach nicht gleich wieder vorn, faellt er doch.
    guard SchluesselfachKanal.fragt else { return zuziehen() }
    SchluesselfachKanal.nachFrage = { [weak self] in
      SchluesselfachKanal.nachFrage = nil
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
        if scene.activationState != .foregroundActive { self?.zuziehen() }
      }
    }
  }

  override func sceneDidEnterBackground(_ scene: UIScene) {
    zuziehen()
    super.sceneDidEnterBackground(scene)
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    sagSchrift()
    // LIEGT NOCH EINE ENTSCHLUESSELTE DATEI OFFEN, entscheidet erst Dart, ob gesperrt wird,
    // und nimmt sie dann weg. Bis dahin bleibt der Vorhang, sonst blitzte sie auf.
    guard FensterKanal.zeigtEtwas, FensterKanal.instanz.vorschauVerbergen else { return aufziehen() }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
      if scene.activationState == .foregroundActive { self?.aufziehen() }
    }
  }

  private func aufziehen() {
    vorhang?.removeFromSuperview()
    vorhang = nil
  }

  private func zuziehen() {
    guard vorhang == nil, let fenster = window else { return }
    let v = UIView(frame: fenster.bounds)
    v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    // In "Liquid Glass" in den Farben und der Schrift des Systems: bei jeder Frage nach dem
    // Gesicht faellt er kurz, und dunkel vor einer hellen App waere das ein Blitz.
    let glas = GlasKanal.instanz.an
    v.backgroundColor =
      glas ? .systemBackground : UIColor(red: 11 / 255, green: 12 / 255, blue: 18 / 255, alpha: 1)
    let schrift = UILabel()
    schrift.text = "BitDM"
    schrift.textColor =
      glas ? .label : UIColor(red: 181 / 255, green: 171 / 255, blue: 252 / 255, alpha: 1)
    schrift.font =
      glas
      ? .systemFont(ofSize: 28, weight: .bold) : .monospacedSystemFont(ofSize: 22, weight: .semibold)
    schrift.translatesAutoresizingMaskIntoConstraints = false
    v.addSubview(schrift)
    NSLayoutConstraint.activate([
      schrift.centerXAnchor.constraint(equalTo: v.centerXAnchor),
      schrift.centerYAnchor.constraint(equalTo: v.centerYAnchor),
    ])
    fenster.addSubview(v)
    vorhang = v
  }
}
