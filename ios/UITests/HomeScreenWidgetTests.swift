import XCTest

/// Adds the widgets to a real Home Screen, the way a person would.
final class HomeScreenWidgetTests: XCTestCase {
    private let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() { continueAfterFailure = false }

    func testWidgetsShowTheAppsTimes() {
        // Add a second time by hand, as a person would.
        let app = XCUIApplication()
        app.launch()
        let add = app.buttons["Add a time"]
        for _ in 0..<4 where !(add.exists && add.isHittable) { app.swipeUp() }
        tap(add)
        snap("app-with-dinner")
        XCUIDevice.shared.press(.home)
        sleep(2)
        addWidget(page: 0)
        expectOnHomeScreen("bedtime")
        expectOnHomeScreen("Dinner")
        snap("home-small")

        // Changing the app must also change a widget that is already there.
        app.launchArguments = ["-demo"]
        app.launch()
        XCUIDevice.shared.press(.home)
        sleep(3)
        addWidget(page: 1)
        expectOnHomeScreen("Gym")
        snap("home-medium")
        addWidget(page: 2)
        expectOnHomeScreen("of the day left") // Only the large widget says this when there are other times.
        sleep(5)
        snap("home-large")
        XCTAssertFalse(widget("Breakfast").exists, "A time that has passed is still shown")

        widget("bedtime").press(forDuration: 1)
        // Usually a menu opens. On a slow machine the touch lasts longer and starts editing the Home Screen
        // instead, where a tap on the widget opens its settings. Either can take a while to appear.
        let menuItem = home.buttons["Edit Widget"], done = home.buttons["Done"]
        let deadline = Date.now.addingTimeInterval(60)
        while !menuItem.exists, !done.exists, Date.now < deadline { sleep(1) }
        if menuItem.exists { menuItem.tap() } else { widget("bedtime").tap() }
        XCTAssertTrue(home.switches.firstMatch.waitForExistence(timeout: 60), "The widget's settings did not load")
        sleep(1)
        snap("edit-widget")
        // The label is part of the switch, so touch its right end. A busy simulator can miss a touch.
        let followsApp = home.switches.firstMatch
        for _ in 0..<5 where followsApp.value as? String == "1" {
            followsApp.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
            sleep(4)
        }
        expectOnHomeScreen("Other times")
        snap("edit-widget-own-times")
    }

    private func widget(_ text: String) -> XCUIElement {
        home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func expectOnHomeScreen(_ text: String, line: UInt = #line) {
        if !widget(text).waitForExistence(timeout: 20) {
            snap("no-\(text)")
            XCTFail("\(text) is not on the Home Screen\n\(home.debugDescription)", line: line)
        }
    }

    /// The widget gallery shows small first, then medium, then large.
    private func addWidget(page: Int) {
        let result = home.cells.matching(NSPredicate(format: "label CONTAINS 'Time Left'")).firstMatch
        searchGallery()
        // The system can take a while to list the widgets of an app that was only just installed.
        for _ in 0..<8 where !result.waitForExistence(timeout: 8) {
            tap(home.buttons["Close"])
            sleep(5)
            searchGallery()
        }
        tap(result)
        sleep(2)
        for _ in 0..<page { home.swipeLeft(); sleep(1) }
        snap("gallery-\(page)")
        tap(home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch)
        sleep(2)
        // Sometimes the system has already left editing by itself.
        let done = home.buttons["Done"]
        if done.waitForExistence(timeout: 4), done.isHittable { done.tap() }
        sleep(2)
    }

    private func searchGallery() {
        let edit = home.buttons["Edit"]
        if !edit.exists {
            home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).press(forDuration: 2)
            // Held on an icon instead of an empty spot.
            let editHomeScreen = home.buttons["Edit Home Screen"]
            if editHomeScreen.waitForExistence(timeout: 2) { editHomeScreen.tap() }
        }
        tap(edit)
        tap(home.buttons["Add Widget"])
        let search = home.searchFields.firstMatch
        tap(search)
        search.typeText("Time Left")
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
