// apple_fensterbild.swift <ziel.png> [mitgrund] — das vorderste Fenster von
// BitDM, sonst nichts vom Schreibtisch. Fuer tools/apple_lauf.sh.
//
// "mitgrund": zusammen mit dem Fenster von tools/apple_hintergrund.swift, und
// nur diese beiden. So ist zu sehen, was durch Glas durchscheint, ohne dass je
// ein ganzer Schreibtisch aufgenommen wird.
import AppKit

let ziel = CommandLine.arguments[1]
let mitGrund = CommandLine.arguments.count > 2
let liste = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []

func nummer(_ f: [String: Any]) -> CGWindowID { f[kCGWindowNumber as String] as? CGWindowID ?? 0 }
func rahmen(_ f: [String: Any]) -> CGRect {
  (f[kCGWindowBounds as String] as! CFDictionary?).flatMap(CGRect.init(dictionaryRepresentation:)) ?? .zero
}

// Die Liste geht von vorn nach hinten; Ebene 0 sind gewoehnliche Fenster, 3 die,
// die ueber allen schweben (apple_glas_test.dart). Die kleinen gehoeren zu Schatten und
// Merkbildern, das niedrige zur Titelleiste im Vollbild.
guard
  let bitdm = liste.first(where: {
    $0[kCGWindowOwnerName as String] as? String == "BitDM-Probe"
      && [0, 3].contains($0[kCGWindowLayer as String] as? Int ?? -1) && rahmen($0).width > 600
      && rahmen($0).height > 200
  })
else {
  FileHandle.standardError.write("kein Fenster von BitDM-Probe\n".data(using: .utf8)!)
  exit(1)
}

guard mitGrund else {
  let p = Process()
  p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
  p.arguments = ["-x", "-o", "-l", String(nummer(bitdm)), ziel]
  try p.run()
  p.waitUntilExit()
  exit(p.terminationStatus)
}

// Apple bietet das im SDK nicht mehr an, das System kann es noch. Fuer ein
// Testwerkzeug genuegt das; in die App gehoert so etwas nicht.
typealias Aufnahme = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?
guard let zeiger = dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImageFromArray") else { exit(2) }
let nimmAuf = unsafeBitCast(zeiger, to: Aufnahme.self)
let fenster = [bitdm] + liste.filter { $0[kCGWindowOwnerName as String] as? String == "hintergrund" }
var nummern = fenster.map { UnsafeRawPointer(bitPattern: UInt(nummer($0))) }
guard
  let bild = nimmAuf(
    rahmen(bitdm), CFArrayCreate(nil, &nummern, nummern.count, nil), 1 << 3)?.takeRetainedValue(),
  let png = NSBitmapImageRep(cgImage: bild).representation(using: .png, properties: [:])
else { exit(3) }
try png.write(to: URL(fileURLWithPath: ziel))
