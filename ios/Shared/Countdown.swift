import Foundation

/// Pure time arithmetic, no UI. Same rules as the Windows version.
enum Countdown {
    /// The current "day" and when its target falls.
    struct Day: Equatable {
        var start: Date
        var target: Date

        func remaining(at now: Date) -> TimeInterval { target.timeIntervalSince(now) }

        /// Share of the day that is left, 0 to 1.
        func fraction(at now: Date) -> Double {
            let total = target.timeIntervalSince(start)
            return total <= 0 ? 0 : min(1, max(0, remaining(at: now) / total))
        }

        /// One value per hour of the day, first hour first: how much of that hour is left, 0 to 1.
        func hours(at now: Date) -> [Double] {
            let count = max(1, Int((target.timeIntervalSince(start) / 3600).rounded(.up)))
            let left = remaining(at: now) / 3600
            return (0..<count).map { min(1, max(0, left - Double(count - 1 - $0))) }
        }
    }

    enum Urgency { case calm, soon, urgent }

    struct Part: Equatable {
        var number: String
        var unit: String
    }

    /// If target and reset are the same time (e.g. both 0:00), the target is the end of the day.
    static func day(at now: Date, resetMinutes: Int, targetMinutes: Int, calendar: Calendar = .current) -> Day {
        func moment(_ minutes: Int, _ date: Date, addingDays days: Int = 0) -> Date {
            let base = calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: date))!
            return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: base) ?? base
        }
        var start = moment(resetMinutes, now)
        if start > now { start = moment(resetMinutes, now, addingDays: -1) }
        var target = moment(targetMinutes, start)
        if target <= start { target = moment(targetMinutes, start, addingDays: 1) }
        return Day(start: start, target: target)
    }

    static func urgency(_ remaining: TimeInterval) -> Urgency {
        remaining < 30 * 60 ? .urgent : remaining < 2 * 3600 ? .soon : .calm
    }

    static func parts(_ interval: TimeInterval, seconds: Bool = false) -> [Part] {
        let total = Int(abs(interval).rounded(.down))
        let h = total / 3600, m = total / 60 % 60, s = total % 60
        if total < 60 { return seconds ? [Part(number: "\(s)", unit: "s")] : [Part(number: "<1", unit: "m")] }
        var parts: [Part] = []
        if h > 0 { parts.append(Part(number: "\(h)", unit: "h")) }
        parts.append(Part(number: h > 0 ? String(format: "%02d", m) : "\(m)", unit: "m"))
        if seconds { parts.append(Part(number: String(format: "%02d", s), unit: "s")) }
        return parts
    }

    static func text(_ interval: TimeInterval, seconds: Bool = false) -> String {
        parts(interval, seconds: seconds).map { $0.number + $0.unit }.joined(separator: " ")
    }

    static func label(_ name: String, over: Bool) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return (over ? "Past " : "Until ") + (trimmed.isEmpty ? "target" : trimmed)
    }

    /// When a widget needs to redraw: now, then just after each full minute.
    static func refreshDates(from now: Date, count: Int, calendar: Calendar = .current) -> [Date] {
        guard let minute = calendar.dateInterval(of: .minute, for: now)?.start else { return [now] }
        return [now] + (1..<max(1, count)).map { minute.addingTimeInterval(Double($0) * 60 + 1) }
    }
}
