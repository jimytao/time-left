import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: Store!
    private var widget: WidgetController!
    private var menuBar: MenuBarController!
    private var settingsWindow: SettingsWindowController!

    /// The tests run inside the app; they make their own widgets.
    static var isTesting: Bool {
        let env = ProcessInfo.processInfo.environment
        return ["XCTestConfigurationFilePath", "XCTestBundlePath", "XCTestSessionIdentifier"].contains { env[$0] != nil }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !Self.isTesting else { return }
        NSApp.mainMenu = Self.mainMenu()
        let args = UserDefaults.standard
        let demo = args.bool(forKey: "demo")
        store = demo ? Self.demoStore(args) : Store()
        settingsWindow = SettingsWindowController(store: store)
        widget = WidgetController(store: store)
        widget.openSettings = { [weak self] in self?.settingsWindow.show() }
        menuBar = MenuBarController(store: store, widget: widget, openSettings: widget.openSettings)
        widget.menuProvider = { [weak self] in self?.menuBar.makeMenu() }
        widget.ticked = { [weak self] now in self?.menuBar.update(at: now) }
        widget.show()
        if (store.isFirstLaunch && !demo) || args.bool(forKey: "showSettings") { settingsWindow.show() }
        store.save()
    }

    /// Opening the app again, from Finder or Spotlight, brings the widget and its settings back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard store != nil else { return true }
        store.options.visible = true
        widget.refresh()
        settingsWindow.show()
        return false
    }

    /// For screenshots: sample times, nothing saved. `-demo YES -placement onDesktop -theme light -locked YES -seconds YES -at 80,120`
    private static func demoStore(_ args: UserDefaults) -> Store {
        let name = "com.jimytao.timeleft.mac.demo"
        UserDefaults().removePersistentDomain(forName: name)
        let store = Store(defaults: UserDefaults(suiteName: name) ?? .standard)
        store.settings.extras = AppSettings.parseTimes("Lunch 12:30, Dinner 18:00, Gym 20:30")
        if let value = args.string(forKey: "placement").flatMap(MacOptions.Placement.init) { store.options.placement = value }
        if let value = args.string(forKey: "theme").flatMap(MacOptions.Theme.init) { store.options.theme = value }
        if args.object(forKey: "locked") != nil { store.options.locked = args.bool(forKey: "locked") }
        if args.object(forKey: "seconds") != nil { store.options.showSeconds = args.bool(forKey: "seconds") }
        // Distance of the top left corner from the top left of the main screen.
        if let at = args.string(forKey: "at")?.split(separator: ",").compactMap({ Double($0) }), at.count == 2,
           let screen = NSScreen.main?.frame {
            store.options.origin = CGPoint(x: screen.minX + at[0], y: screen.maxY - at[1])
        }
        return store
    }

    /// Not shown, since the app has no Dock icon, but it makes Copy, Paste and Close work in the settings window.
    private static func mainMenu() -> NSMenu {
        let main = NSMenu()
        func submenu(_ title: String, _ items: [(String, Selector, String)]) {
            let menu = NSMenu(title: title)
            for (name, action, key) in items { menu.addItem(withTitle: name, action: action, keyEquivalent: key) }
            main.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = menu
        }
        submenu("Time Left", [("Quit Time Left", #selector(NSApplication.terminate(_:)), "q")])
        submenu("File", [("Close", #selector(NSWindow.performClose(_:)), "w")])
        submenu("Edit", [
            ("Undo", Selector(("undo:")), "z"), ("Redo", Selector(("redo:")), "Z"),
            ("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"),
            ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a"),
        ])
        return main
    }
}
