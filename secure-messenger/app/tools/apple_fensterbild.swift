// apple_fensterbild.swift <ziel.png> — das vorderste Fenster von BitDM, sonst
// nichts vom Schreibtisch. Fuer tools/apple_lauf.sh.
import CoreGraphics
import Foundation

let ziel = CommandLine.arguments[1]
let liste =
  CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
  as? [[String: Any]] ?? []
// Die Liste geht von vorn nach hinten; Ebene 0 sind gewoehnliche Fenster.
guard
  let fenster = liste.first(where: {
    $0[kCGWindowOwnerName as String] as? String == "BitDM"
      && $0[kCGWindowLayer as String] as? Int == 0
  }), let nummer = fenster[kCGWindowNumber as String] as? Int
else {
  FileHandle.standardError.write("kein Fenster von BitDM\n".data(using: .utf8)!)
  exit(1)
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
p.arguments = ["-x", "-o", "-l", String(nummer), ziel]
try p.run()
p.waitUntilExit()
exit(p.terminationStatus)
