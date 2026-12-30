import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct TimeLeftWidgets: WidgetBundle {
    var body: some Widget {
        CountdownWidget()
        CountdownLiveActivity()
    }
}

/// Settings live in the widget itself (touch and hold, Edit Widget). That needs no App Group,
/// so it keeps working when the app is sideloaded, and each widget can count to a different time.
struct TargetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Daily Target"
    static let description = IntentDescription("Counts down to one time of day.")

    @Parameter(title: "Until", default: "bedtime")
    var name: String

    @Parameter(title: "Hour (0-23)", default: 23, inclusiveRange: (0, 23))
    var hour: Int

    @Parameter(title: "Minute", default: 30, inclusiveRange: (0, 59))
    var minute: Int

    @Parameter(title: "New day starts at hour", default: 0, inclusiveRange: (0, 23))
    var resetHour: Int
}

struct CountdownEntry: TimelineEntry {
    var date: Date
    var name: String
    var day: Countdown.Day

    init(date: Date, intent: TargetIntent) {
        self.date = date
        name = intent.name
        day = Countdown.day(at: date, resetMinutes: intent.resetHour * 60, targetMinutes: intent.hour * 60 + intent.minute)
    }
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CountdownEntry { CountdownEntry(date: .now, intent: TargetIntent()) }

    func snapshot(for intent: TargetIntent, in context: Context) async -> CountdownEntry {
        CountdownEntry(date: .now, intent: intent)
    }

    func timeline(for intent: TargetIntent, in context: Context) async -> Timeline<CountdownEntry> {
        // Four hours of minutes per reload stays far below the system's daily reload budget.
        let entries = Countdown.refreshDates(from: .now, count: 240).map { CountdownEntry(date: $0, intent: intent) }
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
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct EntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: CountdownEntry

    var body: some View {
        CountdownWidgetView(name: entry.name, day: entry.day, now: entry.date, family: family)
            .containerBackground(.background, for: .widget)
    }
}

struct CountdownLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CountdownAttributes.self) { context in
            let state = context.state, over = state.over || context.isStale
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(Countdown.label(state.name, over: over)).foregroundStyle(.secondary)
                    Spacer()
                    LiveTimer(state: state, over: over).font(.system(size: 34, weight: .semibold, design: .rounded))
                }
                LiveBar(state: state, over: over)
            }
            .padding(16)
        } dynamicIsland: { context in
            let state = context.state, over = state.over || context.isStale
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(Countdown.label(state.name, over: over)).foregroundStyle(.secondary).padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    LiveTimer(state: state, over: over).font(.title2.weight(.semibold)).padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    LiveBar(state: state, over: over).padding(.horizontal, 6)
                }
            } compactLeading: {
                LiveRing(state: state, over: over)
            } compactTrailing: {
                LiveTimer(state: state, over: over).font(.caption.weight(.semibold)).frame(maxWidth: 58)
            } minimal: {
                LiveRing(state: state, over: over)
            }
        }
    }
}

private func stateColor(_ over: Bool) -> Color { (over ? Countdown.Urgency.urgent : .calm).color }

/// The system keeps this running, so it stays exact without any updates from the app.
private struct LiveTimer: View {
    var state: CountdownAttributes.ContentState
    var over: Bool

    var body: some View {
        Group {
            if over {
                Text(timerInterval: state.target...state.target.addingTimeInterval(24 * 3600), countsDown: false)
            } else {
                Text(timerInterval: state.start...state.target, countsDown: true)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .foregroundStyle(over ? stateColor(true) : .primary)
    }
}

private struct LiveBar: View {
    var state: CountdownAttributes.ContentState
    var over: Bool

    var body: some View {
        if over {
            DayBar(fraction: 0, color: stateColor(true))
        } else {
            ProgressView(timerInterval: state.start...state.target, countsDown: true, label: { EmptyView() }, currentValueLabel: { EmptyView() })
                .tint(stateColor(false))
        }
    }
}

private struct LiveRing: View {
    var state: CountdownAttributes.ContentState
    var over: Bool

    var body: some View {
        if over {
            Image(systemName: "exclamationmark.circle.fill").foregroundStyle(stateColor(true))
        } else {
            ProgressView(timerInterval: state.start...state.target, countsDown: true, label: { EmptyView() }, currentValueLabel: { EmptyView() })
                .progressViewStyle(.circular)
                .tint(stateColor(false))
                .frame(width: 20, height: 20)
        }
    }
}
