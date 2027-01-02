import AppKit
import Combine
import SwiftUI

/// A borderless window that never takes focus, shows on every Space and stays put in Mission Control.
final class WidgetPanel: NSPanel {
    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 242, height: 100), styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        title = "Time Left"
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = true
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Holds the SwiftUI card and handles the mouse: drag to move, drag the corner to resize, double-click for settings.
final class WidgetHostView: NSView {
    let hosting: NSHostingView<WidgetCard>
    var locked = false
    var doubleClicked: () -> Void = {}
    var resizeBegan: () -> Void = {}
    /// The new width as a share of the width when the drag began.
    var resized: (CGFloat) -> Void = { _ in }
    var menuProvider: () -> NSMenu? = { nil }

    static let gripSize: CGFloat = 18

    init(card: WidgetCard) {
        hosting = NSHostingView(rootView: card)
        super.init(frame: NSRect(origin: .zero, size: hosting.fittingSize))
        // Only its own size: the window is sized by hand, so it keeps its top left corner.
        hosting.sizingOptions = [.intrinsicContentSize]
        hosting.frame = bounds
        hosting.autoresizingMask = [.width, .height]
        addSubview(hosting)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    // Every click lands here, not in the SwiftUI view. A locked widget gets none: the window ignores the mouse.
    override func hitTest(_ point: NSPoint) -> NSView? { !locked && frame.contains(point) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func menu(for event: NSEvent) -> NSMenu? { menuProvider() }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { doubleClicked(); return }
        let point = convert(event.locationInWindow, from: nil)
        if point.x >= bounds.maxX - Self.gripSize && point.y <= Self.gripSize {
            trackResize()
        } else {
            window?.performDrag(with: event)
        }
    }

    private func trackResize() {
        guard let window else { return }
        let startX = NSEvent.mouseLocation.x, startWidth = window.frame.width
        resizeBegan()
        while let event = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]), event.type != .leftMouseUp {
            resized(max(40, startWidth + NSEvent.mouseLocation.x - startX) / startWidth)
        }
    }
}

/// The countdown on the desktop: places the window, keeps it the size of its content and redraws it every second.
final class WidgetController: NSObject, NSWindowDelegate {
    /// Just above the desktop icons, so below every app window, and still there when you click the wallpaper.
    static let desktopLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)

    let store: Store
    let panel = WidgetPanel()
    let host: WidgetHostView
    var now: () -> Date = { Date() }
    var systemIsDark: () -> Bool = { NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua }
    var openSettings: () -> Void = {}
    var ticked: (Date) -> Void = { _ in }
    var menuProvider: () -> NSMenu? = { nil } { didSet { host.menuProvider = menuProvider } }

    private var timer: Timer?
    private var changes: AnyCancellable?
    private var placing = false
    private var resizeStartScale = 1.0

    init(store: Store) {
        self.store = store
        host = WidgetHostView(card: WidgetCard(settings: store.settings, options: store.options, now: Date(), dark: false))
        super.init()
        panel.contentView = host
        panel.delegate = self
        host.doubleClicked = { [weak self] in self?.openSettings() }
        host.resizeBegan = { [weak self] in
            guard let self else { return }
            self.resizeStartScale = self.store.options.scale
        }
        host.resized = { [weak self] ratio in
            guard let self else { return }
            self.store.options.scale = min(MacOptions.scales.upperBound, max(MacOptions.scales.lowerBound, self.resizeStartScale * Double(ratio)))
            self.refresh()
        }
        changes = store.objectWillChange.receive(on: RunLoop.main).sink { [weak self] _ in self?.refresh() }
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    var isDark: Bool {
        switch store.options.theme {
        case .light: return false
        case .dark: return true
        case .system: return systemIsDark()
        }
    }

    var card: WidgetCard { WidgetCard(settings: store.settings, options: store.options, now: now(), dark: isDark) }

    /// Puts the window where it was, or in the top right corner, then starts the clock.
    func show() {
        host.hosting.rootView = card
        place()
        refresh()
        startTimer()
    }

    /// Call after anything changes. Cheap enough to run every second.
    func refresh() {
        let options = store.options
        panel.level = options.placement == .onTop ? .floating : Self.desktopLevel
        panel.ignoresMouseEvents = options.locked
        host.locked = options.locked
        host.hosting.rootView = card
        fit()
        if options.visible {
            if !panel.isVisible { panel.orderFrontRegardless() }
        } else if panel.isVisible {
            panel.orderOut(nil)
        }
    }

    /// The window takes the size of its content and keeps its top left corner, so text keeps its size when a time disappears.
    func fit() {
        let size = host.hosting.fittingSize
        var frame = panel.frame
        guard size.width > 0, size.height > 0, frame.size != size else { return }
        let top = frame.maxY
        frame.size = size
        frame.origin.y = top - size.height
        setFrame(frame)
    }

    func place() {
        let size = host.hosting.fittingSize
        let screens = NSScreen.screens.map(\.visibleFrame)
        let main = NSScreen.main?.visibleFrame ?? screens.first ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let topLeft = store.options.origin ?? CGPoint(x: main.maxX - size.width - 24, y: main.maxY - 24)
        setFrame(Self.keepOnScreen(NSRect(x: topLeft.x, y: topLeft.y - size.height, width: size.width, height: size.height), screens: screens))
    }

    func resetPosition() {
        store.options.origin = nil
        place()
        refresh()
    }

    /// A widget left on a screen that has gone comes back to the main one.
    static func keepOnScreen(_ rect: NSRect, screens: [NSRect]) -> NSRect {
        guard let first = screens.first else { return rect }
        let visible = screens.contains { screen in
            let overlap = screen.intersection(rect)
            return !overlap.isNull && overlap.width >= min(40, rect.width) && overlap.height >= min(20, rect.height)
        }
        if visible { return rect }
        var moved = rect
        moved.origin.x = min(max(rect.minX, first.minX), first.maxX - rect.width)
        moved.origin.y = min(max(rect.minY, first.minY), first.maxY - rect.height)
        return moved
    }

    private func setFrame(_ frame: NSRect) {
        placing = true
        panel.setFrame(frame, display: true)
        placing = false
    }

    func windowDidMove(_ notification: Notification) {
        guard !placing else { return }
        let origin = CGPoint(x: panel.frame.minX, y: panel.frame.maxY)
        if store.options.origin != origin { store.options.origin = origin }
    }

    @objc private func screensChanged() {
        setFrame(Self.keepOnScreen(panel.frame, screens: NSScreen.screens.map(\.visibleFrame)))
    }

    private func startTimer() {
        timer?.invalidate()
        // Tick just after each full second, like a clock.
        let next = Date(timeIntervalSinceReferenceDate: Date().timeIntervalSinceReferenceDate.rounded(.down) + 1.02)
        let timer = Timer(fireAt: next, interval: 1, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        timer.tolerance = 0.05
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc private func tick() {
        refresh()
        ticked(now())
    }
}
