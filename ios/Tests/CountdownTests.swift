import XCTest

final class CountdownTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Australia/Melbourne")!
        return c
    }()

    private func date(_ text: String) -> Date {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = calendar.timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f.date(from: text)!
    }

    private func left(_ now: String, reset: Int, target: Int) -> String {
        let day = Countdown.day(at: date(now), resetMinutes: reset, targetMinutes: target, calendar: calendar)
        let rest = day.remaining(at: date(now))
        return (rest < 0 ? "-" : "") + Countdown.text(rest, seconds: true)
    }

    func testRemaining() {
        XCTAssertEqual(left("2026-06-10 14:00:00", reset: 0, target: 1410), "9h 30m 00s")
        XCTAssertEqual(left("2026-06-10 00:00:01", reset: 0, target: 1410), "23h 29m 59s")
        XCTAssertEqual(left("2026-06-10 23:29:30", reset: 0, target: 1410), "30s")
        XCTAssertEqual(left("2026-06-10 23:45:00", reset: 0, target: 1410), "-15m 00s")
    }

    func testMidnightTargetCountsToEndOfDay() {
        XCTAssertEqual(left("2026-06-10 22:10:00", reset: 0, target: 0), "1h 50m 00s")
        XCTAssertEqual(left("2026-06-10 00:00:00", reset: 0, target: 0), "24h 00m 00s")
    }

    func testTargetAfterMidnight() {
        XCTAssertEqual(left("2026-06-10 22:00:00", reset: 300, target: 60), "3h 00m 00s")
        XCTAssertEqual(left("2026-06-11 00:30:00", reset: 300, target: 60), "30m 00s")
        XCTAssertEqual(left("2026-06-11 02:00:00", reset: 300, target: 60), "-1h 00m 00s")
    }

    func testDaylightSavingChangesRealTimeLeft() {
        // Melbourne skips 02:00-03:00 on 4 October 2026.
        XCTAssertEqual(left("2026-10-04 01:00:00", reset: 0, target: 1410), "21h 30m 00s")
    }

    func testTextWithoutSeconds() {
        XCTAssertEqual(Countdown.text(5 * 3600 + 3 * 60 + 59), "5h 03m")
        XCTAssertEqual(Countdown.text(47 * 60 + 10), "47m")
        XCTAssertEqual(Countdown.text(59), "<1m")
    }

    func testUrgency() {
        XCTAssertEqual(Countdown.urgency(2 * 3600), .calm)
        XCTAssertEqual(Countdown.urgency(2 * 3600 - 1), .soon)
        XCTAssertEqual(Countdown.urgency(30 * 60 - 1), .urgent)
        XCTAssertEqual(Countdown.urgency(-5), .urgent)
    }

    func testRefreshDatesFollowTheMinute() {
        let dates = Countdown.refreshDates(from: date("2026-06-10 14:00:20"), count: 3, calendar: calendar)
        XCTAssertEqual(dates, [date("2026-06-10 14:00:20"), date("2026-06-10 14:01:01"), date("2026-06-10 14:02:01")])
    }

    func testHoursLeft() {
        let day = Countdown.day(at: date("2026-06-10 20:15:00"), resetMinutes: 0, targetMinutes: 1410, calendar: calendar)
        let hours = day.hours(at: date("2026-06-10 20:15:00"))
        XCTAssertEqual(hours.count, 24)
        XCTAssertEqual(hours.suffix(5), [0, 0.25, 1, 1, 1])
        XCTAssertEqual(day.hours(at: date("2026-06-10 23:45:00")).reduce(0, +), 0)
    }

    func testOtherTimesAreHiddenOnceTheyHavePassed() {
        var settings = AppSettings()
        settings.extras = AppSettings.parseTimes("Breakfast 8:00, Gym 20:30, Lunch 12:30, Dinner 18:00")
        let others = settings.others(at: date("2026-06-10 17:00:00"), calendar: calendar)
        XCTAssertEqual(others.map(\.name), ["Dinner", "Gym"])
        XCTAssertEqual(others[0].remaining, 3600)

        func names(_ now: String) -> [String] { settings.others(at: date(now), calendar: calendar).map(\.name) }
        XCTAssertEqual(names("2026-06-10 17:59:59"), ["Dinner", "Gym"])
        XCTAssertEqual(names("2026-06-10 18:00:00"), ["Gym"])
        XCTAssertEqual(names("2026-06-10 23:59:59"), [])
        XCTAssertEqual(names("2026-06-11 00:00:00"), ["Breakfast", "Lunch", "Dinner", "Gym"])
    }

    func testTimesTypedIntoAWidget() {
        let times = AppSettings.parseTimes("Dinner 18:00, Night walk 21:05;Tea 25:00, nothing, 7:30")
        XCTAssertEqual(times.map(\.name), ["Dinner", "Night walk", "7:30"])
        XCTAssertEqual(times.map(\.minutes), [1080, 1265, 450])
        XCTAssertEqual(AppSettings.timesText(Array(times.prefix(2))), "Dinner 18:00, Night walk 21:05")
        XCTAssertEqual(AppSettings.parseTimes(""), [])
    }

    func testGroupNameFromProfile() {
        let plist = "<?xml version=\"1.0\"?><plist version=\"1.0\"><dict><key>Entitlements</key><dict><key>com.apple.security.application-groups</key>"
            + "<array><string>group.com.jimytao.timeleft.ABCDE12345</string></array></dict></dict></plist>"
        let profile = Data([0x30, 0x82, 0xFF]) + Data(plist.utf8) + Data([0x00, 0xFE])
        XCTAssertEqual(SharedStorage.groups(inProfile: profile), ["group.com.jimytao.timeleft.ABCDE12345"])
        XCTAssertEqual(SharedStorage.groups(inProfile: Data([1, 2, 3])), [])
    }
}
