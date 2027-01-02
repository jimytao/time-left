// An ordinary app window, so CI can show the widget in front of it or behind it.
// Usage: cover X Y WIDTH HEIGHT SECONDS, with X and Y measured from the top left of the main screen.
import AppKit

let numbers = CommandLine.arguments.dropFirst().compactMap { Double($0) }
guard numbers.count == 5, let screen = NSScreen.main?.frame else { fatalError("usage: cover X Y WIDTH HEIGHT SECONDS") }
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let rect = NSRect(x: screen.minX + numbers[0], y: screen.maxY - numbers[1] - numbers[3], width: numbers[2], height: numbers[3])
let window = NSWindow(contentRect: rect, styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
window.title = "Another app"
let label = NSTextField(labelWithString: "An ordinary app window")
label.font = .systemFont(ofSize: 28, weight: .medium)
label.sizeToFit()
label.setFrameOrigin(NSPoint(x: 32, y: rect.height - 90))
window.contentView?.addSubview(label)
window.makeKeyAndOrderFront(nil)
app.activate(ignoringOtherApps: true)
DispatchQueue.main.asyncAfter(deadline: .now() + numbers[4]) { app.terminate(nil) }
app.run()
