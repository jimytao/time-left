import Foundation

struct TimePoint: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = "Dinner"
    var minutes = 18 * 60
}

/// One of the smaller times under the main target.
struct OtherTime: Identifiable, Equatable {
    var id: UUID
    var name: String
    var target: Date
    var remaining: TimeInterval
    var over: Bool { remaining <= 0 }
}

struct AppSettings: Codable, Equatable {
    var name = "bedtime"
    var targetMinutes = 23 * 60 + 30
    var resetMinutes = 0
    var extras: [TimePoint] = []

    func day(at now: Date, calendar: Calendar = .current) -> Countdown.Day {
        Countdown.day(at: now, resetMinutes: resetMinutes, targetMinutes: targetMinutes, calendar: calendar)
    }

    /// What is coming next goes first, then what has passed, latest first. A widget shows as many as it has room for.
    func others(at now: Date, calendar: Calendar = .current) -> [OtherTime] {
        let all = extras.map { point in
            let day = Countdown.day(at: now, resetMinutes: resetMinutes, targetMinutes: point.minutes, calendar: calendar)
            return OtherTime(id: point.id, name: point.name, target: day.target, remaining: day.remaining(at: now))
        }
        return all.filter { !$0.over }.sorted { $0.remaining < $1.remaining } + all.filter(\.over).sorted { $0.remaining > $1.remaining }
    }

    /// "Dinner 18:00, Gym 20:30", as typed into a widget's own settings.
    static func parseTimes(_ text: String) -> [TimePoint] {
        text.split(whereSeparator: { ",;，；\n".contains($0) }).compactMap { item in
            let words = item.split(separator: " ")
            guard let clock = words.last?.split(whereSeparator: { ":：".contains($0) }), clock.count == 2,
                  let hour = Int(clock[0]), let minute = Int(clock[1]), 0..<24 ~= hour, 0..<60 ~= minute else { return nil }
            let name = words.dropLast().joined(separator: " ")
            return TimePoint(name: name.isEmpty ? String(words[0]) : name, minutes: hour * 60 + minute)
        }
    }

    static func timesText(_ points: [TimePoint]) -> String {
        points.map { "\($0.name) \($0.minutes / 60):" + String(format: "%02d", $0.minutes % 60) }.joined(separator: ", ")
    }

    // MARK: Storage

    private static let key = "settings"

    static func load() -> AppSettings {
        // Version 1.0 kept the settings in the app itself.
        read(from: SharedStorage.defaults) ?? read(from: .standard) ?? AppSettings()
    }

    /// Nil when the widget cannot see the app's settings.
    static func loadShared() -> AppSettings? {
        SharedStorage.defaults.map { read(from: $0) ?? AppSettings() }
    }

    private static func read(from defaults: UserDefaults?) -> AppSettings? {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(AppSettings.self, from: $0) }
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
        SharedStorage.defaults?.set(data, forKey: Self.key)
    }
}

/// The App Group the app and its widgets share. Sideloading tools rename the group, or leave it out,
/// so the real name is read from the provisioning profile inside the app.
enum SharedStorage {
    static let defaults: UserDefaults? = groupName.flatMap { UserDefaults(suiteName: $0) }

    private static let builtInName = "group.com.jimytao.timeleft"

    private static let groupName: String? = {
        let profile = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision").flatMap { try? Data(contentsOf: $0) }
        let renamed = profile.map(groups(inProfile:)) ?? []
        let candidates = [builtInName] + renamed.filter { $0.contains("timeleft") }.sorted() + renamed.filter { !$0.contains("timeleft") }.sorted()
        return candidates.first { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }
    }()

    /// A profile is a signed file with a property list in the middle.
    static func groups(inProfile data: Data) -> [String] {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any] else { return [] }
        return entitlements["com.apple.security.application-groups"] as? [String] ?? []
    }
}
