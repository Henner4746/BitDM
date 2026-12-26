// apple_tasten.swift — echte Tastendruecke fuer die Probe von BitDM am Mac.
//
//   tasten <pid> text "Grüße"       tippt, Taste fuer Taste
//   tasten <pid> taste shift+return drueckt eine Taste (return, tab, escape,
//                                   delete, v, a, g, m, w, h, mit cmd+ shift+ option+)
//   tasten <pid> einfuegen "Text"   Zwischenablage setzen, Cmd+V, zuruecksetzen
//   tasten <pid> leiste da|weg      kein Tippen: ob nur noch das Zeichen in der
//                                   Menueleiste da ist (sonst Fehler 7)
//   tasten <pid> dialog /ein/pfad   Datei-Dialog: Cmd+Shift+G, Pfad, zweimal Return
//
// NUR AN DIESEN EINEN PROZESS (postToPid), nie an den ganzen Rechner: steht der
// Mac gesperrt da oder schreibt gerade jemand, landete sonst alles dort.
//
// Jedes Zeichen geht ueber die Taste, die es auf der eingestellten Tastatur
// wirklich hat, auch ueber Akzenttasten (´ und dann e). Das ist der Weg eines
// Menschen: Tastencode, Belegung, Eingabemethode, Textfeld.

import AppKit
import Carbon

let args = CommandLine.arguments
guard args.count == 4, var pid = pid_t(args[1]) else {
  FileHandle.standardError.write(Data("tasten <pid> <art> <was>\n".utf8))
  exit(2)
}

struct Druck { let code: CGKeyCode, mods: CGEventFlags }

let belegung: Data = {
  let q = TISCopyCurrentKeyboardLayoutInputSource().takeRetainedValue()
  let z = TISGetInputSourceProperty(q, kTISPropertyUnicodeKeyLayoutData)!
  return Unmanaged<CFData>.fromOpaque(z).takeUnretainedValue() as Data
}()

/// Was die Taste [code] schreibt; [tot] nimmt eine Akzenttaste mit.
func schreibt(_ code: CGKeyCode, _ mods: UInt32, _ tot: inout UInt32) -> String {
  var laenge = 0
  var zeichen = [UniChar](repeating: 0, count: 8)
  belegung.withUnsafeBytes { roh in
    _ = UCKeyTranslate(
      roh.bindMemory(to: UCKeyboardLayout.self).baseAddress!, code, UInt16(kUCKeyActionDown),
      mods, UInt32(LMGetKbdType()), 0, &tot, 8, &laenge, &zeichen)
  }
  return String(utf16CodeUnits: zeichen, count: laenge)
}

let stufen: [(UInt32, CGEventFlags)] = [
  (0, []), (2, .maskShift), (8, .maskAlternate), (10, [.maskShift, .maskAlternate]),
]

var tafel: [String: [Druck]] = [:]
for (m, f) in stufen {
  for code in CGKeyCode(0)..<CGKeyCode(51) {
    var tot: UInt32 = 0
    let s = schreibt(code, m, &tot)
    if tot == 0 {
      if !s.isEmpty, tafel[s] == nil { tafel[s] = [Druck(code: code, mods: f)] }
      continue
    }
    for (m2, f2) in stufen.prefix(2) {
      for zweite in CGKeyCode(0)..<CGKeyCode(51) {
        var t = tot
        let s2 = schreibt(zweite, m2, &t)
        if s2.count == 1, tafel[s2] == nil {
          tafel[s2] = [Druck(code: code, mods: f), Druck(code: zweite, mods: f2)]
        }
      }
    }
  }
}

func schicke(_ code: CGKeyCode, _ unten: Bool, _ flaggen: UInt64, umschalter: Bool = false) {
  guard let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: unten) else { exit(3) }
  if umschalter { e.type = .flagsChanged }
  e.flags = CGEventFlags(rawValue: flaggen)
  e.postToPid(pid)
  usleep(12_000)
}

/// Umschalttasten werden WIRKLICH gedrueckt, mit dem Vermerk "linke Taste" in
/// den unteren Bits. Nur daran erkennt Flutter sie: ohne ihn kam Shift+Return
/// als blosses Return an und Cmd+V gar nicht.
let umschalter: [(CGEventFlags, CGKeyCode, UInt64)] = [
  (.maskShift, 56, 0x2), (.maskAlternate, 58, 0x20), (.maskCommand, 55, 0x8),
]

