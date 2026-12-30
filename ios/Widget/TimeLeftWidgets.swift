import AppIntents
import SwiftUI
import WidgetKit

@main
struct TimeLeftWidgets: WidgetBundle {
    var body: some Widget {
        CountdownWidget()
    }
}

/// A widget shows the app's times unless it is given its own. Its own times are stored in the widget,
/// which also works when a sideloading tool has left out the App Group.
struct TargetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Times"
    static let description = IntentDescription("Counts down to your times of day.")

    @Parameter(title: "Same times as the app", default: true)
    var followsApp: Bool

    @Parameter(title: "Until", default: "bedtime")
    var name: String

    @Parameter(title: "Hour (0-23)", default: 23, inclusiveRange: (0, 23))
    var hour: Int

    @Parameter(title: "Minute", default: 30, inclusiveRange: (0, 59))
    var minute: Int

    @Parameter(title: "Other times", description: "For example: Dinner 18:00, Gym 20:30")
    var others: String?

    @Parameter(title: "New day starts at hour", default: 0, inclusiveRange: (0, 23))
    var resetHour: Int

    static var parameterSummary: some ParameterSummary {
        When(\.$followsApp, .equalTo, true) {
            Summary { \.$followsApp }
        } otherwise: {
            Summary {
                \.$followsApp
                \.$name
                \.$hour
                \.$minute
                \.$others
                \.$resetHour
            }
        }
    }

    var settings: AppSettings {
        if followsApp, let shared = AppSettings.loadShared() { return shared }
        return AppSettings(name: name, targetMinutes: hour * 60 + minute, resetMinutes: resetHour * 60,
                           extras: AppSettings.parseTimes(others ?? ""))
    }
}

struct CountdownEntry: TimelineEntry {
    var date: Date
    var settings: AppSettings
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CountdownEntry { CountdownEntry(date: .now, settings: AppSettings()) }

    func snapshot(for intent: TargetIntent, in context: Context) async -> CountdownEntry {
        CountdownEntry(date: .now, settings: intent.settings)
    }

    func timeline(for intent: TargetIntent, in context: Context) async -> Timeline<CountdownEntry> {
        // Four hours of minutes per reload stays far below the system's daily reload budget.
        let settings = intent.settings
        let entries = Countdown.refreshDates(from: .now, count: 240).map { CountdownEntry(date: $0, settings: settings) }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "Countdown", intent: TargetIntent.self, provider: Provider()) { entry in
            EntryView(entry: entry)
        }
        .configurationDisplayName("Time Left")
        .description("How much of your day is left.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct EntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: CountdownEntry

    var body: some View {
        CountdownWidgetView(name: entry.settings.name, day: entry.settings.day(at: entry.date),
                            others: entry.settings.others(at: entry.date), now: entry.date, family: family)
            .containerBackground(.background, for: .widget)
    }
}
