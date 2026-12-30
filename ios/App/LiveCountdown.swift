import ActivityKit
import AppIntents
import Foundation

/// Starts and stops the countdown in the Dynamic Island and on the Lock Screen.
enum LiveCountdown {
    static var isRunning: Bool { Activity<CountdownAttributes>.activities.contains { $0.activityState == .active || $0.activityState == .stale } }

    /// Starting again replaces the running one, which also restarts the system's 8-hour limit.
    static func start(_ settings: AppSettings) async throws {
        await stop()
        let now = Date.now, day = settings.day(at: now), over = day.remaining(at: now) <= 0
        let state = CountdownAttributes.ContentState(name: settings.name, start: day.start, target: day.target, over: over)
        _ = try Activity.request(attributes: CountdownAttributes(),
                                 content: ActivityContent(state: state, staleDate: over ? nil : day.target))
    }

    static func stop() async {
        for activity in Activity<CountdownAttributes>.activities { await activity.end(nil, dismissalPolicy: .immediate) }
    }
}

/// For the Shortcuts app: an automation can run this whenever a video app is opened.
struct ShowCountdownIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Show Countdown"
    static let description = IntentDescription("Shows the time left in the Dynamic Island and on the Lock Screen.")

    func perform() async throws -> some IntentResult {
        try await LiveCountdown.start(.load())
        return .result()
    }
}

struct TimeLeftShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ShowCountdownIntent(), phrases: ["Show \(.applicationName)"], shortTitle: "Show Countdown", systemImageName: "timer")
    }
}
