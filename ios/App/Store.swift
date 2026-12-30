import Foundation

struct TimePoint: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = "Dinner"
    var minutes = 18 * 60
}

struct AppSettings: Codable, Equatable {
    var name = "bedtime"
    var targetMinutes = 23 * 60 + 30
    var resetMinutes = 0
    var extras: [TimePoint] = []

    func day(at now: Date) -> Countdown.Day { day(at: now, minutes: targetMinutes) }
    func day(at now: Date, minutes: Int) -> Countdown.Day {
        Countdown.day(at: now, resetMinutes: resetMinutes, targetMinutes: minutes)
    }

    private static let key = "settings"

    static func load() -> AppSettings {
        guard let data = UserDefaults.standard.data(forKey: key),
              let saved = try? JSONDecoder().decode(AppSettings.self, from: data) else { return AppSettings() }
        return saved
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.key) }
    }
}

final class Store: ObservableObject {
    @Published var settings = AppSettings.load() {
        didSet { if settings != oldValue { settings.save() } }
    }
}
