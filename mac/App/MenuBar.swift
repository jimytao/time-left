import AppKit

/// The menu bar item: time left at a glance, and the way to unlock a widget that lets clicks pass through.
final class MenuBarController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let store: Store
    private let widget: WidgetController
    private let openSettings: () -> Void

    init(store: Store, widget: WidgetController, openSettings: @escaping () -> Void) {
        self.store = store
        self.widget = widget
        self.openSettings = openSettings
        super.init()
        let image = NSImage(systemSymbolName: "hourglass", accessibilityDescription: "Time Left")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.imagePosition = .imageLeading
        item.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        update(at: Date())
    }

    /// "9h 21m", or "+15m" once the target has passed.
    static func title(_ settings: AppSettings, at now: Date) -> String {
        let left = settings.day(at: now).remaining(at: now)
        return (left <= 0 ? "+" : "") + Countdown.text(left)
    }

    func update(at now: Date) {
        let title = store.options.menuBarText ? " " + Self.title(store.settings, at: now) : ""
        if item.button?.title != title { item.button?.title = title }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        Self.fill(menu, store: store, target: self)
    }

    /// The same menu opens from the menu bar and from a right-click on the widget.
    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        Self.fill(menu, store: store, target: self)
        return menu
    }

    private static func fill(_ menu: NSMenu, store: Store, target: MenuBarController) {
        menu.removeAllItems()
        let now = Date(), settings = store.settings, options = store.options
        let left = settings.day(at: now).remaining(at: now)
        menu.addItem(withTitle: "\(Countdown.label(settings.name, over: left <= 0)): \(Countdown.text(left))", action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        add(menu, "Lock (clicks pass through)", #selector(toggleLock), target, on: options.locked)
        add(menu, "Always on top", #selector(putOnTop), target, on: options.placement == .onTop)
        add(menu, "On the desktop, below every window", #selector(putOnDesktop), target, on: options.placement == .onDesktop)
        add(menu, options.visible ? "Hide the widget" : "Show the widget", #selector(toggleVisible), target)
        menu.addItem(.separator())
        add(menu, "Settings\u{2026}", #selector(showSettings), target, key: ",")
        add(menu, "Reset position", #selector(resetPosition), target)
        menu.addItem(.separator())
        add(menu, "Quit Time Left", #selector(NSApplication.terminate(_:)), nil, key: "q")
    }

    private static func add(_ menu: NSMenu, _ title: String, _ action: Selector, _ target: AnyObject?, on: Bool = false, key: String = "") {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        item.target = target
        item.state = on ? .on : .off
    }

    @objc private func toggleLock() { store.options.locked.toggle() }
    @objc private func putOnTop() { store.options.placement = .onTop; store.options.visible = true }
    @objc private func putOnDesktop() { store.options.placement = .onDesktop; store.options.visible = true }
    @objc private func toggleVisible() { store.options.visible.toggle() }
    @objc private func showSettings() { openSettings() }
    @objc private func resetPosition() { store.options.visible = true; widget.resetPosition() }
}
