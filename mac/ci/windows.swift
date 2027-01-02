// Checks the real windows on screen, front to back, without any screen recording permission.
// Usage: windows top|desktop|settings
import CoreGraphics
import Foundation

struct Window { var id: Int; var owner: String; var layer: Int; var bounds: CGRect }

let mode = CommandLine.arguments.dropFirst().first ?? ""
let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
let windows: [Window] = info.map { w in
    let b = w[kCGWindowBounds as String] as? [String: Double] ?? [:]
    return Window(id: w[kCGWindowNumber as String] as? Int ?? 0, owner: w[kCGWindowOwnerName as String] as? String ?? "",
                  layer: w[kCGWindowLayer as String] as? Int ?? 0,
                  bounds: CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0))
}
for (i, w) in windows.enumerated() where w.owner == "Time Left" || w.owner == "cover" {
    print("#\(i) id=\(w.id) \(w.owner) layer=\(w.layer) \(w.bounds)")
}

func fail(_ text: String) -> Never { print("FAIL: " + text); exit(1) }

let floating = 3, desktop = Int(CGWindowLevelForKey(.desktopIconWindow)) + 1, statusBar = Int(CGWindowLevelForKey(.statusWindow))
let mine = windows.enumerated().filter { $0.element.owner == "Time Left" }
// Newer macOS draws menu bar items in another process, so a missing one is only reported.
print(mine.contains(where: { $0.element.layer == statusBar }) ? "menu bar item: found" : "menu bar item: not listed as a window of the app")

switch mode {
case "settings":
    guard let settings = mine.first(where: { $0.element.layer == 0 && $0.element.bounds.height > 300 }) else { fail("no settings window") }
    print("settings=\(settings.element.id)")
case "top", "desktop":
    let level = mode == "top" ? floating : desktop
    guard let widget = mine.first(where: { $0.element.layer == level }) else { fail("no widget at window level \(level)") }
    guard let cover = windows.enumerated().first(where: { $0.element.owner == "cover" }) else { fail("no other app window") }
    guard widget.element.bounds.intersects(cover.element.bounds) else { fail("the widget does not overlap the other window") }
    if mode == "top" && widget.offset > cover.offset { fail("the widget is behind the other window") }
    if mode == "desktop" && widget.offset < cover.offset { fail("the widget is in front of the other window") }
    print("widget=\(widget.element.id)")
    print("OK: the widget is \(mode == "top" ? "in front of" : "behind") the other app's window")
default:
    fail("usage: windows top|desktop|settings")
}
