import AppKit
import SwiftUI
import XCTest
@testable import TimeLeft

/// The widget window itself: where it sits, how it takes clicks, its size. Runs inside the app.
@MainActor
final class WidgetTests: XCTestCase {
    private var store: Store!
    private var widget: WidgetController!
    private let suite = "com.jimytao.timeleft.mac.tests"

    /// 14:08 today: 9h 21m until 23:29.
    private let now = Calendar.current.date(bySettingHour: 14, minute: 8, second: 0, of: Date())!

    override func setUp() {
        UserDefaults().removePersistentDomain(forName: suite)
        store = Store(defaults: UserDefaults(suiteName: suite)!)
        store.settings.targetMinutes = 23 * 60 + 29
        widget = WidgetController(store: store)
        widget.now = { [now] in now }
        widget.systemIsDark = { true }
        widget.show()
    }

    override func tearDown() {
        widget.panel.orderOut(nil)
        UserDefaults().removePersistentDomain(forName: suite)
    }

    func testOnTopFloatsAboveAppWindowsOnEverySpace() {
        XCTAssertEqual(widget.panel.level, .floating)
        XCTAssertGreaterThan(widget.panel.level.rawValue, NSWindow.Level.normal.rawValue)
        XCTAssertTrue(widget.panel.isVisible)
        let behavior = widget.panel.collectionBehavior
        XCTAssertTrue(behavior.contains(.canJoinAllSpaces))
        XCTAssertTrue(behavior.contains(.stationary))
        XCTAssertTrue(behavior.contains(.fullScreenAuxiliary))
        XCTAssertFalse(widget.panel.hidesOnDeactivate)
        XCTAssertFalse(widget.panel.canBecomeKey, "Clicking the widget must not take focus from the app you are using")
    }

    func testOnTheDesktopSitsBelowAppWindowsAndAboveTheIcons() {
        store.options.placement = .onDesktop
        widget.refresh()
        XCTAssertEqual(widget.panel.level, WidgetController.desktopLevel)
        XCTAssertLessThan(widget.panel.level.rawValue, NSWindow.Level.normal.rawValue)
        XCTAssertGreaterThan(widget.panel.level.rawValue, Int(CGWindowLevelForKey(.desktopIconWindow)))
        XCTAssertTrue(widget.panel.isVisible)
    }

    func testLockedLetsClicksPassThrough() {
        XCTAssertFalse(widget.panel.ignoresMouseEvents)
        XCTAssertNotNil(widget.host.hitTest(NSPoint(x: 10, y: 10)))
        store.options.locked = true
        widget.refresh()
        XCTAssertTrue(widget.panel.ignoresMouseEvents)
        XCTAssertNil(widget.host.hitTest(NSPoint(x: 10, y: 10)))
    }

    func testWindowIsTheSizeOfItsContent() {
        let plain = widget.panel.frame
        XCTAssertEqual(plain.width, WidgetCard.width(seconds: false), accuracy: 1)
        XCTAssertGreaterThan(plain.height, 60)

        store.settings.extras = AppSettings.parseTimes("Dinner 18:00, Gym 20:30")
        widget.refresh()
        let taller = widget.panel.frame
        XCTAssertEqual(taller.width, plain.width, accuracy: 0.5)
        XCTAssertGreaterThan(taller.height, plain.height + 30, "Each other time adds a row")
        XCTAssertEqual(taller.maxY, plain.maxY, accuracy: 0.5, "The top edge stays where it was")
        XCTAssertEqual(taller.minX, plain.minX, accuracy: 0.5)

        store.settings.extras = []
        widget.refresh()
        XCTAssertEqual(widget.panel.frame.height, plain.height, accuracy: 0.5, "A time that is gone gives its room back")
    }

    func testResizingScalesEverythingTogether() {
        let small = widget.panel.frame.size
        widget.host.resizeBegan()
        widget.host.resized(2)
        XCTAssertEqual(store.options.scale, 2, accuracy: 0.001)
        let large = widget.panel.frame.size
        XCTAssertEqual(large.width, small.width * 2, accuracy: 2)
        XCTAssertEqual(large.height / large.width, small.height / small.width, accuracy: 0.02, "Keeps its proportions")
        widget.host.resized(100)
        XCTAssertEqual(store.options.scale, MacOptions.scales.upperBound)
    }

    func testSecondsMakeItWider() {
        store.options.showSeconds = true
        widget.refresh()
        XCTAssertEqual(widget.panel.frame.width, WidgetCard.width(seconds: true), accuracy: 1)
    }

    func testHiddenAndShownAgain() {
        store.options.visible = false
        widget.refresh()
        XCTAssertFalse(widget.panel.isVisible)
        store.options.visible = true
        widget.refresh()
        XCTAssertTrue(widget.panel.isVisible)
    }

