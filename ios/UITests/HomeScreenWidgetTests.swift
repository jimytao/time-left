import XCTest

/// Adds the widgets to a real Home Screen, the way a person would.
final class HomeScreenWidgetTests: XCTestCase {
    private let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() { continueAfterFailure = false }

    func testAddAndEditWidgets() {
        XCUIApplication().launch() // Registers the widget with the system.
        XCUIDevice.shared.press(.home)
        sleep(2)
        addWidget(page: 0)
        addWidget(page: 1)
        snap("home-screen")

        let widget = home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Until bedtime' OR label CONTAINS 'Past bedtime'")).firstMatch
        XCTAssertTrue(widget.waitForExistence(timeout: 10), home.debugDescription)
        widget.press(forDuration: 1.5)
        tap(home.buttons["Edit Widget"])
        sleep(2)
        snap("edit-widget")
    }

    /// The widget gallery shows small first, then medium.
    private func addWidget(page: Int) {
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).press(forDuration: 2)
        tap(home.buttons["Edit"])
        tap(home.buttons["Add Widget"])
        let search = home.searchFields.firstMatch
        tap(search)
        search.typeText("Time Left")
        sleep(2)
        snap("search-\(page)")
        tap(home.cells.matching(NSPredicate(format: "label CONTAINS 'Time Left'")).firstMatch)
        sleep(2)
        for _ in 0..<page { home.swipeLeft(); sleep(1) }
        snap("gallery-\(page)")
        tap(home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch)
        sleep(2)
        tap(home.buttons["Done"])
        sleep(2)
    }

    private func tap(_ element: XCUIElement, line: UInt = #line) {
        if !element.waitForExistence(timeout: 10) {
            snap("missing-line-\(line)")
            XCTFail("Not found: \(element)\n\(home.debugDescription)", line: line)
        }
        element.tap()
    }

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