func druecke(_ d: Druck) {
  var flaggen: UInt64 = 0
  let noetig = umschalter.filter { d.mods.contains($0.0) }
  for (f, code, links) in noetig {
    flaggen |= f.rawValue | links
    schicke(code, true, flaggen, umschalter: true)
  }
  schicke(d.code, true, flaggen)
  schicke(d.code, false, flaggen)
  for (f, code, links) in noetig.reversed() {
    flaggen &= ~(f.rawValue | links)
    schicke(code, false, flaggen, umschalter: true)
  }
}

func tippe(_ text: String) {
  for z in text.precomposedStringWithCanonicalMapping {
    guard let folge = tafel[String(z)] else {
      FileHandle.standardError.write(Data("keine Taste fuer \(z)\n".utf8))
      exit(4)
    }
    folge.forEach(druecke)
  }
}

let namen: [String: CGKeyCode] = [
  "return": 36, "tab": 48, "escape": 53, "delete": 51, "v": 9, "a": 0, "g": 5, "m": 46, "w": 13, "h": 4,
]

func taste(_ name: String) {
  var mods: CGEventFlags = []
  var code: CGKeyCode?
  for teil in name.split(separator: "+") {
    switch teil {
    case "cmd": mods.insert(.maskCommand)
    case "shift": mods.insert(.maskShift)
    case "option": mods.insert(.maskAlternate)
    default: code = namen[String(teil)]
    }
  }
  guard let c = code else { exit(5) }
  druecke(Druck(code: c, mods: mods))
}

func eigenerDialog() -> pid_t? {
  typealias Wer = @convention(c) (pid_t) -> pid_t
  guard let z = dlsym(dlopen(nil, RTLD_NOW), "responsibility_get_pid_responsible_for_pid") else {
    return nil
  }
  let verantwortlich = unsafeBitCast(z, to: Wer.self)
  let p = Process()
  let rohr = Pipe()
  p.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
  p.arguments = ["-f", "com.apple.appkit.xpc.openAndSavePanelService"]
  p.standardOutput = rohr
  try? p.run()
  p.waitUntilExit()
  return String(decoding: rohr.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    .split(separator: "\n").compactMap { pid_t($0) }.first { verantwortlich($0) == pid }
}

switch args[2] {
case "text": tippe(args[3])
case "taste": taste(args[3])
case "einfuegen":
  // WAS DRINSTAND, KOMMT ZURUECK: die Zwischenablage gehoert dem Menschen.
  let ablage = NSPasteboard.general
  let vorher = (ablage.pasteboardItems ?? []).map { alt -> NSPasteboardItem in
    let neu = NSPasteboardItem()
    for typ in alt.types { if let d = alt.data(forType: typ) { neu.setData(d, forType: typ) } }
    return neu
  }
  ablage.clearContents()
  ablage.setString(args[3], forType: .string)
  taste("cmd+v")
  usleep(900_000)
  ablage.clearContents()
  if !vorher.isEmpty { ablage.writeObjects(vorher) }
case "dialog":
  // APPLES DATEI-DIALOG IST EIN EIGENER PROZESS, sobald eine App im Sandkasten
  // laeuft. Er bekommt die Tasten, nicht BitDM. Jede App hat ihren eigenen:
  // genommen wird nur der, fuer den macOS diesen Prozess verantwortlich nennt.
  guard let dienst = eigenerDialog() else {
    FileHandle.standardError.write(Data("kein Datei-Dialog von BitDM offen\n".utf8))
    exit(6)
  }
  pid = dienst
  taste("cmd+shift+g")
  usleep(1_200_000)
  taste("cmd+a")
  tippe(args[3])
  usleep(900_000)
  taste("return")
  usleep(1_200_000)
  taste("return")
case "leiste":
  // DAS ZEICHEN SELBST SIEHT MAN HIER NICHT: seit macOS 26 zeichnet es ein
  // Prozess des Systems. Zu sehen ist, ob BitDM ohne Fenster weiterlaeuft und
  // sich aus dem Dock genommen hat.
  let alle =
    CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
  let fenster = alle.contains {
    $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int == 0
  }
  let app = NSRunningApplication(processIdentifier: pid)
  let nurLeiste = app?.activationPolicy == .accessory && !fenster
  guard app != nil, nurLeiste == (args[3] == "da") else {
    FileHandle.standardError.write(
      Data("laeuft \(app != nil), Fenster \(fenster), Art \(app?.activationPolicy.rawValue ?? -1)\n".utf8))
    exit(7)
  }
default: exit(2)
}