    func testMovingIsRemembered() {
        widget.panel.setFrameOrigin(NSPoint(x: 200, y: 300))
        let frame = widget.panel.frame
        XCTAssertEqual(store.options.origin, CGPoint(x: frame.minX, y: frame.maxY))
        let again = Store(defaults: UserDefaults(suiteName: suite)!)
        XCTAssertEqual(again.options.origin, store.options.origin)
        XCTAssertFalse(again.isFirstLaunch)
    }

    func testAWidgetOffScreenComesBack() {
        let screen = NSRect(x: 0, y: 0, width: 1440, height: 875)
        let inside = NSRect(x: 100, y: 100, width: 242, height: 110)
        XCTAssertEqual(WidgetController.keepOnScreen(inside, screens: [screen]), inside)
        let gone = WidgetController.keepOnScreen(NSRect(x: 3000, y: -800, width: 242, height: 110), screens: [screen])
        XCTAssertTrue(screen.contains(gone))
        let partly = NSRect(x: 1400, y: 100, width: 242, height: 110) // 40 points still showing
        XCTAssertEqual(WidgetController.keepOnScreen(partly, screens: [screen]), partly)
    }

    func testSettingsSurviveARestart() {
        store.settings.name = "sleep"
        store.settings.extras = AppSettings.parseTimes("Dinner 18:00")
        store.options.placement = .onDesktop
        store.options.locked = true
        store.options.theme = .light
        let again = Store(defaults: UserDefaults(suiteName: suite)!)
        XCTAssertEqual(again.settings, store.settings)
        XCTAssertEqual(again.options, store.options)
    }

    func testOptionsFromAnOlderVersion() throws {
        let old = try JSONDecoder().decode(MacOptions.self, from: Data(#"{"locked": true, "placement": "somewhere", "scale": 99}"#.utf8))
        XCTAssertTrue(old.locked)
        XCTAssertEqual(old.placement, .onTop)
        XCTAssertEqual(old.scale, MacOptions.scales.upperBound)
        XCTAssertTrue(old.showBar)
    }

    func testMenuBarTitle() {
        var settings = AppSettings()
        settings.targetMinutes = 23 * 60 + 29
        XCTAssertEqual(MenuBarController.title(settings, at: now), "9h 21m")
        settings.targetMinutes = 13 * 60 + 18
        settings.resetMinutes = 6 * 60
        XCTAssertEqual(MenuBarController.title(settings, at: now), "+50m")
    }

    // MARK: Pictures

    /// Draws the real window into a picture, as a check that it draws at all and for the pull request.
    func testTheWindowDraws() throws {
        store.settings.extras = AppSettings.parseTimes("Dinner 18:00, Gym 20:30")
        widget.refresh()
        let view = widget.host
        view.layoutSubtreeIfNeeded()
        let rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: rep)
        var opaque = 0
        for x in stride(from: 0, to: rep.pixelsWide, by: 4) {
            for y in stride(from: 0, to: rep.pixelsHigh, by: 4) where (rep.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.5 { opaque += 1 }
        }
        XCTAssertGreaterThan(opaque, 100, "The window is empty")
        try save(rep, "window")
    }

    /// Every look of the widget side by side, on a wallpaper colour.
    func testGallery() throws {
        func card(_ left: TimeInterval, others: String = "", dark: Bool = true, _ change: (inout MacOptions) -> Void = { _ in }) -> some View {
            var settings = AppSettings()
            let target = now.addingTimeInterval(left)
            let c = Calendar.current.dateComponents([.hour, .minute], from: target)
            settings.targetMinutes = c.hour! * 60 + c.minute!
            settings.resetMinutes = left < 0 ? 6 * 60 : 0
            settings.extras = AppSettings.parseTimes(others)
            var options = MacOptions()
            options.locked = true
            change(&options)
            return WidgetCard(settings: settings, options: options, now: now, dark: dark)
        }
        let gallery = HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 24) {
                card(9 * 3600 + 21 * 60, others: "Dinner 18:00, Gym 20:30")
                card(9 * 3600 + 21 * 60, dark: false)
                card(80 * 60, others: "Dinner 15:00", dark: false)
            }
            VStack(alignment: .leading, spacing: 24) {
                card(17 * 60, others: "Dinner 14:20")
                card(-50 * 60)
                card(9 * 3600 + 21 * 60) { $0.showSeconds = true }
                card(9 * 3600 + 21 * 60, others: "Dinner 18:00") { $0.locked = false }
                card(9 * 3600 + 21 * 60) { $0.opacity = 0; $0.showBar = false }
            }
        }
        .padding(28)
        .background(Palette.rgb(0x7B8FA8))
        let renderer = ImageRenderer(content: gallery)
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.cgImage)
        XCTAssertGreaterThan(image.width, 1000)
        try save(NSBitmapImageRep(cgImage: image), "gallery")
    }

    private func save(_ rep: NSBitmapImageRep, _ name: String) throws {
        let png = try XCTUnwrap(rep.representation(using: .png, properties: [:]))
        let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let folder = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try png.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
        }
    }
}
