// apple_felder.swift <pid> [menue] — was die Bedienungshilfen des Macs von den Textfeldern
// der Probe sehen, mit "menue" auch die Menueleiste.
//
// GEHOERT ZU VerdecktesFeld.swift: steht die Schreibmarke in einem verdeckten Passwort,
// muessen hier Punkte stehen und "AXSecureTextField". Dafuer muss die Probe vorn liegen,
// denn erst dann legt Flutter sein Textfeld von AppKit an. Braucht das Recht
// "Bedienungshilfen" und fasst nur com.bitdm.probe an.
import AppKit
let pid = pid_t(CommandLine.arguments[1])!
guard NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == "com.bitdm.probe" else { print("nicht die Probe"); exit(9) }
let ax = AXUIElementCreateApplication(pid)
func at(_ e: AXUIElement, _ n: String) -> Any? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, n as CFString, &v) == .success ? v : nil }
AXUIElementSetAttributeValue(ax, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
Thread.sleep(forTimeInterval: 1.5)
func zeig(_ e: AXUIElement, _ was: String) {
  print(was, at(e, "AXRole") ?? "-", at(e, "AXSubrole") ?? "-", "wert=", at(e, "AXValue") ?? "-", "titel=", at(e, "AXTitle") ?? "-", "beschr=", at(e, "AXDescription") ?? "-", "platz=", at(e, "AXPlaceholderValue") ?? "-", "zeichen=", at(e, "AXNumberOfCharacters") ?? "-", "auswahl=", at(e, "AXSelectedText") ?? "-", "geschuetzt=", at(e, "AXContainsProtectedContent") ?? "-")
}
func geh(_ e: AXUIElement, _ t: Int) {
  let r = at(e, "AXRole") as? String ?? ""
  if r == "AXMenuBar" && CommandLine.arguments.count > 2 { for m in at(e, "AXChildren") as? [AXUIElement] ?? [] { print("MENUE", at(m, "AXTitle") ?? "-"); for u in at(m, "AXChildren") as? [AXUIElement] ?? [] { print("   ", (at(u, "AXChildren") as? [AXUIElement] ?? []).map { at($0, "AXTitle") as? String ?? "" }.filter { !$0.isEmpty }.joined(separator: " | ")) } }; return }
  if r == "AXMenuBar" { return }
  if r.contains("Text") && r != "AXStaticText" { zeig(e, "FELD") }
  if t < 50 { for k in at(e, "AXChildren") as? [AXUIElement] ?? [] { geh(k, t + 1) } }
}
geh(ax, 0)
if let f = at(ax, "AXFocusedUIElement") { zeig(f as! AXUIElement, "FOKUS") }
