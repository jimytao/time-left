import SwiftUI

struct ContentView: View {
    @ObservedObject var store: Store
    @Environment(\.scenePhase) private var scenePhase

    private static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""

    var body: some View {
        NavigationStack {
            Form {
                Section { TimelineView(.periodic(from: .now, by: 1)) { summary(at: $0.date) } }

                Section {
                    Label("Touch and hold an empty spot on the Home Screen", systemImage: "1.circle")
                    Label("Tap Edit, then Add Widget, and search for Time Left", systemImage: "2.circle")
                    Label("Swipe to pick small, medium or large. Larger widgets show more of your times", systemImage: "3.circle")
                } header: {
                    Text("Put it on your Home Screen")
                } footer: {
                    if store.widgetsFollowApp {
                        Text("Widgets show the times below. To give one its own, touch and hold it and choose Edit Widget.")
                    }
                }

                if !store.widgetsFollowApp {
                    Section {
                        Button("Copy my other times") { UIPasteboard.general.string = AppSettings.timesText(store.settings.extras) }
                            .disabled(store.settings.extras.isEmpty)
                    } footer: {
                        Text("The tool that installed this app did not let it share data with its widgets. Touch and hold the widget, choose Edit Widget, turn off Same times as the app, and paste your times into Other times.")
                    }
                }

                Section {
                    HStack {
                        Text("Until")
                        TextField("bedtime", text: $store.settings.name).multilineTextAlignment(.trailing)
                    }
                    DatePicker("Time", selection: time($store.settings.targetMinutes), displayedComponents: .hourAndMinute)
                    DatePicker("A new day starts at", selection: time($store.settings.resetMinutes), displayedComponents: .hourAndMinute)
                } header: {
                    Text("Daily target")
                } footer: {
                    if targetIsAfterMidnight {
                        Text("Your target is after midnight. Start the new day at about 6:00, or this will read as overdue all day.").foregroundStyle(.red)
                    }
                }

                Section {
                    ForEach($store.settings.extras) { $point in
                        HStack {
                            TextField("Name", text: $point.name)
                            DatePicker(point.name, selection: time($point.minutes), displayedComponents: .hourAndMinute).labelsHidden()
                        }
                    }
                    .onDelete { store.settings.extras.remove(atOffsets: $0) }
                    Button("Add a time") { store.settings.extras.append(TimePoint()) }
                } header: {
                    Text("Other times")
                } footer: {
                    Text("Once a time has passed, it is hidden until the next day.")
                }

                Section {} footer: { Text("Time Left \(Self.version)").frame(maxWidth: .infinity) }
            }
            .navigationTitle("Time Left")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: scenePhase) { _, phase in if phase != .active { store.updateWidgets() } }
        }
    }

    private func summary(at now: Date) -> some View {
        let day = store.settings.day(at: now), left = day.remaining(at: now), urgency = Countdown.urgency(left)
        return VStack(alignment: .leading, spacing: 8) {
            Text(Countdown.label(store.settings.name, over: left <= 0)).foregroundStyle(.secondary)
            BigTime(interval: left, seconds: true, size: 54).foregroundStyle(urgency.numberColor)
            DayBar(fraction: day.fraction(at: now), color: urgency.color, height: 8)
            ForEach(store.settings.others(at: now)) { OtherRow(other: $0, font: .body, showsClock: true).padding(.top, 4) }
        }
        .padding(.vertical, 8)
    }

    private var targetIsAfterMidnight: Bool {
        store.settings.targetMinutes > store.settings.resetMinutes && store.settings.targetMinutes <= 6 * 60
    }

    /// Settings store minutes since midnight; DatePicker wants a Date.
    private func time(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: .now) ?? .now },
            set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            }
        )
    }
}
