// Bearbeiten.swift — das Menue "Bearbeiten" fuer die Textfelder von Flutter.
// Warum das noetig ist: lib/core/bearbeiten.dart.
//
// NUR FUER DAS FENSTER VON BITDM. Liegt ein Fenster von macOS davor (Datei waehlen, Sichern
// unter), gehen die Punkte wie in jedem Programm an das, was dort die Schreibmarke hat.
//
// Die Tasten (Befehl-V und so weiter) kommen hier nicht an: die nimmt Flutter vorher.

import Cocoa
import FlutterMacOS

final class Bearbeiten: NSObject, NSMenuItemValidation {
  static let instanz = Bearbeiten()

  private var kanal: FlutterMethodChannel?
  private weak var fenster: NSWindow?
  /// Was gerade etwas taete, von Dart.
  private var geht: Set<String> = []
  private weak var menue: NSMenu?
  /// Je Menuepunkt, was er in macOS ausloest.
  private var punkte: [ObjectIdentifier: Selector] = [:]

  private static let namen = [
    "undo:": "undo", "redo:": "redo", "cut:": "cut", "copy:": "copy", "paste:": "paste",
    "pasteAsPlainText:": "paste", "delete:": "delete", "selectAll:": "selectAll",
  ]

  func melde(_ bote: FlutterBinaryMessenger, fenster: NSWindow) {
    self.fenster = fenster
    let k = FlutterMethodChannel(name: "bitdm/bearbeiten", binaryMessenger: bote)
    k.setMethodCallHandler { [weak self] aufruf, antwort in
      guard aufruf.method == "geht" else { return antwort(FlutterMethodNotImplemented) }
      self?.geht = Set(aufruf.arguments as? [String] ?? [])
      // Beim Aufklappen fragt macOS ohnehin. VoiceOver liest das Menue auch zugeklappt.
      self?.menue?.update()
      antwort(nil)
    }
    kanal = k
  }

  /// Nimmt die Punkte an sich. Erst, wenn das Menue da ist (applicationDidFinishLaunching).
  func nimm(_ m: NSMenu?) {
    for p in m?.items ?? [] {
      if let a = p.action, Self.namen[NSStringFromSelector(a)] != nil {
        menue = m
        punkte[ObjectIdentifier(p)] = a
        p.target = self
        p.action = #selector(tu(_:))
      }
      nimm(p.submenu)
    }
  }

  private var hier: Bool {
    guard let f = fenster else { return false }
    return NSApp.keyWindow === f && f.attachedSheet == nil
  }

  @objc private func tu(_ p: NSMenuItem) {
    guard let a = punkte[ObjectIdentifier(p)] else { return }
    if hier {
      if let n = Self.namen[NSStringFromSelector(a)] { kanal?.invokeMethod("tu", arguments: n) }
    } else {
      NSApp.sendAction(a, to: nil, from: p)
    }
  }

  func validateMenuItem(_ p: NSMenuItem) -> Bool {
    guard let a = punkte[ObjectIdentifier(p)] else { return true }
    if hier { return Self.namen[NSStringFromSelector(a)].map(geht.contains) ?? false }
    guard let ziel = NSApp.target(forAction: a, to: nil, from: p) as? NSObject else { return false }
    // Gefragt wird mit dem Punkt, wie er ohne uns aussaehe.
    let frage = NSMenuItem(title: p.title, action: a, keyEquivalent: "")
    if let z = ziel as? NSMenuItemValidation { return z.validateMenuItem(frage) }
    if let z = ziel as? NSUserInterfaceValidations { return z.validateUserInterfaceItem(frage) }
    return true
  }
}
